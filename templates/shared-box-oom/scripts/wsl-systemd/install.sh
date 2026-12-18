#!/usr/bin/env bash
# install.sh: stop one OOM kill from taking down the whole WSL VM.
#
# Installs DefaultOOMPolicy=continue and an init.scope drop-in with OOMPolicy=continue,
# and turns on the persistent journal (the only place the evidence of this failure
# survives a VM restart). Run inside the distro with sudo, then `wsl --shutdown` from
# Windows, then run `sudo ./install.sh --verify`.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)

verify() {
  local ok=0 def scope
  def=$(systemctl show -p DefaultOOMPolicy --value 2>/dev/null || true)
  scope=$(systemctl show init.scope -p OOMPolicy --value 2>/dev/null || true)
  echo "DefaultOOMPolicy: ${def:-unknown}"; [ "$def" = continue ] || ok=1
  echo "init.scope OOMPolicy: ${scope:-unknown}"; [ "$scope" = continue ] || ok=1
  if [ -d /var/log/journal ]; then echo "journal: persistent"; else echo "journal: volatile"; ok=1; fi
  if pgrep -x earlyoom >/dev/null; then echo "earlyoom: running"; else echo "earlyoom: not running"; ok=1; fi
  [ $ok -eq 0 ] && echo "OK" || echo "NOT OK (if you just installed, run wsl --shutdown first)"
  return $ok
}

[ "$(id -u)" -eq 0 ] || { echo "run with sudo" >&2; exit 1; }
[ "${1:-}" = --verify ] && { verify; exit; }
[ -d /run/systemd/system ] || { echo "systemd is not running: set [boot] systemd=true in /etc/wsl.conf" >&2; exit 1; }

install -D -m 644 "$here/oom-policy.conf" /etc/systemd/system.conf.d/oom-policy.conf
install -D -m 644 "$here/init.scope-oom-policy.conf" /etc/systemd/system/init.scope.d/oom-policy.conf
mkdir -p /var/log/journal
systemd-tmpfiles --create --prefix /var/log/journal
systemctl restart systemd-journald
systemctl daemon-reload
echo "installed. Now from Windows: wsl --shutdown. Then: sudo $0 --verify"
