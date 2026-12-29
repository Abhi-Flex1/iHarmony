// SPDX-License-Identifier: GPL-2.0-or-later
#include "device/audio/in_process_service.hpp"
#include "device/camera/in_process_service.hpp"
#include <cstdio>
#include <atomic>
#include <memory>

using Port=std::unique_ptr<uml::gpu::InProcessVhostUserService>;
static Port sound, camera;
static unsigned enabled;
extern "C" void configureDevices(unsigned mask){enabled=mask;}
extern "C" int startDevice(unsigned id){
    try {
        if(id==25){
            uml::audio::ServiceOptions options;
            if(enabled&1){
                options.microphone=std::make_shared<uml::audio::MicrophoneSwitch>(uml::platform::makeAppleMicrophoneAuthorization());
                options.microphone->restore();
            }
            sound=uml::audio::makeInProcessService(options);
            return sound->takeConnectionDescriptor().release();
        }
        if(id==uml::camera::cameraDeviceId && (enabled&2)){
            camera=uml::camera::makeInProcessCameraService(uml::platform::makeAppleCamera(),{});
            return camera->takeConnectionDescriptor().release();
        }
    }catch(const std::exception &error){
        std::fprintf(stderr,"iHarmony device %u failed: %s\n",id,error.what());
    }
    return -1;
}
extern "C" void stopDevices(){
    camera.reset();sound.reset();
}

#include "Resources.h"
#include "platform/apple/os_memory_limit.hpp"
#include "platform/apple/os_address_space.hpp"
#include "runtime/guest_memory_budget.hpp"
namespace ram = uml::runtime::guest_memory;

RAMRange machineRAM(uint64_t physical,unsigned cores){
    auto run=uml::platform::os_limited_free_address_run(ram::native_window_floor_bytes);
    auto ceiling=ram::process_guest_memory_ceiling_mib(false,physical,run.value_or(0));
    auto limit=uml::platform::os_memory_limit_bytes();
    if(!limit || (run && !*run))return {1536,1536};
    auto maximum=ram::conservative_guest_memory_mib(limit,cores,ram::launch_memory_set,ceiling);
    auto recommended=ram::default_guest_memory(limit,cores,ram::launch_memory_set,ceiling).mib;
    return {std::min(recommended,maximum),maximum};
}
extern "C" void setGraphicsBudget(uint64_t);
void planGraphics(unsigned memory,unsigned cores){
    auto limit=uml::platform::os_memory_limit_bytes();
    auto budget=ram::gpu_budget(limit,memory,cores);
    setGraphicsBudget(limit?budget.bytes:384ULL<<20);
}
