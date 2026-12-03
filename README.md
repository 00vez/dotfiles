# dotfiles

Portable zsh-Konfiguration für macOS, Linux, WSL2 und Termux.

## Features

Dateisuche, Verzeichnislisting, Baum-Ansicht, Metadaten, farbiges Cat —
alles als Kurzbefehle, die auf allen Plattformen identisch laufen.

## Installation

Ablauf: **1.** Pakete (je nach OS) → **2.** Oh My Zsh + Repo (alle) → **3.** Plugin (nicht macOS) → **4.** Neustart.

### 1. Pakete

#### macOS

```bash
brew install mdcat jq pygments tree fd fzf ripgrep zsh-autosuggestions zsh-history-substring-search
```

#### Debian / Ubuntu / WSL2

```bash
sudo apt install zsh git curl tree jq python3-pygments fd-find fzf ripgrep
```

Ohne sudo-Rechte: `su -` und die Befehle als root ausführen.

#### Termux

```bash
pkg install zsh git curl tree jq python fd ripgrep fzf
chsh -s zsh
```

### 2. Oh My Zsh + Repo (alle Plattformen)

```bash
RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
git clone https://github.com/00vez/dotfiles.git ~/dotfiles
cd ~/dotfiles
ln -sfn "$PWD/.zshrc" ~/.zshrc
```

Der Symlink braucht einen **absoluten** Pfad. Ein relatives Ziel wie `ln -sf .zshrc ~/.zshrc` erzeugt eine Schleife ("Too many levels of symbolic links").
Existiert `~/.oh-my-zsh` schon, bricht der Installer ab. Das ist unproblematisch, einfach überspringen.

### 3. History-Substring-Search (Linux, WSL2, Termux)

Auf macOS entfällt der Schritt, `brew` hat das Plugin bereits installiert.

```bash
git clone --depth 1 https://github.com/zsh-users/zsh-history-substring-search.git \
  ~/.oh-my-zsh/custom/plugins/zsh-history-substring-search
```

### 4. Neu starten

```bash
exec zsh -l
```

Fehlt ein Tool, meldet `f`, `t`, `i`, `catm` den passenden Install-Befehl für dein OS.


## Gerätespezifische Konfiguration

Optionale lokale Einstellungen können in `~/.zshrc.extra` hinterlegt werden.
Die Datei wird am Ende der `.zshrc` automatisch geladen, sofern sie existiert.
Dadurch lassen sich bestehende Einstellungen ergänzen oder überschreiben,
ohne die versionierte `.zshrc` zu verändern.

