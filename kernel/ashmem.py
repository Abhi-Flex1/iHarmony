# SPDX-License-Identifier: GPL-2.0-only
from pathlib import Path
import re,subprocess
base=Path(__file__).resolve().parents[1]/'.deps'
f=Path('drivers/staging/android/ashmem.c')
if not f.exists():
    subprocess.run(['git','apply','--include=drivers/staging/android/*ashmem*',base/'ash.patch'],check=True)
s=f.read_text().replace('#include <linux/memcheck.h>','#include <linux/shrinker.h>')
s=re.sub(r'static struct shrinker ashmem_shrinker = .*?\n};','static struct shrinker *ashmem_shrinker;',s,flags=re.S)
s=s.replace('&ashmem_shrinker','ashmem_shrinker')
s=re.sub(r'ret = register_shrinker.*?init_ashmem_process_info\(\);','''ashmem_shrinker = shrinker_alloc(0, "ashmem-shrinker");
	if (!ashmem_shrinker) {
		ret = -ENOMEM;
		goto out_demisc;
	}
	ashmem_shrinker->count_objects = ashmem_shrink_count;
	ashmem_shrinker->scan_objects = ashmem_shrink_scan;
	ashmem_shrinker->seeks = DEFAULT_SEEKS * 4;
	shrinker_register(ashmem_shrinker);''',s,flags=re.S)
f.write_text(s)
d=Path('drivers/Makefile')
if 'staging/android/ashmem.o' not in d.read_text():
    with d.open('a') as out:out.write('obj-y += staging/android/ashmem.o\n')
f.write_text(f.read_text().replace('current->mm->get_unmapped_area(file,','mm_get_unmapped_area(current->mm, file,'))
