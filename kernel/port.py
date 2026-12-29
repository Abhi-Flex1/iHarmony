# SPDX-License-Identifier: GPL-2.0-only
"""Apply OpenHarmony's token driver and Binder ABI to a clean Kernarium kernel."""
from pathlib import Path
import subprocess
base=Path(__file__).resolve().parents[1]/'.deps'
def edit(path,at,new):
    f=Path(path)
    s=f.read_text()
    assert s.count(at)==1,at
    f.write_text(s.replace(at,new))
def lines(name,start,end):
    return ''.join((base/('oh-'+name)).read_text().splitlines(True)[start-1:end])
d=Path('drivers/accesstokenid')
d.mkdir()
for name in ['access_tokenid.c','access_tokenid.h','Makefile','Kconfig']:
    (d/name).write_bytes((base/('oh-'+name)).read_bytes())
with open('drivers/Makefile','a') as f:f.write('\nobj-y += accesstokenid/\n')
with open('drivers/Kconfig','a') as f:f.write('\nsource "drivers/accesstokenid/Kconfig"\nconfig BINDER_SENDER_INFO\n\tdef_bool ACCESS_TOKENID\n')
edit(d/'access_tokenid.c','#include "access_tokenid.h"','#include "access_tokenid.h"\n#define NWEBSPAWN_UID KUIDT_INIT(3081)')
edit('include/linux/sched.h','\t/* CPU-specific state of this task: */','\tu64 token, ftoken;\n\t/* CPU-specific state of this task: */')
f='include/uapi/linux/android/binder.h'
edit(f,'enum {\n\tBINDER_WRITE_READ',lines('binder.h',254,268)+lines('binder.h',284,286)+'\nenum {\n\tBINDER_WRITE_READ')
for t,fields in [('thread','struct access_token tokens;\n\tu64 sender_pid_nr;'),('transaction','u64 sender_tokenid, first_tokenid;')]:
    key='struct binder_'+t+' {'
    edit('drivers/android/binder_internal.h',key,key+'\n\t'+fields)
f='drivers/android/binder.c'
edit(f,'t->sender_euid = task_euid(proc->tsk);',lines('binder.c',3245,3249).strip())
edit(f,'trd->sender_pid =\n','thread->sender_pid_nr = task_tgid_nr(sender);\n\t\t\ttrd->sender_pid =\n')
edit(f,'trd->sender_pid = 0;', 'thread->sender_pid_nr = 0;\n\t\t\ttrd->sender_pid = 0;')
edit(f,'t->buffer->allow_user_free = 1;', 't->buffer->allow_user_free = 1;\n'+lines('binder.c',4827,4832))
edit(f,'case BINDER_GET_EXTENDED_ERROR:',lines('binder.c',106,121)+lines('binder.c',5636,5706).split('\tdefault:')[0].strip()+'\n\tcase BINDER_GET_EXTENDED_ERROR:')
edit(f,'trace_binder_ioctl(cmd, arg);','size_t size = _IOC_SIZE(cmd);\n\ttrace_binder_ioctl(cmd, arg);')
# isatty probes on the token descriptor are normal. Reject them without
# flooding the serial console with thousands of unrelated diagnostics.
edit(d/'access_tokenid.c','if (_IOC_TYPE(cmd) != ACCESS_TOKEN_ID_IOCTL_BASE) {',"""if (_IOC_TYPE(cmd) == 'T')
		return -ENOTTY;
	if (_IOC_TYPE(cmd) != ACCESS_TOKEN_ID_IOCTL_BASE) {""")
