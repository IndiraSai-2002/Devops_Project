#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:-your-dockerhub-username/devops-flask:latest}"

if [[ "$IMAGE" == your-dockerhub-username/* ]]; then
  echo "Replace the placeholder image with your Docker Hub image, or pass it as the first argument." >&2
  exit 1
fi

sed "s#your-dockerhub-username/devops-flask:latest#$IMAGE#" \
  k8s/deployment.yaml | kubectl apply -f -
kubectl apply -f k8s/service.yaml
kubectl rollout status deployment/devops-flask --timeout=180s
