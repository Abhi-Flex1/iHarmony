# SPDX-License-Identifier: GPL-2.0-or-later
import mmap,pathlib
path=pathlib.Path(__file__).resolve().parents[1]/'.deps/guest/vendor.img'
with path.open('r+b') as f,mmap.mmap(f.fileno(),0) as disk:
    old=b'/dev/block/vdd               /data       ext4'
    new=old.replace(b'vdd ',b'ubdd')
    i=disk.find(old)
    if i>=0:
        assert disk.find(old,i+1)==-1
        disk[i:i+len(old)]=new
    assert disk.find(new)>=0
    # The UML kernel exposes Binder devices inside binderfs.
    import json
    anchor=b'"write /proc/sys/vm/min_free_kbytes 10240"'
    start=disk.find(anchor)
    if start>=0:
        assert disk.find(anchor,start+1)==-1
        end=disk.find(b']',start)
        cmds=['mkdir /dev/bfs','mount binder binder /dev/bfs','chmod 0666 /dev/bfs/binder','symlink /dev/bfs/binder /dev/binder']
        replacement=json.dumps(cmds)[1:-1].encode()
        assert len(replacement)<=end-start<500
        disk[start:end]=replacement.ljust(end-start)
    assert disk.find(b'symlink /dev/bfs/binder /dev/binder')>=0
