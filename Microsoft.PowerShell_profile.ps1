#Requires -Version 7.2
# PowerShell profile — PowerShell 7.2+ in Windows Terminal.
# Two parts: (1) personal helper functions, (2) zsh-style aliases/commands
# ported for parity with the dev-bootcamp zsh setup. All ported commands were
# verified working under real pwsh on this machine.

# ===========================================================================
# Personal helper functions
# ===========================================================================

function tten { & "$HOME\bin\tten.ps1" @args }
function ttde { & "$HOME\bin\ttde.ps1" @args }
function gst  { & git status }
function gic  { & git clone @args}


function tailnet   { & "C:\Users\v\Documents\lib\llama_monitor\tailnet.ps1" }
function hardfetch { & "C:\Users\v\Documents\lib\hardfetch\bin\hardfetch.exe" @args}
function ept { python C:\Users\v\Documents\lib\scripts\export_to_phone.py @args }

# cd ohne Argument -> nach ~/Documents
if (Get-Alias cd -ErrorAction SilentlyContinue) { Remove-Item Alias:cd -Force }
function cd {
    if ($args.Count -eq 0) { Set-Location "$HOME\Documents\lib" }
    else { Set-Location @args }
}

# -- ops -- ollama ps plus
function ops { python C:\Users\v\documents\lib\ops-llama-ps\ops.py @args }

# -- ssdm -- ssh unraid sata drives info
function ssdm { ssh unraid 'ts=$(date "+%H:%M %d.%m"); for d in /dev/sd[a-z]; do t=$(smartctl -A "$d" 2>/dev/null | awk "/Temperature_Celsius/{print \$10}"); model=$(smartctl -i "$d" 2>/dev/null | awk -F": " "/Device Model/{print \$2}"); [ -n "$t" ] && echo "[$ts] $d ($model): ${t}C"; done' }

# -- wt -- whats running
function wt { python C:\Users\v\Documents\lib\wt-whats-running\wt.py @args }

# -- psmux sessions (kein Socket pro Name; $Name ist der Session-Name) --
function tn {
    param(
        [Parameter(Position = 0)]
        [string]$Name
    )

    if (-not $Name) {
        # Ohne Parameter: erste freie Nummer auf Default-Socket (N+1).
        $Name = '1'
        $i = 1
        while ($true) {
            psmux has-session -t $Name 2>$null
            if ($LASTEXITCODE -ne 0) { break }
            $i++
            $Name = "$i"
        }
        psmux new-session -s $Name -- pwsh -NoLogo
    }
    else {
        # psmux hat einen einzigen Server, keine Sockets. $Name ist nur der Session-Name.
        psmux has-session -t $Name 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Session '$Name' existiert bereits."
            return
        }
        psmux new-session -s $Name -- pwsh -NoLogo
    }
}

function ta {
    param(
        [Parameter(Position = 0)]
        [string]$Name
    )

    $raw = psmux ls -F '#{session_name}|#{session_windows}|#{session_created}|#{session_last_attached}|#{session_attached}' 2>$null
    if (-not $raw) {
        Write-Host 'Keine psmux-Sessions gefunden.'
        return
    }
    $sessions = @($raw)
    for ($k = 0; $k -lt $sessions.Count; $k++) {
        $parts = $sessions[$k] -split '\|'
        $created = [DateTimeOffset]::FromUnixTimeSeconds([long]$parts[2]).LocalDateTime.ToString('HH:mm dd.MM')
        $last = [DateTimeOffset]::FromUnixTimeSeconds([long]$parts[3]).LocalDateTime.ToString('HH:mm dd.MM')
        $att = if ($parts[4] -eq '1') { 'aktiv' } else { "zuletzt $last" }
        Write-Host ("  [{0}] {1}  ({2} Fenster, erstellt {3}, {4})" -f ($k + 1), $parts[0], $parts[1], $created, $att)
    }
    $choice = Read-Host ("Session wählen [1-{0}]" -f $sessions.Count)
    if (-not $choice) { $choice = '1' }
    $idx = 0
    if (-not [int]::TryParse($choice, [ref]$idx) -or $idx -lt 1 -or $idx -gt $sessions.Count) {
        Write-Host 'Ungültige Auswahl.'
        return
    }
    $target = ($sessions[$idx - 1] -split '\|')[0]
    psmux attach -t $target
}

