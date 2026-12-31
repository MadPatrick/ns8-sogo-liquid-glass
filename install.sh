#!/bin/bash
# SOGo "Liquid Glass" theme - installer for the NethServer 8 (NS8) SOGo module.
#
# Usage (as root on the NS8 node):
#   ./install.sh [MODULE_ID] [--logo /path/to/logo.svg] [--default dark|light|original|auto]
#   DRY_RUN=1 ./install.sh [MODULE_ID]      # only show what would happen
#
# MODULE_ID defaults to the first SOGo module found (sogo1, sogo2, ...).
# --default sets the theme for users who have not chosen one in
# Preferences > General > Theme (default: light).
#
# What it does (idempotent, safe to run again after "git pull"):
#   1. backs up the files it touches to <state>/liquid-glass-backup-<date>/
#   2. copies custom_theme.js into the module state directory
#   3. adds a systemd drop-in (sogo-app.service.d/liquid-glass.conf) that copies
#      the theme into the running container after every (re)start, so the theme
#      survives module updates (ExecStart itself is not overridden)
#   4. adds SOGoUIAdditionalJSFiles = (js/custom_theme.js); to sogo.conf.local
#   5. restarts SOGo
set -euo pipefail

DRY_RUN=${DRY_RUN:-0}
MOD=""
LOGO=""
DEFAULT_THEME=light
while [ $# -gt 0 ]; do
  case "$1" in
    --logo) LOGO=${2:?--logo needs a file}; shift 2 ;;
    --default) DEFAULT_THEME=${2:?--default needs dark, light, original or auto}; shift 2 ;;
    -h|--help) sed -n '2,23p' "$0"; exit 0 ;;
    *) MOD=$1; shift ;;
  esac
done

run() { if [ "$DRY_RUN" = 1 ]; then echo "[dry-run] $*"; else "$@"; fi; }

[ "$(id -u)" = 0 ] || { echo "Run as root on the NS8 node." >&2; exit 1; }
command -v runagent >/dev/null || { echo "runagent not found: this installer is for NethServer 8. See README for other SOGo installs." >&2; exit 1; }

if [ -z "$MOD" ]; then
  MOD=$(ls -d /home/sogo[0-9]* 2>/dev/null | head -1 | xargs -r basename || true)
fi
[ -n "$MOD" ] && [ -d "/home/$MOD/.config/state" ] || { echo "SOGo module not found (try: ./install.sh sogo1)" >&2; exit 1; }

HERE=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
SRC=$HERE/custom_theme.js
STATE=/home/$MOD/.config/state
DROPIN_DIR=/home/$MOD/.config/systemd/user/sogo-app.service.d
DROPIN=$DROPIN_DIR/liquid-glass.conf
TPL=$STATE/templates/sogo.conf.local
WSR=/usr/lib/GNUstep/SOGo/WebServerResources
BK=$STATE/liquid-glass-backup-$(date +%Y%m%d-%H%M%S)

[ -f "$SRC" ] || { echo "custom_theme.js not found next to install.sh" >&2; exit 1; }
case "$DEFAULT_THEME" in dark|light|original|auto) ;; *) echo "--default must be dark, light, original or auto" >&2; exit 1 ;; esac
grep -q "^var PDB_DEFAULT_THEME=" "$SRC" || { echo "custom_theme.js has no PDB_DEFAULT_THEME line" >&2; exit 1; }
if [ -n "$LOGO" ]; then
  [ -f "$LOGO" ] || { echo "logo file not found: $LOGO" >&2; exit 1; }
  case "$LOGO" in *.svg) ;; *) echo "logo must be an .svg file" >&2; exit 1 ;; esac
fi

echo "Installing Liquid Glass theme into module $MOD"

# 1. backup
run mkdir -p "$BK"
for f in "$STATE/custom_theme.js" "$TPL" "$DROPIN" "$STATE/liquid-glass-logo.svg"; do
  [ -e "$f" ] && run cp -a "$f" "$BK/"
done
# NS8 runs "chown -R" as the module user on ~/.config during a module update, which
# fails on anything owned by root. Also repairs backups made by older versions.
run find "$STATE" -maxdepth 1 -type d -name 'liquid-glass-backup-*' -exec chown -hR "$MOD:$MOD" {} +
echo "Backup: $BK"

