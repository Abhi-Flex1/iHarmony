#!/bin/bash
set -eu
cd "$(dirname "$0")/../.deps"
k=Kernarium
clang -c ../src/host.c -I$k/darwin/api/include -o host.o
lib=$(find build -name libuml_emulator.a |head -1)
kernel=$(echo $k/.build/kernel/artifacts/*/kernel/vmlinux)
clang++ host.o -Wl,-export_dynamic,-force_load,"$lib",-sectcreate,__TEXT,__uml_elf,"$kernel",-sectalign,__TEXT,__uml_elf,0x4000 -framework Foundation -framework CoreMedia -framework AVFoundation -framework CoreVideo -framework VideoToolbox -framework CoreGraphics -framework IOSurface -framework Accelerate -framework Metal -framework IOKit -framework Security -lcompression -o host
