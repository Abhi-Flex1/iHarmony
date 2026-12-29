// SPDX-License-Identifier: GPL-2.0-or-later
#include "../src/disks.h"
#include <assert.h>

int main(void){
    char path[]="/tmp/ih-data-XXXXXX";
    int fd=mkstemp(path);
    assert(fd>=0);
    assert(!ftruncate(fd,4*IH_GIB));
    assert(prepareData(NULL,path,6*IH_GIB)!=0); // Missing ext4 signature.
    assert(pwrite(fd,"\x53\xef",2,1080)==2);
    assert(pwrite(fd,"saved",5,4*IH_GIB-5)==5);
    assert(!prepareData(NULL,path,6*IH_GIB));
    assert(!prepareData(NULL,path,6*IH_GIB));
    assert(prepareData(NULL,path,4*IH_GIB)!=0);
    assert(prepareData(NULL,path,6*IH_GIB+1)!=0);
    struct stat s;
    assert(!fstat(fd,&s) && s.st_size==6*IH_GIB);
    char data[5];
    assert(pread(fd,data,5,4*IH_GIB-5)==5 && !memcmp(data,"saved",5));
    close(fd);
    unlink(path);
}
