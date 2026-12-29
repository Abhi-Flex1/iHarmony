#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/camera.py
root=$PWD
net="$root/.deps/Kernarium-OH/.build/mac-net/lib/pkgconfig"
test -f "$net/slirp.pc" || bash scripts/network.sh macos
export PKG_CONFIG_PATH="$net:${PKG_CONFIG_PATH:-}"
prefix=.deps/Kernarium-OH/.build/dependencies/apple-gpu-vulkan-experiment/macos-arm64
test -d "$prefix/Frameworks" || IH_PLATFORM=macos bash scripts/gpu.sh
# Add the profiling target after the runtime targets in our private copy.
if ! grep -q '^if(IH_PROFILE)' .deps/Kernarium-OH/CMakeLists.txt; then
    cat >> .deps/Kernarium-OH/CMakeLists.txt <<'CMAKE'

if(IH_PROFILE)
    include("${IH_ROOT}/scripts/profile.cmake")
endif()
CMAKE
fi
(cd .deps/Kernarium-OH && cmake --preset macos-unit -B ../mac-oh \
    -DUML_BUILD_UNIT_TESTS=OFF -DUML_BUILD_TOOLING_TESTS=OFF \
    -DUML_BUILD_KERNEL_RUNNER=ON -DUML_KERNEL_PRODUCT=android-17 \
    -DUML_AOT_ARTIFACT="$root/.deps/oh-artifact" -DIH_ROOT="$root" \
    -DIH_PROFILE=ON -DIH_CAM_TEST="${IH_CAM_TEST:-OFF}" -DCMAKE_PROJECT_INCLUDE=)
cmake --build .deps/mac-oh --target probe -j6
export DYLD_FRAMEWORK_PATH="$root/.deps/mac-oh/lib:$root/$prefix/Frameworks"
export UML_GPU_FRAME_STATS=1
python3 - <<'PY'
import subprocess,tempfile,pathlib,zipfile,shutil
for shot in ('settings','scroll','recents','home','camera'):
    pathlib.Path('.deps',shot+'.png').unlink(missing_ok=True)
with tempfile.TemporaryDirectory(dir='.deps') as scratch:
    subprocess.run(['cp','-cR','.deps/guest',scratch+'/disks'],check=True)
    with zipfile.ZipFile('.deps/oniro.zip') as archive:
        for name in ('userdata.img','updater.img'):
            disk=pathlib.Path(scratch,'disks',name)
            if not disk.exists():
                with archive.open('images/'+name) as src,disk.open('wb') as dst:
                    shutil.copyfileobj(src,dst,1024*1024)
    with open('.deps/profile-serial.log','wb') as log:
        proc=subprocess.Popen(['.deps/mac-oh/probe',scratch+'/disks'],stdin=subprocess.PIPE,stdout=log)
        try:
            if proc.wait(timeout=180):raise SystemExit('Probe failed')
        finally:
            if proc.poll() is None:proc.kill()
            proc.wait()
PY
