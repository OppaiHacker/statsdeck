#!/usr/bin/env bash
# statsdeck installer.
#   ./install.sh                  link config, write config.json, start service
#   ./install.sh --monitor DP-2   pick the monitor without asking
#   ./install.sh --uninstall      stop service, remove link (config.json stays)
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"
link="$cfg_home/quickshell/statsdeck"
conf="$cfg_home/statsdeck/config.json"
unit="$cfg_home/systemd/user/statsdeck.service"
monitor=""

say() { printf '\033[1;36m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }

while [ $# -gt 0 ]; do
    case "$1" in
        --monitor) monitor="${2:?--monitor needs a name, e.g. DP-2}"; shift 2 ;;
        --uninstall)
            systemctl --user disable --now statsdeck.service 2>/dev/null || true
            rm -f "$unit" && systemctl --user daemon-reload
            [ -L "$link" ] && rm "$link"
            say "Removed. Settings kept in $conf"
            exit 0 ;;
        -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
        *) warn "unknown option: $1"; exit 1 ;;
    esac
done

# ---------- dependencies ----------
qs="$(command -v qs || command -v quickshell || true)"
[ -n "$qs" ] || { warn "quickshell is not installed (Arch: pacman -S quickshell)"; exit 1; }
for tool in nvidia-smi vnstat headsetcontrol magick gsettings ip df top setpriv; do
    command -v "$tool" >/dev/null || warn "optional: $tool not found, its part of the deck stays empty"
done
fc-list : family | grep -i "JetBrainsMono Nerd Font" >/dev/null || warn "font JetBrainsMono Nerd Font not found (ttf-jetbrains-mono-nerd)"
fc-list : family | grep -i "Fira Sans" >/dev/null || warn "font Fira Sans not found (ttf-fira-sans)"

# ---------- config link ----------
mkdir -p "$(dirname "$link")"
if [ -e "$link" ] && [ ! -L "$link" ]; then
    warn "$link exists and is not a link, leaving it alone"; exit 1
fi
ln -sfn "$repo" "$link"
say "Linked $link -> $repo"

# ---------- settings ----------
if [ ! -f "$conf" ]; then
    mkdir -p "$(dirname "$conf")"
    cp "$repo/config.example.json" "$conf"
    if [ -z "$monitor" ] && [ -t 0 ] && command -v hyprctl >/dev/null; then
        mapfile -t mons < <(hyprctl monitors -j | python3 -c 'import json,sys
for m in json.load(sys.stdin): print(m["name"], f"{m[\"width\"]}x{m[\"height\"]}", m["description"])')
        echo "Which monitor gets the deck?"
        echo "  0) auto (every monitor but the largest)"
        for i in "${!mons[@]}"; do echo "  $((i + 1))) ${mons[$i]}"; done
        read -rp "Number [0]: " n
        [ -n "${n:-}" ] && [ "$n" -gt 0 ] 2>/dev/null && monitor="${mons[$((n - 1))]%% *}"
    fi
    say "Wrote $conf"
fi
if [ -n "$monitor" ]; then
    python3 - "$conf" "$monitor" <<'EOF'
import json, sys
p, m = sys.argv[1], sys.argv[2]
c = json.load(open(p))
c["monitor"] = m
json.dump(c, open(p, "w"), indent=2, ensure_ascii=False)
EOF
    say "Monitor: $monitor"
fi

# ---------- autostart ----------
mkdir -p "$(dirname "$unit")"
cat > "$unit" <<EOF
[Unit]
Description=statsdeck hardware deck (quickshell)
PartOf=graphical-session.target
After=graphical-session.target

[Service]
ExecStart=$qs -c statsdeck
Restart=on-failure
RestartSec=3

[Install]
WantedBy=graphical-session.target
EOF
systemctl --user daemon-reload
if systemctl --user is-active -q graphical-session.target; then
    systemctl --user enable --now statsdeck.service
    systemctl --user restart statsdeck.service
    say "Running. Edit $conf, changes apply live."
else
    systemctl --user enable statsdeck.service
    warn "graphical-session.target is not active in this session."
    warn "Start it from your compositor instead, e.g. Hyprland: exec-once = $qs -c statsdeck"
fi
