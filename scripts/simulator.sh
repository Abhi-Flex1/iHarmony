#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/apple.sh simulator
if [[ -n ${UDID:-} ]]; then
    xcrun simctl install "$UDID" build/Simulator/iHarmony.app
    xcrun simctl launch "$UDID" dev.abhiflex1.iharmony
fi
