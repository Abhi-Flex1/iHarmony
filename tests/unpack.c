#include "../src/disks.h"
int main(int argc,char **argv){
    if(argc!=4)return 2;
    return unpack(argv[1],argv[2],atoll(argv[3]))!=0;
}
