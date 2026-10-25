#!/bin/bash
# 导出 B 站 Toy 网页版并打 zip（照《不散》的 bilibili/export_web.sh）。
#
#   bash bilibili/export_web.sh   -> ../导出/B站版/meme_bilibili_web/ 和 meme_bilibili_web.zip（上传 Toy 用这个 zip）
#   目录里：index.*（主包）、music.pck（背景音乐）、hd.pck（清晰模式的高清梗图），都要一起传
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
# 分包（Shared/packs.gd、bilibili/分包.py）：主包不带背景音乐、梗图最长边 512（同学立绘按流畅模式画面上的大小，约 416，见 压缩梗图.py）；音乐包、高清梗图包另外放在旁边，
# 游戏里按需下载（音乐进游戏后在后台下，高清图选了「清晰」才下）。
python3 bilibili/分包.py presets
# 照片一类的图（梗图、写真）改成有损 WebP 导入：先导入一遍（新加的图生成 .import），改设置，再导入一遍
"$GODOT" --headless --import >/dev/null 2>&1 || true
python3 bilibili/压缩梗图.py 512
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless -s bilibili/打包.gd -- music "$(cd "$OUT" && pwd)/music.pck"
# 高清梗图包：拷一份工程（连 .godot 的导入缓存），按 1024 重新导入梗图，导出同样路径的图
HD_DIR="$(mktemp -d)/meme"
rsync -a --exclude '.git' ./ "$HD_DIR/"
python3 "$HD_DIR/bilibili/压缩梗图.py" 1024
"$GODOT" --headless --path "$HD_DIR" --import >/dev/null 2>&1 || true
HD_OUT="$(cd "$OUT" && pwd)/hd.pck"
"$GODOT" --headless --path "$HD_DIR" -s bilibili/打包.gd -- hd "$HD_OUT"
rm -rf "$(dirname "$HD_DIR")"
python3 bilibili/分包.py manifest "$OUT"          # 两个包的大小、md5 → Data/packs.json（主包带上它）
"$GODOT" --headless --export-release "Bilibili" "$OUT/index.html"
# 引擎模板必须是关掉 wasm 异常处理和 SIMD 的那份（Toy 手册附录 Q），不然老安卓手机到 100% 报 unexpected section <Tag>。
# 校园伪人 2026-10-23 前一直在用旧模板，查出来才换：这里每次导出都查一遍，旧的就不让导出。
python3 - "$OUT/index.wasm" <<'PY'
import sys
b = open(sys.argv[1], 'rb').read()
i, ids = 8, set()
while i < len(b):
    sid = b[i]; i += 1
    n = s = 0
    while True:
        x = b[i]; i += 1; n |= (x & 0x7f) << s; s += 7
        if x < 0x80:
            break
    ids.add(sid); i += n
if 13 in ids:
    sys.exit("index.wasm 里有 wasm 异常处理段（tag）：引擎模板是旧的，老安卓手机打不开。换成 meme/meme/bilibili/web_nothreads_release_slim.zip")
print("index.wasm：没有异常处理段，老手机能打开")
PY
# Godot 下载器的漏洞（寻找伪人 2026-10-15，玩家卡在 0%）：边下边统计进度的那段读数据出错时把错误吞了，流既不结束也不报错，
# 网络半路断一下就永远卡住，也不会重试。给它补上「出错就把错误传出去」，Godot 才会重下（最多 4 遍）。
python3 - "$OUT/index.js" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = """onloadprogress(reader, controller).then(function () {
					controller.close();
				});"""
new = """onloadprogress(reader, controller).then(function () {
					controller.close();
				}, function (err) {
					controller.error(err);
				});"""
if old not in s:
    sys.exit("index.js 里找不到下载器那段代码（Godot 版本变了？），补丁没打上")
open(p, "w").write(s.replace(old, new))
print("index.js：下载器出错重试的补丁已打上")
PY
# 启动时读存档（IndexedDB → 内存）没有超时（iPhone 卡死，2026-10-24）：Godot 等 FS.syncfs(true) 回话才往下走，
# iOS 的 App 内网页里 IndexedDB 偶尔一直不回话（猜：卡死的旧页面还活在 App 里占着它），引擎就永远停在「正在启动」。
# 8 秒没回话就当这次没有存档、照常进游戏（window.memeIdbStuck = true，游戏里提示这次的进度存不下来）。
python3 - "$OUT/index.js" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = "return new Promise(function(resolve,reject){FS.syncfs(true,function(err){"
new = ("return new Promise(function(resolve,reject){var memeDone=false;var memeT=setTimeout(function(){if(memeDone)return;memeDone=true;"
       "GodotFS._mount_points=[];GodotFS._idbfs=false;GodotRuntime.print('IndexedDB 8 秒没回话：这次不读存档');"
       "try{window.memeIdbStuck=true}catch(e){}resolve(new Error('IndexedDB timeout'))},8000);"
       "FS.syncfs(true,function(err){if(memeDone)return;memeDone=true;clearTimeout(memeT);")
if s.count(old) != 1:
    sys.exit("index.js 里找不到读存档那段代码（Godot 版本变了？），超时补丁没打上")
open(p, "w").write(s.replace(old, new))
print("index.js：读存档 8 秒超时的补丁已打上")
PY
# 主包交给引擎时（copy_to_fs）别再复制一份（1.7，2026-10-25：有玩家启动时内存不够，报 Parameter "mem" is null）：
# FS.writeFile 默认把 15MB 的主包 slice 一份放进虚拟文件系统，原来那份要等浏览器回收，紧接着引擎启动、wasm 堆要长，两份正好同时在。
# 传 canOwn: true，文件系统直接接手这块内存（Godot 随后就把自己那份引用清空了）。
python3 - "$OUT/index.js" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = "FS.writeFile(path,new Uint8Array(buffer))}"
new = "FS.writeFile(path,new Uint8Array(buffer),{canOwn:true})}"
if s.count(old) != 1:
    sys.exit("index.js 里找不到 copy_to_fs 的 FS.writeFile（Godot 版本变了？），补丁没打上")
open(p, "w").write(s.replace(old, new))
print("index.js：主包交给引擎时不再复制一份")
PY
# 工程里的梗图导入设置改回 1024：编辑器里、桌面上看的还是清楚的（512 只给网页主包用）
python3 bilibili/压缩梗图.py 1024
"$GODOT" --headless --import >/dev/null 2>&1 || true
# 加载界面、开始菜单、设置菜单里显示的版本号：VERSION 加北京时间，一眼看出线上是不是新版
VERSION="v$(tr -d '[:space:]' < bilibili/VERSION) · $(TZ=Asia/Shanghai date '+%m.%d %H:%M')"
sed -i '' "s/__MEME_VERSION__/$VERSION/" "$OUT/index.html"
# 加载界面的底图（游戏第一页的截图）和只留用到的字的像素字体，嵌进 index.html
python3 bilibili/加载界面.py "$OUT"
gzip -9 -c "$OUT/index.wasm" > "$OUT/index.wasm.gz.bin"
gzip -9 -c "$OUT/index.pck" > "$OUT/index.pck.gz.bin"
rm -f "$ZIP"
(cd "$OUT" && zip -q -r "../$(basename "$ZIP")" . -x '.DS_Store')
ls -la "$OUT" "$ZIP"
