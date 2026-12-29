// SPDX-License-Identifier: GPL-2.0-or-later
#include <zlib.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
// Restore each disk once. A failed import never replaces a saved volume.
static int unpack(const char *src,const char *dst,long long length) {
    struct stat s;
    if (!stat(dst,&s)) return s.st_size==length ? 0 : -1;
    char tmp[2048];
    if (snprintf(tmp,sizeof(tmp),"%s.partial",dst)>=(int)sizeof(tmp)) return -1;
    gzFile input=gzopen(src,"rb");
    if (!input) return -1;
    int out=open(tmp,O_CREAT|O_TRUNC|O_WRONLY,0600);
    if(out<0){gzclose(input);return -1;}
    enum { blockSize=262144 };
    unsigned char *buf=malloc(blockSize);
    gzbuffer(input,131072);
    char header[8];
    int ok=buf && gzread(input,header,sizeof header)==sizeof header &&
           !memcmp(header,"IHSP0001",sizeof header);
    for(long long offset=0;ok && offset<length;offset+=blockSize){
        int n=length-offset<blockSize?(int)(length-offset):blockSize;
        int marker=gzgetc(input);
        if(marker==0)continue;
        ok=marker==1 && gzread(input,buf,n)==n && pwrite(out,buf,n,offset)==n;
    }
    if(ok)ok=gzread(input,buf,1)==0 && gzeof(input) && !ftruncate(out,length);
    free(buf);
    if(gzclose(input)!=Z_OK)ok=0;
    if(close(out))ok=0;
    if(ok && !rename(tmp,dst))return 0;
    unlink(tmp);return -1;
}

// Never shrink a saved ext4 image. The guest grows its mounted filesystem
// online, including on a retry after an interrupted first start.
#define IH_GIB (1LL<<30)
static int prepareData(const char *src,const char *dst,long long requested){
    struct stat s;
    if(requested<4*IH_GIB || requested%IH_GIB)return -1;
    if(stat(dst,&s) && unpack(src,dst,4*IH_GIB))return -1;
    if(stat(dst,&s) || !S_ISREG(s.st_mode) || s.st_size<4*IH_GIB ||
       s.st_size%IH_GIB || requested<s.st_size)return -1;
    if(s.st_size==requested)return 0;
    int fd=open(dst,O_RDWR|O_NOFOLLOW);
    if(fd<0)return -1;
    unsigned char magic[2];
    int ok=pread(fd,magic,2,1024+56)==2 && magic[0]==0x53 && magic[1]==0xef &&
        !fstat(fd,&s) && s.st_size<=requested && !ftruncate(fd,requested);
    close(fd);
    return ok?0:-1;
}
