import os
import platform
import socket
import threading
import time

from flask import Flask, g, jsonify, render_template, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

app = Flask(__name__)

APP_VERSION = "1.0.0"
APP_STARTED_AT = time.monotonic()
_request_count: int = 0
_request_count_lock = threading.Lock()
HTTP_REQUESTS = Counter(
    "devops_flask_http_requests",
    "HTTP requests served by the Flask application.",
    ("method", "endpoint", "status"),
)
HTTP_REQUEST_DURATION = Histogram(
    "devops_flask_http_request_duration_seconds",
    "HTTP request duration in seconds.",
    ("method", "endpoint"),
)


@app.before_request
def count_request() -> None:
    global _request_count
    with _request_count_lock:
        _request_count += 1
    g.request_started_at = time.perf_counter()


@app.after_request
def record_request_metrics(response):
    if request.endpoint != "metrics":
        endpoint = request.endpoint or "unknown"
        HTTP_REQUESTS.labels(request.method, endpoint, str(response.status_code)).inc()
        HTTP_REQUEST_DURATION.labels(request.method, endpoint).observe(
            time.perf_counter() - g.request_started_at
        )
    return response


@app.get("/")
def home():
    return render_template("index.html")


@app.get("/health")
def health():
    return jsonify(status="healthy"), 200


@app.get("/metrics")
def metrics():
    return app.response_class(generate_latest(), mimetype=CONTENT_TYPE_LATEST)


@app.get("/version")
def version():
    return jsonify(version=os.getenv("APP_VERSION", APP_VERSION)), 200


@app.get("/api/info")
def runtime_info():
    return jsonify(
        service="devops-flask",
        version=os.getenv("APP_VERSION", APP_VERSION),
        environment=os.getenv("APP_ENV", "local"),
        hostname=socket.gethostname(),
        python_version=platform.python_version(),
    )


@app.get("/api/diagnostics")
def diagnostics():
    with _request_count_lock:
        requests_served = _request_count

    return jsonify(
        uptime_seconds=max(0, int(time.monotonic() - APP_STARTED_AT)),
        requests_served=requests_served,
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)
