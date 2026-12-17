#!/usr/bin/env bash
# Restart only previously provisioned resources. Preserve container identities.
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:$PATH"
[[ -s reports/cluster.uid && -f reports/vm-owned && -f reports/compose-owned && -s .env ]]
docker compose -f docker-compose.yml -f compose.registry.yml -f compose.monitoring.yml start postgres redis
docker compose -f docker-compose.yml -f compose.registry.yml -f compose.monitoring.yml start backend frontend registry node-exporter cadvisor prometheus grafana
if [[ -s terraform/terraform.tfstate ]] && terraform -chdir=terraform state list | grep -Fx 'docker_container.frontend'; then
  docker start ssed-tf-postgres ssed-tf-redis ssed-tf-backend ssed-tf-frontend
fi
mp=$(command -v multipass.exe)
if ! "$mp" list --format json | jq -e 'any(.list[]; .name=="ssed-taskflow" and .state=="Running")' >/dev/null; then
  "$mp" start ssed-taskflow
fi
"$mp" exec ssed-taskflow -- bash -ec 'test -f ~/.ssed-taskflow && cd ~/taskflow && docker compose start'
ip=$("$mp" info ssed-taskflow --format json | jq -er '.info["ssed-taskflow"].ipv4[0]' | tr -d '\r')
if [[ $ip != "$(awk 'NR==1 {print $1}' reports/vm-host)" ]]; then
  echo 'VM address changed. Run bash vm.sh to refresh the pinned host key and verification configuration.'
  exit 1
fi
minikube status -p ssed-lab >/dev/null || minikube start -p ssed-lab --driver=docker --cpus=2 --memory=3072
kubectl config use-context ssed-lab
[[ $(kubectl get ns default -o jsonpath='{.metadata.uid}') == "$(cat reports/cluster.uid)" ]]
for ns in default ssed-demo; do
  kubectl -n "$ns" rollout status deploy/ssed-frontend --timeout=180s
done
curl -fsS --retry 10 --retry-all-errors --retry-delay 2 http://127.0.0.1/health
curl -fsS --retry 10 --retry-all-errors --retry-delay 2 http://127.0.0.1:3002/api/health
