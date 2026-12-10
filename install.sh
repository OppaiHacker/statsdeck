#!/usr/bin/env bash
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
        -h|--help)
            echo "usage: install.sh [--monitor NAME] [--uninstall]"
            echo "  --monitor DP-2   put the deck on this output without asking"
            echo "  --uninstall      stop the service and remove the link, config.json stays"
            exit 0 ;;
        *) warn "unknown option: $1"; exit 1 ;;
    esac
done

qs="$(command -v qs || command -v quickshell || true)"
[ -n "$qs" ] || { warn "quickshell is not installed (Arch: pacman -S quickshell)"; exit 1; }
for tool in nvidia-smi vnstat headsetcontrol magick gsettings ip df top setpriv; do
    command -v "$tool" >/dev/null || warn "optional: $tool not found, its part of the deck stays empty"
done
fc-list : family | grep -i "JetBrainsMono Nerd Font" >/dev/null || warn "font JetBrainsMono Nerd Font not found (ttf-jetbrains-mono-nerd)"
fc-list : family | grep -i "Fira Sans" >/dev/null || warn "font Fira Sans not found (ttf-fira-sans)"

mkdir -p "$(dirname "$link")"
if [ -e "$link" ] && [ ! -L "$link" ]; then
    warn "$link exists and is not a link, leaving it alone"; exit 1
fi
ln -sfn "$repo" "$link"
say "Linked $link -> $repo"

if [ ! -f "$conf" ]; then
    mkdir -p "$(dirname "$conf")"
    cp "$repo/config.example.json" "$conf"
    say "Wrote $conf"
fi
if [ -z "$monitor" ] && [ -t 0 ] && command -v hyprctl >/dev/null; then
    current="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("monitor", "auto"))' "$conf")"
    mapfile -t mons < <(hyprctl monitors -j | python3 -c 'import json,sys
for m in json.load(sys.stdin): print(m["name"], "%dx%d" % (m["width"], m["height"]), m["description"])')
    echo "Which monitor gets the deck? Now: $current"
    echo "  0) auto (first monitor that is not the largest)"
    for i in "${!mons[@]}"; do echo "  $((i + 1))) ${mons[$i]}"; done
    read -rp "Number, Enter keeps $current: " n
    if [ "${n:-}" = 0 ]; then
        monitor=auto
    elif [ -n "${n:-}" ] && [ "$n" -gt 0 ] 2>/dev/null && [ "$n" -le "${#mons[@]}" ]; then
        monitor="${mons[$((n - 1))]%% *}"
    fi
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
