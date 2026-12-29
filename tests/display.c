// SPDX-License-Identifier: GPL-2.0-or-later
#include "../src/display.h"
#include <assert.h>
#include <stdio.h>
#include <time.h>

static uint32_t source[HEIGHT][WIDTH+1];

int main(void){
    ih_scanout(source,WIDTH,HEIGHT,WIDTH*4-1,0);
    assert(!takeFrame());
    source[HEIGHT-1][WIDTH-1]=0x12345678;
    source[0][37]=0xffcc0000;
    ih_scanout(source,WIDTH,HEIGHT,sizeof source[0],1);
    Frame *owned=takeFrame();
    assert(owned && atomic_load(&visibleFrame));
    assert(owned->pixels[WIDTH*HEIGHT-1]==0x12785634);
    assert(owned->pixels[37]==0xff0000cc);

    // Replacing an unconsumed frame must never modify one held by UIKit.
    double start=clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
    for(unsigned i=1;i<=180;i++){
        source[0][37]=i;
        ih_scanout(source,WIDTH,HEIGHT,WIDTH*4,0);
    }
    double elapsed=(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)-start)/1e9;
    Frame *newest=takeFrame();
    assert(newest && newest->pixels[37]==180 && !takeFrame());
    assert(owned->pixels[37]==0xff0000cc);
    releaseFrame(owned);
    releaseFrame(newest);
    for(unsigned i=0;i<4;i++)assert(!atomic_load(&frames[i].busy));
    printf("HD mailbox passed, %.3f ms per copy (host only)\n",elapsed*1000/180);
}
