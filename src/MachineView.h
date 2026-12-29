// SPDX-License-Identifier: GPL-2.0-or-later
#import <UIKit/UIKit.h>
#import <math.h>
#import "Permissions.h"

static UIColor *aqua(void){return [UIColor colorWithRed:.35 green:.92 blue:.84 alpha:1];}
static UIColor *ink(void){return [UIColor colorWithRed:.034 green:.065 blue:.108 alpha:1];}
static UILabel *label(NSString *text,UIFontTextStyle style,UIColor *color){
    UILabel *value=[UILabel new];
    value.text=text;
    value.font=[UIFont preferredFontForTextStyle:style];
    value.textColor=color;
    value.adjustsFontForContentSizeCategory=YES;
    value.numberOfLines=0;
    return value;
}
@interface OrbitCard : UIView
@property(nonatomic,strong) UILabel *title;
@property(nonatomic,strong) UILabel *detail;
@end
@implementation OrbitCard
- (instancetype)initWithFrame:(CGRect)frame {
    if(!(self=[super initWithFrame:frame]))return nil;
    self.layer.cornerRadius=25;
    self.layer.cornerCurve=kCACornerCurveContinuous;
    self.clipsToBounds=YES;
    self.contentMode=UIViewContentModeRedraw;
    UILabel *k=label(@"ONIRO    /    7.0.7",UIFontTextStyleCaption1,aqua());
    k.font=[UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightSemibold];
    _title=label(@"OpenHarmony",UIFontTextStyleTitle1,UIColor.whiteColor);
    _title.font=[UIFont systemFontOfSize:27 weight:UIFontWeightBold];
    _title.numberOfLines=1;
    _title.adjustsFontSizeToFitWidth=YES;
    _detail=label(@"",UIFontTextStyleFootnote,UIColor.whiteColor);
    UIStackView *copy=[[UIStackView alloc] initWithArrangedSubviews:@[k,_title,_detail]];
    copy.axis=UILayoutConstraintAxisVertical;
    copy.spacing=6;
    copy.translatesAutoresizingMaskIntoConstraints=NO;
    [self addSubview:copy];
    [NSLayoutConstraint activateConstraints:@[
        [copy.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:20],
        [copy.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-75],
        [copy.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [copy.topAnchor constraintGreaterThanOrEqualToAnchor:self.topAnchor constant:18],
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:136]]];
    return self;
}
- (void)drawRect:(CGRect)rect {
    CGContextRef ctx=UIGraphicsGetCurrentContext();
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    CGFloat colors[]={.057,.17,.23,1,.08,.23,.36,1,.12,.43,.49,1};
    CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
    CGGradientRef gradient=CGGradientCreateWithColorComponents(space,colors,NULL,3);
    CGContextDrawLinearGradient(ctx,gradient,CGPointZero,CGPointMake(w,h),0);
    CGGradientRelease(gradient);CGColorSpaceRelease(space);
    CGContextTranslateCTM(ctx,w-28,h/2);
    CGContextRotateCTM(ctx,.47);
    for(int i=0;i<34;i++){
        CGFloat t=i/33.0;
        CGContextSetRGBStrokeColor(ctx,.31+.4*t,.96,.93,.12+.66*t);
        CGContextSetLineWidth(ctx,1.3);
        CGContextStrokeEllipseInRect(ctx,CGRectMake(-89+t*56,-125+t*49,178-t*110,250-t*98));
        CGContextRotateCTM(ctx,.026);
    }
}
@end

