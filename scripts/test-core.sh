#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/module-cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache"
# Runs the same assertions as XCTest without requiring a full Xcode installation.
swiftc -D STANDALONE_TEST -parse-as-library Sources/RestCore/*.swift \
  Tests/RestCoreTests/TimerEngineTests.swift -o .build/RestCoreTests
.build/RestCoreTests
