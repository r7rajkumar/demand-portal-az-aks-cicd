from fastapi.testclient import TestClient
from main import app

client = TestClient(app)


def test_liveness():
    response = client.get("/health/live")
    assert response.status_code == 200
    assert response.json() == {"status": "alive"}


def test_readiness():
    response = client.get("/health/ready")
    assert response.status_code == 200
    assert response.json() == {"status": "ready"}


def test_create_and_get_request():
    payload = {
        "requester": "raj",
        "resource_type": "aks-namespace",
        "justification": "new project sandbox",
    }
    create_resp = client.post("/requests", json=payload)
    assert create_resp.status_code == 201
    created = create_resp.json()
    assert created["status"] == "pending"

    get_resp = client.get(f"/requests/{created['id']}")
    assert get_resp.status_code == 200
    assert get_resp.json()["requester"] == "raj"


def test_get_nonexistent_request():
    response = client.get("/requests/9999")
    assert response.status_code == 404


def test_approve_request():
    payload = {
        "requester": "raj",
        "resource_type": "acr-repo",
        "justification": "container image storage",
    }
    created = client.post("/requests", json=payload).json()
    approve_resp = client.put(f"/requests/{created['id']}/approve")
    assert approve_resp.status_code == 200
    assert approve_resp.json()["status"] == "approved"
