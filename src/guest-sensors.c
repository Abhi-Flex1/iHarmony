// SPDX-License-Identifier: GPL-2.0-or-later
// Freestanding entry for the ARM64 Oniro image. The loader provides musl.
extern int SetParameter(const char *,const char *);
extern int open(const char *,int,...);
extern long read(int,void *,unsigned long);
extern int close(int);
extern int dprintf(int,const char *,...);
extern void _exit(int) __attribute__((noreturn));
static const char *names[]={
    "emulator.gnss.location","emulator.sensor.accelerometer",
    "emulator.sensor.gyroscope","emulator.sensor.magnetic_field",
    "emulator.sensor.barometer","emulator.sensor.proximity"
};
void _start(void){
    int fd=open("/dev/ttyS1",2);
    int log=open("/dev/kmsg",1);
    dprintf(log,"iHarmony sensor port %d\n",fd);
    if(fd<0)_exit(1);
    char line[96],buf[512];
    unsigned n=0,seen=0;
    for(;;){
        long length=read(fd,buf,sizeof buf);
        if(length<=0)break;
        for(long i=0;i<length;i++){
            char c=buf[i];
            if(c=='\r')continue;
            if(c!='\n'){
                if(n<sizeof line-1)line[n++]=c;
                else n=sizeof line;
                continue;
            }
            if(n>=2 && n<sizeof line && line[0]>='0' && line[0]<='5' && line[1]==' '){
                unsigned id=line[0]-'0';
                line[n]=0;
                int result=SetParameter(names[id],line+2);
                if(!(seen&(1U<<id))){
                    dprintf(log,"iHarmony sensor %u result %d\n",id,result);
                    seen|=1U<<id;
                }
            }
            n=0;
        }
    }
    close(fd);
    _exit(0);
}
