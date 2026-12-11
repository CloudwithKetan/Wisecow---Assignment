# Wisecow on Kubernetes (Accuknox DevOps Assessment)

Wisecow is a small shell application (`wisecow.sh`, from https://github.com/nyrahul/wisecow) that displays random quotes using an ASCII cow.

This repository containerizes the application, deploys it to Kubernetes with TLS, and automates the build and deployment process using GitHub Actions. It also contains two monitoring scripts for Problem Statement 2.

## Project Structure

| Path | Purpose |
|---|---|
| `Dockerfile`, `.dockerignore` | Docker image using Ubuntu 24.04, fortune-mod, cowsay, netcat-openbsd and a non-root user (UID 1001) |
| `k8s/namespace.yaml` | Creates the `wisecow` namespace |
| `k8s/deployment.yaml` | Kubernetes Deployment with 2 replicas and readiness probe |
| `k8s/service.yaml` | ClusterIP Service, port 80 to container port 4499 |
| `k8s/ingress.yaml` | NGINX Ingress with TLS (`wisecow.local`) |
| `k8s/clusterissuer.yaml` | cert-manager self-signed certificate issuer |
| `kind.yaml` | Local Kind cluster configuration with ports 80/443 mapped to the host |
| `.github/workflows/ci-cd.yml` | GitHub Actions workflow for Docker image build, push and Kubernetes deployment |
| `scripts/system_health.sh` | Problem 2: CPU, memory, disk and process monitoring |
| `scripts/app_health_check.sh` | Problem 2: HTTP application health checker |

## 1. Build and Test the Docker Image

Build the Docker image:

```bash
docker build -t wisecow:test .
```

Run the container:

```bash
docker run -d -p 4499:4499 --name wisecow wisecow:test
```

Test the application:

```bash
curl localhost:4499
```

Stop and remove the container:

```bash
docker rm -f wisecow
```

## 2. Create a Kubernetes Cluster and Deploy the Application

Create the local Kind cluster:

```bash
kind create cluster --config kind.yaml
```

Load the Docker image into Kind:

```bash
kind load docker-image wisecow:test
```

Install the NGINX Ingress Controller:

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
```

Wait for the Ingress Controller:

```bash
kubectl wait -n ingress-nginx --for=condition=ready pod -l app.kubernetes.io/component=controller --timeout=180s
```

Install cert-manager:

```bash
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/latest/download/cert-manager.yaml
```

Wait for cert-manager:

```bash
kubectl -n cert-manager rollout status deploy/cert-manager-webhook
```

Apply the application manifests:

```bash
kubectl apply -f k8s/clusterissuer.yaml
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml -f k8s/service.yaml -f k8s/ingress.yaml
```

For local image testing, update the Deployment image:

```bash
kubectl -n wisecow set image deploy/wisecow wisecow=wisecow:test
```

Verify the deployment:

```bash
kubectl -n wisecow get pods,ingress,certificate
```

## 3. Test HTTPS

Test the application using HTTPS:

```bash
curl -k --resolve wisecow.local:443:127.0.0.1 https://wisecow.local
```

The certificate is self-signed, so the `-k` option skips certificate verification. The HTTPS connection is still encrypted.

To access the application through a browser, add the following entry to your hosts file:

```text
127.0.0.1 wisecow.local
```

## 4. CI/CD Using GitHub Actions

The GitHub Actions workflow automates the build and deployment process.

### Workflow triggers

- Push to the `main` branch.
- Manual execution using `workflow_dispatch`.

### Build and Push

The workflow:

1. Checks out the repository.
2. Builds the Docker image.
3. Logs in to Docker Hub.
4. Pushes the image to Docker Hub using two tags:
   - Git commit SHA
   - `latest`

Docker image repository:

```text
docker.io/cloudwithketan/wisecow
```

### Continuous Deployment

After a successful image build:

1. The self-hosted GitHub Actions runner connects to the local Kind cluster.
2. Kubernetes manifests are applied.
3. The Deployment is updated with the newly built image tag.
4. Kubernetes rollout status is checked.

### GitHub Repository Configuration

Configure the following repository secrets under:

**Settings → Secrets and variables → Actions**

| Secret | Description |
|---|---|
| `DOCKERHUB_USERNAME` | Docker Hub username |
| `DOCKERHUB_TOKEN` | Docker Hub access token with Read & Write permissions |

### Self-hosted Runner

A self-hosted GitHub Actions runner is used for the deployment job because the local Kind cluster is not directly accessible from GitHub-hosted runners.

The runner must be installed on the machine where the Kind cluster is running and must have access to its Kubernetes configuration.

The Docker Hub repository is public, so an image pull secret is not required.

## 5. Problem Statement 2: Monitoring Scripts

Two Bash scripts are included.

### System Health Monitoring

File:

```text
scripts/system_health.sh
```

Monitors:

- CPU usage
- Memory usage
- Disk usage
- Running processes

Alerts are generated when configured thresholds are exceeded.

Run once:

```bash
./scripts/system_health.sh
```

Run continuously every 30 seconds:

```bash
INTERVAL=30 ./scripts/system_health.sh
```

Use a custom CPU threshold:

```bash
CPU_THRESHOLD=70 ./scripts/system_health.sh
```

### Application Health Checker

File:

```text
scripts/app_health_check.sh
```

Checks application availability using HTTP status codes.

Test the local application:

```bash
./scripts/app_health_check.sh http://localhost:4499
```

Test the HTTPS endpoint:

```bash
INSECURE=1 ./scripts/app_health_check.sh https://wisecow.local
```

The script reports:

- UP when the HTTP status code is between 200 and 399.
- DOWN when the status code indicates an error or the application does not respond.

Both scripts write their output to log files in the current directory:

- `system_health.log`
- `app_health.log`

**Note:** The system health monitoring script requires a Linux environment because it uses `/proc/stat`, `free`, and other Linux utilities.

## Screenshots and Evidence

Add screenshots demonstrating:

1. Wisecow application running over HTTPS.
2. Successful GitHub Actions workflow.
3. Kubernetes Pods, Ingress and TLS Certificate.
4. System Health Monitoring script output.
5. Application Health Checker output.
