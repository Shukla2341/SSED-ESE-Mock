# TaskFlow viva and README answers

## 1. Networking and proxy

**Why use a user-defined bridge?** Docker provides service-name DNS and isolates the project from containers on other bridges. Nginx resolves backend even when its IP changes after recreation. Only the frontend publishes an application port. A bridge alone does not encrypt traffic.

**What does Nginx do?** It serves the React build and sends API and health requests to backend on TCP 3000. Host preserves the requested host, X-Real-IP records the direct client, X-Forwarded-For extends the proxy chain and X-Forwarded-Proto records HTTP or HTTPS. Trust forwarded values only from known proxies. A syntax check before reload helps prevent downtime.

## 2. Registry and VM

**How does a local image reach a VM?** Build from a Dockerfile, tag with registry, repository and version, push the layers and manifest, then pull the same tag from the VM. The VM has its own localhost. SSH remote forwarding connects its loopback port 5000 to the host registry. Compose injects secrets, starts data services and publishes web port 80. Check the VM IP, HTTP response, running images and restricted ports. UFW allows SSH and HTTP. Avoid publishing internal ports because Docker forwarding can bypass UFW.

## 3. Terraform

**What makes it declarative?** You describe the desired resources. The Docker provider translates them into Docker API calls. State maps configuration addresses to actual IDs. Terraform compares configuration, recorded state and live resources to plan changes. Protect state because it may contain credentials.

**What are the lifecycle stages?** Init prepares the working directory and providers. Plan previews the difference. Apply executes an approved plan. Destroy removes managed resources. A second plan with detailed exit codes returns 0 for no changes, 1 for an error and 2 for a proposed change. Changing the environment label on terraform_data tests a metadata update without replacing the database.

## 4. Kubernetes

**Which fields control what?**

| Field | Purpose |
|---|---|
| apiVersion | API group and version, such as apps/v1 for Deployments |
| kind | Resource type, such as Service |
| metadata | Name, namespace and labels |
| spec | Desired behavior |
| replicas | Desired number of pods, three for the frontend |
| selector | Labels identifying managed pods or traffic destinations |
| template | Labels and container definitions for new pods |
| type | ClusterIP for internal traffic or NodePort for access via a node |
| port | Listening port on the Service |
| targetPort | Destination port on a selected pod |

**Why does a deleted pod return?** The Deployment manages a ReplicaSet. It observes too few replicas and creates a new pod with a new UID. Readiness decides when traffic can reach it. PostgreSQL uses a PVC. Redis acts as a disposable cache.

## 5. Helm

**How are releases versioned?** Install renders templates and creates revision 1. Upgrade changes values, here the frontend tag and visible version badge, creating revision 2. Rollback to revision 1 reapplies the earlier configuration as revision 3. Revision numbers increase even when the application version goes back. Uninstall removes release resources. Review storage retention first because a chart-managed claim may be deleted. The chart uses a separate namespace to isolate fixed service names.

## 6. Monitoring

**Prometheus or Grafana?** Prometheus scrapes time series and evaluates PromQL and alert rules. Grafana queries those series and displays them as panels. Alertmanager can route notifications when configured. This lab checks alert state in Prometheus.

**How do you diagnose slow or intermittent failures?** Compare request volume and the p95 duration histogram with errors, CPU and memory. If p95 exceeds 500 ms for 30 seconds the latency rule fires. A failed scrape for 15 seconds triggers the availability rule. Repeated unauthenticated requests create a controlled 401 spike for the separate error rule. An alert enters pending while the condition persists and firing after the configured duration. Check logs and target health to distinguish authentication failures, overload and a stopped backend.

## Evidence from this deployment

**Why does the Helm demo still show chart appVersion 1.0.0?** The chart metadata is static. The release override changed the frontend image tag. Revision 2 served the 2.0.0 badge on port 8083, while the default namespace served 1.0.0 on 8081.

**Why use Grafana on 3002?** The grader tests that host port 3000 is closed. Grafana listens on 3000 inside its container and publishes 3002 on loopback.

**What proves the replacement worked?** The original pod UID disappeared and three replicas became ready again within three seconds. A subsequent service request succeeded.
