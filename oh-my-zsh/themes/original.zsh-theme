# %{ ... %} で挟むと、その中の色設定はプロンプトの長さ計算に含まれない。
# $(...) で受け取るとプロンプトを表示するたびにサブシェルが起動するため、関数の戻り値は REPLY に入れる。

function __omz_custom_theme_colorize {
    local color_name="${1}"
    local text="${2}"
    if [ "${color_name}" = 'gray' ]; then
        REPLY="%{"$'\e'"[38;5;250m%}${text}%{${reset_color}%}"
    else
        REPLY="%{${fg[${color_name}]}%}${text}%{${reset_color}%}"
    fi
}

function __omz_custom_theme_bold_colorize {
    __omz_custom_theme_colorize "${1}" "${2}"
    REPLY="%{${terminfo[bold]}%}${REPLY}"
}

function __omz_custom_theme_visible_length {
    emulate -L zsh
    setopt extended_glob
    # ダブルクォートの中では $'\e' が解釈されず、'%{%}' はシングルクォートまで文字として扱われるため、変数に入れてからパターンに使う
    local escape=$'\e'
    local empty_braces='%{%}'
    local text="${1//${escape}\[[0-9;]#[a-zA-Z]/}"
    text="${text//${empty_braces}/}"
    REPLY="${#text}"
}

