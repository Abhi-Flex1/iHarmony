#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -eu
cd "$(dirname "$0")/.."
(cd .deps/Kernarium && cmake --preset macos-unit -B ../build -DUML_BUILD_UNIT_TESTS=OFF -DUML_BUILD_TOOLING_TESTS=OFF -DUML_BUILD_KERNEL_RUNNER=ON -DUML_KERNEL_PRODUCT=android-17)
cmake --build .deps/build -j5 --target uml_emulator
bash scripts/host.sh
clang -O3 -Wall -Wextra -Werror -Wno-unused-function tests/display.c -o .deps/display-test
.deps/display-test
clang -Wall -Wextra -Werror tests/storage.c -lz -o .deps/storage-test
.deps/storage-test
clang tests/unpack.c -lz -o .deps/unpack
python3 tests/check.py
