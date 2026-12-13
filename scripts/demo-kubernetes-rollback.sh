#!/usr/bin/env bash
set -euo pipefail

DEPLOYMENT="${1:-devops-flask}"
CONTAINER="${2:-flask-app}"
IMAGE="${3:?Usage: $0 [deployment] [container] <new-image:tag>}"

CURRENT_IMAGE="$(kubectl get "deployment/$DEPLOYMENT" \
  -o "jsonpath={.spec.template.spec.containers[?(@.name=='$CONTAINER')].image}")"
if [[ -z "$CURRENT_IMAGE" ]]; then
  echo "Container '$CONTAINER' was not found in deployment '$DEPLOYMENT'." >&2
  exit 1
fi
if [[ "$CURRENT_IMAGE" == "$IMAGE" ]]; then
  echo "The requested image is already deployed; choose a different image tag." >&2
  exit 1
fi

echo "Current image: $CURRENT_IMAGE"
echo "Demonstration image: $IMAGE"
kubectl rollout history "deployment/$DEPLOYMENT"
kubectl set image "deployment/$DEPLOYMENT" "$CONTAINER=$IMAGE"
kubectl rollout status "deployment/$DEPLOYMENT" --timeout=180s

echo "Rolling back to the previous Deployment revision."
kubectl rollout undo "deployment/$DEPLOYMENT"
kubectl rollout status "deployment/$DEPLOYMENT" --timeout=180s
kubectl rollout history "deployment/$DEPLOYMENT"
