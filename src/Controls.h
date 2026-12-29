// SPDX-License-Identifier: GPL-2.0-or-later
#if IH_GPU
#import <CoreHaptics/CoreHaptics.h>
#import <MediaPlayer/MediaPlayer.h>

// Keep the public system volume control attached to this scene. The
// underlying slider is optional and its availability varies by audio route.
@interface PhoneControls : NSObject
@property(nonatomic,strong) MPVolumeView *volume;
@property(nonatomic,strong) CHHapticEngine *engine;
@property(nonatomic,strong) id<CHHapticPatternPlayer> player;
@property(nonatomic,strong) AVCaptureDevice *light;
@property(nonatomic,weak) UIView *host;
@property(nonatomic) BOOL allowCamera,ownsLight;
@end
@implementation PhoneControls
- (instancetype)initWithHost:(UIView *)view {
    if(!(self=[super init]))return nil;
    _host=view;
    _volume=[[MPVolumeView alloc]initWithFrame:CGRectMake(-300,0,240,40)];
    _volume.accessibilityElementsHidden=YES;
    [view addSubview:_volume];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(resign:)
        name:UIApplicationWillResignActiveNotification object:nil];
    return self;
}
- (void)setLight:(BOOL)on device:(AVCaptureDevice *)device {
    if(!device.hasTorch || ![device lockForConfiguration:nil])return;
    if(on)self.ownsLight=[device setTorchModeOnWithLevel:0.6 error:nil];
    else if(self.ownsLight){device.torchMode=AVCaptureTorchModeOff;self.ownsLight=NO;}
    [device unlockForConfiguration];
}
- (void)resign:(NSNotification *)notification { [self pause]; }
- (void)pause {
    [self.player stopAtTime:0 error:nil];
    if(self.ownsLight)[self setLight:NO device:self.light];
}
- (void)receive:(char)kind value:(int)value {
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || !self.host.window)return;
    switch(kind){
        case 'B':
            if(value>=1 && value<=255)self.host.window.windowScene.screen.brightness=MAX(.03,value/255.0);
            break;
        case 'V':
            if(value<0 || value>15)return;
            for(UIView *v in self.volume.subviews)if([v isKindOfClass:UISlider.class]){
                UISlider *slider=(UISlider *)v;
                [slider setValue:value/15.0 animated:NO];
                [slider sendActionsForControlEvents:UIControlEventValueChanged];
                [slider sendActionsForControlEvents:UIControlEventTouchUpInside];
                break;
            }
            break;
        case 'T':
            if(!self.allowCamera || value!=1 ||
                [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo]!=AVAuthorizationStatusAuthorized)return;
            if(!self.light)self.light=[AVCaptureDevice defaultDeviceWithDeviceType:AVCaptureDeviceTypeBuiltInWideAngleCamera
                 mediaType:AVMediaTypeVideo position:AVCaptureDevicePositionBack];
            [self setLight:!self.ownsLight device:self.light];
            break;
        case 'H': {
            [self.player stopAtTime:0 error:nil];
            if(value<=0)return;
            if(value<45 || !CHHapticEngine.capabilitiesForHardware.supportsHaptics){
                [[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
                return;
            }
            if(!self.engine){
                self.engine=[[CHHapticEngine alloc]initAndReturnError:nil];
                self.engine.playsHapticsOnly=YES;
                self.engine.autoShutdownEnabled=YES;
            }
            if(![self.engine startAndReturnError:nil])return;
            CHHapticEvent *event=[[CHHapticEvent alloc]initWithEventType:CHHapticEventTypeHapticContinuous
                parameters:@[] relativeTime:0 duration:MIN(value,2000)/1000.0];
            CHHapticPattern *pattern=[[CHHapticPattern alloc]initWithEvents:@[event] parameters:@[] error:nil];
            if(!pattern)return;
            self.player=[self.engine createPlayerWithPattern:pattern error:nil];
            [self.player startAtTime:0 error:nil];
            break;
        }
    }
}
@end
#endif
