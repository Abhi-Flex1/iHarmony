// SPDX-License-Identifier: GPL-2.0-or-later
#import <UIKit/UIKit.h>
#include <sys/socket.h>
#include <signal.h>
#include "boot.h"
#include "disks.h"

@interface Console : UIViewController <UITextFieldDelegate>
@end
@implementation Console {
    UITextView *screen;
    UITextField *command;
    UILabel *status;
    UIButton *start;
    UISegmentedControl *mode;
    int channel;
    NSMutableData *queue;
    BOOL running;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    self.view.backgroundColor=[UIColor colorWithRed:.045 green:.066 blue:.10 alpha:1];
    UIColor *mint=[UIColor colorWithRed:.41 green:.91 blue:.79 alpha:1];
    self.view.tintColor=mint;
    UILabel *name=[UILabel new];
    name.text=@"iHarmony";
    name.font=[UIFont boldSystemFontOfSize:34];
    status=[UILabel new];
    status.textColor=mint;
    status.font=[UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    status.text=@"OpenHarmony 7.0   /   ARM64   /   No JIT";
    mode=[[UISegmentedControl alloc] initWithItems:@[@"Recovery shell",@"System boot"]];
    mode.selectedSegmentIndex=0;
    [mode addTarget:self action:@selector(explain) forControlEvents:UIControlEventValueChanged];
    screen=[UITextView new];
    screen.editable=NO;
    screen.font=[UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    screen.backgroundColor=[UIColor colorWithWhite:0 alpha:.4];
    screen.textColor=[UIColor colorWithWhite:.91 alpha:1];
    screen.layer.cornerRadius=14;
    screen.textContainerInset=UIEdgeInsetsMake(15,10,15,10);
    screen.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    start=[UIButton buttonWithType:UIButtonTypeSystem];
    [start setTitle:@"Start guest" forState:UIControlStateNormal];
    start.backgroundColor=mint;
    [start setTitleColor:UIColor.blackColor forState:UIControlStateNormal];
    start.titleLabel.font=[UIFont boldSystemFontOfSize:17];
    start.layer.cornerRadius=13;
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
    UIStackView *stack=[[UIStackView alloc] initWithArrangedSubviews:@[name,status,mode,screen,start,command]];
    stack.axis=UILayoutConstraintAxisVertical;
    stack.spacing=12;
    stack.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:stack];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [stack.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
        [stack.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-12],
        [start.heightAnchor constraintGreaterThanOrEqualToConstant:48],
        [command.heightAnchor constraintGreaterThanOrEqualToConstant:42]]];
    queue=[NSMutableData data];
    channel=-1;
    [self explain];
}
- (void)explain {
    screen.text=mode.selectedSegmentIndex==0 ?
    @"Recovery shell\n\nRun the OpenHarmony shell on Kernarium’s Linux kernel. The system and vendor partitions mount read-only.\n\nTry these commands\n\n  uname -a\n  ls /system/app\n  ls /vendor/etc\n  cat /proc/meminfo\n\nShut down with poweroff -f.\n\nFirst launch unpacks the guest disks. Keep the app open with 9 GB free." :
    @"Experimental system boot\n\nStarts OpenHarmony init and shows the serial log. System services currently encounter permission errors. There is no graphical desktop or app launcher.\n\nUse recovery for an interactive shell. Relaunch the app to change modes.\n\nKeep the app open with 9 GB free.";
}
- (void)update:(NSString *)message {
    dispatch_async(dispatch_get_main_queue(),^{self->status.text=message;});
}
- (void)flush {
    NSData *batch;
    @synchronized(queue){if(!queue.length)return;batch=[queue copy];[queue setLength:0];}
    NSString *s=[[NSString alloc] initWithData:batch encoding:NSUTF8StringEncoding] ?: [[NSString alloc] initWithData:batch encoding:NSISOLatin1StringEncoding];
    s=[s stringByReplacingOccurrencesOfString:@"\r" withString:@""];
    if([s containsString:@"ohos #"] && running)status.text=@"Recovery shell ready";
    if([s containsString:@"PERMISSION DENIED"] && running)status.text=@"System services blocked · see log";
    NSString *tail=[screen.text stringByAppendingString:s];
    screen.text=tail.length>24000?[tail substringFromIndex:tail.length-24000]:tail;
    if(screen.text.length)[screen scrollRangeToVisible:NSMakeRange(screen.text.length-1,1)];
}
- (BOOL)textFieldShouldReturn:(UITextField *)field {
    NSData *data=[[field.text stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    if(channel>=0 && data.length<=4096 && send(channel,data.bytes,data.length,MSG_DONTWAIT)==(ssize_t)data.length)field.text=@"";
    return NO;
}
- (void)launch {
    if(running)return;
    running=YES;
    mode.enabled=NO;
    start.hidden=YES;
    BOOL full=mode.selectedSegmentIndex==1;
    screen.text=@"";
    status.text=@"Preparing disks…";
    UIApplication.sharedApplication.idleTimerDisabled=YES;
    NSThread *worker=[[NSThread alloc]initWithBlock:^{@autoreleasepool{
        int result=[self runGuest:full];
        dispatch_async(dispatch_get_main_queue(),^{
            self->running=NO;
            self->status.text=result?[NSString stringWithFormat:@"Guest stopped (%d)",result]:@"Powered off";
            self->command.hidden=YES;
            if(self->channel>=0){close(self->channel);self->channel=-1;}
            self->screen.text=[self->screen.text stringByAppendingString:result==-100?@"\nDisk preparation failed. Check free space and relaunch.":@"\nRelaunch iHarmony for another boot."];
            UIApplication.sharedApplication.idleTimerDisabled=NO;
        });
    }}];
    worker.stackSize=8*1024*1024;
    [worker start];
}
- (int)runGuest:(BOOL)full {
    NSString *src=[NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"Guest"];
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *base=[[fm URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"Oniro-7.0.7"];
    if(![fm createDirectoryAtURL:base withIntermediateDirectories:YES attributes:nil error:nil])return -100;
    [base setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    NSString *dir=base.path;
    NSArray *names=@[@"system.img",@"vendor.img",@"updater.img",@"userdata.img"];
    long long sizes[]={3221225472LL,524288000,22264694,4294967296LL};
    for(int i=0;i<4;i++){
        [self update:[NSString stringWithFormat:@"Preparing %@  ·  %d/4",names[i],i+1]];
        NSString *file=[dir stringByAppendingPathComponent:names[i]];
        NSString *source=[[src stringByAppendingPathComponent:names[i]] stringByAppendingPathExtension:@"gz"];
        if(unpack(source.fileSystemRepresentation,file.fileSystemRepresentation,sizes[i]))return -100;
    }
    NSString *ram=[dir stringByAppendingPathComponent:@"ramdisk.img"];
    if(![fm fileExistsAtPath:ram] && ![fm copyItemAtPath:[src stringByAppendingPathComponent:@"ramdisk.img"] toPath:ram error:nil])return -100;
    int pair[2];
    if(socketpair(AF_UNIX,SOCK_STREAM,0,pair))return -103;
    int client=pair[0],guest=pair[1];
    dispatch_async(dispatch_get_main_queue(),^{
        self->channel=client;
        self->command.hidden=full;
        self->status.text=@"Booting Kernarium…";
        [NSTimer scheduledTimerWithTimeInterval:.2 target:self selector:@selector(flush) userInfo:nil repeats:YES];
    });
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        char buf[8192];ssize_t n;
        while((n=read(client,buf,sizeof buf))>0){
            @synchronized(self->queue){
                if(self->queue.length>128*1024)[self->queue setLength:0];
                [self->queue appendBytes:buf length:n];
            }
        }
    });
    int result=boot(dir.fileSystemRepresentation,dir.fileSystemRepresentation,full,guest,guest);
    close(guest);
    return result;
}
@end
@interface App : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController=[Console new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc,char **argv){
    @autoreleasepool{signal(SIGPIPE,SIG_IGN);return UIApplicationMain(argc,argv,nil,NSStringFromClass(App.class));}
}
