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
    # Double the pixel density with the VKMS dimensions to preserve UI size.
    old=b'<dpi>160</dpi>'
    new=b'<dpi>320</dpi>'
    i=disk.find(old)
    if i>=0:
        assert disk.find(old,i+1)==-1
        disk[i:i+len(old)]=new
    assert disk.find(new)>=0

# Provision the release's own navigation extension. Its distribution
# certificate is the same one used by SystemUI. Keep signature checks on.
import hashlib, ssl, subprocess, tempfile, zipfile
debugfs='/opt/homebrew/opt/e2fsprogs/sbin/debugfs'
def read_file(part, name):
    return subprocess.check_output([debugfs,'-R','cat '+name,path.with_name(part+'.img')])
with tempfile.TemporaryDirectory() as tmp:
    tmp=pathlib.Path(tmp)
    hap=tmp/'nav.hap'
    hap.write_bytes(read_file('system','/system/app/com.ohos.floatingnavigation/Floatingnavigation.hap'))
    assert zipfile.is_zipfile(hap)
    data=hap.read_bytes()
    start=data.index(b'{"version-name":"2.0.0"')
    profile=json.JSONDecoder().raw_decode(data[start:start+20000].decode(errors='replace'))[0]['bundle-info']
    assert profile['bundle-name']=='com.ohos.floatingnavigation'
    cert=ssl.PEM_cert_to_DER_cert(profile['distribution-certificate'])
    digest=hashlib.sha256(cert).hexdigest().upper()
    caps=json.loads(read_file('system','/system/etc/app/install_list_capability.json'))
    apps={r['bundleName']:r for r in caps['install_list']}
    assert digest=='8E93863FC32EE238060BF69A9B37E2608FFFB21F93C862DD511CBAC9F30024B5'
    assert digest in apps['com.ohos.systemui']['app_signature']
    apps[profile['bundle-name']]['app_signature']=[digest]
    (tmp/'ih-caps.json').write_text(json.dumps(caps))
    (tmp/'ih-nav.sh').write_bytes((path.parents[2]/'src/ih-navigation.sh').read_bytes())
    subprocess.run(['bash','scripts/sensors.sh'],cwd=path.parents[2],check=True)
    (tmp/'ih-sensors').write_bytes((path.parents[1]/'ih-sensors').read_bytes())
    (tmp/'ih-sensors').chmod(0o755)
    (tmp/'ih-quota').write_bytes((path.parents[1]/'ih-quota').read_bytes())
    (tmp/'ih-quota').chmod(0o755)
    (tmp/'ih-haptics.sh').write_bytes((path.parents[2]/'src/ih-haptics.sh').read_bytes())
    raw=read_file('vendor','/etc/init.emulator.cfg')
    cfg=json.loads(raw)
    for component in ('controls','torch'):
        file='ih-'+component+'.sh'
        (tmp/file).write_bytes((path.parents[2]/'src'/file).read_bytes())
        name='ih'+component
        if not any(s['name']==name for s in cfg.get('services',[])):
            cfg.setdefault('services',[]).append({'name':name,'path':['/system/bin/sh','/vendor/etc/'+file],
                'uid':'root','gid':['root'],'once':1,'start-mode':'condition'})
            next(j for j in cfg['jobs'] if j['name']=='boot')['cmds'].append('start '+name)
    if not any(s['name']=='ihhaptics' for s in cfg.get('services',[])):
        cfg.setdefault('services',[]).append({'name':'ihhaptics','path':['/system/bin/sh','/vendor/etc/ih-haptics.sh'],
            'uid':'root','gid':['root'],'once':1,'start-mode':'condition'})
        next(j for j in cfg['jobs'] if j['name']=='boot')['cmds'].append('start ihhaptics')
    if not any(s['name']=='ihsensors' for s in cfg.get('services',[])):
        cfg.setdefault('services',[]).append({'name':'ihsensors','path':['/vendor/bin/ih-sensors'],
            'uid':'root','gid':['root'],'once':1,'start-mode':'condition'})
        next(j for j in cfg['jobs'] if j['name']=='boot')['cmds'].append('start ihsensors')
    if not any(s['name']=='ihnav'  for s in cfg.get('services',[])):
        for job in cfg['jobs']:
            job['cmds']=[s.replace('/BATT ','/battery ').replace('/ACAD ','/kernarium-mains ') for s in job['cmds']]
            if job['name']=='pre-init':
                job['cmds'].append('mount none /vendor/etc/ih-caps.json /system/etc/app/install_list_capability.json bind')
            if job['name']=='post-fs-data':
                job['cmds'].append('start ihnav')
        cfg.setdefault('services',[]).append({'name':'ihnav','path':['/system/bin/sh','/vendor/etc/ih-nav.sh'],
            'uid':'root','gid':['root'],'once':1,'start-mode':'condition'})
    if json.loads(raw)!=cfg:
        new=json.dumps(cfg,separators=(',',':')).encode()
        with path.open('r+b') as f,mmap.mmap(f.fileno(),0) as disk:
            i=disk.find(raw)
            assert i>=0 and len(new)<=len(raw)
            disk[i:i+len(raw)]=new.ljust(len(raw))
    for name in ('ih-caps.json','ih-nav.sh','ih-haptics.sh','ih-controls.sh','ih-torch.sh','ih-sensors','ih-quota'):
        dest=('/bin/' if name in ('ih-sensors','ih-quota') else '/etc/')+name
        for cmd in ('rm '+dest,'write '+name+' '+dest):
            subprocess.run([debugfs,'-w','-R',cmd,path],cwd=tmp,check=True)
        assert read_file('vendor',dest)==(tmp/name).read_bytes()

    audio=read_file('vendor','/etc/hdfconfig/alsa_adapter.json')
    if b'AudioPCI' in audio:
        settings=json.loads(audio)
        settings['adapters'][0]['cardName']='VirtIO SoundCard'
        encoded=json.dumps(settings,separators=(',',':')).encode()
        with path.open('r+b') as f,mmap.mmap(f.fileno(),0) as disk:
            offset=disk.find(audio)
            assert offset>=0 and len(encoded)<=len(audio)
            disk[offset:offset+len(audio)]=encoded.ljust(len(audio))
