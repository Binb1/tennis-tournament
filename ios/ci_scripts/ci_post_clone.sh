#!/bin/sh
# Xcode Cloud: the crowd of the stadiums is a Metal shader, and its compiler does not come with Xcode.
set -e
xcodebuild -downloadComponent MetalToolchain
