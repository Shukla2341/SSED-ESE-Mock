# Run TaskFlow from Windows

Open Docker Desktop and wait for Engine running. In Settings > Resources > WSL Integration, enable your Ubuntu distribution if needed. Use normal Windows PowerShell as the Windows user who owns Docker Desktop and Multipass. No Windows elevation is expected.

```powershell
Set-Location 'C:\Users\Ashutosh\Downloads\SSED-ESE-Mock'
.\Start-TaskFlow.ps1
```

If PowerShell script execution is restricted, use the following from that same directory. This starts the Linux program directly, without changing execution policy. Use the exact Ubuntu name from wsl --list --verbose if different.

```powershell
wsl.exe -d Ubuntu --exec bash ./setup-and-deploy.sh
```

Use one launcher. Repeat the same command after a failure. Keep reports/ and .env between runs. For grading alone after deployment, run .\Start-TaskFlow.ps1 -VerifyOnly or bash run-verification.sh in Ubuntu.

## Approval points

- YES approves the specific missing packages, local CLI downloads, existing project tags, VM setup or context change displayed. Ubuntu apt requests your Ubuntu sudo password locally. No passwords belong in chat. The VM uses its own sudo account. No host firewall rules are changed.
- LIFECYCLE at the final prompt authorizes deleting one lab frontend pod and the temporary Helm release lifecycle. Enter leaves those five tests skipped. A clean non-destructive run still needs the lifecycle evidence.
- The normal workflow keeps Terraform infrastructure and the demonstration Helm release live. The grader uses its own temporary namespace. Do not run a teardown against an unfamiliar workspace.

## Execution order in Ubuntu

The orchestrator checks dependencies, Docker context, listeners, existing resources and the grader, then invokes the following stages. Run these separately only after the corresponding preflight has succeeded. Use the launcher for normal retries.

| Stage | Operations |
|---|---|
| bash lab.sh lab1 | docker compose config -q, build, up --wait, nginx -t and reload, node smoke.mjs. The first smoke test creates a synthetic user and task and checks PostgreSQL and Redis responses. |
| bash lab.sh publish | Start the local registry and push version 1 images. |
| bash lab.sh lab2 | Provision or reuse the marked VM, configure UFW, pull over SSH reverse forwarding and save actual IP and key path in ignored verify.local.env. |
| bash lab.sh lab3 | terraform fmt, init, validate, plan, inspect JSON, apply additions, output, state list, check drift, update metadata and check drift again. |
| bash lab.sh lab4 | Load local images, create the secret if absent, server dry-run, apply, wait for rollouts and inspect services. |
| bash lab.sh lab5 | helm lint --strict, template with overrides, build and publish v2, install and upgrade in ssed-demo. |
| bash lab.sh lab6 | Run exporters, Prometheus and Grafana, check rules, generate 401 responses, test live alert, targets and panel queries. |
| bash run-verification.sh | Check original grader against Git, run all suites with --config, --json, --junit and --verbose. |

The wrapper uses the working grader directly on Linux. For a CRLF checkout it strips line-ending carriage returns in a separate reports file and checks byte equality against Git before execution. The tracked grader stays unchanged.

## Commands actually tested in the restricted session

PowerShell ran git status --short, git ls-files, git diff --check, docker context show, docker compose version, docker compose config -q, docker compose config --services, kubectl version --client, kubectl config get-contexts, netstat -ano -p tcp, node secrets.cjs (first creation only), python offline.py, node metrics-test.mjs and node --check smoke.mjs. The PowerShell parser checked the launcher. Prettier from the installed VS Code extension parsed monitoring YAML and Helm metadata. See reports/offline.txt.

Docker startup, WSL access, Bash startup, Multipass inventory and Git staging failed in this session. See TROUBLESHOOTING.md. No Ubuntu stage has run here.

## Recovery session and reboot

Run in Ubuntu WSL from the checkout. After reboot, start Docker Desktop, wait for its engine, then use the following. The restart helper was syntax-checked. A physical reboot was not performed.

```bash
cd /mnt/c/Users/Ashutosh/Downloads/SSED-ESE-Mock
bash restart.sh
bash run-verification.sh all
```

The final prompt accepts LIFECYCLE only when authorized to replace one frontend pod and remove a temporary Helm installation. Enter skips those five cases. The wrapper enables strict mode and checks the original grader against Git. In mirrored WSL, with-vm.sh may use Windows WSL root for a temporary point-to-point interface and guest sudo over authenticated SSH. The /32 route is removed on exit. Run only against the owned VM.

Use separate WSL terminals for live browser access. Stop each with Ctrl+C.

```bash
kubectl --context ssed-lab -n default port-forward svc/ssed-frontend-svc 8081:80
kubectl --context ssed-lab -n ssed-demo port-forward svc/ssed-frontend-svc 8083:80
```

## Deployment history

The following records the operational steps. Detailed subcommands are in lab.sh, vm.sh and run-verification.sh. This is a record, not a script to replay. Historical logs are retained under reports.

1. Reviewed git status, deployment log, docker ps -a, docker images, docker volume ls, docker network ls, ss -lnt, Multipass inventory and Minikube profiles. Checked the four existing services, curl http://127.0.0.1/health, node smoke.mjs, nginx -t and bash run-verification.sh lab1. Kept both v1 images.
2. Ran bash lab.sh publish and bash run-verification.sh lab2. The initial inventory had no VM. Ran terraform -chdir=terraform fmt and init, then bash lab.sh lab3. The plan gates allowed creates followed by a single metadata update. Tested node smoke.mjs http://127.0.0.1:8082.
3. Ran minikube start -p ssed-lab --driver=docker --cpus=2 --memory=3072, inspected ownership, recorded the namespace UID and ran bash lab.sh lab4. Linted and rendered the Helm chart. Built frontend with --build-arg VERSION=2.0.0, pushed localhost:5000/ssed-frontend:2.0.0 and ran REUSE_IMAGES=yes bash lab.sh lab5.
4. Ran bash lab.sh lab6, retried after Grafana startup, and checked targets, alert state and every dashboard expression. See monitor2.log.
5. Ran bash lab.sh lab2 with approval, resumed the transfer portion of vm.sh over the Windows SSH transport, checked Windows TCP reachability and ran bash with-vm.sh bash run-verification.sh lab2. See vm2.log, guest.log and windows-ports.log.
6. Ran bash with-vm.sh bash run-verification.sh all with lifecycle approval. Enabled strict mode in the wrapper, then ran bash run-verification.sh all with lifecycle approval again. Checked JSON, JUnit and grader bytes. Captured the UI via isolated Edge with temporary port-forwards and a second burst of 50 unauthenticated requests.