function tl {
    param(
        [Parameter(Position = 0)]
        [string]$Name
    )

    # psmux kennt kein -L-Socket-Konzept; Sessions sind global.
    # Optionaler Parameter wird als Session-Name-Filter benutzt.
    $raw = psmux ls -F '#{session_name}|#{session_windows}|#{session_created}|#{session_attached}' 2>$null
    if (-not $raw) { Write-Host 'Keine psmux-Sessions gefunden.'; return }

    $found = $false
    foreach ($line in @($raw)) {
        $parts = $line -split '\|'
        if ($PSBoundParameters.ContainsKey('Name') -and $parts[0] -ne $Name) { continue }
        $found = $true
        $created = [DateTimeOffset]::FromUnixTimeSeconds([long]$parts[2]).LocalDateTime.ToString('HH:mm dd.MM')
        $att = if ($parts[3] -eq '1') { 'aktiv' } else { 'detached' }
        Write-Host ("{0}  ({1} Fenster, erstellt {2}, {3})" -f $parts[0], $parts[1], $created, $att)
    }
    if (-not $found) { Write-Host "Keine psmux-Session namens '$Name'." }
}

function tk {
    param(
        [Parameter(Position = 0)]
        [string]$Name = 'main'
    )

    # psmux kennt nur einen Server; der Parameter wird fuer Rueckwaertskompatibilitaet
    # weiterhin akzeptiert (Aufruf 'tk' oder 'tk -Name main' bleiben gueltig).
    if ($Name -ne 'main' -and $Name -ne 'default') {
        Write-Warning "psmux hat keinen Socket '$Name'; 'tk' beendet alle Sessions."
    }
    psmux kill-server
}

# ===========================================================================
# zsh-style aliases & commands (ported for parity — verified under pwsh)
# ===========================================================================

# ---------------------------------------------------------------------------
# Color helper (parity with zsh's 256-color palette; requires ANSI host)
# ---------------------------------------------------------------------------

$Script:ExtColors = @{}
$Script:ExtColorKeys = @{
    'py' = '214'; 'js' = '227'; 'jsx' = '227'; 'ts' = '75'; 'tsx' = '75'; 'go' = '80'; 'rs' = '209';
    'c' = '111'; 'cpp' = '111'; 'h' = '111'; 'java' = '173'; 'rb' = '203'; 'php' = '140';
    'sh' = '150'; 'zsh' = '150'; 'ps1' = '150'; 'psm1' = '150';
    'md' = '114'; 'txt' = '81';
    'json' = '141'; 'jsonl' = '141';
    'yaml' = '208'; 'yml' = '208';
    'xml' = '172'; 'html' = '172'; 'toml' = '179'; 'csv' = '37';
    'png' = '213'; 'jpg' = '213'; 'jpeg' = '213'; 'gif' = '213'; 'svg' = '213'; 'webp' = '213'; 'ico' = '213'; 'bmp' = '213'; 'tiff' = '213';
    'mp4' = '207'; 'mov' = '207'; 'avi' = '207'; 'mkv' = '207'; 'webm' = '207'; 'flv' = '207'; 'wmv' = '207'; 'm4v' = '207';
    'zip' = '203'; 'tar' = '203'; 'gz' = '203'; 'rar' = '203'; '7z' = '203'; 'bz2' = '203';
    'exe' = '150'; 'cmd' = '150'; 'bat' = '150'
}
foreach ($k in $Script:ExtColorKeys.Keys) { $Script:ExtColors[$k] = $Script:ExtColorKeys[$k] }

function Get-TypeColor {
    param([Parameter(Mandatory)][string]$Path, [bool]$IsDir = $false)
    if ($IsDir) { return '34' } # blue (dirs stay simple)
    $ext = [System.IO.Path]::GetExtension($Path).TrimStart('.').ToLower()
    if ($ext) { $c = $Script:ExtColors[$ext]; if ($c) { return $c } }
    return '255'
}

function Write-Colored {
    param([string]$Text, [string]$Code)
    # Raw ANSI escapes so the exact 256-color codes match the zsh version 1:1.
    $esc = [char]27
    "$esc[38;5;${Code}m${Text}${esc}[0m"
}

# f / ff / t / tt share the parser and walker with Zsh.
function Find-DotfilesPython {
    $pythonNames = if ($IsWindows) { 'python', 'python3' } else { 'python3', 'python' }
    Get-Command $pythonNames -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
}

function Invoke-DotfilesFs {
    param([string]$Mode, [object[]]$Arguments)
    $python = Find-DotfilesPython
    if (-not $python) { Write-Error 'f/ff/t/tt benötigen Python 3.'; return }
    # Native argument forwarding on Unix can expand a literal *.
    $json = ConvertTo-Json -InputObject @($Arguments) -Compress
    $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))
    $OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $source = @'
