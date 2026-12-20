#!/bin/bash

# hook はセッションの最初のペインが起動した後に実行されるので、リンクのパスはペインを起動するときに渡す。
# $TMUX の中身は形式が文書化されていないので、セッションは tmux に尋ねる。
IFS=$'\t' read -r socket_path session_id < <(tmux display-message -p -t "${TMUX_PANE}" '#{socket_path}	#{session_id}')

if [ -n "${socket_path}" ] && [ -n "${session_id}" ]; then
    # 前のサーバーのリンクが残っていると、hook が張り直すまでシェルが古い行き先を使ってしまうので、先に張り直す
    "${BASH_SOURCE[0]%/*}/../hooks/follow-client-ssh-agent.sh" "${socket_path}" "${session_id}"
    SSH_AUTH_SOCK="$("${BASH_SOURCE[0]%/*}/../lib/ssh-agent-link-path.sh" "${socket_path}" "${session_id}")"
    export SSH_AUTH_SOCK
fi

# default-command が空のときの tmux と同じく、ログインシェルにする
exec -l "${SHELL}"
