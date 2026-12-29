# SPDX-License-Identifier: GPL-2.0-or-later
"""Build a no-JIT Kernarium blob from the pinned Oniro ext4 partitions."""
from pathlib import Path
import gzip, hashlib, html, subprocess, sys, zipfile

deps=Path(__file__).resolve().parents[1]/'.deps'
root=deps/'ohroot'
tools=deps/'Kernarium/tools/aot'
libs=['/system/lib/ld-musl-aarch64.so.1',
      '/system/lib64/libskia_canvaskit.z.so',
      '/system/lib64/platformsdk/libark_jsruntime.so',
      '/system/lib64/lib2d_graphics.z.so',
      '/system/lib64/librender_service.z.so',
      '/system/lib64/platformsdk/librender_service_base.z.so',
      '/system/lib64/libc++_shared.so',
      '/system/lib64/chipset-sdk-sp/libc++.so',
      '/system/lib64/chipset-sdk-sp/libeventhandler.z.so',
      '/system/lib64/chipset-sdk-sp/libutils.z.so',
      '/system/lib64/libhilog.so',
      '/system/lib64/platformsdk/libipc_single.z.so',
      '/system/lib64/ndk/libffrt.so',
      '/system/lib64/platformsdk/libjs_environment.z.so',
      '/system/lib64/platformsdk/libruntime.z.so',
      '/system/lib64/platformsdk/libace_napi.z.so',
      '/system/lib64/chipset-sdk-sp/libbegetutil.z.so',
      '/system/lib64/chipset-sdk-sp/libhitrace_meter.so',
      '/system/lib64/chipset-sdk-sp/libsec_shared.z.so',
      '/system/lib64/chipset-sdk-sp/libunwinder.z.so',
      '/system/lib64/platformsdk/libace_compatible.z.so',
      '/vendor/lib64/chipsetsdk/libgallium_dri.so']
def extract(name,target):
    target.parent.mkdir(exist_ok=True,parents=True)
    target.unlink(missing_ok=True)
    part='vendor' if name.startswith('/vendor/') else 'system'
    subprocess.run(['/opt/homebrew/opt/e2fsprogs/sbin/debugfs','-R',
                    f'dump {name.removeprefix("/vendor")} "{target}"',
                    deps/'guest'/(part+'.img')],check=True)
    assert target.stat().st_size>0
for name in libs:
    extract(name,root/name[1:])
# Translate Oniro's plain-text notice records into the rewriter's XML format.
notice=root/'system/etc/NOTICE.txt'
extract('/system/etc/NOTICE.txt',notice)
with gzip.open(notice.with_suffix('.xml.gz'),'wt') as out:
    out.write('<licenses>\n')
    for section in notice.read_text(errors='replace').split('Notices for file(s):')[1:]:
        files,sep,body=section.partition('-'*60)
        matched=set(files.splitlines()).intersection(libs)
        # Oniro moves this library into platformsdk at installation.
        if '/system/lib64/librender_service_base.z.so' in files.splitlines():
            matched.add('/system/lib64/platformsdk/librender_service_base.z.so')
        if not matched:continue
        assert sep and body.strip()
        key=hashlib.sha256(body.encode()).hexdigest()
        for name in sorted(matched):
            out.write(f'<file-name contentId="{key}" lib="{name}">{name}</file-name>\n')
        out.write(f'<file-content contentId="{key}"><![CDATA[{html.escape(body)}]]></file-content>\n')
    out.write('</licenses>')
with zipfile.ZipFile(deps/'oniro.zip') as archive:
    manifest=archive.read('images/SHA256SUMS')
system=next(line.split()[0] for line in manifest.decode().splitlines() if line.endswith('  system.img'))
# Use a private source copy so the upstream Android build and its library
# manifest stay intact. Retain the upstream artifact and source checks.
import shutil
repo=deps/'Kernarium-OH'
subprocess.run(['rsync','-a','--exclude=.git','--exclude=tools/aot/libraries.txt',
                str(deps/'Kernarium')+'/',str(repo)+'/'],check=True)
(repo/'tools/aot/libraries.txt').write_text(''.join(f'library {lib}\n' for lib in libs))
tools=repo/'tools/aot'
# The vendor combines Mesa and LLVM in one ELF. Emitting both in one A64
# unit overflows the direct branch range. Limit entries to the Mesa region
# and the Virgl driver of this pinned build. Keep the complete page table and original hashes.
rewrite=tools/'rewrite.py'
source=(deps/'Kernarium/tools/aot/rewrite.py').read_text()
anchor='        self.covered: set[int] = set()'
assert source.count(anchor)==1
# Stripped ACE has a single 40 MiB symbol covering almost all of .text.
# Intersect the known code with the hot MiB regions from the unlock trace
# before decoding. The normal rewriter handles exits to untranslated PCs.
source=source.replace(anchor,"""
        if name == '/system/lib64/platformsdk/libace_compatible.z.so':
            regions = (0x9, 0xb, 0xe, 0x14, 0x15, 0x20, 0x22, 0x23, 0x2c, 0x2e, 0x31)
            self.functions = [
                elf64.Function(max(f.start,r<<20), min(f.end,(r+1)<<20))
                for f in self.functions for r in regions
                if f.start < (r+1)<<20 and f.end > r<<20]
""" + anchor)
anchor='        self.text_coverage = self._cover_unsized_text()'
assert source.count(anchor)==1
rewrite.write_text(source.replace(anchor,"""
        if name == '/system/lib64/platformsdk/libace_compatible.z.so':
            self.text_coverage = {'bytes': self.elf.sections['.text'][2],
                                  'baseline_bytes': 4*len(self.covered), 'added_bytes': 0}
        else:
            self.text_coverage = self._cover_unsized_text()
        if name == '/vendor/lib64/chipsetsdk/libgallium_dri.so':
            self.functions = [f for f in self.functions if f.end <= 0x12e0000 or 0x2974000 <= f.start < 0x2990000]
            self.covered = {pc for f in self.functions for pc in range(f.start, f.end, 4)}
            self.words = {pc: self.words[pc] for pc in self.covered}
"""))
subprocess.run([sys.executable,tools/'rewrite.py','--root',root,'--out',deps/'oh-aot',
                '--release-id','oniro-7.0.7','--release-manifest-sha256',hashlib.sha256(manifest).hexdigest(),
                '--system-partition-sha256',system,'--jobs','3',
                *[arg for name in libs for arg in ('--library',name)]],check=True)

sys.path.insert(0,str(tools))
import release_artifact as artifact
out=deps/'oh-artifact'
out.mkdir(exist_ok=True)
for filename in ('blob.bin','manifest.json','licences.json'):
    shutil.copyfile(deps/'oh-aot'/filename,out/filename)
identity=dict(release_id='oniro-7.0.7',release_manifest_sha256=hashlib.sha256(manifest).hexdigest(),
              system_partition_sha256=system)
artifact.write_description(out,identity,libs,[],repo)
artifact.verify(out,repo=repo,_sources=(root,{}))
(out.parent/'oniro.h').write_text('#define IH_RELEASE "--aot-release='+','.join(identity.values())+'"\n')
