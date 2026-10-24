#!/bin/bash
# 测试 Toy：导出 Godot 空工程（用校园伪人的精简引擎模板），只留 gz 版引擎，和 index.html 一起打成 probe_toy.zip。
#   bash 打包.sh  -> 测试Toy/probe_toy.zip（上传 Toy 用这个）
set -euo pipefail
cd "$(dirname "$0")"
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
rm -rf build/godot build/web && mkdir -p build/godot build/web/godot
"$GODOT" --headless --path godot --import >/dev/null 2>&1 || true
"$GODOT" --headless --path godot --export-release Web ../build/godot/index.html >/dev/null 2>&1
W=build/web
cp build/godot/index.js build/godot/index.pck build/godot/index.audio.worklet.js build/godot/index.audio.position.worklet.js "$W/godot/"
gzip -9 -c build/godot/index.wasm > "$W/godot/index.wasm.gz.bin"
SIZES="{\"godot/index.wasm\":$(stat -f%z build/godot/index.wasm),\"godot/index.pck\":$(stat -f%z build/godot/index.pck)}"
sed "s#__FILE_SIZES__#$SIZES#" index.html > "$W/index.html"
rm -f probe_toy.zip
(cd "$W" && zip -q -r ../../probe_toy.zip . -x '.DS_Store')
ls -la "$W" "$W/godot" probe_toy.zip
