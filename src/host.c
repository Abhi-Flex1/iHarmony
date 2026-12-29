// SPDX-License-Identifier: GPL-2.0-or-later
#include "boot.h"
#include <stdlib.h>
#include <signal.h>
int main(int argc,char **argv){
    if(argc!=4)return 64;
    signal(SIGPIPE,SIG_IGN);
    int fd=atoi(argv[3]);
    int r=boot(argv[1],argv[1],"vendor.img",2,1,-1,strcmp(argv[2],"full")==0,fd,fd);
    fprintf(stderr,"Kernarium returned %d, display frames %u\n",r,atomic_load(&sequence));
    return r;
}
