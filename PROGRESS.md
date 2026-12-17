# TaskFlow verification · 17 December 2026

**100/100** on the original grader with strict and lifecycle checks enabled. The run ended at 19:36:44 UTC. All 38 checks passed. No failures or skips. See reports/all-20261217-193521-18561.{json,xml,log}. The earlier full run also scored 100. Per-suite reports before lifecycle approval include historical skips.

|Lab|Checks|Score|Observed result|
|---|---|---|---|
|1 Compose|9|18/18|Four healthy services, private backend, zero frontend/backend restarts, HTTP routing and forwarding headers. Smoke test exercised registration, login, task write, PostgreSQL read and Redis hit.|
|2 Registry and VM|5|12/12|Both v1 manifests available. Ubuntu 24.04 guest ssed-taskflow served HTTP and passed the SSH audit. Windows also reached 22 and 80 while 3000, 3001, 5432 and 6379 timed out.|
|3 Terraform|6|15/15|Docker provider 3.9.0. Created 11 tracked resources, updated only terraform_data.metadata to verified-local, then observed zero drift.|
|4 Kubernetes|7|20/20|Three ready frontend replicas recovered in 3 seconds after pod deletion. Service returned HTTP and the 1 GiB claim was bound.|
|5 Helm|6|18/18|Strict lint and overrides passed. Temporary release went through revisions 1, 2 and 3 before clean uninstall. Separate ssed-demo release remains at revision 2.|
|6 Monitoring|5|17/17|Three healthy targets, five live panel queries, three rules. Controlled 401 traffic put HttpErrorBurst into firing state. See reports/alerts.json and reports/grafana.png.|

## Architecture and endpoints

The browser reaches Nginx at http://127.0.0.1/. Nginx serves React and proxies /api and /health to Express on backend:3000. PostgreSQL stores tasks and Redis caches reads. Compose stores data in the project db and cache volumes. The local registry at http://127.0.0.1:5000/v2/_catalog serves ssed-backend and ssed-frontend at 1.0.0 plus frontend 2.0.0. The VM pulled through SSH remote forwarding and exposes http://10.97.0.133/ to Windows. Terraform uses its own ssed-tf-net and database volume at http://127.0.0.1:8082/ through its frontend.

Minikube profile ssed-lab uses Docker and Kubernetes 1.37.0. In default, ssed-frontend-svc maps NodePort 30080 to port 80. ClusterIP services keep the backend and stores internal. The ConfigMap supplies the schema and a runtime Secret supplies credentials. The Helm chart uses the same topology in ssed-demo with release ssed-release. Verified temporary forwards on 8081 and 8083 are closed after testing. See COMMANDS.md.

Prometheus at http://127.0.0.1:9090/targets scrapes backend, node-exporter and cAdvisor every five seconds. Grafana at http://127.0.0.1:3002/d/taskflow uses taskflow-prom. Host metrics describe Docker Desktop's Linux environment. Incidents clear after the evaluation window.

## Environment and retention

Ubuntu 26.04.1 on WSL2 6.6.87.2, mirrored networking, 16 logical CPUs, 7.6 GiB WSL memory. Docker Desktop Engine 29.9.2, Compose 5.6.1, Nginx 1.28.3, Git 2.53.0, Node 22.22.1, npm 9.2.0, Python 3.14.4, Terraform 1.13.5, Minikube 1.39.0, kubectl 1.38.0 and Helm 3.19.0. Windows Multipass uses HCS. About 16 GiB remained on C: after deployment.

The README teardown step remains pending separate approval. Keep the live state for demonstration and TC3.5. No prior volume, VM or unrelated Minikube profile was removed. The final grader copy matched the Git original after newline normalization. SHA-256 ca54d7eda62714feeee98a91f5f38dadf7dad26efc2c7eb8067ac18c0c04e8bc.
