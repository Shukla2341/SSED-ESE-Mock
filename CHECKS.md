# Original strict verification results

Run ssed-verify-20261217-193521 · 2026-12-17T19:36:44+0000

|Test|Result|Points|Requirement|
|---|---|---|---|
|TC1.1|PASS|2/2|Dockerfiles exist for frontend/backend & pass syntax audit|
|TC1.2|PASS|3/3|Compose AST: shared user-defined bridge, depends_on & restart|
|TC1.3|PASS|2/2|Compose AST: backend publishes zero external host ports|
|TC1.4|PASS|2/2|Runtime: frontend & backend containers running with 0 restarts|
|TC1.5|PASS|2/2|Runtime: containers share non-default custom bridge network|
|TC1.6|PASS|2/2|Runtime: internal DNS resolves backend service & TCP connects|
|TC1.7|PASS|1/1|Security: backend port unreachable from host network|
|TC1.8|PASS|2/2|Nginx syntax valid & forwarding headers configured|
|TC1.9|PASS|2/2|Nginx live HTTP proxy serves frontend & forwards API upstream|
|TC2.1|PASS|2/2|Image references follow registry + SemVer tagging convention|
|TC2.2|PASS|3/3|OCI manifests pullable from container registry|
|TC2.3|PASS|3/3|VM endpoint returns healthy HTTP response|
|TC2.4|PASS|2/2|VM firewall blocks restricted backend/database ports|
|TC2.5|PASS|2/2|VM SSH audit confirms published registry containers|
|TC3.1|PASS|2/2|Terraform files present & pass strict HCL formatting check|
|TC3.2|PASS|2/2|Zero hardcoded secrets/keys & state excluded via .gitignore|
|TC3.3|PASS|3/3|Terraform init & validate pass with 0 errors|
|TC3.4|PASS|3/3|HCL defines provider, compute/container, network, tags & out|
|TC3.5|PASS|3/3|Idempotency check: terraform plan returns exit code 0|
|TC3.6|PASS|2/2|State tracks live resources (or verified clean destroy log)|
|TC4.1|PASS|2/2|K8s YAML manifests contain Deployment, Service & core fields|
|TC4.2|PASS|2/2|Server-side dry-run passes against Kubernetes API server|
|TC4.3|PASS|3/3|Deployment meets min replicas with 0 unavailable Pods|
|TC4.4|PASS|3/3|All selector-matched Pods are Running and Ready|
|TC4.5|PASS|3/3|Service exposes Pods via valid type & ready Endpoint IPs|
|TC4.6|PASS|4/4|Chaos test: Pod deletion triggers self-healing with new UID|
|TC4.7|PASS|3/3|Live HTTP traffic succeeds through Kubernetes Service|
|TC5.1|PASS|2/2|Helm chart layout valid & passes 'helm lint --strict'|
|TC5.2|PASS|4/4|Anti-hardcoding: --set overrides dynamically render templates|
|TC5.3|PASS|3/3|Lifecycle [1/4]: Install v1 in sandbox creates Revision 1|
|TC5.4|PASS|3/3|Lifecycle [2/4]: Atomic upgrade to v2 creates Revision 2|
|TC5.5|PASS|3/3|Lifecycle [3/4]: Rollback to v1 creates monotonic Revision 3|
|TC5.6|PASS|3/3|Lifecycle [4/4]: Uninstall cleanly removes all K8s orphans|
|TC6.1|PASS|3/3|Prometheus healthy & scraping >=2 UP targets|
|TC6.2|PASS|3/3|PromQL queries return active app/host telemetry vectors|
|TC6.3|PASS|4/4|Prometheus alert rules cover latency & downtime/error rates|
|TC6.4|PASS|3/3|Grafana healthy with verified Prometheus datasource|
|TC6.5|PASS|4/4|Grafana custom dashboard has >=4 panels with live PromQL|
