#!/usr/bin/env bash
set -Eeuo pipefail
trap 'rc=$?; echo "vm.sh:$LINENO failed (exit $rc)" >&2' ERR
umask 077
mp="/mnt/c/Program Files/Multipass/bin/multipass.exe"
vm=ssed-taskflow
key="$HOME/.ssh/ssed_taskflow"
mkdir -p "$HOME/.ssh"
[[ -f "$key" ]] || ssh-keygen -q -t ed25519 -N '' -f "$key"
inventory=$("$mp" list --format json </dev/null)
if ! jq -e --arg vm "$vm" '.list[]|select(.name==$vm)' <<<"$inventory" >/dev/null; then
  read -rp 'Create dedicated VM, install Docker and UFW inside it and allow SSH and HTTP? Type YES: ' answer
  [[ $answer == YES ]] || exit 1
  "$mp" launch 24.04 --name "$vm" --cpus 2 --memory 2G --disk 8G
  touch reports/vm-owned
  "$mp" exec "$vm" -- touch /home/ubuntu/.ssed-taskflow
else
  [[ -f reports/vm-owned ]] || { echo 'VM name already in use'; exit 1; }
  if ! jq -e --arg vm "$vm" '.list[]|select(.name==$vm and .state=="Running")' <<<"$inventory" >/dev/null; then "$mp" start "$vm"; fi
fi
"$mp" exec "$vm" -- test -f /home/ubuntu/.ssed-taskflow || { echo 'Existing VM is not managed by this script'; exit 1; }
ip=$("$mp" info "$vm" --format json | jq -er --arg vm "$vm" '.info[$vm].ipv4[0]' | tr -d '\r')
"$mp" exec "$vm" -- bash -c 'grep -qxF "$1" ~/.ssh/authorized_keys || echo "$1" >> ~/.ssh/authorized_keys' _ "$(cat "$key.pub")"
"$mp" exec "$vm" -- sudo bash -ec '
if ! docker compose version >/dev/null 2>&1; then
  apt-get update
  apt-get install -y docker.io docker-compose-v2 ufw
fi
systemctl enable --now docker
usermod -aG docker ubuntu
ufw default deny incoming
ufw allow OpenSSH
ufw allow 80/tcp
ufw --force enable
ufw status'
"$mp" exec "$vm" -- cat /etc/ssh/ssh_host_ed25519_key.pub | tr -d '\r' | awk -v ip="$ip" '{print ip,$1,$2}' > reports/vm-host
transport=()
if ! nc -zw2 "$ip" 22; then
  transport=(-o "ProxyCommand=node.exe vm-ssh.cjs %h")
fi
sshcmd=(ssh "${transport[@]}" -i "$key" -o UserKnownHostsFile=reports/vm-host -o StrictHostKeyChecking=yes -o ConnectTimeout=10 "ubuntu@$ip")
tar cf - docker-compose.yml backend/db/init.sql | "${sshcmd[@]}" 'mkdir -p taskflow && cd taskflow && tar xf -'
ssh "${transport[@]}" -i "$key" -o UserKnownHostsFile=reports/vm-host -o StrictHostKeyChecking=yes -o ExitOnForwardFailure=yes -R 127.0.0.1:5000:127.0.0.1:5000 "ubuntu@$ip" bash -se <<'REMOTE'
cd taskflow
umask 077
if [ ! -f .env ]; then
  printf 'POSTGRES_PASSWORD=%s\nJWT_SECRET=%s\nWEB_BIND=0.0.0.0\n' "$(openssl rand -hex 32)" "$(openssl rand -hex 32)" > .env
fi
docker compose pull
docker compose up -d --no-recreate --no-build --wait
docker compose ps
REMOTE
if (( ${#transport[@]} )); then
  curl.exe -fsS --max-time 10 "http://$ip/health"
else
  curl -fsS --max-time 10 "http://$ip/health"
fi
if [[ -f verify.local.env && ! -f reports/vm-config-owned ]]; then echo 'Preserving existing verify.local.env. Review before running.'; exit 1; fi
touch reports/vm-config-owned
cp verify.env verify.local.env
printf '\nVM_PUBLIC_IP="%s"\nVM_SSH_KEY="%s"\n' "$ip" "$key" >> verify.local.env
