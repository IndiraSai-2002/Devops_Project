import os
import platform
import socket
import threading
import time

from flask import Flask, jsonify, render_template

app = Flask(__name__)

APP_VERSION = "1.0.0"
APP_STARTED_AT = time.monotonic()
_request_count: int = 0
_request_count_lock = threading.Lock()


@app.before_request
def count_request() -> None:
    global _request_count
    with _request_count_lock:
        _request_count += 1


@app.get("/")
def home():
    return render_template("index.html")


@app.get("/health")
def health():
    return jsonify(status="healthy"), 200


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
