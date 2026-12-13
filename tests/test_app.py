import platform

from app.app import APP_VERSION, app


def test_home_page_loads_runtime_inspector():
    response = app.test_client().get("/")

    assert response.status_code == 200
    assert b"Release Inspector" in response.data
    assert b"Refresh live data" in response.data


def test_health_endpoint_returns_healthy_status():
    response = app.test_client().get("/health")

    assert response.status_code == 200
    assert response.get_json() == {"status": "healthy"}


def test_metrics_endpoint_exposes_request_metrics():
    client = app.test_client()
    client.get("/health")

    response = client.get("/metrics")

    assert response.status_code == 200
    assert response.mimetype == "text/plain"
    assert b'devops_flask_http_requests_total{endpoint="health"' in response.data
    assert b"devops_flask_http_request_duration_seconds" in response.data


def test_version_endpoint_uses_release_environment_variable(monkeypatch):
    monkeypatch.setenv("APP_VERSION", "build-42")

    response = app.test_client().get("/version")

    assert response.status_code == 200
    assert response.get_json() == {"version": "build-42"}


def test_runtime_info_reports_current_release_and_environment(monkeypatch):
    monkeypatch.setenv("APP_VERSION", APP_VERSION)
    monkeypatch.setenv("APP_ENV", "test")

    response = app.test_client().get("/api/info")
    data = response.get_json()

    assert response.status_code == 200
    assert data["service"] == "devops-flask"
    assert data["version"] == APP_VERSION
    assert data["environment"] == "test"
    assert data["hostname"]
    assert data["python_version"] == platform.python_version()


def test_diagnostics_reports_process_uptime_and_request_count():
    response = app.test_client().get("/api/diagnostics")
    data = response.get_json()

    assert response.status_code == 200
    assert data["uptime_seconds"] >= 0
    assert data["requests_served"] >= 1
