#!/bin/zsh
# 把 原视频/ 里的视频拆出声音，存到 bgm/（同名 .mp3，Godot 直接能用，音量统一过）。
#   ./分离bgm.sh                      全部转（已经有的跳过）
#   ./分离bgm.sh 原视频/xx.mp4 12 8    只要从第 12 秒开始的 8 秒（覆盖已有的）
cd "${0:A:h}"
conv() {  # 输入 输出 [开始秒 时长]
  local cut=()
  [[ -n "$3" ]] && cut=(-ss "$3")
  [[ -n "$4" ]] && cut+=(-t "$4")
  ffmpeg -hide_banner -loglevel error -y "${cut[@]}" -i "$1" -vn -af loudnorm=I=-16:TP=-1.5 \
    -ar 44100 -c:a libmp3lame -q:a 2 "$2" && echo "好了: $2（$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$2" | cut -d. -f1) 秒）"
}
if [[ -n "$1" ]]; then
  conv "$1" "bgm/${${1:t}:r}.mp3" "$2" "$3"; exit
fi
setopt null_glob
for f in 原视频/*.(mp4|flv|mkv|mov|webm|m4a|mp3|m4s|MP4); do
  out="bgm/${${f:t}:r}.mp3"
  [[ -e "$out" ]] || conv "$f" "$out"
done
