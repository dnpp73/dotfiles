#!/bin/bash

socket_path="$1"
session_id="$2"
session_link_path="$("${BASH_SOURCE[0]%/*}/../lib/ssh-agent-link-path.sh" "${socket_path}" "${session_id}")"

# tmux 3.4 には hook からクライアントの環境を読む方法が無いので、update-environment がセッションにコピーした値を読む
client_ssh_auth_sock=''
session_environment="$(tmux -S "${socket_path}" show-environment -t "${session_id}" SSH_AUTH_SOCK 2>/dev/null)"
case "${session_environment}" in
    SSH_AUTH_SOCK=*)
        client_ssh_auth_sock="${session_environment#SSH_AUTH_SOCK=}"
        ;;
esac

# 1 回の接続で hook が 2 回実行され、2 回目には 1 回目に書いたリンクのパスが入っている
if [ "${client_ssh_auth_sock}" = "${session_link_path}" ]; then
    exit 0
fi

if [ -S "${client_ssh_auth_sock}" ]; then
    ln -sfn "${client_ssh_auth_sock}" "${session_link_path}"
    tmux -S "${socket_path}" set-environment -t "${session_id}" SSH_AUTH_SOCK "${session_link_path}"
else
    # 前の接続の agent を指したままにすると、別の接続から転送された agent を使ってしまう
    rm -f "${session_link_path}"
fi