# Keep this block identical to those in Zsh and the other PowerShell profile.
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
'@
    $source | & $python.Source -X utf8 - $Mode --argv $encoded
}

function f  { Invoke-DotfilesFs f $args }
function ff { Invoke-DotfilesFs ff $args }
function t  { Invoke-DotfilesFs t $args }
function tt { Invoke-DotfilesFs tt $args }

# ---------------------------------------------------------------------------
# i — path info: absolute/relative, type, size, timestamps, ACL owner.
# NOTE: Windows/NTFS has no direct equivalent of Unix "ctime" (metadata-changed
# timestamp) exposed via standard APIs — that field is omitted, not faked.
#
# Struktur-ID (Verzeichnis): MD5 über RelPfad|Länge|mtime-ticks aller Einträge.
# Kein Inhalt wird gelesen. Erkennt Struktur- und Metadatenänderungen.
#
# Fingerprint (Datei): SHA256 über die Dateigröße als uint64 little-endian,
# danach bei bis einschließlich 192 KiB der vollständige Inhalt, sonst genau
# drei Blöcke à 64 KiB bei Offset 0, floor((Größe-65536)/2) und Größe-65536.
# Pfad, Name, Endung und Zeitstempel sind nicht Teil des Hash-Eingangs.
# Angezeigt werden die ersten 15 Hex-Zeichen (60 Bit) des vollen SHA256.
#
# GRENZE: Gleicher Fingerprint heißt gleiche Größe und gleiche Stichproben, nicht
# garantiert identischen vollständigen Inhalt. Änderungen außerhalb der drei
# Stichproben können unentdeckt bleiben. Der Fingerprint ist eine Duplikat- und
# Änderungserkennung, keine Integritätsprüfung gegenüber Dritten.
# Gleiche Structure-ID heißt gleiche Pfad-/Größen-/Zeitstempelstruktur, nicht
# gleichen Inhalt.
# ---------------------------------------------------------------------------

