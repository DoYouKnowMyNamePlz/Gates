#!/usr/bin/env bash
# Gates for KDE — installer for the Plasma 6 Desktop Containment.
#
# Usage:
#   ./install.sh                 Install/upgrade the KPackage and activate it as the desktop containment
#   ./install.sh --install-only  Install/upgrade the KPackage only
#   ./install.sh --activate      Switch desktop containments to Gates (makes a backup first)
#   ./install.sh --deactivate    Restore the desktop containment backup
#   ./install.sh --uninstall     Deactivate (if needed) and remove the KPackage
#   ./install.sh --status        Show package, activation, and backup status
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ID="com.github.DoYouKnowMyNamePlz.gates"
PKG="$HERE/plasma-containment/$ID"
CONFIG="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
BACKUP_DIR="$HOME/.config/gates-kde"
BACKUP="$BACKUP_DIR/plasma-appletsrc.before-activation.backup"
PLASMA_UNITS="plasma-plasmashell.service"

die() { echo "Error: $*" >&2; exit 1; }

require_tools() {
    command -v kpackagetool6 >/dev/null 2>&1 || die "kpackagetool6 not found. Install the KDE Plasma 6 workspace packages first."
    command -v python3 >/dev/null 2>&1 || die "python3 is required."
}

restart_plasma() {
    if systemctl --user is-active --quiet "$PLASMA_UNITS" 2>/dev/null; then
        systemctl --user reset-failed "$PLASMA_UNITS" 2>/dev/null || true
        systemctl --user restart "$PLASMA_UNITS"
    elif command -v plasmashell >/dev/null 2>&1; then
        nohup plasmashell --replace >/dev/null 2>&1 &
    else
        echo "Note: plasma-plasmashell is not running; the change will apply on next login." >&2
    fi
}

is_installed() {
    kpackagetool6 --type Plasma/Applet --show "$ID" >/dev/null 2>&1
}

install_package() {
    require_tools
    [ -f "$PKG/metadata.json" ] || die "Package not found at $PKG"
    if is_installed; then
        kpackagetool6 --type Plasma/Applet --upgrade "$PKG" >/dev/null
        echo "Upgraded $ID"
    else
        kpackagetool6 --type Plasma/Applet --install "$PKG" >/dev/null
        echo "Installed $ID"
    fi
}

activate() {
    require_tools
    is_installed || die "$ID is not installed. Run ./install.sh --install-only first."
    [ -f "$CONFIG" ] || die "Plasma config not found at $CONFIG"

    mkdir -p "$BACKUP_DIR"
    if [ ! -f "$BACKUP" ]; then
        cp -a "$CONFIG" "$BACKUP"
        echo "Saved desktop containment backup to $BACKUP"
    fi

    python3 - "$CONFIG" "$ID" <<'PY'
import pathlib, re, sys

config = pathlib.Path(sys.argv[1])
plugin_id = sys.argv[2]
lines = config.read_text(encoding="utf-8").splitlines()
out = []
in_desktop = False
found = 0
changed = 0
section_re = re.compile(r"^\[Containments\]\[[^\]]+\]$")

for line in lines:
    s = line.strip()
    if s.startswith("[") and s.endswith("]"):
        in_desktop = bool(section_re.match(s))
    if in_desktop and s.startswith("plugin="):
        found += 1
        value = s.split("=", 1)[1]
        if value in ("org.kde.plasma.folder", "org.kde.desktopcontainment"):
            line = "plugin=" + plugin_id
            changed += 1
        elif value == plugin_id:
            changed += 1
    out.append(line)

if found == 0:
    raise SystemExit("No Plasma desktop containment found in " + str(config))
if changed == 0:
    raise SystemExit("No desktop containment could be switched to " + plugin_id)
config.write_text("\n".join(out) + "\n", encoding="utf-8")
print(f"Switched {changed} desktop containment(s) to {plugin_id}")
PY
    restart_plasma
    echo "Activated Gates. Open the desktop right-click menu to add your first gate."
}

deactivate() {
    [ -f "$BACKUP" ] || die "No backup found at $BACKUP"
    [ -f "$CONFIG" ] || die "Plasma config not found at $CONFIG"
    cp -a "$BACKUP" "$CONFIG"
    echo "Restored original desktop containments from $BACKUP"
    restart_plasma
}

uninstall_all() {
    require_tools
    if [ -f "$CONFIG" ] && grep -q "^plugin=$ID$" "$CONFIG" && [ -f "$BACKUP" ]; then
        deactivate
    fi
    if is_installed; then
        kpackagetool6 --type Plasma/Applet --remove "$ID" >/dev/null
        echo "Removed $ID"
    else
        echo "$ID is not installed"
    fi
}

status() {
    if is_installed; then
        echo "Package: installed ($ID)"
    else
        echo "Package: not installed ($ID)"
    fi
    if [ -f "$CONFIG" ]; then
        python3 - "$CONFIG" "$ID" <<'PY'
import pathlib, re, sys
config = pathlib.Path(sys.argv[1])
plugin_id = sys.argv[2]
active = []
section = None
for line in config.read_text(encoding="utf-8").splitlines():
    s = line.strip()
    m = re.match(r"^\[Containments\]\[([^\]]+)\]$", s)
    if m:
        section = m.group(1)
    elif s.startswith("plugin=") and s.split("=", 1)[1] == plugin_id and section:
        active.append(section)
print("Active desktop containment(s): " + (", ".join(active) if active else "none"))
PY
    fi
    echo "Backup: $([ -f "$BACKUP" ] && echo "$BACKUP" || echo "none")"
}

case "${1:-}" in
    ""|--install)
        install_package
        activate
        ;;
    --install-only)
        install_package
        ;;
    --activate)
        activate
        ;;
    --deactivate)
        deactivate
        ;;
    --uninstall)
        uninstall_all
        ;;
    --status)
        status
        ;;
    -h|--help)
        sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
        ;;
    *)
        echo "Unknown option: $1" >&2
        sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//' >&2
        exit 2
        ;;
esac
