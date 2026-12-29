# SPDX-License-Identifier: GPL-2.0-or-later
enable_language(OBJC)
function(ih_device)
    add_executable(ih_device "${IH_ROOT}/src/main.m" "${IH_ROOT}/src/GPU.cpp" "${IH_ROOT}/src/Devices.cpp")
    target_include_directories(ih_device PRIVATE "${PROJECT_SOURCE_DIR}/darwin"
        "${PROJECT_SOURCE_DIR}/darwin/api/include" "${PROJECT_SOURCE_DIR}/darwin/device/vhost_user")
    target_compile_options(ih_device PRIVATE "$<$<COMPILE_LANGUAGE:OBJC>:-fobjc-arc>"
        "-include" "${IH_ROOT}/.deps/oniro.h")
    target_compile_definitions(ih_device PRIVATE IH_GPU=1 IH_NETWORK=1)
    target_link_libraries(ih_device PRIVATE UML::NetworkProvider UML::AudioDevice UML::CameraDevice UML::AppleCamera "-framework CoreHaptics" "-framework MediaPlayer" "-framework CoreMotion" "-framework CoreLocation" uml_gpu_service UML::BatteryDevice UML::HostBattery uml_arm64_aot_framework
        "-framework UIKit" "-framework Foundation" "-framework CoreMedia"
        "-framework AVFoundation" "-framework CoreVideo" "-framework VideoToolbox"
        "-framework CoreGraphics" "-framework IOSurface" "-framework Accelerate"
        "-framework Metal" "-framework MetalKit" "-framework Security" "-framework QuartzCore"
        z compression)
    add_dependencies(ih_device uml_emulator)
    set_property(TARGET ih_device APPEND PROPERTY LINK_DEPENDS "${IH_KERNEL}" "$<TARGET_FILE:uml_emulator>")
    set_target_properties(ih_device PROPERTIES MACOSX_BUNDLE FALSE BUILD_WITH_INSTALL_RPATH YES
        INSTALL_RPATH "@executable_path/Frameworks")
    target_link_options(ih_device PRIVATE "-Wl,-export_dynamic,-force_load,$<TARGET_FILE:uml_emulator>"
        "-Wl,-sectcreate,__TEXT,__uml_elf,${IH_KERNEL},-sectalign,__TEXT,__uml_elf,0x4000")
endfunction()
cmake_language(DEFER CALL ih_device)
