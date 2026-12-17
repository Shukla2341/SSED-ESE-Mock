#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")"
umask 077
export PATH="$HOME/.local/bin:$PATH"
# Ubuntu's date may print nanoseconds for %3N. Use installed GNU date for millisecond timings.
if command -v gnudate >/dev/null && [[ ! $(date +%s%3N) =~ ^[0-9]{13}$ ]]; then
  timebin=$(mktemp -d)
  ln -s "$(command -v gnudate)" "$timebin/date"
  trap 'unlink "$timebin/date"; rmdir "$timebin"' EXIT
  export PATH="$timebin:$PATH"
fi
suite=${1:-all}
if [[ ( $suite == all || $suite == lab2 ) && -f reports/vm-host && -s verify.local.env && -z ${TASKFLOW_LINK:-} ]]; then
  export TASKFLOW_LINK=1
  bash with-vm.sh bash run-verification.sh "$suite"
  exit $?
fi
[[ $suite =~ ^(all|lab[1-6])$ ]] || exit 2
mkdir -p reports
stamp=$(date +%Y%m%d-%H%M%S)-$$
prefix=reports/$suite-$stamp
config=verify.env
if [[ -s verify.local.env ]]; then config=verify.local.env; fi
if [[ -f .env ]]; then
  export TF_VAR_db_password="$(sed -n 's/^POSTGRES_PASSWORD=//p' .env)"
  export TF_VAR_jwt_secret="$(sed -n 's/^JWT_SECRET=//p' .env)"
fi
grader=verify.sh
if grep -q $'\r$' verify.sh; then
  grader=reports/grader-$stamp.sh
  sed 's/\r$//' verify.sh > "$grader"
fi
git show HEAD:verify.sh | cmp - "$grader" || { echo 'Grader differs from original Git content'; exit 1; }
lifecycle=false
args=(--strict --config "$config" --suite "$suite" --json "$prefix.json" --junit "$prefix.xml" --verbose)
if [[ $suite == all ]]; then
  [[ $(kubectl config current-context) == ssed-lab ]] || exit 1
  [[ -s reports/cluster.uid && $(cat reports/cluster.uid) == "$(kubectl get namespace default -o jsonpath='{.metadata.uid}')" ]] || { echo 'Cluster does not match deployment record'; exit 1; }
  echo 'Optional lifecycle checks delete a frontend pod and create, upgrade, roll back and remove a temporary Helm release and namespace.'
  if read -rp 'Type LIFECYCLE to approve those checks, or Enter for non-destructive verification: ' reply && [[ $reply == LIFECYCLE ]]; then
    lifecycle=true
    args+=(--allow-destructive)
  fi
fi
echo "Grading $suite -> $prefix"
bash "$grader" "${args[@]}" 2>&1 | tee "$prefix.log"
test -s "$prefix.json" && test -s "$prefix.xml" || { echo 'Missing grader output'; exit 1; }


jq '.summary' "$prefix.json"
expected=0
if [[ $lifecycle == false ]]; then
  case "$suite" in lab4) expected=1 ;; lab5) expected=4 ;; all) expected=5 ;; esac
fi
jq -e --argjson n "$expected" '.summary.failed==0 and .summary.skipped==$n and all(.tests[]; ((.status | ascii_downcase | startswith("skip"))|not) or (.id|test("^TC(4[.]6|5[.][3456])$")))' "$prefix.json" >/dev/null || { echo 'Unexpected failures or skips. Review the report.'; exit 1; }
if [[ $suite == all ]]; then
  jq -e '.tests|length == 38' "$prefix.json" >/dev/null
fi