```bash
# Eigene Aliase
alias docker='sudo docker'

# Lokale Binaries bevorzugen (ohne doppelte PATH-Einträge)
typeset -U path
path=("$HOME/custom/bin" $path)

# Umgebungsvariablen
export EDITOR=nano
``

Änderungen werden mit `reload` übernommen. In Zsh und PowerShell lädt der Befehl
das aktive Profil neu. `✓` markiert das Profil und jedes gefundene Werkzeug.
`✗` markiert fehlende Werkzeuge und zeigt ihren Einsatzbereich. Optionale Extras dürfen fehlen. Der Check installiert keine Pakete.

Die `.zshrc.extra` liegt außerhalb des Git-Repositorys und bleibt bei
Git-Updates erhalten. Die bestehende `.zshrc.local` bleibt weiterhin
für den gerätespezifischen Prompt-Namen reserviert.

In Zsh meldet `reload` zusätzlich, ob `~/.zshrc.extra` geladen wurde, leer
ist oder fehlt. Bei `~/.zshrc.local` zeigt es den verwendeten Prompt-Namen
oder den Grund, warum keiner angezeigt wird. Die Übersicht gibt keine Werte
aus `.zshrc.extra` aus. Ein Syntaxfehler wird vor dem Laden erkannt. Meldet
die Zusatzdatei beim Laden einen Fehler, liefert `reload` ihren Exitcode.
Fehlende optionale Tools erscheinen in der Liste, während der Reload erfolgreich bleibt.

## Befehle (zsh)

| Befehl | Typ | Beschreibung |
|--------|-----|--------------|
| `f <args>` | Funktion | Dateisuche ohne versteckte Dateien |
| `ff <args>` | Funktion | Wie `f`, inkl. versteckter Dateien |
| `ll [dir]` | Funktion | Verzeichnislisting mit Größe, Datum und Farbe |
| `l [dir]` | Funktion | Gleiches Listing mit versteckten Dateien und Ordnern |
| `t` / `tt` | Funktion | Verzeichnisbaum. `tt` zeigt auch versteckte Einträge. Beide zeigen leere Ordner. |
| `i <pfad>` | Funktion | Metadaten: Typ, Größe, Rechte, Owner, mtime/ctime |
| `catmd <datei>` | Funktion | Markdown/JSON/YAML farbig via `less` |
| `catm <datei>` | Funktion | Wie `catmd`, ohne Pager |
| `py` | Alias | `python3` |
| `reload` | Funktion | Profil neu laden und Abhängigkeiten prüfen |
| `cl` | Alias | `clear` |
| `cc` / `oc` | Alias | `claude` / `opencode` (Argumente wie `-v` gehen direkt ans jeweilige CLI) |

### Gemeinsame Kurzsyntax für Zsh und PowerShell

`f`, `ff`, `t` und `tt` brauchen Python 3.8 oder neuer.
Die Befehle sind direkt im jeweiligen Profil enthalten.

| Aufruf | Bedeutung |
|---|---|
| `f` / `ff` / `t` / `tt` | Kurzhilfe, auch mit `-h` oder `--help` |
| `f report .txt .ps1 src/` | Name enthält `report`. Endung `.txt` oder `.ps1`. Suche in `src/`. |
| `ff %TODO %%Fixme` | Beide Begriffe müssen in einer Datei vorkommen. `%%` beachtet Groß-/Kleinschreibung. |
| `ff .ps1 '%def main' -2 *20` | Zwei Kontextzeilen und höchstens 20 Dateien. `*0` zeigt alle. |
| `f * src/ :2` | Nur Ordner unter `src/`, bis Tiefe 2. `:1` zeigt direkte Kinder. |
| `t .` / `tt .` | Baum mit leeren Ordnern. `tt` zeigt auch versteckte Einträge. |
| `tt * src/ :2` | Nur Ordner im Baum, bis Tiefe 2. |
| `tt . -a` | Vollständiger Baum inklusive sonst ausgeblendeter Ordner. |

Beide Bäume haben kein 100er-Limit. `:0` bedeutet unbegrenzte Tiefe. Ohne
`-a` bleiben `.git`, `node_modules`, Cache- und Build-Ordner
ausgeblendet. Verzeichnislinks und Junctions werden nicht rekursiv verfolgt.
Inhaltssuche zeigt standardmäßig bis zu 200 Dateien mit der Gesamtzahl der Treffer.
Die alten Inhaltspräfixe `,` und `,,` funktionieren weiterhin als
Übergang. `%` und `%%` lassen sich in beiden Shells direkt eingeben.

## Befehle (PowerShell, Windows)

`Microsoft.PowerShell_profile.ps1` deckt die Suche in pwsh 7 ab.

| Befehl | Beschreibung |
|--------|--------------|
| `f` / `ff` | Suche wie zsh |
| `t .` / `tt .` / `ll` / `l` | Baum / Listing / Listing inklusive versteckter Einträge |
| `i` | Metadaten |
| `catm` / `catmd` | farbiges Cat ohne/mit Pager |
| `reload` | Aktives PowerShell-Profil neu laden und Abhängigkeiten prüfen |
| `cc` / `oc` | Aliase für `claude` und `opencode`, z. B. `oc -v` |
| `..` `...` `....` | 1/2/3 Ebenen hoch |

## Hinweise

- **Reload** nach Edits: `reload`.
- **Theme:** `robbyrussell`. Andere Themes in `~/.oh-my-zsh/custom/themes/` + `ZSH_THEME` in `.zshrc`.
- **Zeilenenden:** `.zshrc` muss LF sein — `.gitattributes` erzwingt das.
- **Private PowerShell-Helpers** (`tn`, `oc`, `hardfetch` …) sind nicht portabel und nur in der Vollvariante der `.ps1`.
- **Prompt-Name:** `echo foo > ~/.zshrc.local` setzt `foo` (magenta) vor das `➜`. Datei leer oder fehlend = Standard-robbyrussell. Liegt außerhalb des Repos.
