#!/usr/bin/env bash
set -euo pipefail

APP_URL="http://127.0.0.1:8080"
PROMETHEUS_URL="http://127.0.0.1:9090"
GRAFANA_URL="http://127.0.0.1:3000"

for command in kubectl curl python3; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Required command '$command' is not installed." >&2
    exit 1
  fi
done

kubectl get service devops-flask >/dev/null
kubectl get service prometheus -n devops-monitoring >/dev/null
kubectl get service grafana -n devops-monitoring >/dev/null

kubectl port-forward service/devops-flask 8080:80 &
APP_FORWARD_PID=$!
kubectl port-forward -n devops-monitoring service/prometheus 9090:9090 &
PROMETHEUS_FORWARD_PID=$!
kubectl port-forward -n devops-monitoring service/grafana 3000:3000 &
GRAFANA_FORWARD_PID=$!
FORWARD_PIDS=("$APP_FORWARD_PID" "$PROMETHEUS_FORWARD_PID" "$GRAFANA_FORWARD_PID")

cleanup() {
  local pid status

  for pid in "${FORWARD_PIDS[@]}"; do
    if kill -0 "$pid" 2>/dev/null && ! kill "$pid"; then
      echo "Could not stop port-forward process $pid." >&2
    fi
  done

  for pid in "${FORWARD_PIDS[@]}"; do
    if wait "$pid"; then
      continue
    else
      status=$?
      if [[ "$status" -ne 143 && "$status" -ne 130 ]]; then
        echo "Port-forward process $pid exited with status $status." >&2
      fi
    fi
  done
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

wait_for_url() {
  local label="$1"
  local url="$2"
  local pid="$3"
  local attempt

  for attempt in {1..30}; do
    if curl --silent --fail --max-time 1 "$url" >/dev/null; then
      return 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      echo "$label port-forward exited before becoming ready." >&2
      return 1
    fi
    sleep 1
  done

  echo "Timed out waiting for $label at $url." >&2
  return 1
}

wait_for_url "Flask app" "$APP_URL/health" "$APP_FORWARD_PID"
wait_for_url "Prometheus" "$PROMETHEUS_URL/-/ready" "$PROMETHEUS_FORWARD_PID"
wait_for_url "Grafana" "$GRAFANA_URL/api/health" "$GRAFANA_FORWARD_PID"

echo "Generating real health-check traffic for the dashboard."
for attempt in {1..30}; do
  curl --silent --show-error --fail --max-time 2 "$APP_URL/health" >/dev/null
  sleep 1
done

echo "Waiting for Prometheus to scrape a nonzero request rate."
GRAPH_QUERY="sum(rate(devops_flask_http_requests_total[5m]))"
for attempt in {1..30}; do
  query_response="$(curl --silent --show-error --fail --get \
    --data-urlencode "query=$GRAPH_QUERY" "$PROMETHEUS_URL/api/v1/query")"
  if printf '%s' "$query_response" | python3 -c '
import json
import sys

response = json.load(sys.stdin)
results = response.get("data", {}).get("result", [])
sys.exit(0 if any(float(sample["value"][1]) > 0 for sample in results) else 1)
'; then
    break
  fi
  if [[ "$attempt" -eq 30 ]]; then
    echo "Prometheus did not report request traffic. Check its targets at $PROMETHEUS_URL/targets." >&2
    exit 1
  fi
  sleep 2
done

echo "Monitoring is ready:"
echo "  Grafana dashboard: $GRAFANA_URL/d/devops-flask/devops-flask"
echo "  Prometheus targets: $PROMETHEUS_URL/targets"
echo "Press Ctrl+C to stop the local port forwards."
wait "$APP_FORWARD_PID"
