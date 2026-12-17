#!/usr/bin/env bash
# Run from the repository root in Ubuntu. No cleanup or destructive grader modes.
set -Eeuo pipefail
trap 'rc=$?; echo "Stage ${1:-unknown} failed at lab.sh:$LINENO (exit $rc)" >&2' ERR
umask 077
mkdir -p reports
dc=(docker compose -f docker-compose.yml -f compose.registry.yml -f compose.monitoring.yml)
grade() { bash run-verification.sh "$1"; }
cluster() {
  [[ $(kubectl config current-context) == ssed-lab ]] || { echo 'Select the ssed-lab context first'; exit 1; }
}
case "${1:-}" in
lab1)
  [[ -f .env ]] || node secrets.cjs
  docker compose config -q
  if [[ ${REUSE_IMAGES:-no} != yes ]]; then docker compose build backend frontend; fi
  docker compose up -d --no-recreate --no-build --wait
  docker compose exec -T frontend nginx -t
  docker compose exec -T frontend nginx -s reload
  curl -fsS --max-time 5 --retry 5 --retry-all-errors --retry-delay 2 http://127.0.0.1/health |
    jq -e '.status=="ok" and .postgres=="ok" and .redis=="ok"'
  if [[ ! -f reports/smoke.ok || ${REUSE_IMAGES:-no} != yes ]]; then node smoke.mjs; touch reports/smoke.ok; fi
  grade lab1 ;;
publish)
  "${dc[@]}" up -d registry
  curl -fsS --retry 10 --retry-connrefused http://127.0.0.1:5000/v2/
  docker compose push backend frontend ;;
lab2)
  bash vm.sh
  bash run-verification.sh lab2 ;;
lab3)
  POSTGRES_PASSWORD=$(sed -n 's/^POSTGRES_PASSWORD=//p' .env)
  JWT_SECRET=$(sed -n 's/^JWT_SECRET=//p' .env)
  export TF_VAR_db_password="$POSTGRES_PASSWORD" TF_VAR_jwt_secret="$JWT_SECRET"
  tf=(terraform -chdir=terraform)
  "${tf[@]}" fmt -recursive
  "${tf[@]}" init
  "${tf[@]}" validate
  "${tf[@]}" plan -out=review.tfplan
  "${tf[@]}" show -json review.tfplan | jq -e 'all(.resource_changes[]?; .change.actions == ["create"] or .change.actions == ["no-op"])' >/dev/null || { echo 'Review Terraform changes manually. Existing resources would change.'; exit 1; }
  "${tf[@]}" apply review.tfplan
  "${tf[@]}" output
  "${tf[@]}" state list
  "${tf[@]}" plan -detailed-exitcode
  curl -fsS --retry 15 --retry-all-errors --retry-delay 2 http://127.0.0.1:8082/health
  if [[ ! -f terraform/lab.auto.tfvars.json ]]; then
    echo 'Review minor change to the deployment metadata'
    "${tf[@]}" plan -var 'environment_label=verified-local' -out=label.tfplan
    "${tf[@]}" show -json label.tfplan | jq -e 'all(.resource_changes[]?; .change.actions == ["no-op"] or (.address=="terraform_data.metadata" and .change.actions==["update"]))' >/dev/null
    "${tf[@]}" apply label.tfplan
    (set -C; echo '{"environment_label":"verified-local"}' > terraform/lab.auto.tfvars.json)
    "${tf[@]}" plan -detailed-exitcode
  fi
  grade lab3 ;;
lab4)
  cluster
  for img in localhost:5000/ssed-{frontend,backend}:1.0.0 postgres:16-alpine redis:7-alpine; do minikube -p ssed-lab image load "$img"; done
  if [[ -z $(kubectl -n default get secret taskflow-auth --ignore-not-found -o name) ]]; then
    kubectl -n default create secret generic taskflow-auth --from-env-file=.env
  fi
  kubectl -n default apply --dry-run=server -f k8s
  kubectl -n default apply -f k8s
  for app in postgres redis backend frontend; do kubectl -n default rollout status deployment/ssed-$app --timeout=240s; done
  kubectl -n default get pods,svc,pvc
  grade lab4 ;;
