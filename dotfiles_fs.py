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
