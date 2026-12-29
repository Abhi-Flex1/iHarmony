// SPDX-License-Identifier: GPL-2.0-or-later
// Enable Linux VFS user accounting on existing non-quota ext4 installations.
// A new external quota file starts tracking changes from this boot onward.
extern long syscall(long,...);
extern int open(const char *,int,...);
extern int close(int);
extern long write(int,const void *,unsigned long);
extern int fsync(int);
extern int dprintf(int,const char *,...);
extern void _exit(int) __attribute__((noreturn));
void _start(void){
    const char *dev="/dev/block/ubdd";
    const char *path="/data/.iharmony.aquota.user";
    int format=0;
    int log=open("/dev/kmsg",1);
    // AArch64 quotactl, Q_GETFMT, USRQUOTA
    if(!syscall(60,0x80000400u,dev,0,&format))_exit(0);
    int fd=open(path,1|64|128|131072,0600);
    if(fd>=0){
        // Linux quotaio_v2.h, revision 1. Header, info and empty radix root.
        static const unsigned words[512]={0xd9c01f11,1,604800,604800,0,2};
        if(write(fd,words,sizeof words)!=sizeof words || fsync(fd))_exit(1);
        close(fd);
    }
    int result=syscall(60,0x80000200u,dev,4,path);
    dprintf(log,"iHarmony quota activation %d\n",result);
    _exit(result!=0);
}