lab5)
  cluster
  chart=helm/ssed-makeup
  helm lint --strict "$chart"
  helm template ssed-test "$chart" --set image.tag=verify-tag-999,replicaCount=7,service.port=18443 >/dev/null
  image=localhost:5000/ssed-frontend:2.0.0
  if [[ ${REUSE_IMAGES:-no} != yes ]] || ! docker image inspect "$image" >/dev/null 2>&1; then
    docker build --build-arg VERSION=2.0.0 -t "$image" frontend
  fi
  docker push "$image"
  minikube -p ssed-lab image load "$image"
  releases=$(helm list -a -n ssed-demo -o json)
  if ! jq -e 'any(.[]; .name=="ssed-release")' <<<"$releases" >/dev/null; then
    helm install ssed-release "$chart" -n ssed-demo --create-namespace --wait
  fi
  helm history ssed-release -n ssed-demo
  current=$(helm get values ssed-release -n ssed-demo -a -o json | jq -r .image.tag)
  if [[ $current == 1.0.0 ]]; then
    helm upgrade ssed-release "$chart" -n ssed-demo --set-string image.tag=2.0.0 --wait
  fi
  kubectl -n ssed-demo rollout status deployment/ssed-frontend --timeout=180s
  kubectl -n ssed-demo get deployment ssed-frontend -o json | jq -e '.spec.template.spec.containers[0].image|endswith(":2.0.0")'
  helm history ssed-release -n ssed-demo
  grade lab5 ;;
lab6)
  "${dc[@]}" config -q
  "${dc[@]}" up -d --no-recreate prometheus grafana node-exporter cadvisor
  "${dc[@]}" exec -T prometheus promtool check config /etc/prometheus/prometheus.yml
  "${dc[@]}" exec -T prometheus promtool check rules /etc/prometheus/alerts.yml
  curl -fsS --retry 15 --retry-all-errors --retry-delay 2 http://127.0.0.1:3002/api/health
  curl -sS -o /dev/null http://127.0.0.1/api/tasks
  sleep 12
  for i in {1..50}; do curl -sS -o /dev/null http://127.0.0.1/api/tasks; sleep 0.25; done
  sleep 12
  curl -fsS http://127.0.0.1:9090/api/v1/targets | tee reports/targets.json | jq '.data.activeTargets[]|[.labels.job,.health,.lastError]'
  jq -e '(.data.activeTargets|length)>=3 and all(.data.activeTargets[]; .health=="up")' reports/targets.json >/dev/null
  curl -fsS http://127.0.0.1:9090/api/v1/alerts | tee reports/alerts.json | jq '.data.alerts'
  jq -e 'any(.data.alerts[]; .labels.alertname=="HttpErrorBurst" and (.state=="pending" or .state=="firing"))' reports/alerts.json >/dev/null
  for n in {0..4}; do
    query=$(jq -r ".panels[$n].targets[0].expr" monitoring/dashboard.json)
    curl -fsSG --data-urlencode "query=$query" http://127.0.0.1:9090/api/v1/query | jq -e '.status=="success" and (.data.result|length)>0'
  done
  grade lab6 ;;
verify)
  cluster
  POSTGRES_PASSWORD=$(sed -n 's/^POSTGRES_PASSWORD=//p' .env)
  JWT_SECRET=$(sed -n 's/^JWT_SECRET=//p' .env)
  export TF_VAR_db_password="$POSTGRES_PASSWORD" TF_VAR_jwt_secret="$JWT_SECRET"
  grade "${2:-all}" ;;
*) echo 'Usage: bash lab.sh lab1|publish|lab2|lab3|lab4|lab5|lab6|verify'; exit 2 ;;
esac
