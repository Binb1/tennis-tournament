#!/bin/sh
# Xcode Cloud: the crowd of the stadiums is a Metal shader, and its compiler does not always come with Xcode.
set -e
if ! xcrun metal --version; then
    xcodebuild -downloadComponent MetalToolchain
fi
