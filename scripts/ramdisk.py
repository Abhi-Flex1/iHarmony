# SPDX-License-Identifier: GPL-2.0-or-later
import gzip, pathlib
root=pathlib.Path(__file__).resolve().parents[1]
src=gzip.decompress((root/'.deps/images/ramdisk.img').read_bytes())
def record(name,body,mode=0o100755):
    name=name.encode()+b'\0'
    fields=[0x123456,mode,0,0,1,0,len(body),0,0,0,0,len(name),0]
    h=b'070701'+b''.join(b'%08X'%f for f in fields)+name
    return h+b'\0'*(-len(h)%4)+body+b'\0'*(-len(body)%4)
p=0
while True:
    assert src[p:p+6]==b'070701'
    size=int(src[p+54:p+62],16)
    n=int(src[p+94:p+102],16)
    if src[p+110:p+110+n]==b'TRAILER!!!\0':break
    p=((p+110+n+3)&~3)+((size+3)&~3)
result=src[:p]+record('ih-shell',(root/'src/ih-shell').read_bytes())+src[p:]
dst=root/'.deps/guest'
dst.mkdir(exist_ok=True)
(dst/'ramdisk.img').write_bytes(gzip.compress(result,mtime=0))
