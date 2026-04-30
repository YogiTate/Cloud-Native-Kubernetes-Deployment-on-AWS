# Cloud-Native Kubernetes Deployment on AWS

Production-grade cloud-native deployment pipeline running Kubernetes on AWS EC2 / EKS, fully
automated with CI/CD and container orchestration best practices.

## Architecture Flow

```
Linux  →  GitHub  →  Jenkins  →  Docker Hub  →  Kubernetes  →  AWS (EC2 / EKS)
                                                        │
                                                        └─→  Service / LoadBalancer / Ingress
```

| Layer        | Tool / Service                                                         |
| ------------ | ---------------------------------------------------------------------- |
| Source       | GitHub (`github.com/YogiTate`)                                         |
| Build        | Jenkins pipeline (`Jenkinsfile`) + Docker BuildKit                     |
| Registry     | Docker Hub (`yogitate/cloud-native-app`)                               |
| Orchestrator | Kubernetes (kubeadm on EC2, or EKS managed control plane)              |
| Compute      | AWS EC2 (Ubuntu 22.04, t3.medium)                                      |
| Network      | NodePort + AWS NLB / ALB Ingress                                       |
| Scaling      | HorizontalPodAutoscaler (CPU & memory)                                 |
| Reliability  | Liveness / readiness probes, rolling updates, automated rollback       |

## Repository Layout

```
.
├── app/                  # Sample Node.js HTTP service
│   ├── server.js
│   └── package.json
├── Dockerfile            # Multi-stage, non-root, healthcheck
├── .dockerignore
├── k8s/                  # Kubernetes manifests
│   ├── namespace.yaml
│   ├── deployment.yaml   # 3 replicas, rolling updates, probes, resource limits
│   ├── service.yaml      # NodePort + LoadBalancer (AWS NLB)
│   ├── ingress.yaml      # AWS ALB ingress
│   └── hpa.yaml          # HPA: 3-10 pods at 60% CPU / 75% memory
├── Jenkinsfile           # CI/CD: lint → build → scan → push → deploy → verify
├── jenkins/              # Self-hosted Jenkins (Docker Compose) with kubectl baked in
│   ├── Dockerfile.jenkins
│   └── docker-compose.yml
├── aws/                  # EC2 bootstrap + security group
│   ├── ec2-userdata.sh   # containerd + kubeadm + kubelet
│   ├── launch-ec2.sh     # aws CLI launcher
│   └── security-group.json
└── scripts/              # Local helpers
    ├── deploy.sh
    └── rollback.sh
```

## Quick Start (Local)

Run the app directly:

```bash
cd app && node server.js
# In another shell:
curl localhost:3000/        # main payload
curl localhost:3000/healthz # liveness
curl localhost:3000/ready   # readiness
```

Build and deploy to a local cluster (minikube / kind / Docker Desktop K8s):

```bash
./scripts/deploy.sh           # build image + apply k8s/
kubectl -n cloud-native get pods,svc
kubectl -n cloud-native port-forward svc/cloud-native-app-nodeport 8080:80
curl localhost:8080
```

## Running on AWS EC2

```bash
export REGION=us-east-1 KEY_NAME=my-key
./aws/launch-ec2.sh           # provisions SG + EC2, runs ec2-userdata.sh
ssh -i ~/.ssh/my-key.pem ubuntu@<public-ip>

# On the instance, bring up a single-node cluster:
sudo kubeadm init --pod-network-cidr=10.244.0.0/16
mkdir -p $HOME/.kube && sudo cp /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
kubectl apply -f https://raw.githubusercontent.com/flannel-io/flannel/master/Documentation/kube-flannel.yml
kubectl taint nodes --all node-role.kubernetes.io/control-plane-

# Then from your laptop (or the node) deploy the app:
kubectl apply -f k8s/
```

## CI/CD Pipeline (Jenkins)

Stages defined in [`Jenkinsfile`](Jenkinsfile):

1. **Checkout** — pulls source from GitHub.
2. **Lint & Unit Test** — `npm test` against the app.
3. **Build Docker Image** — tags both `${BUILD_NUMBER}` and `latest`.
4. **Scan Image (Trivy)** — surfaces HIGH/CRITICAL CVEs (skipped if Trivy absent).
5. **Push to Docker Hub** — uses Jenkins `dockerhub-creds` credential.
6. **Deploy to Kubernetes** — `kubectl apply` + `kubectl set image` + `rollout status`.
7. **Smoke Test** — checks pod / service state.
8. **Post-failure** — automatic `kubectl rollout undo`.

Jenkins credentials required:

| ID                | Type              | Purpose                          |
| ----------------- | ----------------- | -------------------------------- |
| `dockerhub-creds` | Username/Password | Push to Docker Hub               |
| `kubeconfig`      | Secret file       | Authenticate kubectl against K8s |

Spin up Jenkins locally:

```bash
cd jenkins && docker compose up -d
# UI on http://localhost:8080 — initial admin password:
docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

## Production Hardening Built In

- Non-root container user, read-only root FS, all caps dropped.
- `requests`/`limits` set so the scheduler can pack pods predictably.
- `maxUnavailable: 0` rolling updates → zero-downtime deploys.
- Liveness + readiness probes wired to dedicated endpoints.
- HPA scales 3 → 10 pods on CPU/memory pressure.
- Automatic `kubectl rollout undo` on failed deploys.
- AWS NLB (`service.yaml`) and ALB Ingress (`ingress.yaml`) annotations ready for EKS.

## Verification Performed

| Check                                      | Result |
| ------------------------------------------ | ------ |
| `node app/server.js` — `/`, `/healthz`, `/ready` | OK |
| YAML parse for all `k8s/*.yaml`            | OK     |
| Manifest kinds & apiVersions               | OK     |
| Docker build                               | Skipped — Docker Desktop daemon not running on this host. Run `./scripts/deploy.sh` once Docker is up. |
| `kubectl apply --dry-run=server`           | Skipped — no live cluster reachable. |
