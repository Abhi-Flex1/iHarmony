#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
xcodegen generate --spec tests/project.yml --project build
xcodebuild test -project build/GuestTests.xcodeproj -scheme GuestTests -derivedDataPath build/DerivedData -destination "platform=iOS Simulator,id=$UDID" -parallel-testing-enabled NO -only-testing:"GuestTests/GuestTests/$1"
