// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <stdint.h>
#include <stdatomic.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#define WIDTH 720
#define HEIGHT 1568
static atomic_flag updating=ATOMIC_FLAG_INIT;
// The mailbox owns one slot until the UI takes it. Core Graphics then
// owns that slot until it releases the provider, even across display ticks.
typedef struct {
    atomic_bool busy;
    uint32_t pixels[WIDTH*HEIGHT];
} Frame;
static Frame frames[4];
static _Atomic(Frame *) pendingFrame;
static void releaseFrame(Frame *frame){
    if(frame)atomic_store_explicit(&frame->busy,0,memory_order_release);
}
static Frame *takeFrame(void){
    return atomic_exchange(&pendingFrame,NULL);
}
static atomic_uint sequence;
static atomic_uint dimensions;
static atomic_bool visibleFrame;
static int touchFD=-1;
static int touchGuest=-1;
static void setupTouch(void){
    int pair[2];
    if(!socketpair(AF_UNIX,SOCK_DGRAM,0,pair)){
        touchFD=pair[0]; touchGuest=pair[1];
    }
}
static int sendTouch(int x,int y,int pressed){
    struct {uint16_t type,code; int32_t value;} events[]={
        {3,0,x},{3,1,y},{1,330,pressed},{0,0,0}};
    return send(touchFD,events,sizeof events,MSG_DONTWAIT)==sizeof events;
}
// Entered from VKMS while the guest owns a mapped, linear primary plane.
// No allocation, UIKit calls or waiting on a host lock in the kernel callback.
__attribute__((visibility("default"),used))
void ih_scanout(const void *src,uint32_t w,uint32_t h,uint32_t stride,uint32_t rgba){
    atomic_store(&dimensions,(w<<16)|h);
    if(w!=WIDTH || h!=HEIGHT || stride<w*4 || stride>16384 || !src)return;
    if(atomic_flag_test_and_set_explicit(&updating,memory_order_acquire))return;
    Frame *frame=NULL;
    for(unsigned i=0;i<sizeof frames/sizeof frames[0];i++){
        if(!atomic_exchange_explicit(&frames[i].busy,1,memory_order_acquire)){
            frame=&frames[i];
            break;
        }
    }
    if(!frame)goto done;
    uint32_t *pixels=frame->pixels;
    if(!rgba && stride==w*4)memcpy(pixels,src,sizeof frame->pixels);
    else for(unsigned y=0;y<h;y++){
        const uint32_t *row=(const uint32_t *)((const char*)src+y*stride);
        uint32_t *dst=pixels+y*w;
        if(!rgba)memcpy(dst,row,w*4);
        else for(unsigned x=0;x<w;x++){
            uint32_t v=row[x];
            dst[x]=(v&0xff00ff00)|((v&255)<<16)|((v>>16)&255);
        }
    }
    if(!atomic_load(&visibleFrame)){
        for(unsigned i=0;i<WIDTH*HEIGHT;i+=37){
            if(((pixels[i]^pixels[0])&0xffffff)!=0){atomic_store(&visibleFrame,1);break;}
        }
    }
    releaseFrame(atomic_exchange(&pendingFrame,frame));
    atomic_fetch_add(&sequence,1);
done:
    atomic_flag_clear_explicit(&updating,memory_order_release);
}
