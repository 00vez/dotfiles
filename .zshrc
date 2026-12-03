# --------------------------------------------------------------------
#  .zshrc — portabel: macOS · Linux · WSL2 · Termux
# --------------------------------------------------------------------

# Keep the first occurrence of each PATH entry when reloading.
typeset -gU PATH path

# Portable PATH: brew für Apple Silicon, Intel und Linux/Linuxbrew + lokale Binaries.
export PATH="$HOME/.local/bin:$HOME/Documents/.verapdf:/usr/local/bin:$PATH"
[[ -d /opt/homebrew/bin ]] && export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
[[ -d /home/linuxbrew/.linuxbrew/bin ]] && export PATH="/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin:$PATH"

# Betriebssystem erkennen: eine .zshrc für macOS (Intel + Apple Silicon), Linux, WSL2 und Termux.
if [[ -n "$TERMUX_VERSION" || -d /data/data/com.termux ]]; then
  OS="termux"
elif [[ "$(uname -r)" == *[Mm]icrosoft* ]]; then
  OS="wsl"
elif [[ "$OSTYPE" == darwin* ]]; then
  OS="macos"
elif [[ "$OSTYPE" == linux* ]]; then
  OS="linux"
else
  OS="unknown"
fi

# Plattformneutrale Builtins: zsh/stat (statt BSD/GNU-stat), zsh/datetime (strftime),
# zsh/terminfo (Pfeiltasten unter WSL2/tmux).
zmodload zsh/stat 2>/dev/null
zmodload zsh/datetime 2>/dev/null
zmodload zsh/terminfo 2>/dev/null

# Erforderliches Tool prüfen; bei Fehlen OS-spezifischen Installationsweg ausgeben.
_require() {
  local tool="$1"
  local macos_cmd="${2:-brew install $tool}"
  local linux_cmd="${3:-sudo apt install $tool}"
  local wsl_cmd="${4:-$linux_cmd}"
  command -v "$tool" >/dev/null 2>&1 && return 0
  local cmd="$macos_cmd"
  [[ "$OS" == "linux"  ]] && cmd="$linux_cmd"
  [[ "$OS" == "wsl"    ]] && cmd="$wsl_cmd"
  [[ "$OS" == "termux" ]] && cmd="pkg install $tool"
  print -P "%F{1}Fehler:%f '$tool' ist nicht installiert." >&2
  print -P "  Installation ($OS): %F{3}$cmd%f" >&2
  return 1
}

# Wie _require, aber nicht fatal (Hinweis statt Abbruch) – für optionale Features.
_warn_tool() {
  local tool="$1"
  local macos_cmd="${2:-brew install $tool}"
  local linux_cmd="${3:-sudo apt install $tool}"
  local wsl_cmd="${4:-$linux_cmd}"
  local cmd="$macos_cmd"
  [[ "$OS" == "linux"  ]] && cmd="$linux_cmd"
  [[ "$OS" == "wsl"    ]] && cmd="$wsl_cmd"
  [[ "$OS" == "termux" ]] && cmd="pkg install $tool"
  print -P "%F{3}Hinweis:%f '$tool' fehlt. Installation ($OS): %F{3}$cmd%f" >&2
}

# Erste existierende Datei aus Argumenten sourcen; sonst Warnung.
_source_first() {
  local label="$1"; shift
  local p
  for p in "$@"; do
    [[ -f "$p" ]] && { source "$p"; return 0; }
  done
  _warn_tool "$label"
  return 1
}

# HOMEBREW_PREFIX kann auf WSL/Linux/Termux leer sein ? Pfad-Fallback verhindert "/share/…".
_hbp="${HOMEBREW_PREFIX:-/nonexistent}"

# zsh-autosuggestions: egal ob via brew (macOS/Linux) oder apt (Debian/Ubuntu/WSL2) installiert.
_source_first zsh-autosuggestions \
  "$_hbp/share/zsh-autosuggestions/zsh-autosuggestions.zsh" \
  /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
  "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions/zsh-autosuggestions.plugin.zsh"

export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="robbyrussell"
plugins=(git)

