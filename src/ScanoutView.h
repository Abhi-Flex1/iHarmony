// SPDX-License-Identifier: GPL-2.0-or-later
#import <UIKit/UIKit.h>
#include "display.h"

@interface ScanoutView : UIImageView
@property(nonatomic,readonly) unsigned submitted;
- (void)refreshFrame;
@end
static void recycleFrame(void *info,const void *bytes,size_t size){
    releaseFrame(info);
}
@implementation ScanoutView {
    UIImageView *software;
    CGColorSpaceRef rgb;
    NSUInteger presentedFrames;
    CFTimeInterval sampleStart;
}
// Keep the full edge touch target while moving guest chrome clear of the
// phone's camera housing and home indicator. Both paths use the same rect.
- (CGRect)guestBounds {
    UIEdgeInsets safe=self.window.safeAreaInsets;
    CGFloat top=MAX(0,safe.top-12),bottom=MAX(0,safe.bottom-6);
    return UIEdgeInsetsInsetRect(self.bounds,UIEdgeInsetsMake(top,0,bottom,0));
}
- (void)layoutSubviews {
    [super layoutSubviews];
    for(UIView *view in self.subviews)if(view==software || view.tag==781)view.frame=self.guestBounds;
}
- (void)safeAreaInsetsDidChange {
    [super safeAreaInsetsDidChange];
    [self setNeedsLayout];
}
- (void)dealloc {
    if(rgb)CGColorSpaceRelease(rgb);
}
- (void)refreshFrame {
    if(self.hidden)return;
    Frame *slot=takeFrame();
    if(!slot)return;
    if(!rgb)rgb=CGColorSpaceCreateDeviceRGB();
    CGDataProviderRef data=CGDataProviderCreateWithData(slot,slot->pixels,sizeof slot->pixels,recycleFrame);
    if(!data){releaseFrame(slot);return;}
    CGImageRef frame=CGImageCreate(WIDTH,HEIGHT,8,32,WIDTH*4,rgb,kCGBitmapByteOrder32Little|kCGImageAlphaNoneSkipFirst,data,NULL,false,kCGRenderingIntentDefault);
    if(frame){if(!software){software=[[UIImageView alloc]initWithFrame:self.guestBounds];[self addSubview:software];}_submitted++;software.image=[UIImage imageWithCGImage:frame];CGImageRelease(frame);}
    CGDataProviderRelease(data);
    if(!frame)return;
    CFTimeInterval now=CACurrentMediaTime();
    if(!sampleStart)sampleStart=now;
    if(now-sampleStart>=2){
        NSLog(@"iHarmony %.1f submitted FPS over %.2fs",presentedFrames/(now-sampleStart),now-sampleStart);
        sampleStart=now;
        presentedFrames=0;
    }
    presentedFrames++;
}
- (void)deliver:(NSSet<UITouch *> *)touches down:(BOOL)pressed {
    CGPoint p=[touches.anyObject locationInView:self];
    CGRect viewport=self.guestBounds;
    p.y-=viewport.origin.y;
    CGSize b=viewport.size;
    if(b.width<=0 || b.height<=0)return;
    CGFloat x=p.x/b.width;
    CGFloat y=p.y/b.height;
    sendTouch((int)(32767*MIN(1,MAX(0,x))),(int)(32767*MIN(1,MAX(0,y))),pressed);
}
- (void)touchesBegan:(NSSet *)t withEvent:(UIEvent *)e {[self deliver:t down:YES];}
- (void)touchesMoved:(NSSet *)t withEvent:(UIEvent *)e {[self deliver:t down:YES];}
- (void)touchesEnded:(NSSet *)t withEvent:(UIEvent *)e {[self deliver:t down:NO];}
- (void)touchesCancelled:(NSSet *)t withEvent:(UIEvent *)e {[self deliver:t down:NO];}
@end
