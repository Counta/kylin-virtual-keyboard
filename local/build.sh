#!/bin/bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")/.."
mkdir -p build
stage=$(mktemp -d "$PWD/build/source.XXXXXXXX")
# Build from the current working files. lrelease modifies tracked .qm files.
git ls-files -z --cached --others --exclude-standard --deduplicate |
  tar --null -T - -cf - | tar -xf - -C "$stage"
lrelease6 "$stage"/translations/*.ts
cmake -S "$stage" -B "$stage/out" -DCMAKE_BUILD_TYPE=None -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_CXX_FLAGS=-O1
cmake --build "$stage/out" -j "${JOBS:-2}"
sh "$stage/local/workarea/build.sh" "$stage/out/kylin-workarea"
install -m755 "$stage/out/src/kylin-virtual-keyboard" "$stage/out/kylin-workarea" build/