# Suppress oh-my-zsh glob errors (missing caches/custom dirs).
setopt NULL_GLOB
if [[ -f $ZSH/oh-my-zsh.sh ]]; then
  source $ZSH/oh-my-zsh.sh
  [[ -s ~/.zshrc.local ]] && { _pn=$(<~/.zshrc.local); [[ -n ${_pn//[[:space:]]/} ]] && PROMPT="%B%F{magenta}${_pn//\%/%%}%f%b $PROMPT"; unset _pn; }  # Prompt-Name
else
  _warn_tool oh-my-zsh
fi
unsetopt NULL_GLOB

# typesetsilent: verhindert "mtime=<wert>"-Fremdzeilen in f-Ausgabe durch doppelte local-Deklarationen.
setopt typesetsilent

# zsh-history-substring-search — Plugin-Pfad mehrfach probiert (brew, distro, oh-my-zsh, git clone).
typeset -g _hss_loaded=0
_source_first zsh-history-substring-search \
  "$_hbp/share/zsh-history-substring-search/zsh-history-substring-search.zsh" \
  /usr/share/zsh-history-substring-search/zsh-history-substring-search.zsh \
  /usr/local/share/zsh-history-substring-search/zsh-history-substring-search.zsh \
  "$ZSH/plugins/zsh-history-substring-search/zsh-history-substring-search.plugin.zsh" \
  "$ZSH/custom/plugins/zsh-history-substring-search/zsh-history-substring-search.zsh" \
  && _hss_loaded=1

# Pfeiltasten — terminfo deckt WSL2 + tmux Application-Mode ab; Fallback auf ANSI.
if (( _hss_loaded )); then
  if [[ -n "${terminfo[kcuu1]:-}" ]]; then
    bindkey "${terminfo[kcuu1]}" history-substring-search-up
    bindkey "${terminfo[kcud1]}" history-substring-search-down
  else
    bindkey '^[[A' history-substring-search-up
    bindkey '^[[B' history-substring-search-down
  fi
fi

if (( $+commands[code] )); then
  export EDITOR="${EDITOR:-code --wait}"
else
  export EDITOR="${EDITOR:-vim}"
fi

if command -v pyenv 1>/dev/null 2>&1; then
  eval "$(pyenv init --path)"
  eval "$(pyenv init -)"
fi

if command -v fd >/dev/null 2>&1; then
  export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
elif command -v fdfind >/dev/null 2>&1; then
  export FZF_DEFAULT_COMMAND='fdfind --type f --hidden --follow --exclude .git'
fi
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_DEFAULT_OPTS="--height 40% --layout=reverse --border"

# --- Farben ---------------------------------------------------------
# Setzt REPLY_COLOR (kein Subshell); Aufrufer liest $REPLY_COLOR.
typeset -g REPLY_COLOR
_type_color() {
  if [[ -d "$1" ]]; then REPLY_COLOR=blue; return; fi
  case "${1:e:l}" in
    py)      REPLY_COLOR=214 ;;
    js|jsx)  REPLY_COLOR=227 ;;
    ts|tsx)  REPLY_COLOR=75  ;;
    go)      REPLY_COLOR=80  ;;
    rs)      REPLY_COLOR=209 ;;
    c|cpp|h) REPLY_COLOR=111 ;;
    java)    REPLY_COLOR=173 ;;
    rb)      REPLY_COLOR=203 ;;
    php)     REPLY_COLOR=140 ;;
    sh|zsh)  REPLY_COLOR=150 ;;
    md)      REPLY_COLOR=114 ;;
    txt)     REPLY_COLOR=81  ;;
    json|jsonl) REPLY_COLOR=141 ;;
    yaml|yml)   REPLY_COLOR=208 ;;
    xml|html)   REPLY_COLOR=172 ;;
    toml)       REPLY_COLOR=179 ;;
    csv)        REPLY_COLOR=37  ;;
    png|jpg|jpeg|gif|svg|webp|ico|bmp|tiff) REPLY_COLOR=213 ;;
    mp4|mov|avi|mkv|webm|flv|wmv|m4v)       REPLY_COLOR=207 ;;
    zip|tar|gz|rar|7z|bz2)                  REPLY_COLOR=203 ;;
    *) REPLY_COLOR=white ;;
  esac
}

# --- Tool-Discovery -------------------------------------------------
_find_rg() {
  command -v rg >/dev/null 2>&1 && { command -v rg; return 0; }
  local p
  for p in "$HOME/.cargo/bin/rg" "$HOME/.local/bin/rg" \
           /opt/homebrew/bin/rg /usr/local/bin/rg \
           /home/linuxbrew/.linuxbrew/bin/rg; do
    [[ -x "$p" ]] && { print -r -- "$p"; return 0; }
  done
  return 1
}

