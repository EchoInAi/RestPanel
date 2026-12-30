#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/swift-local.sh build
export CLANG_MODULE_CACHE_PATH="$PWD/.build/module-cache"
# Do not assume SwiftPM's output layout, which differs between Xcode versions.
mkdir -p .build/shortcut-checks
swiftc -emit-module -emit-library -module-name RestCore Sources/RestCore/*.swift \
  -emit-module-path .build/shortcut-checks/RestCore.swiftmodule -o .build/shortcut-checks/libRestCore.dylib
swiftc -parse-as-library -I .build/shortcut-checks -L .build/shortcut-checks -lRestCore \
  -Xlinker -rpath -Xlinker @executable_path Sources/RestPanel/Localization.swift Sources/RestPanel/ShortcutRecorder.swift \
  Tests/ShortcutRecorderChecks.swift -o .build/shortcut-checks/ShortcutRecorderChecks
.build/shortcut-checks/ShortcutRecorderChecks
