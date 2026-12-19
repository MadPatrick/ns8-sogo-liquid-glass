#!/bin/bash
# SOGo "Liquid Glass" theme - remove it from a NethServer 8 SOGo module.
#
# Usage (as root on the NS8 node):
#   ./uninstall.sh [MODULE_ID] [BACKUP_DIR]
#
# Without BACKUP_DIR the theme is simply removed. With BACKUP_DIR (made by
# install.sh) the files that existed before the install are put back.
set -euo pipefail

MOD=${1:-$(ls -d /home/sogo[0-9]* 2>/dev/null | head -1 | xargs -r basename || true)}
BK=${2:-}
[ "$(id -u)" = 0 ] || { echo "Run as root on the NS8 node." >&2; exit 1; }
[ -n "$MOD" ] && [ -d "/home/$MOD/.config/state" ] || { echo "SOGo module not found (try: ./uninstall.sh sogo1)" >&2; exit 1; }

STATE=/home/$MOD/.config/state
DROPIN=/home/$MOD/.config/systemd/user/sogo-app.service.d/liquid-glass.conf
TPL=$STATE/templates/sogo.conf.local

rm -f "$DROPIN" "$STATE/liquid-glass-logo.svg"
if [ -n "$BK" ]; then
  [ -d "$BK" ] || { echo "backup dir not found: $BK" >&2; exit 1; }
  [ -f "$BK/sogo.conf.local" ] && cp -a "$BK/sogo.conf.local" "$TPL"
  [ -f "$BK/liquid-glass.conf" ] && cp -a "$BK/liquid-glass.conf" "$DROPIN"
  [ -f "$BK/liquid-glass-logo.svg" ] && cp -a "$BK/liquid-glass-logo.svg" "$STATE/"
  if [ -f "$BK/custom_theme.js" ]; then cp -a "$BK/custom_theme.js" "$STATE/custom_theme.js"; else rm -f "$STATE/custom_theme.js"; fi
else
  [ -f "$TPL" ] && sed -i '/^[[:space:]]*SOGoUIAdditionalJSFiles = (js\/custom_theme\.js);[[:space:]]*$/d' "$TPL"
  rm -f "$STATE/custom_theme.js"
fi

runagent -m "$MOD" systemctl --user daemon-reload
runagent -m "$MOD" systemctl --user restart sogo
echo "Liquid Glass theme removed from $MOD. Reload SOGo in your browser (Ctrl+F5)."
