// SPDX-License-Identifier: GPL-2.0-or-later
#include <zlib.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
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
    unsigned char *buf=malloc(262144);
    long long total=0;
    int n=-1;
    while(buf && (n=gzread(input,buf,262144))>0){
        total+=n;
        if(total>length) break;
        int i=0;
        while(i<n && !buf[i])i++;
        if(i==n){if(lseek(out,n,SEEK_CUR)<0)break;}
        else if(write(out,buf,n)!=n)break;
    }
    free(buf);
    int ok=gzclose(input)==Z_OK && n==0 && total==length && !ftruncate(out,total);
    if(close(out))ok=0;
    if(ok && !rename(tmp,dst))return 0;
    unlink(tmp);return -1;
}
