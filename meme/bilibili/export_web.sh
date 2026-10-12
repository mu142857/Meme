#!/bin/bash
# 导出 B 站 Toy 网页版并打 zip（照《不散》的 bilibili/export_web.sh）。
#
#   bash bilibili/export_web.sh   -> ../导出/B站版/meme_bilibili_web/ 和 meme_bilibili_web.zip（上传 Toy 用这个 zip）
#
# 用 bilibili/ 里的精简引擎（只有 2D、无线程、没有 RegEx，从《不散》拷来的，配置见 custom.py）和 shell.html。
# 再把引擎和资源包压成 *.gz.bin：Toy 的 CDN 不压缩 .wasm/.pck，shell.html 在浏览器里边下边解压；
# 原文件留着给不支持解压的旧浏览器兜底。每次上传前先把 bilibili/VERSION 加一。
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
OUT="../导出/B站版/meme_bilibili_web"
ZIP="../导出/B站版/meme_bilibili_web.zip"
rm -rf "${OUT:?}"
mkdir -p "$OUT"
# 照片一类的图（梗图、写真）改成有损 WebP 导入：先导入一遍（新加的图生成 .import），改设置，再导入一遍
"$GODOT" --headless --import >/dev/null 2>&1 || true
python3 bilibili/压缩梗图.py
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --export-release "Bilibili" "$OUT/index.html"
# 加载界面、开始菜单、设置菜单里显示的版本号：VERSION 加北京时间，一眼看出线上是不是新版
VERSION="v$(tr -d '[:space:]' < bilibili/VERSION) · $(TZ=Asia/Shanghai date '+%m.%d %H:%M')"
sed -i '' "s/__MEME_VERSION__/$VERSION/" "$OUT/index.html"
gzip -9 -c "$OUT/index.wasm" > "$OUT/index.wasm.gz.bin"
gzip -9 -c "$OUT/index.pck" > "$OUT/index.pck.gz.bin"
rm -f "$ZIP"
(cd "$OUT" && zip -q -r "../$(basename "$ZIP")" . -x '.DS_Store')
ls -la "$OUT" "$ZIP"
