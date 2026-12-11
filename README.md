# Wisecow on Kubernetes (Accuknox DevOps assessment)

Wisecow is a small shell app (`wisecow.sh`, from https://github.com/nyrahul/wisecow) that serves a random
quote said by an ASCII cow. This repo containerises it, deploys it to Kubernetes with TLS,
and automates build and deploy with GitHub Actions. It also holds two monitoring scripts (Problem 2).

> Copy the original `wisecow.sh` into the repo root (unchanged) before building.

## Layout

| Path | Purpose |
|---|---|
| `Dockerfile`, `.dockerignore` | Image: Ubuntu 24.04 + fortune-mod, cowsay, netcat-openbsd, non-root user (UID 1001) |
| `k8s/namespace.yaml` | Namespace `wisecow` |
| `k8s/deployment.yaml` | 2 replicas, zero-downtime rolling update, readiness probe |
| `k8s/service.yaml` | ClusterIP Service, port 80 -> container port 4499 |
| `k8s/ingress.yaml` | nginx Ingress with TLS (`wisecow.local`) |
| `k8s/clusterissuer.yaml` | cert-manager self-signed issuer |
| `kind.yaml` | Local kind cluster with ports 80/443 mapped to the host |
| `.github/workflows/ci-cd.yml` | CI (build and push to GHCR) and CD (deploy to the cluster) |
| `scripts/system_health.sh` | Problem 2: CPU, memory, disk and process monitor |
| `scripts/app_health_check.sh` | Problem 2: HTTP application health checker |

## 1. Test the image

```bash
docker build -t wisecow:test .
docker run -d -p 4499:4499 --name wisecow wisecow:test
curl localhost:4499          # prints a cow
docker rm -f wisecow
```

## 2. Create a cluster and deploy (kind)

```bash
kind create cluster --config kind.yaml
kind load docker-image wisecow:test

# ingress controller and cert-manager
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
kubectl wait -n ingress-nginx --for=condition=ready pod -l app.kubernetes.io/component=controller --timeout=180s
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/latest/download/cert-manager.yaml
kubectl -n cert-manager rollout status deploy/cert-manager-webhook

# application
kubectl apply -f k8s/clusterissuer.yaml
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml -f k8s/service.yaml -f k8s/ingress.yaml
kubectl -n wisecow set image deploy/wisecow wisecow=wisecow:test      # use the locally loaded image
kubectl -n wisecow get pods,ingress,certificate
```

## 3. Test HTTPS

```bash
curl -k --resolve wisecow.local:443:127.0.0.1 https://wisecow.local
```

The certificate is self-signed, so browsers show a warning (`-k` skips the check). The traffic is still encrypted.
To use a browser, add `127.0.0.1 wisecow.local` (or the server IP) to your hosts file.

## 4. CI/CD (GitHub Actions)

On every push to `main`: build the image, push it to `ghcr.io/<owner>/wisecow` (tags: commit SHA and `latest`),
then apply the manifests and roll the Deployment to the new tag.

Setup:
1. Repository secret `KUBE_CONFIG_B64` = `base64 -w0 ~/.kube/config`.
2. Make the GHCR package public (or add an image pull secret).
3. A GitHub-hosted runner cannot reach a cluster that only listens on localhost (kind). Use a self-hosted runner
   on the same machine (`runs-on: self-hosted` for the deploy job) or a cluster with a reachable API.
4. The `ClusterIssuer` is applied once by hand (step 2), not by the pipeline.

## 5. Problem 2 scripts

```bash
./scripts/system_health.sh                                   # run once
INTERVAL=30 CPU_THRESHOLD=70 ./scripts/system_health.sh      # repeat every 30 s, custom limit
./scripts/app_health_check.sh http://localhost:4499          # UP or DOWN by HTTP status
INSECURE=1 ./scripts/app_health_check.sh https://wisecow.local
```

Both write a log file (`system_health.log`, `app_health.log`) in the current folder.
`system_health.sh` needs Linux (`/proc/stat`, `free`).

## Screenshots

Add here: the cow over HTTPS, a successful Actions run, `kubectl get pods,ingress,certificate`, and the output of both scripts.
