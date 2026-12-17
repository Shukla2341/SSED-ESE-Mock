#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")"
umask 077
mkdir -p reports
exec 9>>reports/deploy.lock
flock -n 9 || { echo 'Another deployment is running'; exit 1; }
log=reports/deploy-$(date +%Y%m%d-%H%M%S)-$$.log
exec > >(tee -a "$log") 2>&1
stage=preflight
trap 'echo "Stopped at $stage, line $LINENO. See $log and rerun after correction."' ERR
echo "TaskFlow $(date -Is) | $PWD | $log"
for script in setup-and-deploy.sh prerequisites.sh lab.sh vm.sh run-verification.sh; do bash -n "$script"; done
source ./prerequisites.sh
git show HEAD:verify.sh | diff --strip-trailing-cr -q - verify.sh
[[ -f .env ]] || node secrets.cjs
grep -Eq '^POSTGRES_PASSWORD=[A-Za-z0-9_-]+$' .env && grep -Eq '^JWT_SECRET=.+' .env || { echo 'Check .env format. Preserve existing credentials.'; exit 1; }
[[ -z ${WEB_BIND:-} && -z ${COMPOSE_FILE:-} && -z ${COMPOSE_PROJECT_NAME:-} ]] || { echo 'Unset conflicting Compose overrides for this shell'; exit 1; }
case $(docker context inspect --format '{{.Endpoints.docker.Host}}') in
  unix://*) ;;
  *) echo 'Select local Docker Desktop integration first'; exit 1 ;;
esac
[[ -z ${DOCKER_HOST:-} || $DOCKER_HOST == unix://* ]] || exit 1
dc=(docker compose -f docker-compose.yml -f compose.registry.yml -f compose.monitoring.yml)
"${dc[@]}" config -q
project=$("${dc[@]}" config --format json | jq -er .name)
echo "Docker project $project"
for mapping in 80:frontend 3000:closed 3002:grafana 5000:registry 8082:terraform 8085:cadvisor 9090:prometheus 9100:node-exporter 18888:grader; do
  port=${mapping%:*}
  service=${mapping#*:}
  owners=$(docker ps --format '{{.ID}} {{.Ports}}' | awk -v p=":$port->" 'index($0,p){print $1}')
  if [[ -n $owners ]]; then
    for cid in $owners; do
      if [[ $service == terraform && -s terraform/terraform.tfstate && $(docker inspect -f '{{.Name}}' "$cid") == /ssed-tf-frontend ]]; then continue; fi
      [[ $service != closed && $service != grader && $(docker inspect -f '{{index .Config.Labels "com.docker.compose.project"}}' "$cid") == "$project" && $(docker inspect -f '{{index .Config.Labels "com.docker.compose.service"}}' "$cid") == "$service" ]] || { echo "Docker port $port conflict"; exit 1; }
    done
  elif timeout 2 bash -c "exec 3<>/dev/tcp/127.0.0.1/$port" 2>/dev/null; then
    echo "Port $port already in use. No process stopped."; exit 1
  fi
done
if [[ ! -f reports/compose-owned ]]; then
  prior=$(docker ps -aq --filter "label=com.docker.compose.project=$project")
  vols=$(docker volume ls -q --filter "label=com.docker.compose.project=$project")
  if [[ -n $prior$vols ]]; then
    docker ps -a --filter "label=com.docker.compose.project=$project"
    echo "$vols"
    approve 'Confirm these existing Compose resources belong to this assignment and can be reused.'
  fi
  for image in localhost:5000/ssed-frontend:{1,2}.0.0 localhost:5000/ssed-backend:1.0.0; do
    if docker image inspect "$image" >/dev/null 2>&1; then approve "Allow rebuilding the existing assignment tag $image?"; fi
  done
  touch reports/compose-owned
fi
run_stage() {
  stage=$1
  echo "=== $(date -Is) $stage ==="
  if [[ -s reports/$stage.ok && -s verify.local.env && $REUSE_IMAGES == yes && $stage == lab2 ]] && "$mp" info ssed-taskflow --format json | jq -e '.info["ssed-taskflow"].state=="Running"' >/dev/null && bash run-verification.sh lab2; then
    echo 'Reused verified VM'
  else
    bash lab.sh "$stage"
  fi
  date -Is > "reports/$stage.ok"
}
fingerprint=$(find frontend backend -type f ! -path '*/node_modules/*' ! -path '*/dist/*' -print0 | sort -z | xargs -0 sha256sum | sha256sum)
export REUSE_IMAGES=no
if [[ -s reports/images.sha && $(cat reports/images.sha) == "$fingerprint" ]] && docker image inspect localhost:5000/ssed-{frontend,backend}:1.0.0 >/dev/null 2>&1; then
  export REUSE_IMAGES=yes
fi
run_stage lab1
run_stage publish
echo "$fingerprint" > reports/images.sha
run_stage lab2
run_stage lab3
stage=cluster
previous=$(kubectl config current-context 2>/dev/null || true)
if [[ -n $previous && $previous != ssed-lab ]]; then
  approve "Switch kubectl from $previous to the local ssed-lab profile?"
fi
if ! minikube status -p ssed-lab >/dev/null 2>&1; then
  minikube start -p ssed-lab --driver=docker --cpus=2 --memory=3072
fi
kubectl config use-context ssed-lab
kubectl get nodes
uid=$(kubectl get namespace default -o jsonpath='{.metadata.uid}')
if [[ ! -s reports/cluster.uid || $(cat reports/cluster.uid) != "$uid" ]]; then
  existing=$(kubectl -n default get -f k8s --ignore-not-found -o name)
  secret=$(kubectl -n default get secret taskflow-auth --ignore-not-found -o name)
  demo=$(kubectl get ns ssed-demo --ignore-not-found -o name)
  [[ -z $existing$secret$demo ]] || { echo "Existing resources conflict: $existing $secret $demo. No changes made to them."; exit 1; }
  echo "$uid" > reports/cluster.uid
fi
run_stage lab4
run_stage lab5
run_stage lab6
stage=final
bash run-verification.sh all
echo "Review grader totals including skips in reports. Execution log: $log"
