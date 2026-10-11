#!/bin/zsh
# 把 梗图_截图/ 里所有图片抠掉背景，存到 梗图_抠好/（同名 .png，原分辨率，背景透明）。
# 已经抠过的会跳过；想重抠就先删掉 梗图_抠好/ 里那张。用的是 macOS 自带的「抠出主体」。
cd "${0:A:h}"
tool="../美术/_工具/抠图.swift"
setopt null_glob
for f in 梗图_截图/*.(png|jpg|jpeg|webp|heic|PNG|JPG|JPEG); do
  out="梗图_抠好/${${f:t}:r}.png"
  [[ -e "$out" ]] && continue
  swift "$tool" "$f" "$out"
done
