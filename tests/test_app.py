from app.app import APP_VERSION, app


def test_home_page_returns_welcome_message():
    response = app.test_client().get("/")

    assert response.status_code == 200
    assert b"DevOps Demo Application" in response.data
    assert b"The Flask application is running." in response.data


def test_health_endpoint_returns_healthy_status():
    response = app.test_client().get("/health")

    assert response.status_code == 200
    assert response.get_json() == {"status": "healthy"}


def test_version_endpoint_returns_application_version():
    response = app.test_client().get("/version")

    assert response.status_code == 200
    assert response.get_json() == {"version": APP_VERSION}
