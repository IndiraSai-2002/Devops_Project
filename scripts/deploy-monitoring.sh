#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${GRAFANA_ADMIN_PASSWORD:-}" ]]; then
  echo "Set GRAFANA_ADMIN_PASSWORD before deploying monitoring." >&2
  exit 1
fi

kubectl apply -f k8s/monitoring/prometheus.yaml
printf '%s' "$GRAFANA_ADMIN_PASSWORD" | \
  kubectl create secret generic grafana-admin \
    --namespace devops-monitoring \
    --from-file=admin-password=/dev/stdin \
    --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f k8s/monitoring/grafana.yaml

kubectl rollout status deployment/prometheus -n devops-monitoring --timeout=180s
kubectl rollout status deployment/grafana -n devops-monitoring --timeout=180s
