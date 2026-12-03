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
typeset -g _dotfiles_prompt_name=''
typeset -g _dotfiles_prompt_status='fehlt (optional)'
if [[ -f $ZSH/oh-my-zsh.sh ]]; then
  source $ZSH/oh-my-zsh.sh
fi
if [[ -e ~/.zshrc.local || -L ~/.zshrc.local ]]; then
  if [[ ! -f ~/.zshrc.local || ! -r ~/.zshrc.local ]]; then
    _dotfiles_prompt_status='keine lesbare Datei'
  else
    _dotfiles_prompt_name=$(<~/.zshrc.local)
    if [[ -z ${_dotfiles_prompt_name//[[:space:]]/} ]]; then
      _dotfiles_prompt_status='leer'
    elif [[ ! -f $ZSH/oh-my-zsh.sh ]]; then
      _dotfiles_prompt_status='Name vorhanden, Oh My Zsh fehlt'
    else
      _pn=${(V)_dotfiles_prompt_name}
      _pn=${_pn//\%/%%}
      if [[ -o prompt_subst ]]; then
        _pn=${_pn//\\/\\\\}
        _pn=${_pn//\$/\\\$}
        _pn=${_pn//\`/\\\`}
      fi
      PROMPT="%B%F{magenta}$_pn%f%b $PROMPT"
      unset _pn
      _dotfiles_prompt_status='aktiv'
    fi
  fi
fi
[[ -f $ZSH/oh-my-zsh.sh ]] || _warn_tool oh-my-zsh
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
_dotfiles_fs_run() {
  _require python3 || return 1
  command python3 -X utf8 - "$@" <<'DOTFILES_PY'
# Keep this block identical to those in the two PowerShell profiles.
#!/usr/bin/env python3
"""Shared f, ff, t and tt commands for Zsh and PowerShell."""
import base64
import fnmatch
import heapq
import json
import os
import re
import stat
import sys


PRUNED = set("""
.git node_modules __pycache__ .venv venv .pytest_cache .mypy_cache .tox
target .next .nuxt .cache .terraform dist build coverage vendor .gradle .m2
.build .eggs .angular .turbo .parcel-cache cmakefiles site-packages .idea .vscode
""".split())
IMAGES = set("png jpg jpeg gif svg webp ico bmp tiff".split())
VIDEOS = set("mp4 mov avi mkv webm flv wmv m4v".split())
CODE = set("""py js jsx ts tsx go rs c cpp h java rb php sh zsh ps1 psm1 json
jsonl yaml yml xml html toml csv zip tar gz rar 7z bz2""".split())
HELPS = {"help", "?", "-h", "--help", "—help"}


def help_text(tree):
    if tree:
        return """t / tt   Verzeichnisbaum. tt zeigt auch versteckte Einträge.
t .      Baum im aktuellen Verzeichnis. Leere Ordner bleiben sichtbar.
t src/ :2   Bis Tiefe 2. :1 zeigt nur direkte Kinder, :0 alle Ebenen.
t * src/    Nur Verzeichnisse.
tt . -a     Auch übliche Cache-, VCS- und Build-Ordner anzeigen.
t . -h      Lesbare Dateigrößen.
Der Baum hat kein Trefferlimit. Links werden angezeigt, aber nicht verfolgt."""
    return """f / ff   Dateisuche. ff zeigt auch versteckte Einträge.
f report .txt .ps1 src/   Name enthält report, Endung .txt oder .ps1.
f %TODO %%Fixme            Beide Texte in einer Datei. %% prüft Groß-/Kleinschreibung.
ff .ps1 '%def main' -2 *20   Zwei Kontextzeilen, höchstens 20 Dateien.
f * src/ :2               Nur Ordner, bis Tiefe 2. :1 zeigt direkte Kinder.
*0 und :0 sind unbegrenzt. Inhaltssuche zeigt standardmäßig bis zu 200 Dateien.
-v zeigt den Suchmodus."""


class Options:
    def __init__(self, mode, args):
        self.tree = mode in ("t", "tt")
        self.hidden = mode in ("ff", "tt")
        self.root = None
        self.depth = self.before = self.after = 0
        self.limit = None
        self.dirs = self.all = self.sizes = self.verbose = False
        self.patterns = []
        self.extensions = set()
        self.terms = []
        self.tags = []
        values = iter(args)
        positional = False
        for arg in values:
            if positional:
                self.set_root(arg)
            elif arg == "--":
                positional = True
            elif arg in ("*", "-d") and (arg == "*" or self.tree):
                self.dirs = True
            elif re.fullmatch(r":[0-9]+", arg):
                self.depth = int(arg[1:])
            elif self.tree:
                if arg in ("-a", "-all"):
                    self.all = self.hidden = True
                elif arg == "-h":
                    self.sizes = True
                elif arg == "-L":
                    value = next(values, "")
                    if not re.fullmatch(r"[0-9]+", value):
                        raise ValueError("-L erwartet eine nichtnegative Tiefe.")
                    self.depth = int(value)
                elif arg.startswith("-") and not os.path.isdir(arg):
                    raise ValueError(f"Unbekannte Option: {arg}")
                else:
                    self.set_root(arg)
            elif re.fullmatch(r"\*[0-9]+", arg):
                self.limit = int(arg[1:])
            elif re.fullmatch(r"-[0-9]+", arg):
                self.before = self.after = int(arg[1:])
            elif re.fullmatch(r"\+[0-9]+", arg):
                self.after = int(arg[1:])
            elif arg in ("-v", "--verbose"):
                self.verbose = True
            elif arg.startswith(("%", ",")):
                sensitive = arg[:2] in ("%%", ",,")
                value = arg[2 if sensitive else 1:]
                if not value:
                    raise ValueError("Nach % oder %% muss Suchtext folgen.")
                self.terms.append((value, sensitive))
            elif arg.startswith("=") and len(arg) > 1:
                self.tags.append(arg[1:])
            elif arg in (".", "..") or arg.endswith(("/", "\\")) or os.path.isdir(arg):
                self.set_root(arg)
            elif arg.startswith("."):
                self.extensions.add(arg.lower())
            else:
                self.patterns.append(arg.replace("\\", "/").casefold())
        if self.dirs and (self.terms or self.tags):
            raise ValueError("Inhaltssuche kann nicht mit * kombiniert werden.")
        self.root = self.root or "."
        if not os.path.isdir(self.root):
            raise ValueError(f"Verzeichnis fehlt: {self.root}")

    def set_root(self, value):
        if self.root is not None:
            raise ValueError("Nur ein Suchverzeichnis erlaubt.")
        self.root = value


CONTROL_ESCAPES = {
    code: {9: "\\t", 10: "\\n", 13: "\\r"}.get(code, f"\\x{code:02x}")
    for code in (*range(32), 127)
}


def quoted_name(value):
    return value.translate(CONTROL_ESCAPES)


def entries(path, options):
    with os.scandir(path) as iterator:
        for entry in iterator:
            attrs = entry.stat(follow_symlinks=False).st_file_attributes if os.name == "nt" else 0
            is_link = entry.is_symlink() or bool(attrs & getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0))
            is_dir = entry.is_dir(follow_symlinks=False) or bool(attrs & getattr(stat, "FILE_ATTRIBUTE_DIRECTORY", 0))
            name = entry.name.casefold()
            if not options.hidden and (name.startswith(".") or attrs & getattr(stat, "FILE_ATTRIBUTE_HIDDEN", 0)):
                continue
            if not options.all and (
                name == ".ds_store" or (is_dir and (
                    name in PRUNED or name.endswith(".egg-info") or name.startswith("cmake-build-")
                    or (name == "src" and os.path.basename(path).casefold() == "ggml")
                ))
            ):
                continue
            yield entry, is_dir, is_link


def colored(label, is_dir):
    if not sys.stdout.isatty() or "NO_COLOR" in os.environ:
        return label
    extension = os.path.splitext(label)[1].lower().lstrip(".")
    if is_dir:
        color = "34"
    elif extension in IMAGES:
        color = "38;5;213"
    elif extension in VIDEOS:
        color = "38;5;207"
    else:
        color = {"txt": "38;5;81", "md": "38;5;114", "py": "38;5;214",
                 "ps1": "38;5;150", "json": "38;5;141"}.get(extension, "37")
    return f"\x1b[{color}m{label}\x1b[0m"


def directories_first(item):
    entry, is_dir, _ = item
    return not is_dir, entry.name.casefold(), entry.name


def list_tree(options):
    def children(path):
        return sorted((item for item in entries(path, options) if not options.dirs or item[1]),
                      key=directories_first)

    print(quoted_name(options.root))
    def branches(path, prefix, depth):
        items = children(path)
        for index in range(len(items) - 1, -1, -1):
            yield items[index], prefix, depth, index == len(items) - 1

    stack = list(branches(options.root, "", 1))
    while stack:
        (entry, is_dir, is_link), prefix, depth, last = stack.pop()
        label = quoted_name(entry.name) + ("/" if is_dir else "@" if is_link else "")
        if options.sizes and not is_dir:
            label = f"[{human_size(entry.stat(follow_symlinks=False).st_size)}] {label}"
        print(prefix + ("└── " if last else "├── ") + colored(label, is_dir))
        if is_dir and not is_link and (not options.depth or depth < options.depth):
            stack.extend(branches(entry.path, prefix + ("    " if last else "│   "), depth + 1))


def human_size(size):
    for unit in ("B", "K", "M", "G", "T"):
        if size < 1024 or unit == "T":
            return f"{size:g}B" if unit == "B" else f"{size:.1f}{unit}"
        size /= 1024


def walk(root, options):
    stack = [(root, 1)]
    while stack:
        folder, depth = stack.pop()
        for entry, is_dir, is_link in entries(folder, options):
            if is_dir and not is_link and (not options.depth or depth < options.depth):
                stack.append((entry.path, depth + 1))
            yield entry, is_dir, is_link


def read_matching_text(path, terms):
    with open(path, "rb") as file:
        raw = file.read()
    if raw.startswith((b"\xff\xfe", b"\xfe\xff")):
        text = raw.decode("utf-16", errors="replace")
    elif b"\0" in raw:
        return None
    else:
        text = raw.decode("utf-8-sig", errors="replace")
    folded = text.casefold() if terms else ""
    if all(term in (text if sensitive else folded) for term, sensitive in terms):
        return text
    return None


def preview(text, terms, options):
    lines = text.splitlines()
    context = set()
    hits = set()
    for i, line in enumerate(lines):
        folded = line.casefold()
        if any(term in (line if sensitive else folded) for term, sensitive in terms):
            hits.add(i)
            context.update(range(max(0, i - options.before), min(len(lines), i + options.after + 1)))
    tags = [term for term in options.tags if term.casefold() in text.casefold()]
    return tags, [(i + 1, lines[i], i in hits) for i in sorted(context)]


def rank(entry, is_dir, extension):
    if is_dir:
        return 6, 0
    data = entry.stat(follow_symlinks=False)
    if extension == "txt":
        group = 0
    elif extension == "md":
        group = 1
    elif (os.name == "nt" and extension in ("exe", "cmd", "bat")) or (os.name != "nt" and data.st_mode & 0o111):
        group = 2
    elif extension in IMAGES:
        group = 3
    elif extension in VIDEOS:
        group = 4
    elif extension in CODE:
        group = 5
    else:
        group = 6
    return group, -data.st_mtime_ns if group < 6 else 0


def search(options):
    root = os.path.abspath(options.root)
    root_prefix = root if root.endswith(os.sep) else root + os.sep
    terms = [(term if sensitive else term.casefold(), sensitive) for term, sensitive in options.terms]
    names = [(("/" in term), re.compile(fnmatch.translate(term if "*" in term else "*" + term + "*")))
             for term in options.patterns]
    has_content = bool(terms or options.tags)
    limit = options.limit if options.limit is not None else (200 if terms else 0)
    total = 0

    def candidates():
        nonlocal total
        for entry, is_dir, is_link in walk(root, options):
            if is_dir != options.dirs or is_link:
                continue
            name = entry.name.casefold()
            ext = os.path.splitext(name)[1]
            if options.extensions and ext not in options.extensions:
                continue
            path = entry.path[len(root_prefix):].replace(os.sep, "/")
            normalized = path.casefold()
            if not all(pattern.match(normalized if use_path else name) for use_path, pattern in names):
                continue
            text = read_matching_text(entry.path, terms) if has_content else ""
            if text is None:
                continue
            total += 1
            key = rank(entry, is_dir, ext[1:]), normalized, path
            # Unlimited results retain only their rendered preview data.
            excerpt = text if limit else preview(text, terms, options) if has_content else ([], [])
            yield key, is_dir, excerpt

    sort_key = lambda record: record[0]
    shown = heapq.nsmallest(limit, candidates(), key=sort_key) if limit else sorted(candidates(), key=sort_key)
    print(quoted_name(root))
    print(f"{len(shown)} / {total} Treffer")
    for (_, _, path), is_dir, excerpt in shown:
        if limit:
            tags, lines = preview(excerpt, terms, options) if has_content else ([], [])
        else:
            tags, lines = excerpt
        mark = f"  [{', '.join(quoted_name(tag) for tag in tags)}]" if tags else ""
        label = quoted_name(path) + ("/" if is_dir else "")
        print("  " + colored(label, is_dir) + mark)
        for number, line, hit in lines:
            print(f"    {'>' if hit else ' '} {number:5}  {quoted_name(line[:100])}{'…' if len(line) > 100 else ''}")
    if options.verbose:
        print("Suchmodus: Python, ohne Symlink-Rekursion")


def main():
    mode, *args = sys.argv[1:]
    if len(args) == 2 and args[0] == "--argv":
        args = [str(arg) for arg in json.loads(base64.b64decode(args[1]))]
    tree = mode in ("t", "tt")
    if not args or args[0] in HELPS:
        print(help_text(tree))
        return 0
    try:
        options = Options(mode, args)
        if tree:
            list_tree(options)
        else:
            search(options)
    except (OSError, ValueError) as error:
        print(f"{mode}: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
DOTFILES_PY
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
unalias reload 2>/dev/null
_reload_dependencies() {
  local tool selected check
  local -a available=() missing=()
  local -a checks=(
    'python3|py, i, f/ff, t/tt' 'git|Git, Prompt' 'jq|JSON'
    'pygmentize|YAML' 'mdcat|Markdown' 'less|JSON/YAML-Pager'
    'fzf|optionale Fuzzy-Suche' 'claude|cc' 'opencode|oc'
    'awk|i' 'du|i' 'readlink|i'
    'uname|Plattformerkennung'
  )
  if [[ -r ~/.zshrc.extra ]]; then
    checks+=('cat|lokale Profileinstellungen')
  fi
  if (( $+functions[sbdeploy] )); then
    checks+=('curl|sbdeploy-Prüfung')
  fi
  for check in "${checks[@]}"; do
    tool="${check%%|*}"
    if whence -p "$tool" >/dev/null 2>&1; then
      available+=("$tool")
    else
      missing+=("$tool — ${check#*|}")
    fi
  done

  if _find_rg >/dev/null 2>&1; then
    available+=(rg)
  else
    missing+=('rg — optionales ripgrep')
  fi
  if selected=$(whence -p fd 2>/dev/null) || selected=$(whence -p fdfind 2>/dev/null); then
    available+=("${selected:t}")
  else
    missing+=('fd oder fdfind — optionale fzf-Dateisuche')
  fi
  for tool in zsh/stat zsh/datetime zsh/terminfo; do
    if zmodload -e "$tool"; then
      available+=("$tool")
    else
      missing+=("$tool — Zsh-Modul")
    fi
  done
  if [[ -r "$ZSH/oh-my-zsh.sh" ]] && (( $+functions[_omz_source] )); then
    available+=(oh-my-zsh)
  else
    missing+=('oh-my-zsh — Prompt und Completion')
  fi
  if (( $+functions[_zsh_autosuggest_start] )); then
    available+=(zsh-autosuggestions)
  else
    missing+=('zsh-autosuggestions — Eingabevorschläge')
  fi
  if (( _hss_loaded )); then
    available+=(zsh-history-substring-search)
  else
    missing+=('zsh-history-substring-search — Verlaufssuche per Pfeiltasten')
  fi

  if (( ${#available} )); then
    printf '✓ %s\n' "${available[@]}"
  fi
  if (( ${#missing} )); then
    printf '✗ %s\n' "${missing[@]}"
  fi
}

reload() {
  local reload_profile="${ZDOTDIR:-$HOME}/.zshrc"
  local extra="$HOME/.zshrc.extra"
  local load_status=0
  if [[ ! -f "$reload_profile" || ! -r "$reload_profile" ]]; then
    print -u2 -r -- "Reload fehlgeschlagen: keine lesbare Datei unter $reload_profile"
    return 1
  fi
  if ! command zsh -fn "$reload_profile"; then
    print -u2 -r -- "Reload fehlgeschlagen: Syntaxfehler in $reload_profile"
    return 1
  fi
  if [[ -r "$extra" && -f "$extra" ]] && ! command zsh -fn "$extra" >/dev/null 2>&1; then
    print -u2 -r -- "Reload fehlgeschlagen: Syntaxfehler in $extra"
    return 1
  fi
  source "$reload_profile" || load_status=$?
  if (( load_status )); then
    print -u2 -r -- "Reload fehlgeschlagen: $reload_profile meldet Exitcode $load_status."
    if [[ -n ${_dotfiles_extra_status:-} ]]; then
      print -u2 -r -- "  .zshrc.extra: $_dotfiles_extra_status"
    fi
    return $load_status
  fi
  rehash
  print -r -- "✓ $reload_profile"
  if [[ "$_dotfiles_extra_status" == geladen ]]; then
    print -r -- "✓ .zshrc.extra"
  else
    print -r -- "  .zshrc.extra: $_dotfiles_extra_status"
  fi
  if [[ "$_dotfiles_prompt_status" == aktiv ]]; then
    print -r -- "✓ ${(V)_dotfiles_prompt_name}"
  else
    print -r -- "  .zshrc.local: $_dotfiles_prompt_status"
  fi
  _reload_dependencies
}
alias cl=clear
alias cc=claude
alias oc=opencode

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
typeset -g _dotfiles_extra_status='fehlt (optional)'
_dotfiles_extra_rc=0
if [[ -e ~/.zshrc.extra || -L ~/.zshrc.extra ]]; then
  if [[ ! -f ~/.zshrc.extra || ! -r ~/.zshrc.extra ]]; then
    _dotfiles_extra_status='keine lesbare Datei'
    _dotfiles_extra_rc=1
  elif [[ ! -s ~/.zshrc.extra ]]; then
    _dotfiles_extra_status='leer'
  elif source ~/.zshrc.extra; then
    _dotfiles_extra_status='geladen'
  else
    _dotfiles_extra_rc=$?
    _dotfiles_extra_status="Laden fehlgeschlagen (Exitcode $_dotfiles_extra_rc)"
  fi
fi
return $_dotfiles_extra_rc