# --- f / ff / t / tt ------------------------------------------------
unalias f ff t tt 2>/dev/null
typeset -g _dotfiles_fs="${${(%):-%x}:A:h}/dotfiles_fs.py"
_dotfiles_fs_run() {
  _require python3 || return 1
  command python3 -X utf8 "$_dotfiles_fs" "$@"
}
f()  { _dotfiles_fs_run f "$@" }
ff() { _dotfiles_fs_run ff "$@" }
t()  { _dotfiles_fs_run t "$@" }
tt() { _dotfiles_fs_run tt "$@" }
alias f='noglob f'
alias ff='noglob ff'
alias t='noglob t'
alias tt='noglob tt'

# --- l / ll ---------------------------------------------------------
unalias l ll 2>/dev/null
_list_dir() {
  setopt local_options null_glob extended_glob
  local label="$1"
  shift
  if [[ "$label" == l ]]; then
    setopt glob_dots
  else
    unsetopt glob_dots
  fi
  local dir="." dirs_only=0
  if [[ "$1" == "*" ]]; then
    dirs_only=1
    shift
  fi
  [[ -n "$1" ]] && dir="$1"
  if [[ ! -d "$dir" ]]; then
    print -u2 -r -- "$label: '$dir' is not a directory"
    return 1
  fi

  local -a paths
  (( dirs_only )) && paths=("$dir"/*(/N)) || paths=("$dir"/*(N))
  (( ${#paths} == 0 )) && return 0

  local -A _z
  local fp sz hsize mtime name color
  for fp in $paths; do
    _z=()
    zstat -H _z "$fp" 2>/dev/null || continue
    strftime -s mtime '%Y-%m-%d %H:%M' "${_z[mtime]}" 2>/dev/null || continue
    sz="${_z[size]}"
    if   (( sz < 1024 ));       then printf -v hsize '%5dB'   $sz
    elif (( sz < 1048576 ));    then printf -v hsize '%5.1fK' $(( sz / 1024.0 ))
    elif (( sz < 1073741824 )); then printf -v hsize '%5.1fM' $(( sz / 1048576.0 ))
    else                             printf -v hsize '%5.1fG' $(( sz / 1073741824.0 ))
    fi
    name="${fp:t}"
    _type_color "$fp"; color="$REPLY_COLOR"
    [[ -d "$fp" ]] && name="${name}/"
    print -Pr "%F{8}${hsize}  ${mtime}%f  %F{$color}${name//\%/%%}%f"
  done
}

ll() { _list_dir ll "$@" }
l()  { _list_dir l "$@" }
alias ll='noglob ll'
alias l='noglob l'

# --- _human ---------------------------------------------------------
_human() {
  awk -v s="${1:-0}" 'BEGIN{
    if (s<1024) printf "%dB", s
    else if (s<1048576) printf "%.1fK", s/1024
    else if (s<1073741824) printf "%.1fM", s/1048576
    else printf "%.1fG", s/1073741824
  }'
}

# --- i --------------------------------------------------------------
i() {
  local target="${1:-.}"
  if [[ ! -e "$target" ]]; then
    echo "i: '$target' does not exist"
    return 1
  fi
  _require python3 || return 1
  local abs rel type size perms owner group mtime ctime
  abs="${target:A}"
  rel=$(python3 -c "import os,sys; print(os.path.relpath(sys.argv[1]))" "$abs")

  local -A _z
  _z=()
  if ! zstat -H _z "$target" 2>/dev/null; then
    echo "i: cannot stat '$target'"
    return 1
  fi
  perms=$(python3 -c 'import stat,sys; print(stat.filemode(int(sys.argv[1])))' "${_z[mode]}")
  owner="${_z[uid]}"
  group="${_z[gid]}"
  size="${_z[size]}"
  strftime -s mtime '%Y-%m-%d %H:%M:%S' "${_z[mtime]}" 2>/dev/null
  strftime -s ctime '%Y-%m-%d %H:%M:%S' "${_z[ctime]}" 2>/dev/null

  if [[ -L "$target" ]]; then
    type="symlink -> $(readlink "$target")"
  elif [[ -d "$target" ]]; then
    type="directory"
    local dsize
    dsize=$(du -sh "$target" 2>/dev/null | awk '{print $1}')
    size="${dsize:-0}"
    if [[ -z "$dsize" || "$dsize" == 0 ]]; then
      size="$(_human "${_z[size]}")"
    fi
  else
    type="file"
    size=$(_human "$size")
  fi

  print -P "%F{cyan}Path:%f      $abs"
  print -P "%F{cyan}Relative:%f  $rel"
  print -P "%F{cyan}Type:%f      $type"
  print -P "%F{cyan}Size:%f      $size"
  print -P "%F{cyan}Perms:%f     $perms  ($owner:$group)"
  print -P "%F{cyan}Modified:%f  $mtime"
  print -P "%F{cyan}Changed:%f   $ctime"
}

# --- Completions ----------------------------------------------------
# Case-insensitive completion matching (scree -> Screenshots_...)
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*' 'm:{a-zA-Z}={A-Za-z} l:|=* r:|=*'

# Tab-completion at command position: nur History, nicht ganzes $PATH.
# Pure-zsh: ein Lesevorgang, keine 4 Subprozesse (tac/sed/awk/awk).
_history_commands() {
  [[ -r "${HISTFILE:-}" ]] || return
  local -a histlines cmds
  local line first
  local -A seen
  local i

  while IFS= read -r line; do
    histlines+=("$line")
  done < "$HISTFILE"

  setopt local_options extended_glob
  for (( i = ${#histlines[@]}; i > 0; i-- )); do
    line="${histlines[i]}"
    [[ "$line" == ": "* ]] && line="${line#*;}"
    line="${line##[[:space:]]#}"
    first="${line%%[[:space:]]*}"
    [[ -z "$first" ]] && continue
    [[ -n "${seen[$first]:-}" ]] && continue
    if (( $+commands[$first] || $+functions[$first] || $+aliases[$first] || $+builtins[$first] )); then
      seen[$first]=1
      cmds+=("$first")
    fi
  done

  compadd -a cmds
}
if (( $+functions[compdef] )); then
  compdef '_alternative "history:command:_history_commands" "directories:directory:_path_files -/" "files:file:_path_files -f"' -command-
fi

# --- Smart Tab ------------------------------------------------------
typeset -g _tab_last_time=0
_smart_tab() {
  if (( ${#LBUFFER} <= 10 )); then
    zle expand-or-complete
    return 0
  fi
  local now=$EPOCHREALTIME
  if (( now - _tab_last_time < 0.5 )); then
    _tab_last_time=0
    zle expand-or-complete
  else
    _tab_last_time=$now
    zle -M ""
  fi
}
zle -N _smart_tab
bindkey '^I' _smart_tab

# --- Aliase ---------------------------------------------------------
alias py=python3
alias reload="source ~/.zshrc"
alias cl=clear
alias cc=claude

unalias catmd catm 2>/dev/null
catmd() {
  if [[ "$1" == *.json || "$1" == *.jsonl ]]; then
    _require jq || return 1
    jq -C . "$1" | less -R
  elif [[ "$1" == *.yml || "$1" == *.yaml ]]; then
    _require pygmentize "brew install pygments" "sudo apt install python3-pygments" "sudo apt install python3-pygments" || return 1
    pygmentize -l yaml -O style=monokai "$1" | less -R
  else
    _require mdcat "brew install mdcat" "brew install mdcat  (Linuxbrew) bzw. cargo install mdcat" "brew install mdcat  (Linuxbrew) bzw. cargo install mdcat" || return 1
    mdcat --paginate "$@"
  fi
}
catm() {
  if [[ "$1" == *.json || "$1" == *.jsonl ]]; then
    _require jq || return 1
    jq -C . "$1"
  elif [[ "$1" == *.yml || "$1" == *.yaml ]]; then
    _require pygmentize "brew install pygments" "sudo apt install python3-pygments" "sudo apt install python3-pygments" || return 1
    pygmentize -l yaml -O style=monokai "$1"
  else
    _require mdcat "brew install mdcat" "brew install mdcat  (Linuxbrew) bzw. cargo install mdcat" "brew install mdcat  (Linuxbrew) bzw. cargo install mdcat" || return 1
    mdcat "$@"
  fi
}

# --- Machine-specific overrides -------------------------------------
if [[ -r "$HOME/.zshrc.extra" ]]; then
  source "$HOME/.zshrc.extra"
fi
