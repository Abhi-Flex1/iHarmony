// SPDX-License-Identifier: GPL-2.0-or-later
#include <uml/emulator.h>
#if IH_NETWORK
#include "uml_slirp_net.h"
#endif
#ifndef IH_RELEASE
#define IH_RELEASE "--aot=off"
#endif
#include "display.h"
#include <stdio.h>
#include <mach-o/getsect.h>
#include <mach-o/loader.h>
#include <dlfcn.h>
#include <string.h>
#if IH_GPU || IH_PROFILE
extern int startBattery(void);
extern void stopBattery(void);
#endif
#if IH_GPU
extern int startDevice(unsigned);
extern void stopDevices(void);
#endif
#if IH_GPU || IH_PROFILE
#include <fcntl.h>
static int sensorPort=-1;
static void sensorLine(const char *line){
    if(sensorPort>=0)send(sensorPort,line,strlen(line),MSG_DONTWAIT|MSG_NOSIGNAL);
}
#endif
static unsigned guestRAM=1536;
static int boot(const char *dir, const char *data, const char *vendorName, int cores, int accelerate, int gpuFD, int full, int input, int output) {
    Dl_info image;
    unsigned long size=0;
    if (!dladdr((void*)uml_emulator_create,&image)) return -101;
    const void *elf=getsectiondata((const struct mach_header_64 *)image.dli_fbase,"__TEXT","__uml_elf",&size);
    if (!elf || size<4096) return -102;
    struct uml_emulator_config config={UML_EMULATOR_ABI_VERSION,sizeof(config),NULL,elf,size,NULL};
    struct uml_emulator *vm=NULL;
#if IH_NETWORK
    void *net=full?uml_slirp_net_create():NULL;
    struct uml_emulator_network_callbacks callbacks={
        .struct_size=sizeof callbacks,.context=net,.open=uml_slirp_net_open,
        .irq_fd=uml_slirp_net_irq_fd,.read=uml_slirp_net_read,.write=uml_slirp_net_write};
    if(net)config.network=&callbacks;
    else if(full)return -104;
#endif
    int status=uml_emulator_create(&config,&vm);
    if(status){
#if IH_NETWORK
        if(net)uml_slirp_net_destroy(net);
#endif
        return status;
    }
    setupTouch();
    char memory[32];
    snprintf(memory,sizeof memory,"mem=%uM",full?guestRAM:512);
    char inputDevice[96],cpus[32];
    snprintf(cpus,sizeof cpus,"ncpus=%d",cores);
    snprintf(inputDevice,sizeof inputDevice,"uml_vnc_input.fd=%d",touchGuest);
    char initrd[2048],systemdisk[2048],vendor[2048],userdata[2048],misc[2048],console[96];
    snprintf(initrd,sizeof initrd,"initrd=%s/ramdisk.img",dir);
    snprintf(systemdisk,sizeof systemdisk,"ubd1r=%s/system.img",dir);
    snprintf(vendor,sizeof vendor,"ubd2r=%s/%s",dir,vendorName);
    snprintf(userdata,sizeof userdata,"ubd3=%s/userdata.img",data);
    snprintf(misc,sizeof misc,"ubd0=%s/updater.img",data);
    snprintf(console,sizeof console,"ssl0=fd:%d,fd:%d",input,output);
    int batteryFD=-1;
#if IH_GPU || IH_PROFILE
    if(full)batteryFD=startBattery();
#endif
    char battery[80];
    snprintf(battery,sizeof battery,"virtio_uml.device=fd=%d:65535",batteryFD);
    char gpu[80];
    snprintf(gpu,sizeof gpu,"virtio_uml.device=fd=%d:16",gpuFD);
    const char *args[40]={"iHarmony","--execution-engine=gadgets",accelerate?IH_RELEASE:"--aot=off",initrd,console,
        "console=ttyS0","root=/dev/ram0","rootfstype=ext4","rw","panic=0",
        memory,cpus,full?"loglevel=7":"loglevel=5",
        touchGuest>=0?inputDevice:"quiet",full?"rdinit=/init":"rdinit=/ih-shell",misc,
        systemdisk,vendor,userdata,"ohos.boot.hardware=emulator","ohos.boot.timeout_ratio=20",
        "ohos.boot.appfreeze_ratio=9999",
        "ohos.required_mount.system=/dev/block/ubdb@/usr@ext4@ro,barrier=1@wait,required",
        "ohos.required_mount.vendor=/dev/block/ubdc@/vendor@ext4@ro,barrier=1@wait,required",
        "ohos.required_mount.misc=/dev/block/ubda@/misc@none@none=@wait,required",
        batteryFD>=0?battery:"loglevel=7",
        gpuFD>=0?"initcall_blacklist=vkms_init":NULL,gpu,NULL};
    const char *env[]={NULL};
    if (!full) args[18]=NULL;
    int argc=0; while(args[argc])argc++;
#if IH_GPU
    const unsigned ids[]={25,65533};
    char devices[3][80];
    if(full)for(unsigned i=0;i<sizeof ids/sizeof *ids;i++){
        int fd=startDevice(ids[i]);
        if(fd<0)continue;
        snprintf(devices[i],sizeof devices[i],"virtio_uml.device=fd=%d:%u",fd,ids[i]);
        args[argc++]=devices[i];
    }
    args[argc]=NULL;
#endif
#if IH_GPU || IH_PROFILE
    int serial[2],sink=open("/dev/null",O_WRONLY);
    char port[80];
    if(full && sink>=0 && !socketpair(AF_UNIX,SOCK_STREAM,0,serial)){
        sensorPort=serial[0];
        snprintf(port,sizeof port,"ssl1=fd:%d,fd:%d",serial[1],sink);
        args[argc++]=port;args[argc]=NULL;
#if IH_GPU
        extern void startSensors(void);
        startSensors();
#endif
    }
#endif
#if IH_PROFILE && IH_CAM_TEST
    extern int testCamera(void);
    char cam[96];
    snprintf(cam,sizeof cam,"virtio_uml.device=fd=%d:65533",testCamera());
    args[argc++]=cam;
    args[argc]=NULL;
#endif
    status=uml_emulator_run(vm,argc,args,env);
    uml_emulator_destroy(vm);
#if IH_GPU || IH_PROFILE
    if(sink>=0)close(sink);
    if(sensorPort>=0){
#if IH_GPU
        extern void stopSensors(void);
        stopSensors();
#endif
        close(sensorPort);close(serial[1]);sensorPort=-1;
    }
#endif
#if IH_GPU
    stopDevices();
#endif
#if IH_NETWORK
    if(net){uml_slirp_net_stop(net);uml_slirp_net_destroy(net);}
#endif
#if IH_GPU || IH_PROFILE
    if(batteryFD>=0)stopBattery();
#endif
    return status;
}
