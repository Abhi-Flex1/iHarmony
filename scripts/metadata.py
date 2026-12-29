# SPDX-License-Identifier: GPL-2.0-or-later
import plistlib,pathlib,sys
app=pathlib.Path(sys.argv[1])
sim="Simulator" in app.parts
scenes=dict(UIApplicationSupportsMultipleScenes=False,UISceneConfigurations=dict(UIWindowSceneSessionRoleApplication=[dict(UISceneConfigurationName="Guest",UISceneDelegateClassName="GuestScene")]))
def info(name,identifier,kind,**extra):
    return dict(CFBundleName=name,CFBundleExecutable=name,CFBundleIdentifier=identifier,CFBundleInfoDictionaryVersion="6.0",CFBundlePackageType=kind,CFBundleShortVersionString="0.1",CFBundleVersion="10",MinimumOSVersion="26.0",CFBundleSupportedPlatforms=["iPhoneSimulator" if sim else "iPhoneOS"],**extra)
(app/'Info.plist').write_bytes(plistlib.dumps(info('iHarmony','dev.abhiflex1.iharmony','APPL',CFBundleDisplayName='iHarmony',
    CADisableMinimumFrameDurationOnPhone=True,
    NSMotionUsageDescription="Share motion, compass and pressure readings with OpenHarmony for this session.",NSCameraUsageDescription='Share the cameras and flashlight with OpenHarmony during this session.',
    NSMicrophoneUsageDescription='Share microphone audio with OpenHarmony apps during this session.',
    NSLocationWhenInUseUsageDescription='Share your location with OpenHarmony during this foreground session.',
    CFBundleURLTypes=[dict(CFBundleURLName='dev.abhiflex1.iharmony',CFBundleURLSchemes=['iharmony'])],
    UIDeviceFamily=[1],LSRequiresIPhoneOS=True,UILaunchScreen={},UIApplicationSceneManifest=scenes,UIRequiredDeviceCapabilities=['arm64'],UISupportedInterfaceOrientations=['UIInterfaceOrientationPortrait'],CFBundleIcons=dict(CFBundlePrimaryIcon=dict(CFBundleIconFiles=['Icon60'])))))