# 2. theme file
echo "Default theme (users without their own choice): $DEFAULT_THEME"
if [ "$DRY_RUN" = 1 ]; then
  echo "[dry-run] install $SRC as $STATE/custom_theme.js with: var PDB_DEFAULT_THEME='$DEFAULT_THEME';"
else
  TMPJS=$(mktemp)
  sed "s/^var PDB_DEFAULT_THEME=.*/var PDB_DEFAULT_THEME='$DEFAULT_THEME';/" "$SRC" > "$TMPJS"
  install -o "$MOD" -g "$MOD" -m 0644 "$TMPJS" "$STATE/custom_theme.js"
  rm -f "$TMPJS"
fi
[ -n "$LOGO" ] && run install -o "$MOD" -g "$MOD" -m 0644 "$LOGO" "$STATE/liquid-glass-logo.svg"

# 3. systemd drop-in
CONTENT="[Service]
# Added by sogo-liquid-glass install.sh - copies the theme into the container after each start
ExecStartPost=-/usr/bin/podman cp $STATE/custom_theme.js sogo-app:$WSR/js/custom_theme.js"
if [ -n "$LOGO" ] || [ -f "$STATE/liquid-glass-logo.svg" ]; then
  CONTENT="$CONTENT
ExecStartPost=-/usr/bin/podman cp $STATE/liquid-glass-logo.svg sogo-app:$WSR/img/sogo-full.svg"
fi
if [ "$DRY_RUN" = 1 ]; then
  echo "[dry-run] write $DROPIN:"; echo "$CONTENT" | sed 's/^/    /'
else
  mkdir -p "$DROPIN_DIR"
  printf '%s\n' "$CONTENT" > "$DROPIN"
  chown -R "$MOD:$MOD" "$DROPIN_DIR"
fi

# 4. SOGoUIAdditionalJSFiles in sogo.conf.local
if [ ! -f "$TPL" ]; then
  run runagent -m "$MOD" cp ../templates/sogo.conf ./templates/sogo.conf.local
fi
if [ "$DRY_RUN" = 1 ] && [ ! -f "$TPL" ]; then
  echo "[dry-run] add SOGoUIAdditionalJSFiles = (js/custom_theme.js); to $TPL"
elif grep -q 'SOGoUIAdditionalJSFiles' "$TPL"; then
  if grep -q 'SOGoUIAdditionalJSFiles.*custom_theme\.js' "$TPL"; then
    echo "sogo.conf.local already loads js/custom_theme.js"
  else
    echo "WARNING: $TPL already has SOGoUIAdditionalJSFiles without custom_theme.js." >&2
    echo "         Add js/custom_theme.js to that list yourself, then restart: runagent -m $MOD systemctl --user restart sogo" >&2
  fi
else
  if [ "$DRY_RUN" = 1 ]; then
    echo "[dry-run] add SOGoUIAdditionalJSFiles = (js/custom_theme.js); before the last } of $TPL"
  else
    tac "$TPL" | awk '!done && /^[[:space:]]*}[[:space:]]*$/ {print; print "    SOGoUIAdditionalJSFiles = (js/custom_theme.js);"; done=1; next} {print}' | tac > "$TPL.new"
    grep -q 'SOGoUIAdditionalJSFiles' "$TPL.new" || { rm -f "$TPL.new"; echo "Could not find the closing } in $TPL" >&2; exit 1; }
    mv "$TPL.new" "$TPL"
    chown "$MOD:$MOD" "$TPL"
  fi
fi

# 5. restart
run runagent -m "$MOD" systemctl --user daemon-reload
run runagent -m "$MOD" systemctl --user restart sogo
if [ "$DRY_RUN" = 1 ]; then echo "Dry run finished, nothing changed."; exit 0; fi
for i in $(seq 1 30); do
  runagent -m "$MOD" systemctl --user is-active --quiet sogo-app && break
  sleep 2
done
if runagent -m "$MOD" systemctl --user is-active --quiet sogo-app \
   && runagent -m "$MOD" podman exec sogo-app grep -q pdb-liquid-glass "$WSR/js/custom_theme.js"; then
  echo "Done. Reload SOGo in your browser (Ctrl+F5)."
else
  echo "sogo-app is not running or the theme was not copied. Roll back with: ./uninstall.sh $MOD $BK" >&2
  exit 1
fi
