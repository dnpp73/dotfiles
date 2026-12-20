#!/bin/bash

# tmux のソケットのディレクトリは、tmux が本人だけが入れる権限で作るので、他のユーザーが同じ名前を先に作れない
socket_path="$1"
session_id="$2"

echo "${socket_path}.session-${session_id#\$}.ssh-auth-sock"