@interface MachineView : UIScrollView {
    BOOL systemMode,ramReady,diskReady;
    unsigned ramMinimum,ramMaximum,ramSelected;
    unsigned diskMinimum,diskMaximum,diskSelected;
    NSArray<NSNumber *> *diskSteps;
}
@property(nonatomic,strong) UISegmentedControl *cores;
@property(nonatomic,strong) UISwitch *stats,*acceleration,*mic,*camera,*gps,*motion;
@property(nonatomic,strong) UILabel *guide,*memory,*disk;
@property(nonatomic,strong) UISlider *ramSlider,*diskSlider;
@property(nonatomic,strong) OrbitCard *card;
@property(nonatomic,strong) UIView *privacy;
@property(nonatomic,readonly) unsigned memoryMiB,storageLimit;
@property(nonatomic,readonly) unsigned storageGiB;
- (void)configureForSystem:(BOOL)system;
- (void)setMemoryMinimum:(unsigned)minimum recommended:(unsigned)recommended maximum:(unsigned)maximum;
- (void)setStorageMinimum:(unsigned)minimum maximum:(unsigned)maximum;
- (void)refreshMemory;
- (void)refreshDisk;
- (void)ramChanged;
- (void)diskChanged;
@end
@implementation MachineView
static NSString *ramText(unsigned mib){
    if(mib%1024==0)return [NSString stringWithFormat:@"%u GiB",mib/1024];
    return [NSString stringWithFormat:@"%.1f GiB",mib/1024.0];
}
// StorageManager adds the system partition, then rounds the combined
// capacity up to a decimal power-of-two tier. Leave room for that partition.
static unsigned dataForCapacity(unsigned gb){
    return (unsigned)((gb*1000000000ULL)>>30)-3;
}
static NSString *diskText(unsigned gib){
    unsigned gb=8;
    while(gb<4096 && gib>dataForCapacity(gb))gb*=2;
    return [NSString stringWithFormat:@"%u GB",gb];
}
static UIView *setting(NSString *icon,NSString *name,UIView *value){
    UIImageView *symbol=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:icon]];
    symbol.contentMode=UIViewContentModeScaleAspectFit;
    symbol.tintColor=aqua();
    [symbol.widthAnchor constraintEqualToConstant:23].active=YES;
    UILabel *title=label(name,UIFontTextStyleBody,UIColor.whiteColor);
    [title setContentHuggingPriority:UILayoutPriorityDefaultLow-1 forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *row=[[UIStackView alloc]initWithArrangedSubviews:@[symbol,title,value]];
    row.spacing=12;row.alignment=UIStackViewAlignmentCenter;
    [row.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;
    return row;
}
static UIView *adjustable(NSString *icon,NSString *name,UIView *value,UISlider *slider){
    UIStackView *stack=[[UIStackView alloc]initWithArrangedSubviews:@[setting(icon,name,value),slider]];
    stack.axis=UILayoutConstraintAxisVertical;
    stack.spacing=2;
    return stack;
}
static UIView *group(NSArray *items){
    UIStackView *panel=[UIStackView new];
    panel.axis=UILayoutConstraintAxisVertical;
    panel.backgroundColor=[UIColor colorWithRed:.08 green:.119 blue:.17 alpha:1];
    panel.layer.cornerRadius=22;panel.layer.cornerCurve=kCACornerCurveContinuous;
    panel.layoutMarginsRelativeArrangement=YES;
    panel.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(5,16,5,16);
    for(UIView *item in items){
        if(panel.arrangedSubviews.count){
            UIView *line=[UIView new];line.backgroundColor=[UIColor colorWithWhite:1 alpha:.09];
            [line.heightAnchor constraintEqualToConstant:.5].active=YES;
            [panel addArrangedSubview:line];
        }
        [panel addArrangedSubview:item];
    }
    return panel;
}
static UISwitch *toggle(NSString *name,NSInteger tag){
    UISwitch *s=[UISwitch new];s.accessibilityLabel=name;s.tag=tag;
    s.onTintColor=[UIColor colorWithRed:.04 green:.62 blue:.58 alpha:1];
#if IH_GPU
    if(tag)[s addTarget:accessController action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
#endif
    return s;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if(!(self=[super initWithFrame:frame]))return nil;
    UIColor *secondary=UIColor.secondaryLabelColor;
    _cores=[[UISegmentedControl alloc]initWithItems:@[@"2",@"3",@"4"]];
    _cores.selectedSegmentIndex=NSProcessInfo.processInfo.activeProcessorCount>=4?2:0;
    _cores.accessibilityLabel=@"Virtual processors";
    _stats=toggle(@"Show frame rate",0);
    _acceleration=toggle(@"Precompiled libraries",0);
    _acceleration.on=YES;
    _card=[OrbitCard new];
    _memory=label(@"",UIFontTextStyleBody,secondary);
    _memory.textAlignment=NSTextAlignmentRight;
    _disk=label(@"",UIFontTextStyleBody,secondary);
    _disk.textAlignment=NSTextAlignmentRight;
    ramMinimum=ramMaximum=ramSelected=1536;
    diskMinimum=diskMaximum=diskSelected=4;
    ramReady=diskReady=NO;
    _ramSlider=[UISlider new];
    _ramSlider.continuous=YES;
    _ramSlider.accessibilityLabel=@"Memory";
    _ramSlider.accessibilityIdentifier=@"ramControl";
    [_ramSlider addTarget:self action:@selector(ramChanged) forControlEvents:UIControlEventValueChanged];
    _diskSlider=[UISlider new];
    _diskSlider.continuous=YES;
    _diskSlider.accessibilityLabel=@"Storage";
    _diskSlider.accessibilityIdentifier=@"diskControl";
    [_diskSlider addTarget:self action:@selector(diskChanged) forControlEvents:UIControlEventValueChanged];
    [self refreshMemory];
    [self refreshDisk];
    _guide=label(@"",UIFontTextStyleFootnote,secondary);
    UIStackView *body=[[UIStackView alloc]initWithArrangedSubviews:@[
        _card,
        group(@[setting(@"cpu",@"Processors",_cores),adjustable(@"memorychip",@"Memory",_memory,_ramSlider),
                adjustable(@"internaldrive",@"Storage",_disk,_diskSlider),
                label(@"Includes system space. Storage can grow at startup and can’t shrink afterward.",UIFontTextStyleFootnote,secondary)]),
        group(@[setting(@"bolt.fill",@"Precompiled libraries",_acceleration),
                setting(@"waveform.path.ecg",@"Show frame rate",_stats)])]];
#if IH_GPU
    accessController=[GuestAccess new];
    _mic=toggle(@"Microphone",1);_camera=toggle(@"Camera and flashlight",2);_gps=toggle(@"Location",4);_motion=toggle(@"Motion and sensors",8);
    UIStackView *permissions=[[UIStackView alloc]initWithArrangedSubviews:@[
        label(@"Device access",UIFontTextStyleHeadline,UIColor.whiteColor),
        group(@[setting(@"camera",@"Camera and flashlight",_camera),setting(@"mic",@"Microphone",_mic),
                setting(@"location",@"Location",_gps),setting(@"gyroscope",@"Motion and sensors",_motion)]),
        label(@"Access lasts one session. Some guest apps need additional drivers. Guest brightness and media volume changes can affect this iPhone.",UIFontTextStyleFootnote,secondary)]];
    permissions.axis=UILayoutConstraintAxisVertical;permissions.spacing=9;
    _privacy=permissions;[body addArrangedSubview:permissions];
#endif
    [body addArrangedSubview:_guide];
    body.axis=UILayoutConstraintAxisVertical;
    body.spacing=14;
    body.translatesAutoresizingMaskIntoConstraints=NO;
    [self addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [body.widthAnchor constraintEqualToAnchor:self.frameLayoutGuide.widthAnchor],
        [body.topAnchor constraintEqualToAnchor:self.contentLayoutGuide.topAnchor constant:4],
        [body.bottomAnchor constraintEqualToAnchor:self.contentLayoutGuide.bottomAnchor constant:-12],
        [body.leadingAnchor constraintEqualToAnchor:self.contentLayoutGuide.leadingAnchor],
        [body.trailingAnchor constraintEqualToAnchor:self.contentLayoutGuide.trailingAnchor]]];
    return self;
}
- (unsigned)storageLimit {return diskMaximum;}
- (unsigned)memoryMiB {return ramSelected;}
- (unsigned)storageGiB {return diskSelected;}
- (void)refreshMemory {
    _memory.text=systemMode?ramText(ramSelected):@"512 MB";
    _ramSlider.enabled=systemMode && ramMaximum>ramMinimum;
    _ramSlider.accessibilityValue=_memory.text;
}
- (void)refreshDisk {
    _disk.text=diskText(diskSelected);
    _diskSlider.enabled=systemMode && diskMaximum>diskMinimum;
    _diskSlider.accessibilityValue=_disk.text;
}
- (void)ramChanged {
    float raw=_ramSlider.value;
    unsigned value=ramMinimum+(unsigned)lroundf((raw-(float)ramMinimum)/512.0f)*512;
    if(value>ramMaximum)value=ramMaximum;
    if(value<ramMinimum)value=ramMinimum;
    ramSelected=value;
    _ramSlider.value=value;
    [self refreshMemory];
}
- (void)diskChanged {
    if(!diskSteps.count)return;
    NSUInteger index=MIN((NSUInteger)lroundf(_diskSlider.value),diskSteps.count-1);
    diskSelected=diskSteps[index].unsignedIntValue;
    _diskSlider.value=index;
    [self refreshDisk];
}
- (void)setMemoryMinimum:(unsigned)minimum recommended:(unsigned)recommended maximum:(unsigned)maximum {
    if(maximum<minimum)maximum=minimum;
    if(maximum<512)minimum=maximum=recommended=1536;
    ramMinimum=minimum;ramMaximum=maximum;
    unsigned value=ramSelected;
    if(!ramReady || value<minimum || value>maximum){
        value=recommended;
        if(value<minimum)value=minimum;
        if(value>maximum)value=maximum;
    }
    if(value>=minimum && ((value-minimum)%512))value=minimum+((value-minimum)/512)*512;
    ramSelected=value;
    ramReady=YES;
    _ramSlider.minimumValue=minimum;
    _ramSlider.maximumValue=maximum>minimum?maximum:minimum+1;
    _ramSlider.value=value;
    [self refreshMemory];
}
- (void)setStorageMinimum:(unsigned)minimum maximum:(unsigned)maximum {
    if(maximum<minimum)maximum=minimum;
    if(minimum<4)minimum=4;
    if(maximum<4)maximum=4;
    NSMutableArray *steps=[NSMutableArray arrayWithObject:@(minimum)];
    for(unsigned gb=8;gb<=1024;gb*=2){
        unsigned size=dataForCapacity(gb);
        if(size>minimum && size<=maximum && ![diskText(size) isEqual:diskText(minimum)])
            [steps addObject:@(size)];
    }
    diskSteps=[steps copy];
    diskMinimum=minimum;
    diskMaximum=diskSteps.lastObject.unsignedIntValue;
    if(!diskReady || ![diskSteps containsObject:@(diskSelected)])diskSelected=minimum;
    diskReady=YES;
    _diskSlider.minimumValue=0;
    _diskSlider.maximumValue=MAX(1,diskSteps.count-1);
    _diskSlider.value=[diskSteps indexOfObject:@(diskSelected)];
    [self refreshDisk];
}
- (void)configureForSystem:(BOOL)system {
    systemMode=system;
    _cores.enabled=_stats.enabled=system;
    _privacy.hidden=!system;
    [self refreshMemory];
    [self refreshDisk];
    _card.title.text=system?@"OpenHarmony":@"Recovery";
#if IH_GPU
    _card.detail.text=system?@"Metal  ·  720 × 1568":@"Read-only system disks";
#else
    _card.detail.text=system?@"Simulator  ·  720 × 1568":@"Read-only system disks";
#endif
    _guide.text=system?@"Allow 9 GB free for the first boot. Your apps and files stay on the data disk.":@"Try uname -a or ls /system/app. Run poweroff -f to shut down.";
}
@end
