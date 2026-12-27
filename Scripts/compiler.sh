#!/bin/bash
# Shared setup for test.sh and build.sh. The compiler outputs are local to the checkout.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
out="${MESA_BUILD_DIR:-$PWD/.build/mesa}"
mkdir -p "$out/modules"
flags=(-swift-version 6 -module-cache-path "$out/modules" -O)
if [[ "$(uname -s)" == Darwin ]]; then
    flags+=(-target "$(uname -m)-apple-macos14.0")
fi
swiftc "${flags[@]}" -parse-as-library -emit-module -emit-library -static \
    -module-name MesaLayout Sources/MesaLayout/*.swift \
    -emit-module-path "$out/MesaLayout.swiftmodule" -o "$out/libMesaLayout.a"
linked=("${flags[@]}" -I "$out" -L "$out" -lMesaLayout)
swiftc "${linked[@]}" Sources/MesaPlanner/*.swift -o "$out/mesa-plan"
