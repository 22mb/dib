#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

# Command Line Tools ship the testing macros, but SwiftPM looks for them only in Xcode.
plugins="$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
if [ -d "$plugins" ]; then
    set -- -Xswiftc -plugin-path -Xswiftc "$plugins" "$@"
fi
swift test "$@"
