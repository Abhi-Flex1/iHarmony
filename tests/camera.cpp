// SPDX-License-Identifier: GPL-2.0-or-later
#include "device/camera/in_process_service.hpp"
#include "device/camera/camera_source.hpp"
#include <memory>
extern "C" int testCamera(){
 static auto camera=uml::camera::makeInProcessCameraService(uml::camera::makeSyntheticCameraSource(uml::camera::SyntheticProfile::phone),{});
 return camera->takeConnectionDescriptor().release();
}
