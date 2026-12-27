# SPDX-License-Identifier: GPL-2.0-or-later
import gzip,zipfile,shutil,pathlib,concurrent.futures
root=pathlib.Path(__file__).resolve().parents[1]
dst=root/'build/Payload/iHarmony.app/Guest'
dst.mkdir(exist_ok=True,parents=True)
def pack(name):
    with zipfile.ZipFile(root/'.deps/oniro.zip') as z:
        with ((root/'.deps/guest/vendor.img').open('rb') if name=='vendor' else z.open('images/'+name+'.img')) as raw,gzip.open(dst/(name+'.img.gz'),'wb',compresslevel=3) as out:
            shutil.copyfileobj(raw,out,1024*1024)
with concurrent.futures.ThreadPoolExecutor(4) as pool:list(pool.map(pack,['system','vendor','userdata','updater']))
shutil.copy(root/'.deps/guest/ramdisk.img',dst)
shutil.copy(root/'.deps/Kernarium/LICENSE',dst/'Kernarium-LICENSE.txt')
with zipfile.ZipFile(root/'.deps/oniro.zip') as z:
    (dst/'Oniro-LICENSE.txt').write_bytes(z.read('images/LICENSE'))
