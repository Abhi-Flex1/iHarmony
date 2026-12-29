// SPDX-License-Identifier: GPL-2.0-or-later
#import <UIKit/UIKit.h>
#include <sys/socket.h>
#include <sys/mount.h>
#include <signal.h>
#include "boot.h"
#import "ScanoutView.h"
#import "MachineView.h"
#include "disks.h"
#include "Resources.h"
#import "Controls.h"
#if IH_GPU
#import <MetalKit/MetalKit.h>
extern int startGPU(void *,unsigned,unsigned);
extern void setDisplayRate(unsigned);
extern _Bool gpuReady(void);
extern unsigned gpuFrames(_Bool);
extern void pauseGPU(_Bool);
extern void stopGPU(void);
#endif

static NSURL *dataURL(void) {
    NSURL *library=[[NSFileManager defaultManager] URLsForDirectory:NSLibraryDirectory inDomains:NSUserDomainMask].firstObject;
    return [library URLByAppendingPathComponent:@"iHarmony/Oniro-7.0.7"];
}
@interface Console : UIViewController <UITextFieldDelegate>
- (void)handleOpenURL:(NSURL *)url;
@end
@implementation Console {
    UITextView *screen;
    UIStackView *stack;
    ScanoutView *display;
    MachineView *machine;
    UILabel *hud;
    NSInteger cpuCount;
    unsigned ramSelectedMiB,diskSelectedGiB;
    BOOL accelerate, usingGPU, windowReady;
#if IH_GPU
    MTKView *surface;
    PhoneControls *controls;
#endif
    CFTimeInterval started, sampled;
    unsigned lastFrames,lastGuest;
    NSTimer *timer;
    CADisplayLink *link;
    UITextField *command;
    UILabel *status;
    UIButton *start;
    UIView *startup;
    UIActivityIndicatorView *spinner;
    NSMutableString *history;
    UISegmentedControl *mode;
    int channel;
    NSMutableData *queue;
    BOOL running, systemMode, presented;
}
- (void)viewDidLoad {
    [super viewDidLoad];

    self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    self.view.backgroundColor=ink();
    UIColor *mint=aqua();
    self.view.tintColor=mint;
    UILabel *name=[UILabel new];
    name.text=@"iHarmony";
    name.font=[UIFont boldSystemFontOfSize:34];
    status=[UILabel new];
    status.textColor=UIColor.secondaryLabelColor;
    status.font=[UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    status.text=@"ARM64   ·   No JIT";
    UIStackView *heading=[[UIStackView alloc]initWithArrangedSubviews:@[name,status]];
    heading.axis=UILayoutConstraintAxisVertical;
    heading.spacing=3;
    UIButtonConfiguration *helpStyle=[UIButtonConfiguration glassButtonConfiguration];
    helpStyle.image=[UIImage systemImageNamed:@"questionmark.circle"];
    UIButton *help=[UIButton buttonWithConfiguration:helpStyle primaryAction:nil];
    help.accessibilityLabel=@"Session guide";
    [help addTarget:self action:@selector(guide) forControlEvents:UIControlEventTouchUpInside];
    [help.widthAnchor constraintEqualToConstant:48].active=YES;
    [help.heightAnchor constraintEqualToConstant:48].active=YES;
    UIStackView *header=[[UIStackView alloc]initWithArrangedSubviews:@[heading,help]];
    header.alignment=UIStackViewAlignmentCenter;
    mode=[[UISegmentedControl alloc] initWithItems:@[@"Recovery shell",@"System boot"]];
    mode.selectedSegmentIndex=1;

    [mode addTarget:self action:@selector(explain) forControlEvents:UIControlEventValueChanged];
    machine=[MachineView new];
    [machine.cores addTarget:self action:@selector(coresChanged) forControlEvents:UIControlEventValueChanged];
    ramSelectedMiB=1536;diskSelectedGiB=4;
    screen=[UITextView new];
    screen.hidden=YES;
    hud=label(@"",UIFontTextStyleCaption1,UIColor.whiteColor);
    hud.font=[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold];
    hud.backgroundColor=[UIColor colorWithWhite:0 alpha:.72];
    hud.layer.cornerRadius=9;
    hud.clipsToBounds=YES;
    hud.hidden=YES;
    hud.userInteractionEnabled=NO;
    hud.translatesAutoresizingMaskIntoConstraints=NO;
    display=[ScanoutView new];
    display.backgroundColor=UIColor.blackColor;
    display.contentMode=UIViewContentModeScaleToFill;
    display.accessibilityIdentifier=@"guestDisplay";
    display.isAccessibilityElement=YES;
    display.accessibilityLabel=@"OpenHarmony display";
    display.accessibilityHint=@"Tap with two fingers to return to the serial log.";
    display.translatesAutoresizingMaskIntoConstraints=NO;
    UITapGestureRecognizer *logTap=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(showLog)];
    logTap.numberOfTouchesRequired=2;
    logTap.delaysTouchesBegan=NO;
    logTap.delaysTouchesEnded=NO;
    [display addGestureRecognizer:logTap];
    display.userInteractionEnabled=YES;
    display.hidden=YES;
    screen.editable=NO;
    screen.font=[UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    screen.backgroundColor=[UIColor colorWithWhite:.065 alpha:1];
    screen.textColor=[UIColor colorWithWhite:.91 alpha:1];
    screen.layer.cornerRadius=20;
    screen.backgroundColor=[UIColor colorWithRed:.055 green:.098 blue:.141 alpha:1];
    screen.textContainerInset=UIEdgeInsetsMake(15,10,15,10);
    screen.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    UIButtonConfiguration *action=[UIButtonConfiguration prominentGlassButtonConfiguration];
    action.baseBackgroundColor=[UIColor colorWithRed:.015 green:.39 blue:.37 alpha:1];
    action.baseForegroundColor=UIColor.whiteColor;
    action.image=[UIImage systemImageNamed:@"play.fill"];
    action.imagePadding=10;
    action.buttonSize=UIButtonConfigurationSizeLarge;
    start=[UIButton buttonWithConfiguration:action primaryAction:nil];
    history=[NSMutableString string];
    spinner=[[UIActivityIndicatorView alloc]initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge];
    spinner.color=mint;
    OrbitCard *splash=[OrbitCard new];
    splash.detail.text=@"Keep iHarmony open during startup";
    UIStackView *intro=[[UIStackView alloc]initWithArrangedSubviews:@[splash,spinner]];
    intro.axis=UILayoutConstraintAxisVertical;
    intro.spacing=32;
    startup=[UIView new];
    startup.hidden=YES;
    [startup addSubview:intro];
    intro.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
        [intro.leadingAnchor constraintEqualToAnchor:startup.leadingAnchor],
        [intro.trailingAnchor constraintEqualToAnchor:startup.trailingAnchor],
        [intro.centerYAnchor constraintEqualToAnchor:startup.centerYAnchor constant:-32]]];
    [start addTarget:self action:@selector(launch) forControlEvents:UIControlEventTouchUpInside];
    command=[UITextField new];
    command.hidden=YES;
    command.borderStyle=UITextBorderStyleRoundedRect;
    command.placeholder=@"Enter a shell command";
    command.delegate=self;
    command.autocapitalizationType=UITextAutocapitalizationTypeNone;
    command.autocorrectionType=UITextAutocorrectionTypeNo;
    command.smartQuotesType=UITextSmartQuotesTypeNo;
    command.smartDashesType=UITextSmartDashesTypeNo;
    command.returnKeyType=UIReturnKeySend;
    stack=[[UIStackView alloc] initWithArrangedSubviews:@[header,mode,machine,startup,screen,start,command]];
    stack.axis=UILayoutConstraintAxisVertical;
    stack.spacing=14;

    stack.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:stack];
    [self.view addSubview:display];
    [self.view addSubview:hud];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [hud.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [hud.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [hud.heightAnchor constraintGreaterThanOrEqualToConstant:28],
        [display.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [display.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [display.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [display.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [stack.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
        [stack.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-12],
        ]];
    NSLayoutConstraint *startHeight=[start.heightAnchor constraintGreaterThanOrEqualToConstant:56];
    NSLayoutConstraint *commandHeight=[command.heightAnchor constraintGreaterThanOrEqualToConstant:42];
    startHeight.priority=commandHeight.priority=UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[startHeight,commandHeight]];
    queue=[NSMutableData data];
    channel=-1;
    [self explain];
    NSDictionary<NSString *,NSString *> *environment=NSProcessInfo.processInfo.environment;
    NSString *stats=environment[@"IH_STATS"];
    if(stats.boolValue)machine.stats.on=YES;
    NSString *test=environment[@"IH_BOOT"];
    if([test isEqual:@"recovery"] || [test isEqual:@"system"]){
        mode.selectedSegmentIndex=[test isEqual:@"system"];
        dispatch_async(dispatch_get_main_queue(),^{[self launch];});
    }
}
- (BOOL)prefersStatusBarHidden {return display && !display.hidden;}
- (BOOL)prefersHomeIndicatorAutoHidden {return display && !display.hidden;}
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures {
    return display && !display.hidden ? (UIRectEdgeTop|UIRectEdgeBottom) : UIRectEdgeNone;
}
- (void)setFullscreen:(BOOL)fullscreen {
    display.hidden=!fullscreen;
    self.view.backgroundColor=fullscreen?UIColor.blackColor:ink();
    link.paused=!fullscreen;
    stack.hidden=fullscreen;
    hud.hidden=!fullscreen || !machine.stats.on;
    [self setNeedsStatusBarAppearanceUpdate];
    [self setNeedsUpdateOfHomeIndicatorAutoHidden];
    [self setNeedsUpdateOfScreenEdgesDeferringSystemGestures];
    // Metal presents independently. Stop polling the console during play.
    if(running && presented){
        [timer invalidate];
        timer=nil;
        if(!fullscreen || machine.stats.on){
            timer=[NSTimer scheduledTimerWithTimeInterval:fullscreen?1.0:0.2
                target:self selector:@selector(flush) userInfo:nil repeats:YES];
            timer.tolerance=fullscreen?.05:.02;
        }
        if(fullscreen && machine.stats.on){
            sampled=CACurrentMediaTime();
            lastFrames=[self frameCount];
#if IH_GPU
            lastGuest=gpuFrames(0);
#endif
        }
    }
#if !IH_GPU
    if(fullscreen)[display refreshFrame];
#endif
}
- (void)guide {
    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:@"Session guide"
        message:@"Allow 9 GB free for first boot. Swipe up to unlock. Swipe down from the top right for OpenHarmony controls.\n\nTap with two fingers for the serial log. Choose Display to return. Relaunch iHarmony to change hardware settings.\n\nOpen the Oniro App Store inside OpenHarmony to install apps. Only share sensors with apps you trust."
        preferredStyle:UIAlertControllerStyleAlert];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}
- (void)showLog {
    mode.selectedSegmentIndex=0;
    [self explain];
}
- (void)explain {
    if(running){
        BOOL viewing=mode.selectedSegmentIndex==1;
        startup.hidden=presented || !viewing;
        screen.hidden=viewing;
        if(!viewing)screen.text=history;
        [self setFullscreen:viewing && presented];
        return;
    }
    BOOL system=mode.selectedSegmentIndex==1;
    [self updateMachineOptions];
    [machine configureForSystem:system];
    UIButtonConfiguration *action=start.configuration;
    action.title=system?@"Start OpenHarmony":@"Start recovery";
    start.configuration=action;
}
- (void)handleOpenURL:(NSURL *)url {
    if(running || ![url.scheme.lowercaseString isEqualToString:@"iharmony"])return;
    NSURLComponents *components=[NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    if(![components.host isEqualToString:@"boot"])return;
    NSMutableDictionary<NSString *,NSString *> *params=[NSMutableDictionary dictionary];
    for(NSURLQueryItem *item in components.queryItems)if(item.name && item.value)params[item.name]=item.value;
    // External links may select a mode, but never resize persistent storage
    // or start a session with previously selected sensor permissions.
    BOOL recovery=[params[@"mode"] isEqualToString:@"recovery"] || [params[@"boot"] isEqualToString:@"recovery"];
    [self loadViewIfNeeded];
    if(params[@"stats"].boolValue)machine.stats.on=YES;
    mode.selectedSegmentIndex=recovery?0:1;
    [self explain];
}
- (void)coresChanged { [self updateMachineOptions]; }
- (void)updateMachineOptions {
    unsigned cores=(unsigned)machine.cores.selectedSegmentIndex+2;
#if IH_GPU
    RAMRange range=machineRAM(NSProcessInfo.processInfo.physicalMemory,cores);
#else
    RAMRange range={1536,1536};
#endif
    if(range.maximum<512 || range.recommended<512)range=(RAMRange){1536,1536};
    unsigned minimum=MIN(range.maximum,1024U);
    [machine setMemoryMinimum:minimum recommended:range.recommended maximum:range.maximum];
    NSURL *base=dataURL();
    NSDictionary *attributes=[NSFileManager.defaultManager attributesOfItemAtPath:[base.path stringByAppendingPathComponent:@"userdata.img"] error:nil];
    unsigned minimumGiB=4;
    if(attributes){
        long long existing=[attributes[NSFileSize] longLongValue];
        if(existing>=4*IH_GIB && !(existing%IH_GIB) && existing/IH_GIB<=4096)minimumGiB=(unsigned)(existing/IH_GIB);
    }
    long long available=0;
    NSURL *library=[NSFileManager.defaultManager URLsForDirectory:NSLibraryDirectory inDomains:NSUserDomainMask].firstObject;
    NSDictionary *values=[library resourceValuesForKeys:@[NSURLVolumeAvailableCapacityForImportantUsageKey,NSURLVolumeAvailableCapacityKey] error:nil];
    if(values){
        NSNumber *important=values[NSURLVolumeAvailableCapacityForImportantUsageKey];
        NSNumber *ordinary=values[NSURLVolumeAvailableCapacityKey];
        available=important.longLongValue>0?important.longLongValue:ordinary.longLongValue;
    }
    if(available<=0){
        struct statfs fs;
        if(!statfs(library.path.fileSystemRepresentation,&fs))available=(long long)fs.f_bavail*(long long)fs.f_bsize;
    }
    // Reserve room for iOS, the imported system images, and sparse disk writes.
    const long long headroom=5LL*IH_GIB;
    struct stat saved;
    if(!stat([[base URLByAppendingPathComponent:@"userdata.img"] fileSystemRepresentation],&saved))
        available+=MIN(saved.st_size,saved.st_blocks*512LL);
    unsigned maximumGiB=minimumGiB;
    if(available>headroom){
        long long fits=(available-headroom)/IH_GIB;
        if(fits>(long long)maximumGiB)maximumGiB=(unsigned)MIN(fits,4096LL);
    }
    [machine setStorageMinimum:minimumGiB maximum:maximumGiB];
}
- (unsigned)frameCount {
#if IH_GPU
    if(usingGPU)return gpuFrames(1);
#endif
    return display.submitted;
}
- (void)flush {
    static unsigned previous;
    unsigned dims=atomic_load(&dimensions);
    if(dims!=previous){ NSLog(@"VKMS %ux%u",dims>>16,dims&65535); previous=dims; }
    BOOL ready=atomic_load(&visibleFrame);
#if IH_GPU
    // Virtio-GPU offers black fbcon buffers long before SceneBoard starts.
    // The timeout preserves access if init changes its log format.
    if(usingGPU && !presented)
        ready=(windowReady && gpuReady()) || (CACurrentMediaTime()-started>90 && gpuFrames(0)>0);
#endif
    if(running && systemMode && !presented && ready){
        presented=YES;
        [spinner stopAnimating];
        [mode setTitle:@"Display" forSegmentAtIndex:1];
        [[[UINotificationFeedbackGenerator alloc] init] notificationOccurred:UINotificationFeedbackTypeSuccess];
        NSLog(@"iHarmony first visible frame %.2fs",CACurrentMediaTime()-started);
        [mode setEnabled:YES forSegmentAtIndex:1];
        mode.selectedSegmentIndex=1;
        [self explain];
        status.text=@"OpenHarmony 7.0  ·  Running";
    }
    if(!display.hidden){
        CFTimeInterval now=CACurrentMediaTime();
        if(!hud.hidden && now-sampled>=.9){
            unsigned count=[self frameCount];
#if IH_GPU
            unsigned fresh=gpuFrames(0);
            hud.text=[NSString stringWithFormat:@"  %.1f guest  ·  %.1f Metal FPS  ",
                (fresh-lastGuest)/(now-sampled),(count-lastFrames)/(now-sampled)];
            lastGuest=fresh;
#else
            hud.text=[NSString stringWithFormat:@"  %.1f FPS  ·  %ld CPUs  ",(count-lastFrames)/(now-sampled),(long)cpuCount];
#endif
            lastFrames=count;
            sampled=now;
        }
        return; // Keep serial output buffered until the log opens.
    }
    NSData *batch;
    @synchronized(queue){if(!queue.length)return;batch=[queue copy];[queue setLength:0];}
    NSString *s=[[NSString alloc] initWithData:batch encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:batch encoding:NSISOLatin1StringEncoding];
    s=[s stringByReplacingOccurrencesOfString:@"\r" withString:@""];
    if(!systemMode && running && [[screen.text stringByAppendingString:s] containsString:@"ohos #"]){
        status.text=@"Recovery shell ready";
#if TARGET_OS_SIMULATOR
        static BOOL checked;
        if(!checked && [NSProcessInfo.processInfo.environment[@"IH_BOOT"] isEqual:@"recovery"]){
            checked=YES;
            for(NSString *line in @[@"uname -m",@"ls /system/app",@"ls /vendor/etc",@"echo $((7*9))",@"poweroff -f"]){
                command.text=line;
                [self textFieldShouldReturn:command];
            }
        }
#endif
    }
    if(systemMode && running && !presented){
        if([s containsString:@"key: bootevent.renderservice.ready"])status.text=@"Starting OpenHarmony services…";
        if(!windowReady && ([s containsString:@"key: bootevent.wms.ready"] ||
                            [s containsString:@"key: bootevent.lockscreen.ready"])){
            windowReady=YES;
            status.text=@"Waiting for the lock screen…";
        }
        if([s containsString:@"iHarmony resize failed"]){status.text=@"Disk expansion failed · see log";[self showLog];}
        if([s containsString:@"Kernel panic"]){status.text=@"Guest kernel panic";[self showLog];}
    }
    [history appendString:s];
    if(history.length>24000)[history deleteCharactersInRange:NSMakeRange(0,history.length-24000)];
    if(screen.hidden)return;
    screen.text=history;
    if(screen.text.length)[screen scrollRangeToVisible:NSMakeRange(screen.text.length-1,1)];
}
- (BOOL)textFieldShouldReturn:(UITextField *)field {
    NSData *data=[[field.text stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    if(channel>=0 && data.length<=4096 && send(channel,data.bytes,data.length,MSG_DONTWAIT)==(ssize_t)data.length)field.text=@"";
    return NO;
}
- (void)launch {
    if(running)return;
    [self updateMachineOptions];
    BOOL full=systemMode=mode.selectedSegmentIndex==1;
    cpuCount=full?machine.cores.selectedSegmentIndex+2:2;
    ramSelectedMiB=full?machine.memoryMiB:512;
    diskSelectedGiB=full?machine.storageGiB:4;
#if TARGET_OS_SIMULATOR
    NSDictionary *env=NSProcessInfo.processInfo.environment;
    NSInteger disk=[env[@"IH_DISK_GIB"] integerValue];
    if(full && disk>=machine.storageGiB && disk<=machine.storageLimit)
        diskSelectedGiB=(unsigned)disk;
#endif
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    running=YES;
    started=CACurrentMediaTime();
    accelerate=machine.acceleration.on;
#if IH_GPU
    if(full){
        unsigned mask=0;
        if(machine.mic.on && [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio]==AVAuthorizationStatusAuthorized)mask|=1;
        if(machine.camera.on && [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo]==AVAuthorizationStatusAuthorized)mask|=2;
        if(machine.gps.on && (accessController.location.authorizationStatus==kCLAuthorizationStatusAuthorizedWhenInUse ||
            accessController.location.authorizationStatus==kCLAuthorizationStatusAuthorizedAlways))mask|=4;
        accessController.shareGPS=(mask&4)!=0;
        accessController.shareMotion=machine.motion.on;
        configureDevices(mask);
        controls=[[PhoneControls alloc]initWithHost:self.view];
        controls.allowCamera=(mask&2)!=0;
        setDisplayRate((unsigned)self.view.window.windowScene.screen.maximumFramesPerSecond);
        surface=[[MTKView alloc] initWithFrame:display.bounds device:MTLCreateSystemDefaultDevice()];
        surface.preferredFramesPerSecond=self.view.window.windowScene.screen.maximumFramesPerSecond;
        surface.userInteractionEnabled=NO;
        surface.tag=781;
        surface.drawableSize=CGSizeMake(WIDTH,HEIGHT);
        surface.autoResizeDrawable=NO;
        surface.paused=YES;
        [display addSubview:surface];
    }
#endif
    machine.hidden=YES;
    screen.hidden=full;
    startup.hidden=!full;
    if(full)[spinner startAnimating];
    [mode setTitle:@"Serial log" forSegmentAtIndex:0];
    [mode setTitle:full?@"Startup":@"Display" forSegmentAtIndex:1];
    mode.selectedSegmentIndex=full?1:0;
    [mode setEnabled:full forSegmentAtIndex:1];
    start.hidden=YES;
    screen.text=@"";
    status.text=@"Preparing disks…";
    UIApplication.sharedApplication.idleTimerDisabled=YES;
    NSThread *worker=[[NSThread alloc]initWithBlock:^{@autoreleasepool{
        int result=[self runGuest:full];
        dispatch_async(dispatch_get_main_queue(),^{
            [self showLog];
            [self->spinner stopAnimating];
#if IH_GPU
            [self->controls pause];
#endif
            self->running=NO;
            [self->timer invalidate];
            [self->link invalidate];
            self->mode.enabled=NO;
            [self setFullscreen:NO];
            [self flush];
            self->status.text=result?[NSString stringWithFormat:@"Guest stopped (%d)",result]:@"Powered off";
            self->command.hidden=YES;
            if(self->channel>=0){close(self->channel);self->channel=-1;}
            self->screen.text=[self->screen.text stringByAppendingString:result==-1030?@"\nMetal could not start. Check device compatibility and relaunch.":result==-100?@"\nDisk preparation failed. Check free space and relaunch.":@"\nRelaunch iHarmony for another boot."];
            UIApplication.sharedApplication.idleTimerDisabled=NO;
        });
    }}];
    worker.stackSize=8*1024*1024;
    worker.qualityOfService=NSQualityOfServiceUserInitiated;
    [worker start];
}
- (int)runGuest:(BOOL)full {
    NSString *src=[NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"Guest"];
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *base=dataURL();
    if(![fm createDirectoryAtURL:base withIntermediateDirectories:YES attributes:nil error:nil])return -100;
    [base setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    NSString *dir=base.path;
    guestRAM=full?ramSelectedMiB:512;
#if IH_GPU
    if(full)planGraphics(ramSelectedMiB,(unsigned)cpuCount);
#endif
    NSArray *names=@[@"system.img",@"vendor.img",@"updater.img",@"userdata.img"];
    long long sizes[]={3221225472LL,524288000,22264694,4294967296LL};
    // Import independent images concurrently. Only the read-only vendor
    // image changes with DPI. Keep existing writable volumes on upgrades.
    __block atomic_int failed;
    atomic_init(&failed,0);
    const long long *lengths=sizes;
    const long long requestedData=(long long)(diskSelectedGiB>=4?diskSelectedGiB:4)*IH_GIB;
    dispatch_apply(names.count,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t i){
        @autoreleasepool {
            if(i==3 && !full)return;
            NSString *file=[dir stringByAppendingPathComponent:i==1?@"vendor-r01.img":names[i]];
            NSString *source=[[src stringByAppendingPathComponent:names[i]] stringByAppendingPathExtension:@"gz"];
            int error=i==3?
                prepareData(source.fileSystemRepresentation,file.fileSystemRepresentation,requestedData):
                unpack(source.fileSystemRepresentation,file.fileSystemRepresentation,lengths[i]);
            if(error)atomic_store(&failed,1);
        }
    });
    if(atomic_load(&failed))return -100;
    NSLog(@"iHarmony disks ready %.2fs",CACurrentMediaTime()-started);
    NSString *ram=[dir stringByAppendingPathComponent:@"ramdisk.img"];
    if(![fm fileExistsAtPath:ram] && ![fm copyItemAtPath:[src stringByAppendingPathComponent:@"ramdisk.img"] toPath:ram error:nil])return -100;
    int pair[2];
    if(socketpair(AF_UNIX,SOCK_STREAM,0,pair))return -103;
    int client=pair[0],guest=pair[1];
    int gpuFD=-1;
#if IH_GPU
    if(surface)gpuFD=startGPU((__bridge void *)surface,WIDTH,HEIGHT);
    if(full && gpuFD<0){close(client);close(guest);return -1030;}
#endif
    BOOL active=gpuFD>=0;
    dispatch_async(dispatch_get_main_queue(),^{
        self->channel=client;
        self->usingGPU=active;
#if IH_GPU
        if(!active)[self->surface removeFromSuperview];
#endif
        self->command.hidden=full;
        self->status.text=@"Booting Kernarium…";
#if !IH_GPU
        if(full && !active){
            self->link=[CADisplayLink displayLinkWithTarget:self->display selector:@selector(refreshFrame)];
            self->link.preferredFrameRateRange=CAFrameRateRangeMake(30,60,60);
            self->link.paused=YES;
            [self->link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
        }
#endif
        self->timer=[NSTimer scheduledTimerWithTimeInterval:full?0.2:0.05 target:self selector:@selector(flush) userInfo:nil repeats:YES];
    });
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        char buf[8192];ssize_t n;
#if IH_GPU
        char line[256];
        unsigned used=0;
        CFTimeInterval last[256]={0};
#endif
#if TARGET_OS_SIMULATOR
        FILE *log=fopen([dir stringByAppendingPathComponent:@"last-boot.log"].fileSystemRepresentation,"wb");
#endif
        while((n=read(client,buf,sizeof buf))>0){
#if IH_GPU
            // Match complete, bounded kernel messages across partial reads.
            if(full)for(ssize_t i=0;i<n;i++){
                if(buf[i]=='\r')continue;
                if(buf[i]!='\n'){
                    if(used<sizeof line-1)line[used++]=buf[i];
                    continue;
                }
                line[used]=0;used=0;
                const char *tag=strstr(line,"] IHCTRL ");
                char kind,extra;int value;
                if(!tag || sscanf(tag,"] IHCTRL %c %5d%c",&kind,&value,&extra)!=2 ||
                   !kind || !strchr("BVTH",kind))continue;
                CFTimeInterval now=CACurrentMediaTime();
                unsigned idx=(unsigned char)kind;
                if(value && now-last[idx]<(kind=='T'?.25:.025))continue;
                last[idx]=now;
                dispatch_async(dispatch_get_main_queue(),^{
                    if(self->running && self->presented && !self->display.hidden && CACurrentMediaTime()-now<.5)
                        [self->controls receive:kind value:value];
                });
            }
#endif
#if TARGET_OS_SIMULATOR
            if(log){fwrite(buf,1,n,log);fflush(log);}
#endif
            @synchronized(self->queue){
                if(self->queue.length>128*1024)[self->queue setLength:0];
                [self->queue appendBytes:buf length:n];
            }
        }
#if TARGET_OS_SIMULATOR
        if(log)fclose(log);
#endif
    });
    int result=boot(dir.fileSystemRepresentation,dir.fileSystemRepresentation,"vendor-r01.img",(int)cpuCount,accelerate,gpuFD,full,guest,guest);
#if IH_GPU
    if(active)stopGPU();
#endif
    close(guest);
    return result;
}
@end
@interface App : UIResponder <UIApplicationDelegate>
@end
@implementation App
@end
@interface GuestScene : UIResponder <UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation GuestScene
#if IH_GPU
- (void)sceneWillResignActive:(UIScene *)scene {[accessController pause];pauseGPU(1);}
- (void)sceneDidBecomeActive:(UIScene *)scene {pauseGPU(0);[accessController resume];}
#endif
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    Console *root=[Console new];
    self.window=[[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController=root;
    [self.window makeKeyAndVisible];
    for(UIOpenURLContext *context in options.URLContexts)[root handleOpenURL:context.URL];
}
- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)URLContexts {
    for(UIOpenURLContext *context in URLContexts){
        if([self.window.rootViewController isKindOfClass:Console.class])
            [(Console *)self.window.rootViewController handleOpenURL:context.URL];
    }
}
@end
int main(int argc,char **argv){
    @autoreleasepool{
        signal(SIGPIPE,SIG_IGN);
#if IH_GPU
        // Mesa reads these process-wide settings when it creates its first screen.
        NSFileManager *fm=NSFileManager.defaultManager;
        NSURL *cache=[[fm URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject
                      URLByAppendingPathComponent:NSBundle.mainBundle.bundleIdentifier];
        if([fm createDirectoryAtURL:cache withIntermediateDirectories:YES attributes:nil error:nil]){
            setenv("MESA_SHADER_CACHE_DIR",cache.fileSystemRepresentation,0);
            setenv("MESA_SHADER_CACHE_MAX_SIZE","64M",0);
        }else setenv("MESA_SHADER_CACHE_DISABLE","true",0);
#endif
        return UIApplicationMain(argc,argv,nil,NSStringFromClass(App.class));
    }
}
