#!/bin/bash

# パイプで受け取った文字列を base64 にして OSC 52 でクリップボードにコピーする。
# $(cat) で受け取ると末尾の改行が消えるので、選択したとおりのバイト列を base64 に渡す
b64content="$(base64 -w 0)"
if [ -z "${b64content}" ]; then
    exit
fi
printf "\e]52;c;%s\a" "${b64content}"
