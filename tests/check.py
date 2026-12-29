# SPDX-License-Identifier: GPL-2.0-or-later
import pathlib,subprocess,socket,shutil,time,tempfile,hashlib,zipfile
root=pathlib.Path(__file__).resolve().parents[1]
src=root/'build/Payload/iHarmony.app/Guest'
deps=root/'.deps'
def check(cmd,ok=True):
    assert (subprocess.run(cmd).returncode==0)==ok
def run(full,index):
    a,b=socket.socketpair()
    a.settimeout(.4)
    log=bytearray()
    sent=False
    limit=time.monotonic()+(90 if full else 15)
    with (deps/f'host-{index}.log').open('wb') as out:
        p=subprocess.Popen([deps/'host',folder,'full' if full else 'shell',str(b.fileno())],pass_fds=[b.fileno()],stdout=out,stderr=out)
        b.close()
        try:
            while time.monotonic()<limit:
                try:chunk=a.recv(65536)
                except socket.timeout:continue
                if not chunk:break
                log+=chunk
                if full:
                    if b'key: bootevent.appfwk.ready' in log and b'key: bootevent.renderservice.ready' in log:break
                elif b'ohos #' in log and not sent:
                    a.sendall(b'uname -m\nls /system/app\nls /vendor/etc\necho $((7*9))\npoweroff -f\n')
                    sent=True
            if not full:assert p.wait(4)==0
        finally:
            if p.poll() is None:p.kill();p.wait()
            a.close()
            (deps/f'serial-{index}.log').write_bytes(log)
    if full:
        for x in [b'ubdd to /data successful',b'ServiceExec samgr',b'ServiceExec appspawn',b'set samgr ready ret : succeed',b'key: bootevent.renderservice.ready',b'key: bootevent.appfwk.ready']:
            assert x in log,x
        assert b'Kernel panic' not in log
        print('System startup checks passed',index,flush=True)
    else:
        for x in [b'ohos #',b'aarch64',b'SceneBoard',b'fstab.emulator',b'\n63\r']:
            assert x in log,x
        print('Recovery passed',index,flush=True)
with tempfile.TemporaryDirectory(dir=deps) as tmp:
    folder=pathlib.Path(tmp)
    shutil.copy(src/'ramdisk.img',folder)
    check([deps/'unpack',src/'vendor.img.gz',folder/'broken','1234'],False)
    assert not (folder/'broken').exists()
    z=zipfile.ZipFile(deps/'oniro.zip')
    hashes={line.split()[1]:line.split()[0] for line in z.read('images/SHA256SUMS').decode().splitlines()}
    for name in ['system.img','updater.img','vendor.img','userdata.img']:
        target=folder/name
        cmd=[deps/'unpack',src/(name+'.gz'),target,str(z.getinfo('images/'+name).file_size)]
        check(cmd)
        stamp=target.stat().st_mtime_ns
        check(cmd)
        assert target.stat().st_mtime_ns==stamp
        with target.open('rb') as f:actual=hashlib.file_digest(f,'sha256').hexdigest()
        if name=='vendor.img':
            with (deps/'guest'/name).open('rb') as f:assert actual==hashlib.file_digest(f,'sha256').hexdigest()
        else: assert actual==hashes[name]
        print('Verified',name,flush=True)
    for i in range(5):run(False,i)
    run(True,5)
