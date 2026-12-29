#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
cd "$(dirname "$0")/../.deps/Kernarium-OH"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export GIT_COMMITTER_NAME="iHarmony build" GIT_COMMITTER_EMAIL=build@iharmony.invalid
sh dependencies/prepare.sh --product apple-gpu-vulkan-experiment
# Keep the selected Xcode for Metal compilation in Meson's clean environment.
sed 's/env -i /env -i DEVELOPER_DIR="$DEVELOPER_DIR" /g' dependencies/build-apple-gpu.sh > dependencies/build-ih-gpu.sh
sh dependencies/build-ih-gpu.sh --platform "${IH_PLATFORM:-ios}" --jobs 8