function i {
    param([string]$TargetPath = '.')
    if (-not (Test-Path -LiteralPath $TargetPath)) {
        Write-Host "i: '$TargetPath' does not exist"
        return
    }
    $item = Get-Item -LiteralPath $TargetPath -Force
    $abs = $item.FullName
    $rel = Resolve-Path -Relative -LiteralPath $TargetPath

    $type = if ($item.PSIsContainer) { 'directory' }
            elseif ($item.LinkType) { "symlink -> $($item.Target)" }
            else { 'file' }

    $size =
        if ($item.PSIsContainer) {
            $bytes = (Get-ChildItem -LiteralPath $abs -Recurse -File -Force -ErrorAction SilentlyContinue |
                      Measure-Object -Property Length -Sum).Sum
            if (-not $bytes) { $bytes = 0 }
            Format-Bytes $bytes
        } else {
            Format-Bytes $item.Length
        }

    $owner = (Get-Acl -LiteralPath $abs).Owner

    # Structure-ID (Verzeichnis) bzw. Fingerprint (Datei) — siehe Kopfkommentar.
    if ($item.PSIsContainer) {
        try {
            # Kein Inhalt gelesen. Struktur-Hash über RelPfad|Länge|mtime-ticks aller
            # Einträge: erkennt Struktur- und Metadatenänderungen, keine Inhaltsänderung.
            $seed = (Get-ChildItem -LiteralPath $abs -Recurse -Force -ErrorAction SilentlyContinue |
                      Sort-Object FullName |
                      ForEach-Object { "$($_.FullName.Substring($abs.Length))|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" }) -join "`n"
            $md5 = [Security.Cryptography.MD5]::Create()
            try {
                $sid = ([BitConverter]::ToString($md5.ComputeHash([Text.Encoding]::UTF8.GetBytes($seed))) -replace '-', '').ToLowerInvariant()
                $sidNote = 'MD5 structure (path|size|mtime), kein Inhalts-Fingerprint'
            } finally { $md5.Dispose() }
        } catch {
            $sid = "unavailable: $($_.Exception.Message)"
            $sidNote = ''
        }
    } else {
        try {
            $fileSize = [long]$item.Length
            # Hash-Eingang: Dateigröße als uint64 little-endian, danach Inhalt bzw.
            # drei Blöcke à 64 KiB bei Offset 0, floor((size-65536)/2), size-65536.
            # Pfad, Name, Endung und Zeitstempel gehören nicht in den Eingang.
            $fp = [Security.Cryptography.IncrementalHash]::CreateHash([Security.Cryptography.HashAlgorithmName]::SHA256)
            try {
                $sizeBytes = [byte[]]::new(8)
                $u = [uint64]$fileSize
                for ($b = 0; $b -lt 8; $b++) { $sizeBytes[$b] = [byte](($u -shr (8 * $b)) -band 0xFF) }
                $fp.AppendData($sizeBytes)

                $stream = [IO.File]::Open($abs, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
                try {
                    if ($fileSize -le 192KB) {
                        # <=192 KiB: vollständiger Inhalt, max. 192 KiB im Speicher.
                        $all = [byte[]]::new([int]$fileSize)
                        $gotAll = 0
                        while ($gotAll -lt $all.Length) {
                            $n = $stream.Read($all, $gotAll, $all.Length - $gotAll)
                            if ($n -le 0) { throw "unexpected EOF at $gotAll, size $fileSize" }
                            $gotAll += $n
                        }
                        $fp.AppendData($all, 0, $gotAll)
                    } else {
                        $block = [byte[]]::new(65536)
                        $mid = [long][Math]::Floor(($fileSize - 65536) / 2)
                        foreach ($offset in [long]0, $mid, ($fileSize - 65536)) {
                            [void]$stream.Seek($offset, [IO.SeekOrigin]::Begin)
                            $got = 0
                            while ($got -lt 65536) {
                                $n = $stream.Read($block, $got, 65536 - $got)
                                if ($n -le 0) { throw "unexpected EOF at $($offset + $got), size $fileSize" }
                                $got += $n
                            }
                            $fp.AppendData($block, 0, $got)
                        }
                    }
                } finally { $stream.Dispose() }

                $fingerprint = ([BitConverter]::ToString($fp.GetHashAndReset()) -replace '-', '').ToLowerInvariant().Substring(0, 15)
            } finally { $fp.Dispose() }
        } catch {
            $fingerprint = "unavailable: $($_.Exception.Message)"
        }
    }

    Write-Host (Write-Colored "Name:     " '36') $item.Name
    Write-Host (Write-Colored "Type:     " '36') $type
    if (-not $item.PSIsContainer) { Write-Host (Write-Colored "Ext:      " '36') $item.Extension }
    Write-Host (Write-Colored "Path:     " '36') "$abs"
    Write-Host (Write-Colored "Relative: " '36') "$rel"
    Write-Host (Write-Colored "Size:     " '36') "$size"
    Write-Host (Write-Colored "Owner:    " '36') "$owner"
    Write-Host (Write-Colored "Modified: " '36') "$($item.LastWriteTime)"
    Write-Host (Write-Colored "Created:  " '36') "$($item.CreationTime)"
    Write-Host (Write-Colored "Accessed: " '36') "$($item.LastAccessTime)"
    if ($item.PSIsContainer) {
        if ($sidNote) { Write-Host (Write-Colored "Structure-ID: " '36') "$sid  ($sidNote)" }
        else { Write-Host (Write-Colored "Structure-ID: " '36') "$sid" }
    } else {
        Write-Host (Write-Colored "Fingerprint: " '36') "$fingerprint"
    }
}

function Format-Bytes {
    param([long]$Bytes)
    # InvariantCulture: sonst liefert de-DE "2,0K" statt "2.0K".
    $inv = [cultureinfo]::InvariantCulture
    if ($Bytes -lt 1KB) { return "${Bytes}B" }
    if ($Bytes -lt 1MB) { return ($Bytes / 1KB).ToString('N1', $inv) + 'K' }
    if ($Bytes -lt 1GB) { return ($Bytes / 1MB).ToString('N1', $inv) + 'M' }
    return ($Bytes / 1GB).ToString('N1', $inv) + 'G'
}

# ---------------------------------------------------------------------------
# ll — colorized long listing (non-recursive), same color scheme as f/ff/t
# ---------------------------------------------------------------------------

function ll {
    $dirsOnly = $false
    $Dir = '.'
    if ($args.Count -gt 0 -and $args[0] -eq '*') {
        $dirsOnly = $true
        if ($args.Count -gt 1) { $Dir = $args[1] }
    }
    elseif ($args.Count -gt 0) { $Dir = $args[0] }

    if (-not (Test-Path -LiteralPath $Dir -PathType Container)) {
        Write-Host "ll: '$Dir' is not a directory"
        return
    }
    $items = Get-ChildItem -LiteralPath $Dir -Force |
        Where-Object { -not $_.Name.StartsWith('.') } |
        Where-Object { -not $dirsOnly -or $_.PSIsContainer } |
        Sort-Object Name
    foreach ($item in $items) {
        $size = if ($item.PSIsContainer) { '' } else { Format-Bytes $item.Length }
        $mtime = $item.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
        $color = Get-TypeColor $item.FullName -IsDir $item.PSIsContainer
        $name = if ($item.PSIsContainer) { "$($item.Name)\" } else { $item.Name }
        $meta = "{0,-6} {1,8}  {2}" -f $item.Mode, $size, $mtime
        Write-Host (Write-Colored $meta '242') "  $(Write-Colored $name $color)"
    }
}

# ---------------------------------------------------------------------------
# catmd / catm — markdown/json/jsonl/yaml viewer (reuses cross-platform tools:
# jq, mdcat, pygmentize; falls back to Get-Content when a tool is missing).
# NOTE: mdcat/pygmentize strip all styling when stdout is a pipe — that's why
# --ansi (mdcat) forces colors even when captured, and YAML runs uncaptured
# straight to the console. Paging uses native Out-Host -Paging (no `less` on
# Windows).
# ---------------------------------------------------------------------------

function Invoke-CatMdImpl {
    param([bool]$Paginate)
    if ($args.Count -eq 0) { Write-Host "usage: catm/catmd <file>"; return }
    $FilePath = $args[0]
    if (-not (Test-Path -LiteralPath $FilePath)) { Write-Host "catm: '$FilePath' not found"; return }

    $output = $null
    if ($FilePath -match '\.jsonl?$') {
        if (Get-Command jq -ErrorAction SilentlyContinue) {
            try { $output = jq -C . $FilePath 2>$null } catch { $output = $null }
        }
        if ($null -eq $output) { $output = Get-Content $FilePath }
    }
    elseif ($FilePath -match '\.ya?ml$') {
        if (-not $Paginate -and (Get-Command pygmentize -ErrorAction SilentlyContinue)) {
            & pygmentize -l yaml -O style=monokai $FilePath
            return
        }
        $output = Get-Content $FilePath
    }
    else {
        if (Get-Command mdcat -ErrorAction SilentlyContinue) {
            # --ansi erzwingt Styling auch bei Pipe-Ausgabe, --columns 0 deaktiviert
            # Hard-Wrapping (das Terminal soft-wrappt selbst).
            try { $output = mdcat --ansi --columns 0 $FilePath 2>$null } catch { $output = $null }
        }
        if ($null -eq $output) { $output = Get-Content $FilePath }
    }

    if ($Paginate) {
        # Out-Host -Paging blockiert bei umgeleitetem stdin (Jobs/CI) -> dort dumps.
        if ([Console]::IsInputRedirected) { $output }
        else {
            # Q-Quit des Pagers wirft OperationStopped -> still schlucken, kein roter Error.
            try { $output | Out-Host -Paging }
            catch [System.Management.Automation.OperationStoppedException] { }
            catch [System.Management.Automation.PipelineStoppedException] { }
        }
    } else {
        $output
    }
}

function catm  { Invoke-CatMdImpl -Paginate $false @args }
function catmd { Invoke-CatMdImpl -Paginate $true  @args }

# ---------------------------------------------------------------------------
# cath — progress.html viewer (ausnahmslos für progress.html-Struktur optimiert:
# template.html mit h1/h2/h3, li.ok/todo/warn, code, table). Gibt nur
# formatierten Text aus (Dump, kein Paging, pipe-fähig). Ohne Argument wird
# './progress.html' gelesen, sonst der übergebene Pfad.
# NOTE: CSS ::before-Symbole (✓/→/⚠) stehen nicht im Source -> aus Klasse injiziert.
# Farben via Write-Colored (ANSI, pipe-safe wie mdcat --ansi): Datum grau,
# h1 weiß, h2 cyan, h3 hellgrau, ✓ grün, → gelb, ⚠ rot, • grau, `code` petrol.
# ---------------------------------------------------------------------------

function cath {
    $FilePath = if ($args.Count -eq 0) { './progress.html' } else { $args[0] }
    if (-not (Test-Path -LiteralPath $FilePath)) { Write-Host "cath: '$FilePath' not found"; return }
    $t = Get-Content -LiteralPath $FilePath -Raw -Encoding utf8
    $t = [regex]::Replace($t, '(?si)<(script|style).*?</\1>', '')
    $m = [regex]::Match($t, '(?si)<body[^>]*>(.*)</body>')
    if ($m.Success) { $t = $m.Groups[1].Value }
    $t = [regex]::Replace($t, '(?si)<code[^>]*>(.*?)</code>', { param($mm) '`' + $mm.Groups[1].Value + '`' })
    $t = [regex]::Replace($t, '(?i)</?(thead|tbody|table)[^>]*>', "`n")
    $t = [regex]::Replace($t, '(?i)</tr\s*>', "`n")
    $t = [regex]::Replace($t, '(?i)<tr[^>]*>', '')
    $t = [regex]::Replace($t, '(?i)</(th|td)\s*>', ' | ')
    $t = [regex]::Replace($t, '(?i)<(th|td)[^>]*>', '')
    $t = [regex]::Replace($t, '(?i)<div[^>]*class="date"[^>]*>', "`n")
    $t = [regex]::Replace($t, '(?i)<h1[^>]*>', "`n`n# ")
    $t = [regex]::Replace($t, '(?i)<h2[^>]*>', "`n`n## ")
    $t = [regex]::Replace($t, '(?i)<h3[^>]*>', "`n`n### ")
    $t = [regex]::Replace($t, '(?i)</(h1|h2|h3|div|p|ul|ol|table)[^>]*>', "`n")
    $t = [regex]::Replace($t, '(?i)<br\s*/?>', "`n")
    $t = [regex]::Replace($t, '(?i)<p[^>]*>', "`n")
    $t = [regex]::Replace($t, '(?i)<li[^>]*class="ok"[^>]*>', "`n  ✓ ")
    $t = [regex]::Replace($t, '(?i)<li[^>]*class="todo"[^>]*>', "`n  → ")
    $t = [regex]::Replace($t, '(?i)<li[^>]*class="warn"[^>]*>', "`n  ⚠ ")
    $t = [regex]::Replace($t, '(?i)<li[^>]*>', "`n  • ")
    $t = [regex]::Replace($t, '(?i)</li\s*>', '')
    $t = [regex]::Replace($t, '(?i)</?ul[^>]*>', "`n")
    $t = [regex]::Replace($t, '<[^>]+>', '')
    $t = [System.Net.WebUtility]::HtmlDecode($t)
    $lines = $t -split "`n" | ForEach-Object { $_.TrimEnd() }
    $out = @()
    $blank = 0
    foreach ($ln in $lines) {
        $trimmed = $ln.Trim()
        if ($trimmed -match '\|') {
            $trimmed = $trimmed -replace '\s*\|\s*$', ''
            $trimmed = $trimmed -replace '\s*\|\s*', ' | '
        }
        if ($trimmed -eq '') { $blank++; if ($blank -le 1 -and $out.Count -gt 0) { $out += '' } ; continue }
        $blank = 0
        $out += $trimmed
    }
    while ($out.Count -gt 0 -and $out[0] -eq '') { if ($out.Count -eq 1) { $out = @() } else { $out = $out[1..($out.Count-1)] } }
    while ($out.Count -gt 0 -and $out[-1] -eq '') { if ($out.Count -eq 1) { $out = @() } else { $out = $out[0..($out.Count-2)] } }
    # CLI-Formatierung: ANSI via Write-Colored (pipe-safe wie mdcat --ansi).
    # Fett statt Größe: ANSI kennt keine Schriftgröße pro Zeile
    # (Terminal-Grid = eine Größe; Zoom wirkt global). h1 daher fett.
    $e = [char]27
    # Status-Symbole stehen nach Trim() am Zeilenanfang ohne Einzug.
    $fmt = @()
    foreach ($ln in $out) {
        if ($ln -eq '') { $fmt += ''; continue }
        if ($ln -match '^### ') { $fmt += Write-Colored $ln '249'; continue }
        if ($ln -match '^## ') { $fmt += Write-Colored $ln '75'; continue }
        if ($ln -match '^# ') { $fmt += "$e[1;38;5;15m$ln$e[0m"; continue }
        if ($ln -match '^Protokoll zuletzt') { $fmt += Write-Colored $ln '242'; continue }
        if ($ln -match '^✓ ') { $fmt += (Write-Colored '✓ ' '114') + [regex]::Replace($ln.Substring(2), '`[^`]+`', { param($mm) Write-Colored $mm.Value '81' }); continue }
        if ($ln -match '^→ ') { $fmt += (Write-Colored '→ ' '214') + [regex]::Replace($ln.Substring(2), '`[^`]+`', { param($mm) Write-Colored $mm.Value '81' }); continue }
        if ($ln -match '^⚠ ') { $fmt += (Write-Colored '⚠ ' '203') + [regex]::Replace($ln.Substring(2), '`[^`]+`', { param($mm) Write-Colored $mm.Value '81' }); continue }
        if ($ln -match '^• ') { $fmt += (Write-Colored '• ' '242') + [regex]::Replace($ln.Substring(2), '`[^`]+`', { param($mm) Write-Colored $mm.Value '81' }); continue }
        $fmt += [regex]::Replace($ln, '`[^`]+`', { param($mm) Write-Colored $mm.Value '81' })
    }
    $fmt
}

# ---------------------------------------------------------------------------
# Aliases
# ---------------------------------------------------------------------------

Set-Alias -Name cl  -Value Clear-Host
Set-Alias -Name cc -Value claude
Set-Alias -Name oc -Value opencode
if (Get-Command python -ErrorAction SilentlyContinue) { Set-Alias -Name py -Value python }

function Invoke-ProfileDependencyCheck {
    param([string]$ProfilePath)

    $checks = [ordered]@{
        git = 'gst'
        python = 'py, ept, ops, wt'
        jq = 'JSON-Farben'
        pygmentize = 'YAML-Farben'
        mdcat = 'Markdown-Darstellung'
        claude = 'cc'
        opencode = 'oc'
        rg = 'optionales ripgrep'
        fzf = 'optionale Fuzzy-Suche'
        ssh = 'ssdm'
        psmux = 'tn, ta, tl, tk'
    }
    $available = [System.Collections.Generic.List[string]]::new()
    $missing = [System.Collections.Generic.List[string]]::new()
    foreach ($tool in $checks.Keys) {
        if (Get-Command $tool -CommandType Application -ErrorAction SilentlyContinue) {
            $available.Add($tool)
        }
        else {
            $missing.Add("$tool — $($checks[$tool])")
        }
    }
    $python = Find-DotfilesPython
    if ($python) {
        if (-not $available.Contains('python') -or $python.Name -notin 'python', 'python.exe') {
            $available.Add($python.Name)
        }
    }
    else { $missing.Add('Python 3 — f/ff und t/tt') }
    $finder = Get-Command fd, fdfind -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($finder) { $available.Add($finder.Name) }
    else { $missing.Add('fd oder fdfind — optionale Dateisuche') }
    if ($IsWindows) {
        if (Get-Module -Name Microsoft.WinGet.CommandNotFound) {
            $available.Add('Microsoft.WinGet.CommandNotFound')
        }
        else {
            $missing.Add('Microsoft.WinGet.CommandNotFound — optionale Befehlsvorschläge')
        }
        $helperPaths = [ordered]@{
            tten = "$HOME\bin\tten.ps1"
            ttde = "$HOME\bin\ttde.ps1"
            tailnet = 'C:\Users\v\Documents\lib\llama_monitor\tailnet.ps1'
            hardfetch = 'C:\Users\v\Documents\lib\hardfetch\bin\hardfetch.exe'
            ept = 'C:\Users\v\Documents\lib\scripts\export_to_phone.py'
            ops = 'C:\Users\v\documents\lib\ops-llama-ps\ops.py'
            wt = 'C:\Users\v\Documents\lib\wt-whats-running\wt.py'
            curfew = 'C:\Users\v\curfew.ps1'
        }
        foreach ($helperName in $helperPaths.Keys) {
            if (Test-Path -LiteralPath $helperPaths[$helperName] -PathType Leaf) {
                $available.Add($helperName)
            }
            else {
                $missing.Add("$helperName — Datei fehlt: $($helperPaths[$helperName])")
            }
        }
    }
    Write-Host "✓ $ProfilePath"
    foreach ($item in $available) { Write-Host "✓ $item" }
    foreach ($item in $missing) { Write-Host "✗ $item" }
}

function Invoke-Reload {
    $reloadPath = [string]$PROFILE
    if (-not (Test-Path -LiteralPath $reloadPath -PathType Leaf)) {
        Write-Error "Profil fehlt: $reloadPath"
        return
    }
    $parseTokens = $null
    $parseErrors = $null
    $profileAst = [System.Management.Automation.Language.Parser]::ParseFile(
        $reloadPath, [ref]$parseTokens, [ref]$parseErrors
    )
    if ($parseErrors.Count) {
        Write-Error "Profil nicht geladen: $($parseErrors[0].Message)"
        return
    }
    . $reloadPath

    # Dot-sourcing inside a function creates local definitions. Publish profile
    # commands so the reloaded definitions remain available at the prompt.
    foreach ($statement in $profileAst.EndBlock.Statements) {
        if ($statement -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
            $statement.Name -notlike '*:*') {
            $functionItem = Get-Command $statement.Name -CommandType Function
            Set-Item -LiteralPath "Function:global:$($statement.Name)" -Value $functionItem.ScriptBlock
        }
    }
    foreach ($aliasName in 'cl', 'cc', 'oc', 'py', 'reload') {
        $aliasItem = Get-Alias -Name $aliasName -ErrorAction SilentlyContinue
        if ($aliasItem) { Set-Alias -Scope Global -Name $aliasName -Value $aliasItem.Definition }
    }
    Invoke-ProfileDependencyCheck -ProfilePath $reloadPath
}
Set-Alias -Name reload -Value Invoke-Reload

function ..  { Set-Location .. }
function ... { Set-Location ..\.. }
function .... { Set-Location ..\..\.. }

function l {
    $dirsOnly = $false
    $Dir = '.'
    if ($args.Count -gt 0 -and $args[0] -eq '*') {
        $dirsOnly = $true
        if ($args.Count -gt 1) { $Dir = $args[1] }
    }
    elseif ($args.Count -gt 0) { $Dir = $args[0] }

    if (-not (Test-Path -LiteralPath $Dir -PathType Container)) {
        Write-Host "l: '$Dir' is not a directory"
        return
    }
    Get-ChildItem -LiteralPath $Dir -Force |
        Where-Object { -not $dirsOnly -or $_.PSIsContainer } |
        Sort-Object Name |
        Format-Table Mode, LastWriteTime, @{Name = 'Size'; Expression = { Format-Bytes $_.Length } }, Name -AutoSize
}

# ===========================================================================
# Host / module setup
# ===========================================================================

# PowerToys CommandNotFound module (optional: fehlt es, laeuft das Profil weiter).
# Nur "nicht gefunden" wird still geschluckt; ein vorhandenes, aber kaputtes
# Modul ist ein echter Fehler und wird gemeldet.
try {
    Import-Module -Name Microsoft.WinGet.CommandNotFound -ErrorAction Stop
}
catch [System.IO.FileNotFoundException] {
    Write-Verbose "Microsoft.WinGet.CommandNotFound nicht gefunden, uebersprungen."
}
catch {
    Write-Warning "Microsoft.WinGet.CommandNotFound vorhanden, aber nicht ladbar: $($_.Exception.Message)"
}

# autocd: a bare path changes directory (like zsh `setopt autocd`).
# Chains any pre-existing CommandNotFound handler (e.g. PowerToys suggestions).
if (-not $Script:AutocdRegistered) {
    function global:__autocdNoop { }
    $Script:AutocdNoop = Get-Command __autocdNoop
    $Script:PrevCommandNotFound = $ExecutionContext.SessionState.InvokeCommand.CommandNotFoundAction
    $ExecutionContext.SessionState.InvokeCommand.CommandNotFoundAction = {
        param($Name, $EventArgs)
        if (Test-Path -LiteralPath $Name -ErrorAction SilentlyContinue) {
            Set-Location -LiteralPath $Name
            $EventArgs.StopSearch = $true
            $EventArgs.Command = $Script:AutocdNoop
            return
        }
        if ($Script:PrevCommandNotFound) { $Script:PrevCommandNotFound.Invoke($null, $EventArgs) }
    }
    $Script:AutocdRegistered = $true
}
# >>> curfew (Nachtmodus-Steuerung)
function curfew {
    & 'C:\Users\v\curfew.ps1' @args
}
# <<< curfew

# -- nikl -- beendet Gaming-/Socialprozesse, meldet was lief und was nicht
function nikl {
    $targets = @('cs2.exe', 'discord.exe', 'brave.exe', 'steam.exe', 'steamhelper.exe')
    foreach ($t in $targets) {
        $base = $t -replace '\.exe$', ''
        $procs = @(Get-Process -Name $base -ErrorAction SilentlyContinue)
        if ($procs.Count -eq 0) {
            Write-Host ("{0,-16} nicht am Laufen" -f $t)
            continue
        }
        $ok = $true
        $err = $null
        foreach ($p in $procs) {
            try { Stop-Process -Id $p.Id -Force } catch { $ok = $false; $err = $_.Exception.Message }
        }
        $state = if ($ok) { 'OK - beendet' } else { "FEHLER - nicht beendet ($err)" }
        Write-Host ("{0,-16} {1}  ({2} Prozess(e))" -f $t, $state, $procs.Count)
    }
}
# <<< nikl
