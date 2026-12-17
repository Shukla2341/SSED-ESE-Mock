# Diagnosis and recovery

The project is on LAPTOP-TLBOEOI5, Windows 11 Home x64. Node reported 16 logical processors, about 15.7 GiB RAM and about 30.6 GiB free on C at inspection. Storage is near the lower end of the README recommendation. Inspect disk use before starting the VM. No cleanup was performed.

## Separate sandbox failures from Windows issues

Run these in an ordinary PowerShell window outside the restricted session if startup fails.

```powershell
wsl.exe --list --verbose
docker context show
docker version
docker compose version
docker ps -a
docker image ls
docker volume ls
docker network ls
multipass list
Get-Service -Name '*multipass*','*wsl*' -ErrorAction SilentlyContinue
Get-NetTCPConnection -State Listen | Where-Object LocalPort -in 80,3000,3002,5000,8082,8085,9090,9100,18888
& 'C:\Program Files\Git\bin\bash.exe' --version
```

| Observed here | Interpretation and action |
|---|---|
| dockerDesktopLinuxEngine pipe permission denied on docker ps, info and compose up | The Compose client works. Check that docker version prints both client and server outside this session. Start Desktop as the same Windows user and verify WSL integration. |
| Wsl/E_ACCESSDENIED, Git Bash NtCreateDirectoryObject 0xC0000022, CIM denied, Git index.lock permission denied | Consistent with the session restrictions. Elevated diagnostics were rejected by the approval policy. Successful external probes isolate a session issue. If these also fail outside, review local user permissions or contact the device administrator. Do not remove Git locks blindly. |
| Multipass cannot connect to socket | Installation is visible. Daemon state could not be established. If Get-Service confirms the Multipass service exists and is stopped, run Start-Service -Name Multipass in Administrator PowerShell. Retry multipass list as the normal user. |
| Helm download hostname unresolved, Terraform/Helm/Minikube/jq absent from Windows PATH | Ubuntu inventory is unknown. The workflow checks there first and asks before missing-tool installs. Vendor downloads require working DNS and TLS. Existing incompatible tools require review. |
| No kubectl context visible in session | Check minikube profile list and kubectl config get-contexts in Ubuntu. Only the local minikube profile is used. Conflicting Kubernetes objects stop the workflow. |
| Host 3000 | Grafana uses 3002 because TC1.7 checks localhost 3000. The backend remains internal. Identify any other listener before proceeding. |
| Git checkout CRLF | The wrapper validates the LF copy against Git. If the Git ownership check fails, use the repository owner account. Do not disable Git ownership checks globally. |

## Ubuntu diagnostics

```bash
cd /mnt/c/Users/Ashutosh/Downloads/SSED-ESE-Mock
export PATH="$HOME/.local/bin:$PATH"
docker info
docker compose ps
docker compose logs --tail 50 backend frontend
minikube profile list
kubectl config get-contexts
kubectl get pods,svc,pvc -A
helm history ssed-release -n ssed-demo
curl -fsS http://127.0.0.1:9090/api/v1/targets | jq '.data.activeTargets[]|[.labels.job,.health,.lastError]'
```

If the VM is reachable from Windows but fails from Ubuntu, compare Test-NetConnection in PowerShell with curl from Ubuntu using the IP printed by multipass list. WSL must reach the VM directly for the original SSH and HTTP checks. Do not expose the registry publicly. If an earlier VM or namespace has the same name and no ownership marker, inspect it before deciding how to proceed.

Docker Desktop exporters describe its Linux environment. cAdvisor access depends on Docker Desktop mounts and cgroup support. Inspect the targets and logs if metrics are missing. No privileged host container is granted automatically. If a Terraform plan proposes replacement, review it manually. Plans and state can contain secrets even when the CLI redacts them.

## Findings from the live recovery

The earlier sandbox findings above are historical. The old line 60 was bash lab.sh "$stage". Its last recorded action was the Nginx reload. The next operation in the child is the smoke test. No child status, assertion or grader banner survived in that log. A specific original cause cannot be established. The smoke test succeeded repeatedly without rebuilding. The child now reports the failing line and status, and waits for the proxy health response before smoke testing.

The separate Grafana startup returned curl 52 before the API was ready. Bounded retries now cover this case. A running Bash process read a changed script after Terraform grading and logged a trailing parser error. Fresh syntax checks and both complete runs passed. Avoid editing executing shell files. The first browser forward lost the pod during chaos testing. Reopening the forward after recovery fixed it.

The old Minikube volume had no corresponding container. Use ssed-lab. Ubuntu date printed nanoseconds for %3N. The wrapper selects installed GNU date for valid elapsed times. The original grader remains unchanged.

Mirrored WSL sent 10.97.0.133 to Wi-Fi. Windows could reach it. vm-ssh.cjs transports SSH through Windows Node and verifies the guest host key from Multipass. with-vm.sh routes only the actual guest IPv4 address across SSH for Linux checks. The guest firewall still evaluates the traffic. Independently check Windows connectivity with Test-NetConnection. If the guest address changes, inspect multipass list and rerun bash vm.sh on the owned guest. Keep reports/vm-host and the private key local. If an interrupted link leaves ssedlink behind, inspect ip addr show ssedlink before any cleanup.