# macOS 標準の realpath は --relative-to に対応しておらず、プロンプトを表示するたびに外部コマンドを起動したくないため、zsh だけで計算する
function __omz_custom_theme_relative_path {
    emulate -L zsh
    local -a base_parts target_parts relative_parts
    base_parts=(${(s:/:)${1:A}})
    target_parts=(${(s:/:)${2:A}})
    local common=0
    while (( common < $#base_parts && common < $#target_parts )) && [ "${base_parts[common + 1]}" = "${target_parts[common + 1]}" ]; do
        (( common += 1 ))
    done
    local i
    for (( i = common + 1; i <= $#base_parts; i++ )); do
        relative_parts+=('..')
    done
    relative_parts+=("${(@)target_parts[common + 1, -1]}")
    if (( $#relative_parts == 0 )); then
        REPLY='.'
    else
        REPLY="${(j:/:)relative_parts}"
    fi
}

# <tool> version は 1 回で 100 ms 近くかかるため、各ツールの libexec と同じ手順でバージョンファイルを直接読む

function __omz_custom_theme_find_version_file {
    local file_name="${1}"
    local empty_rule="${2}"
    local directory="${PWD%/}"
    while true; do
        local candidate="${directory}/${file_name}"
        if [ "${empty_rule}" = 'allow-empty' ] && [ -f "${candidate}" ]; then
            REPLY="${candidate}"
            return 0
        fi
        if [ "${empty_rule}" = 'require-content' ] && [ -s "${candidate}" ]; then
            REPLY="${candidate}"
            return 0
        fi
        if [ -z "${directory}" ]; then
            break
        fi
        directory="${directory%/*}"
    done
    REPLY=''
    return 1
}

function __omz_custom_theme_read_first_word {
    local version rest
    IFS=$' \t\n\r' read -r -d '' version rest < "${1}"
    REPLY="${version}"
    [ -n "${REPLY}" ]
}

function __omz_custom_theme_read_pyenv_version_file {
    local version rest
    while IFS=$' \t\r' read -r version rest || [ -n "${version}" ]; do
        if [ -z "${version}" ] || [[ "${version}" == \#* ]]; then
            continue
        fi
        REPLY="${version}"
        return 0
    done < "${1}"
    REPLY=''
    return 1
}

function __omz_custom_theme_latest_pyenv_version {
    emulate -L zsh
    setopt extended_glob
    local -a candidates
    candidates=("${1}/versions/${2}"[-.]*(N-/nOn:t))
    candidates=(${candidates:#*-(dev|src|latest)})
    candidates=(${candidates:#(*-|*[0-9])(alpha|beta|a|b|rc)[0-9]#(t|)})
    candidates=(${candidates:#*[0-9]t})
    REPLY="${candidates[1]}"
    [ -n "${REPLY}" ]
}

# インストールされていないバージョンでは <tool> version が何も出力せず、これまで空欄で表示していたため、空文字列を返す

function __omz_custom_theme_pyenv_version {
    local root="${PYENV_ROOT:-${HOME}/.pyenv}"
    local name='' origin
    if [ -n "${PYENV_VERSION}" ]; then
        name="${PYENV_VERSION%%:*}"
        origin='PYENV_VERSION environment variable'
    else
        if __omz_custom_theme_find_version_file '.python-version' 'allow-empty'; then
            origin="${REPLY}"
        else
            origin="${root}/version"
        fi
        if [ -s "${origin}" ] && __omz_custom_theme_read_pyenv_version_file "${origin}"; then
            name="${REPLY}"
        fi
    fi
    if [ -z "${name}" ] || [ "${name}" = 'system' ]; then
        reply=('system' "${origin}" "${root}")
        return
    fi
    local normalized="${name#python-}"
    if [ -d "${root}/versions/${normalized}" ]; then
        name="${normalized}"
    elif [ "${normalized}" != "${name}" ] && [ -d "${root}/versions/${name}" ]; then
        :
    elif __omz_custom_theme_latest_pyenv_version "${root}" "${normalized}"; then
        name="${REPLY}"
    elif [ "${normalized}" != "${name}" ] && __omz_custom_theme_latest_pyenv_version "${root}" "${name}"; then
        name="${REPLY}"
    else
        name=''
    fi
    reply=("${name}" "${origin}" "${root}")
}

function __omz_custom_theme_rbenv_version {
    local root="${RBENV_ROOT:-${HOME}/.rbenv}"
    local name='' origin
    if [ -n "${RBENV_VERSION}" ]; then
        name="${RBENV_VERSION}"
        origin='RBENV_VERSION environment variable'
    else
        if __omz_custom_theme_find_version_file '.ruby-version' 'require-content'; then
            origin="${REPLY}"
        else
            origin="${root}/version"
        fi
        if [ -s "${origin}" ] && __omz_custom_theme_read_first_word "${origin}"; then
            if [ "${REPLY}" != '..' ] && [[ "${REPLY}" != */* ]]; then
                name="${REPLY}"
            fi
        fi
    fi
    if [ -z "${name}" ] || [ "${name}" = 'system' ]; then
        reply=('system' "${origin}" "${root}")
        return
    fi
    if [ -d "${root}/versions/${name}" ]; then
        :
    elif [ -d "${root}/versions/${name#ruby-}" ]; then
        name="${name#ruby-}"
    else
        name=''
    fi
    reply=("${name}" "${origin}" "${root}")
}

function __omz_custom_theme_nodenv_version {
    local root="${NODENV_ROOT:-${HOME}/.nodenv}"
    local name='' origin
    if [ -n "${NODENV_VERSION}" ]; then
        name="${NODENV_VERSION}"
        origin='NODENV_VERSION environment variable'
    else
        if __omz_custom_theme_find_version_file '.node-version' 'require-content'; then
            origin="${REPLY}"
        else
            origin="${root}/version"
        fi
        if [ -s "${origin}" ] && __omz_custom_theme_read_first_word "${origin}"; then
            if [[ "${REPLY}" != *..* ]]; then
                name="${REPLY}"
            fi
        fi
    fi
    if [ -z "${name}" ] || [ "${name}" = 'system' ]; then
        reply=('system' "${origin}" "${root}")
        return
    fi
    if [ -d "${root}/versions/${name}" ]; then
        :
    elif [ -d "${root}/versions/${name/v/}" ]; then
        name="${name/v/}"
    elif [ -d "${root}/versions/${name#node-}" ]; then
        name="${name#node-}"
    elif [ -d "${root}/versions/${name#node-v}" ]; then
        name="${name#node-v}"
    else
        name=''
    fi
    reply=("${name}" "${origin}" "${root}")
}

# goenv はバージョンの判定方法を確認していないため、従来どおり goenv version の出力を使う
function __omz_custom_theme_goenv_version {
    local result
    result="$(goenv version 2>/dev/null)"
    reply=("${result%% *}" "${result}" "$(goenv root)")
}

function __omz_custom_theme_runtime_version_label {
    local label="${1}"
    local name="${2}"
    local origin="${3}"
    local root="${4}"
    local text
    __omz_custom_theme_colorize 'gray' "${label}:"
    text="${REPLY}"
    if [ "${name}" != 'system' ]; then
        local marker='l'
        if [ -n "${name}" ] && [[ "${origin}" == *"${root}"* ]]; then
            marker='g'
        fi
        __omz_custom_theme_colorize 'blue' "${marker}"
        text+="${REPLY}"
        __omz_custom_theme_colorize 'gray' ':'
        text+="${REPLY}"
        __omz_custom_theme_colorize 'cyan' "${name}"
        text+="${REPLY}"
    else
        __omz_custom_theme_colorize 'cyan' 'sys'
        text+="${REPLY}"
    fi
    REPLY="${text} "
}

function __omz_custom_theme_update_segments {
    __omz_custom_theme_tmux_segment=''
    if [ -n "${TMUX}" ]; then
        __omz_custom_theme_colorize 'gray' '|'
        __omz_custom_theme_tmux_segment="${REPLY}"
        __omz_custom_theme_bold_colorize 'blue' 'tmux'
        __omz_custom_theme_tmux_segment+="${REPLY}"
    fi

    __omz_custom_theme_venv_segment=''
    if [ -n "${VIRTUAL_ENV}" ]; then
        __omz_custom_theme_relative_path "${PWD}" "${VIRTUAL_ENV:h}"
        local venv_relative_dirname="${REPLY}"
        __omz_custom_theme_colorize 'gray' '[venv:'
        __omz_custom_theme_venv_segment="${REPLY}"
        __omz_custom_theme_colorize 'cyan' "${venv_relative_dirname}"
        __omz_custom_theme_venv_segment+="${REPLY}"
        __omz_custom_theme_colorize 'gray' ']'
        __omz_custom_theme_venv_segment+="${REPLY}"
    fi

    local versions=''
    local tool label
    for tool label in rbenv rb pyenv py nodenv node goenv go; do
        if (( ! $+commands[${tool}] && ! $+functions[${tool}] )); then
            continue
        fi
        __omz_custom_theme_${tool}_version
        __omz_custom_theme_runtime_version_label "${label}" "${reply[1]}" "${reply[2]}" "${reply[3]}"
        versions+="${REPLY}"
    done
    versions="${versions% }"
    __omz_custom_theme_runtime_versions_segment=''
    if [ -n "${versions}" ]; then
        __omz_custom_theme_colorize 'gray' '['
        __omz_custom_theme_runtime_versions_segment="${REPLY}${versions}"
        __omz_custom_theme_colorize 'gray' ']'
        __omz_custom_theme_runtime_versions_segment+="${REPLY}"
    fi

    __omz_custom_theme_ros_segment=''
    if [ -n "${ROS_DISTRO}" ]; then
        __omz_custom_theme_colorize 'gray' '[ROS:'
        __omz_custom_theme_ros_segment="${REPLY}"
        __omz_custom_theme_colorize 'cyan' "${ROS_DISTRO}"
        __omz_custom_theme_ros_segment+="${REPLY}"
        __omz_custom_theme_colorize 'gray' ']'
        __omz_custom_theme_ros_segment+="${REPLY}"
    fi

    # ディレクトリの省略表示は、非同期で取得した git の情報が更新されるたびに計算し直すため、変化しない部分の文字数はここで計算しておく
    __omz_custom_theme_visible_length "${__omz_custom_theme_tmux_segment}"
    __omz_custom_theme_tmux_segment_length="${REPLY}"
    __omz_custom_theme_visible_length "${__omz_custom_theme_venv_segment}"
    __omz_custom_theme_venv_segment_length="${REPLY}"
    __omz_custom_theme_visible_length "${__omz_custom_theme_runtime_versions_segment}"
    __omz_custom_theme_runtime_versions_segment_length="${REPLY}"
}

# Directory info.
# 60 文字くらいで区切って [...] を間に入れて省略して表示する。最後のディレクトリ名は省略しない。
function __omz_custom_theme_shortened_pwd {
    __omz_custom_theme_visible_length "$(git_prompt_info)"
    local git_prompt_info_length="${REPLY}"

    # ターミナルに表示する都合で、この文字数を超えたら省略する。
    # 'user@host|tmux [ここ] [git:master(✔)][venv:.][rbenv:g:3.2.2 pyenv:l:3.12.5]' みたいになって、 user@host と余裕を見て 25 文字くらい引いておく。
    local num_limit=$((COLUMNS - git_prompt_info_length - __omz_custom_theme_venv_segment_length - __omz_custom_theme_runtime_versions_segment_length - __omz_custom_theme_tmux_segment_length - 25))

    local num_truncation_str_length=5 # '[...]' の文字数

    local current_dir="${PWD/#${HOME}/~}"
    local current_dir_length=${#current_dir}
    if [ "${current_dir_length}" -le "$((num_limit + num_truncation_str_length))" ]; then
        __omz_custom_theme_bold_colorize 'white' "${current_dir}"
        print -rn -- "${REPLY}"
        return
    fi

    local current_dir_basename="${current_dir:t}"
    local basename_length=${#current_dir_basename}

    # '/'.length (1) + basename_length
    local num_minimum_suffix=$((1 + basename_length))

    # 凄い長いディレクトリ名にいるときは num_minimum_suffix が num_limit より大きくなるが、そういう場合は省略しない
    if [ "${num_minimum_suffix}" -gt "${num_limit}" ]; then
        __omz_custom_theme_colorize 'gray' '[...]'
        local shortened="${REPLY}"
        __omz_custom_theme_bold_colorize 'white' "/${current_dir_basename}"
        print -rn -- "${shortened}${REPLY}"
        return
    fi

    # (num_limit - num_minimum_suffix) / 2 # 切り捨てられるので注意
    local num_prefix=$(((num_limit - num_minimum_suffix) / 2))
    local num_suffix=$((num_limit - num_prefix))
    __omz_custom_theme_bold_colorize 'white' "${current_dir[1,$num_prefix]}"
    local shortened="${REPLY}"
    __omz_custom_theme_colorize 'gray' '[...]'
    shortened+="${REPLY}"
    __omz_custom_theme_bold_colorize 'white' "${current_dir[-$num_suffix,-1]}"
    print -rn -- "${shortened}${REPLY}"
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd __omz_custom_theme_update_segments

() {
    local machine_color
    case "${OSTYPE}" in
        darwin*)
            machine_color='yellow'
            ;;
        linux*)
            machine_color='green'
            ;;
        *)
            machine_color='magenta'
            ;;
    esac

    local box_name
    if [ -f ~/.box-name ]; then
        box_name="$(<~/.box-name)"
    else
        box_name="${HOST%.local}"
    fi

    local machine
    __omz_custom_theme_bold_colorize "${machine_color}" '%n'
    machine="${REPLY}"
    __omz_custom_theme_colorize "${machine_color}" '@'
    machine+="${REPLY}"
    __omz_custom_theme_bold_colorize "${machine_color}" "${box_name}"
    machine+="${REPLY}"

    # 三項演算子のようなやつ。
    local exit_flag='%(?.'
    __omz_custom_theme_colorize 'green' '✔'
    exit_flag+="${REPLY}."
    __omz_custom_theme_colorize 'red' '✘'
    exit_flag+="${REPLY})"

    local prompt_char
    if [ "${UID}" -eq 0 ]; then
        __omz_custom_theme_bold_colorize 'red' '#'
    else
        __omz_custom_theme_bold_colorize 'magenta' '$'
    fi
    prompt_char="${REPLY}"

    # Git info.
    local open_paren close_paren
    __omz_custom_theme_colorize 'gray' '('
    open_paren="${REPLY}"
    __omz_custom_theme_colorize 'gray' ')'
    close_paren="${REPLY}"
    __omz_custom_theme_colorize 'gray' '[git:'
    ZSH_THEME_GIT_PROMPT_PREFIX="${REPLY}%{${fg[magenta]}%}"
    __omz_custom_theme_colorize 'gray' ']'
    ZSH_THEME_GIT_PROMPT_SUFFIX="${REPLY}"
    __omz_custom_theme_colorize 'red' '✘'
    ZSH_THEME_GIT_PROMPT_DIRTY="${open_paren}${REPLY}${close_paren}"
    __omz_custom_theme_colorize 'green' '✔'
    ZSH_THEME_GIT_PROMPT_CLEAN="${open_paren}${REPLY}${close_paren}"

    # Prompt format
    # oh-my-zsh は PROMPT に $(git_prompt_info) という文字列が含まれるときだけ git の情報を非同期で取得するため、この書き方を変えない
    PROMPT="${machine}"'${__omz_custom_theme_tmux_segment} $(__omz_custom_theme_shortened_pwd) $(git_prompt_info)${__omz_custom_theme_venv_segment}${__omz_custom_theme_runtime_versions_segment}${__omz_custom_theme_ros_segment}'$'\n'"%h ${exit_flag}  ${prompt_char} "
}
