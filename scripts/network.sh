#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
cd "$(dirname "$0")/../.deps/Kernarium-OH"
export GIT_COMMITTER_NAME="iHarmony build" GIT_COMMITTER_EMAIL=build@iharmony.invalid
sh dependencies/prepare.sh --product ios-network
if [[ ${1:-ios} == macos ]]; then
    meson setup --prefix="$PWD/.build/mac-net" --default-library=static .build/mac-slirp external/sources/libslirp
    meson install -C .build/mac-slirp
else
    sh dependencies/build-ios-network.sh --platform ios
fi
