#!/usr/bin/env bash
# Use only when mirrored WSL cannot route to the Multipass guest.
set -euo pipefail
cd "$(dirname "$0")"
export TASKFLOW_LINK=1
ip=$(awk 'NR==1 {print $1}' reports/vm-host)
[[ $ip =~ ^10\.97\.[012]\.[0-9]+$ && -f reports/vm-owned ]]
if nc -zw2 "$ip" 22; then exec "$@"; fi
root_ip() { wsl.exe -d "$WSL_DISTRO_NAME" -u root --exec /usr/sbin/ip "$@" </dev/null; }
root_ip tuntap add dev ssedlink mode tun user "$(id -u)"
cleanup() {
  if [[ -n ${linkpid:-} ]]; then kill "$linkpid" 2>/dev/null || true; fi
  root_ip tuntap del dev ssedlink mode tun
}
trap cleanup EXIT
root_ip addr add 192.0.2.1 peer "$ip/32" dev ssedlink
root_ip link set ssedlink up
python3 vm-link.py "$ip" local &
linkpid=$!
for i in {1..15}; do
  if curl -fsS --max-time 2 "http://$ip/health"; then
    echo
    "$@"
    exit 0
  fi
  kill -0 "$linkpid"
  sleep 1
done
exit 1
