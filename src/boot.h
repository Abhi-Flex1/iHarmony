// SPDX-License-Identifier: GPL-2.0-or-later
#include <uml/emulator.h>
#include <stdio.h>
#include <mach-o/getsect.h>
#include <mach-o/loader.h>
#include <dlfcn.h>
#include <string.h>
static int boot(const char *dir, const char *data, int full, int input, int output) {
    Dl_info image;
    unsigned long size=0;
    if (!dladdr((void*)uml_emulator_create,&image)) return -101;
    const void *elf=getsectiondata((const struct mach_header_64 *)image.dli_fbase,"__TEXT","__uml_elf",&size);
    if (!elf || size<4096) return -102;
    struct uml_emulator_config config={UML_EMULATOR_ABI_VERSION,sizeof(config),NULL,elf,size,NULL};
    struct uml_emulator *vm=NULL;
    int status=uml_emulator_create(&config,&vm);
    if(status) return status;
    char initrd[2048],systemdisk[2048],vendor[2048],userdata[2048],misc[2048],console[96];
    snprintf(initrd,sizeof initrd,"initrd=%s/ramdisk.img",dir);
    snprintf(systemdisk,sizeof systemdisk,"ubd1r=%s/system.img",dir);
    snprintf(vendor,sizeof vendor,"ubd2r=%s/vendor.img",dir);
    snprintf(userdata,sizeof userdata,"ubd3=%s/userdata.img",data);
    snprintf(misc,sizeof misc,"ubd0=%s/updater.img",data);
    snprintf(console,sizeof console,"ssl0=fd:%d,fd:%d",input,output);
    const char *args[]={"iHarmony","--execution-engine=gadgets","--aot=off",initrd,console,
        "console=ttyS0","root=/dev/ram0","rootfstype=ext4","rw","panic=0",
        full?"mem=1536M":"mem=512M","ncpus=2",full?"loglevel=7":"loglevel=5",
        full?"rdinit=/init":"rdinit=/ih-shell",misc,
        systemdisk,vendor,userdata,"ohos.boot.hardware=emulator","ohos.boot.timeout_ratio=20",
        "ohos.boot.appfreeze_ratio=9999",
        "ohos.required_mount.system=/dev/block/ubdb@/usr@ext4@ro,barrier=1@wait,required",
        "ohos.required_mount.vendor=/dev/block/ubdc@/vendor@ext4@ro,barrier=1@wait,required",
        "ohos.required_mount.misc=/dev/block/ubda@/misc@none@none=@wait,required",NULL};
    const char *env[]={NULL};
    if (!full) args[17]=NULL;
    int argc=0; while(args[argc])argc++;
    status=uml_emulator_run(vm,argc,args,env);
    uml_emulator_destroy(vm);
    return status;
}
