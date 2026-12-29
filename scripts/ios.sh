#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/apple.sh device
(cd build/Device && zip -q -0 -r -X iHarmony.tmp.zip Payload && mv iHarmony.tmp.zip ../iHarmony-0.1.ipa)
unzip -tq build/iHarmony-0.1.ipa
shasum -a256 build/iHarmony-0.1.ipa >build/iHarmony-0.1.ipa.sha256
