# SPDX-License-Identifier: GPL-2.0-or-later
import plistlib,pathlib
app=pathlib.Path("build/Payload/iHarmony.app")
def info(name,identifier,kind,**extra):
    return dict(CFBundleName=name,CFBundleExecutable=name,CFBundleIdentifier=identifier,CFBundleInfoDictionaryVersion="6.0",CFBundlePackageType=kind,CFBundleShortVersionString="0.1.0",CFBundleVersion="1",MinimumOSVersion="26.0",CFBundleSupportedPlatforms=["iPhoneOS"],**extra)
(app/'Info.plist').write_bytes(plistlib.dumps(info('iHarmony','dev.abhiflex1.iharmony','APPL',CFBundleDisplayName='iHarmony',UIDeviceFamily=[1],LSRequiresIPhoneOS=True,UILaunchScreen={},UIRequiredDeviceCapabilities=['arm64'],UISupportedInterfaceOrientations=['UIInterfaceOrientationPortrait'],CFBundleIcons=dict(CFBundlePrimaryIcon=dict(CFBundleIconFiles=['Icon60'])))))
if not (app/'Frameworks/UmlArm64Aot.framework').exists(): raise SystemExit(0)
(app/'Frameworks/UmlArm64Aot.framework/Info.plist').write_bytes(plistlib.dumps(info('UmlArm64Aot','dev.abhiflex1.empty-aot','FMWK')))
