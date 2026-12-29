// SPDX-License-Identifier: GPL-2.0-or-later
#include "device/gpu/in_process_service.hpp"
#include "device/battery/in_process_service.hpp"
#include <atomic>
#include <cstdio>

using Service = uml::gpu::InProcessGpuService;
static std::shared_ptr<Service> live;

static uint64_t graphicsBudget=384ULL<<20;
extern "C" void setGraphicsBudget(uint64_t bytes){graphicsBudget=bytes;}
static unsigned displayRate=60;
extern "C" void setDisplayRate(unsigned maximum){displayRate=maximum>=120?120:60;}
extern "C" int startGPU(void *view, unsigned width, unsigned height) {
    try {
        uml::gpu::InProcessGpuOptions config;
#if IH_PROFILE
        config.displayMode = uml::gpu::DisplayMode::offscreen;
        config.offscreen.drawableWidth=width;
        config.offscreen.drawableHeight=height;
#else
        config.displayMode = uml::gpu::DisplayMode::native;
        config.refreshRate=displayRate; // The service clamps to the screen and iOS power policy.
#endif
        config.nativeView = view;
        config.autoResizeGuest = false;
        config.width = width;
        config.height = height;
        config.dotsPerInch = 320;
        config.pointerMode = uml::input::vnc::PointerMode::touchscreen;
        config.deviceMemoryLimit = graphicsBudget;
        config.sharedMemoryRegions = std::make_shared<uml::virtio::SharedMemoryRegions>();
        auto service = std::make_shared<Service>(std::move(config));
        auto endpoint = service->takeConnectionDescriptor();
        std::atomic_store(&live,service);
        return endpoint.release();
    } catch (const std::exception &error) {
        std::fprintf(stderr,"iHarmony GPU startup failed: %s\n",error.what());
        return -1;
    }
}
extern "C" unsigned gpuFrames(bool presented) {
    if (auto service = std::atomic_load(&live)) {
        if (auto stats = service->displayStatistics())
            return presented ? stats->presentedFrames : stats->offeredFrames;
    }
    return 0;
}
extern "C" void pauseGPU(bool pause) {
    if (auto service = std::atomic_load(&live)) {
        if (pause) (void)service->holdRequests(std::chrono::milliseconds(80));
        else service->releaseRequests();
    }
}
extern "C" void stopGPU() {
    if (auto service = std::atomic_exchange(&live,std::shared_ptr<Service>{})) service->stop();
}

// A scanout can exist for several seconds before the guest draws its UI.
// Probe only changed boot frames and stop all readbacks once graphics appear.
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>
static std::atomic_bool probing, visible;
extern "C" bool gpuReady() {
    if (visible.load()) return true;
    static unsigned checked;
    const auto offered = gpuFrames(false);
    if (offered == checked || probing.exchange(true)) return false;
    auto service = std::atomic_load(&live);
    if (!service) {
        probing.store(false);
        return false;
    }
    checked = offered;
    service->captureFrame(uml::gpu::CaptureGeometry::scanout, [](auto result) {
        if (!result.png.empty()) {
            auto data = CFDataCreateWithBytesNoCopy(nullptr, result.png.data(),
                result.png.size(), kCFAllocatorNull);
            auto source = data ? CGImageSourceCreateWithData(data, nullptr) : nullptr;
            auto image = source ? CGImageSourceCreateImageAtIndex(source, 0, nullptr) : nullptr;
            if (image) {
                unsigned char pixels[32*64]{};
                auto space = CGColorSpaceCreateDeviceGray();
                auto context = CGBitmapContextCreate(pixels,32,64,8,32,space,kCGImageAlphaNone);
                if (context) {
                    CGContextDrawImage(context, CGRectMake(0,0,32,64), image);
                    for (auto value : pixels) {
                        if (value > 16) {visible.store(true);break;}
                    }
                    CGContextRelease(context);
                }
                CGColorSpaceRelease(space);
                CGImageRelease(image);
            }
            if (source) CFRelease(source);
            if (data) CFRelease(data);
        }
        probing.store(false);
    });
    return false;
}

#if IH_PROFILE
extern "C" void saveFrame(const char *path) {
    if(auto service=std::atomic_load(&live))
        service->captureFrame(uml::gpu::CaptureGeometry::scanout,[path](auto pic){
            if(pic.png.empty())return;
            if(auto f=fopen(path,"wb")){
                fwrite(pic.png.data(),1,pic.png.size(),f);
                fclose(f);
            }
        });
}
#endif

static std::unique_ptr<uml::gpu::InProcessVhostUserService> battery;
extern "C" int startBattery() {
    try {
        battery=uml::battery::makeInProcessService();
        return battery->takeConnectionDescriptor().release();
    } catch (const std::exception &error) {
        std::fprintf(stderr,"iHarmony battery unavailable: %s\n",error.what());
        return -1;
    }
}
extern "C" void stopBattery() {
    battery.reset();
}
