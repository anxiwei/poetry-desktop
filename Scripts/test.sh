#!/bin/bash
set -euo pipefail
TASK_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$TASK_ROOT"
python3 -B -m unittest discover -s Tests -p 'test_*.py'
mkdir -p work/ModuleCache
xcrun swiftc -swift-version 5 -module-cache-path work/ModuleCache Sources/Models.swift Sources/PoemAtmosphere.swift Sources/PoemStore.swift Tests/main.swift -o work/PoetryTests
work/PoetryTests Resources/poems.json
