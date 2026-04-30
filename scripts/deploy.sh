#!/usr/bin/env bash
# One-shot local deploy: build image, push (optional), apply manifests.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE="${IMAGE:-yogitate/cloud-native-app}"
TAG="${TAG:-1.0.0}"
NS="${NS:-cloud-native}"
PUSH="${PUSH:-false}"

echo ">>> Building image $IMAGE:$TAG"
docker build -t "$IMAGE:$TAG" -t "$IMAGE:latest" "$ROOT"

if [[ "$PUSH" == "true" ]]; then
  echo ">>> Pushing $IMAGE:$TAG"
  docker push "$IMAGE:$TAG"
  docker push "$IMAGE:latest"
fi

echo ">>> Applying Kubernetes manifests"
kubectl apply -f "$ROOT/k8s/namespace.yaml"
kubectl apply -f "$ROOT/k8s/" -n "$NS"

echo ">>> Waiting for rollout"
kubectl -n "$NS" rollout status deployment/cloud-native-app --timeout=180s
kubectl -n "$NS" get pods,svc
