#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
export HOMEBREW_NO_AUTO_UPDATE=1

if ! command -v xcodegen >/dev/null 2>&1; then
    brew install xcodegen
fi
xcodegen generate

if [ -f Podfile ]; then
    if ! command -v pod >/dev/null 2>&1; then
        brew install cocoapods
    fi
    pod install
fi
