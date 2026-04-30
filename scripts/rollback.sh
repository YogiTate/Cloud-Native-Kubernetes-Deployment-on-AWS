#!/usr/bin/env bash
set -euo pipefail
NS="${NS:-cloud-native}"
DEPLOY="${DEPLOY:-cloud-native-app}"
kubectl -n "$NS" rollout undo deployment/"$DEPLOY"
kubectl -n "$NS" rollout status deployment/"$DEPLOY"
