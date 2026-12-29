// SPDX-License-Identifier: GPL-2.0-or-later
#if IH_GPU
#import <AVFoundation/AVFoundation.h>
#import <CoreLocation/CoreLocation.h>
#import <CoreMotion/CoreMotion.h>
extern void configureDevices(unsigned);
@interface GuestAccess : NSObject <CLLocationManagerDelegate>
@property(nonatomic,strong) CLLocationManager *location;
@property(nonatomic,strong) CMMotionManager *motion;
@property(nonatomic,strong) CMAltimeter *barometer;
@property(nonatomic,weak) UISwitch *gps;
@property(nonatomic) BOOL running,shareGPS,shareMotion,active,ownsProximity;
@end
static GuestAccess *accessController;
static void publishVector(int id,double x,double y,double z){
    char line[96];
    snprintf(line,sizeof line,"%d %.4f %.4f %.4f\n",id,x,y,z);
    sensorLine(line);
}
@implementation GuestAccess
- (void)toggle:(UISwitch *)sender {
    if(!sender.on)return;
    if(sender.tag==8)return;
    if(sender.tag==4){
        self.gps=sender;
        if(!self.location){
            self.location=[CLLocationManager new];
            self.location.delegate=self;
            self.location.distanceFilter=5;
        }
        [self.location requestWhenInUseAuthorization];
        [self locationManagerDidChangeAuthorization:self.location];
        return;
    }
    sender.enabled=NO;
    AVMediaType type=sender.tag==1?AVMediaTypeAudio:AVMediaTypeVideo;
    [AVCaptureDevice requestAccessForMediaType:type completionHandler:^(BOOL granted){
        dispatch_async(dispatch_get_main_queue(),^{
            sender.enabled=YES;
            [sender setOn:granted animated:YES];
        });
    }];
}
- (void)locationManagerDidChangeAuthorization:(CLLocationManager *)manager {
    if(manager.authorizationStatus==kCLAuthorizationStatusDenied ||
       manager.authorizationStatus==kCLAuthorizationStatusRestricted){
        [manager stopUpdatingLocation];
        self.shareGPS=NO;
        if(self.running)sensorLine("0 \n");
        [self.gps setOn:NO animated:YES];
    }
}
- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray<CLLocation *> *)locations {
    CLLocation *p=locations.lastObject;
    if(!self.active || !self.shareGPS || !p || p.horizontalAccuracy<0 || p.timestamp.timeIntervalSinceNow < -30)return;
    char line[96];
    snprintf(line,sizeof line,"0 %.6f %.6f %.1f %.2f %.1f %.1f\n",p.coordinate.latitude,p.coordinate.longitude,
        p.verticalAccuracy>=0?p.altitude:0,MAX(p.speed,0),MAX(p.course,0),p.horizontalAccuracy);
    sensorLine(line);
}
- (void)proximity:(NSNotification *)note {
    if(self.active)sensorLine(UIDevice.currentDevice.proximityState?"5 0\n":"5 5\n");
}
- (void)resume {
    if(!self.running || self.active)return;
    self.active=YES;
    if(self.shareGPS)[self.location startUpdatingLocation];
    if(!self.shareMotion)return;
    NSOperationQueue *queue=NSOperationQueue.mainQueue;
    CMMotionManager *m=self.motion=[CMMotionManager new];
    m.accelerometerUpdateInterval=m.gyroUpdateInterval=m.magnetometerUpdateInterval=.2;
    __weak GuestAccess *weak=self;
    if(m.accelerometerAvailable)[m startAccelerometerUpdatesToQueue:queue withHandler:^(CMAccelerometerData *d,NSError *error){
        if(!weak.active || !d)return;
        CMAcceleration a=d.acceleration;
        publishVector(1,-9.80665*a.x,-9.80665*a.y,-9.80665*a.z);
    }];
    if(m.gyroAvailable)[m startGyroUpdatesToQueue:queue withHandler:^(CMGyroData *d,NSError *error){
        if(!weak.active || !d)return;
        CMRotationRate r=d.rotationRate;publishVector(2,r.x,r.y,r.z);
    }];
    if(m.magnetometerAvailable)[m startMagnetometerUpdatesToQueue:queue withHandler:^(CMMagnetometerData *d,NSError *error){
        if(!weak.active || !d)return;
        CMMagneticField b=d.magneticField;publishVector(3,b.x,b.y,b.z);
    }];
    if([CMAltimeter isRelativeAltitudeAvailable]){
        self.barometer=[CMAltimeter new];
        [self.barometer startRelativeAltitudeUpdatesToQueue:queue withHandler:^(CMAltitudeData *d,NSError *error){
            if(!weak.active || !d)return;
            char line[40];snprintf(line,sizeof line,"4 %.3f\n",10*d.pressure.doubleValue);sensorLine(line);
        }];
    }
    UIDevice *phone=UIDevice.currentDevice;
    self.ownsProximity=!phone.proximityMonitoringEnabled;
    phone.proximityMonitoringEnabled=YES;
    if(phone.proximityMonitoringEnabled){
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(proximity:) name:UIDeviceProximityStateDidChangeNotification object:phone];
        [self proximity:nil];
    }
}
- (void)pause {
    if(!self.active)return;
    self.active=NO;
    [self.location stopUpdatingLocation];
    if(self.shareGPS)sensorLine("0 \n");
    [self.motion stopAccelerometerUpdates];
    [self.motion stopGyroUpdates];
    [self.motion stopMagnetometerUpdates];
    [self.barometer stopRelativeAltitudeUpdates];
    [NSNotificationCenter.defaultCenter removeObserver:self];
    if(self.ownsProximity)UIDevice.currentDevice.proximityMonitoringEnabled=NO;
}
@end
void startSensors(void){
    dispatch_async(dispatch_get_main_queue(),^{
        accessController.running=YES;
        if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive)[accessController resume];
    });
}
void stopSensors(void){
    dispatch_sync(dispatch_get_main_queue(),^{
        [accessController pause];
        accessController.running=NO;
    });
}
#endif
