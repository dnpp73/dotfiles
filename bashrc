# If not running interactively, don't do anything
[ -z "${PS1}" ] && return

# constants
C_DIR=$(
    cd "$(dirname "${BASH_SOURCE:-$0}")" || exit 1
    pwd
)
ORG_DIR="${C_DIR}"
[ -L "${BASH_SOURCE:-$0}" ] && ORG_DIR=$(
    cd "$(dirname "$(readlink "${BASH_SOURCE:-$0}")")" || exit 1
    pwd
)
# COLOR_GREEN_BOLD='\033[1;32m'
# COLOR_RED_BOLD='\033[1;31m'
# COLOR_OFF='\033[0m'

function safe_source() {
    if [ -s "$1" ]; then
        if [ "$2" != "" ]; then
            echo -n "$2 "
        fi
        source "$1"
    fi
}

# loading start line
echo -n '...loading '

# common
safe_source "${ORG_DIR}/common_shrc" 'shrc'

# direnv
if command -v direnv >/dev/null 2>&1; then
    echo -n 'direnv '
    eval "$(direnv hook bash)"
fi

safe_source "${ORG_DIR}/common_sh_toolchains"

export HISTFILE="${HISTRY_DIRECTORY}/bash_history"

# don't put duplicate lines in the history. See bash(1) for more options
# ... or force ignoredups and ignorespace
HISTCONTROL=ignoredups:ignorespace

# 履歴のサイズ。これで半年ぐらい前のやつまで残る？
HISTSIZE=50000
HISTFILESIZE=50000

# 履歴ファイルを上書きではなく追加する。
shopt -s histappend

# "!"をつかって履歴上のコマンドを実行するとき、
# 実行するまえに必ず展開結果を確認できるようにする。
shopt -s histverify

# 履歴の置換に失敗したときやり直せるようにする。
shopt -s histreedit

# 端末の画面サイズを自動認識。
shopt -s checkwinsize

# "@" のあとにホスト名を補完させない。
shopt -u hostcomplete

# つねにパス名のテーブルをチェックする。
shopt -s checkhash

# なにも入力してないときはコマンド名を補完しない。
shopt -s no_empty_cmd_completion

# 細々とした設定。
#set -o emacs
set -o ignoreeof
set -o noclobber
BLOCKSIZE=k
export BLOCKSIZE
export HISTTIMEFORMAT="%y/%m/%d %T "
#export TERM="xterm-color"
#export TERM="screen-256color"
#bind '"\033[3~": delete-char'
bind '"\e[5~": backward-kill-word'
bind '"\e[6~": kill-word'
bind '"\033[H": beginning-of-line'
bind '"\033[F": end-of-line'
bind '"\C-a": beginning-of-line'
bind '"\C-e": end-of-line'
bind '"\C-l": clear-screen'
bind '"\e\e[C": forward-word'  # iTerm2 Custom Key Bindings, Opt + ← to 0x1b 0x1b 0x5b 0x44
bind '"\e\e[D": backward-word' # iTerm2 Custom Key Bindings, Opt + → to 0x1b 0x1b 0x5b 0x43
bind '"\e\C-?": backward-kill-line' # iTerm2 Custom Key Bindings, Cmd + delete to 0x1b 0x7f. 0x1b: esc(\e), 0x7f: delete(\C-?)
# cmd + ← と cmd + → は iTerm2 側で 0x01 と 0x05 に設定している。
# cmd + delete を 0x1b + 0x7f に設定している。
# 他にも結構色々弄ってるかも…。

# bash_completion
if [ -s '/opt/homebrew/etc/profile.d/bash_completion.sh' ]; then
    echo -n 'bash_completion '
    source '/opt/homebrew/etc/profile.d/bash_completion.sh'
elif [ -s '/opt/homebrew/etc/bash_completion' ]; then
    echo -n 'bash_completion '
    source '/opt/homebrew/etc/bash_completion'
elif [ -s '/usr/local/etc/bash_completion' ]; then
    echo -n 'bash_completion '
    source '/usr/local/etc/bash_completion'
elif [ -s '/etc/bash_completion' ]; then
    echo -n 'bash_completion '
    source '/etc/bash_completion'
fi

# Homebrew でインストールした uv は補完ファイルも配置するので、すでに登録されていれば生成しない
if command -v uv >/dev/null 2>&1 && ! complete -p uv >/dev/null 2>&1; then
    echo -n 'uv '
    eval "$(uv generate-shell-completion bash)"
fi
if command -v uvx >/dev/null 2>&1 && ! complete -p uvx >/dev/null 2>&1; then
    echo -n 'uvx '
    eval "$(uvx --generate-shell-completion bash)"
fi

if [[ "${OSTYPE}" == darwin* ]]; then
    # homebrew で入れた curl-ca-bundle
    [ -r '/usr/local/opt/curl-ca-bundle/share/ca-bundle.crt' ] && export SSL_CERT_FILE='/usr/local/opt/curl-ca-bundle/share/ca-bundle.crt'
    [ -r '/opt/homebrew/opt/curl-ca-bundle/share/ca-bundle.crt' ] && export SSL_CERT_FILE='/opt/homebrew/opt/curl-ca-bundle/share/ca-bundle.crt'
fi

# Mac or Ubuntu PS1
safe_source "${ORG_DIR}/bash_prompt" 'bash_prompt'

# alias
unalias -a

# common alias
safe_source "${ORG_DIR}/common_sh_alias" 'alias'

# Mac or Ubuntu alias
#if [ "$(uname)" = 'Darwin' ]; then
#    safe_source "${ORG_DIR}/common_sh_alias_osx"
#elif [ "$(uname)" = 'Linux' ]; then
#    safe_source "${ORG_DIR}/common_sh_alias_ubuntu"
#fi

# 最後に local があれば
safe_source "${HOME}/.bashrc_local" 'bashrc_local'

# loading end line
echo ''

unset COLOR_GREEN_BOLD COLOR_RED_BOLD COLOR_OFF
unset -f safe_source

# Mac /etc/sshd_config check
if [[ "${OSTYPE}" == darwin* ]]; then
    source "${ORG_DIR}/check_osx_sshd_config"
    source "${ORG_DIR}/check_osx_letsencrypt_config"
fi

unset C_DIR ORG_DIR

# LM Studio が勝手に弄って最悪なのだが https://github.com/lmstudio-ai/lmstudio-bug-tracker/issues/656#issuecomment-2938234807 に Workaround があった。
# /Users/dnpp/.cache/lm-studio/bin
