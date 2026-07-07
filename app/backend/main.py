from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from typing import Optional

app = FastAPI(title="Self-Service Demand Portal API")


class DemandRequest(BaseModel):
    requester: str
    resource_type: str
    justification: str
    status: Optional[str] = "pending"


# In-memory store as a placeholder — real implementation reads/writes PostgreSQL
# via the connection string mounted from Key Vault at /mnt/secrets-store.
_requests_db: dict[int, DemandRequest] = {}
_next_id = 1


@app.get("/health/live")
def liveness():
    return {"status": "alive"}


@app.get("/health/ready")
def readiness():
    # A real readiness probe should verify DB connectivity here.
    return {"status": "ready"}


@app.post("/requests", status_code=201)
def create_request(req: DemandRequest):
    global _next_id
    _requests_db[_next_id] = req
    created_id = _next_id
    _next_id += 1
    return {"id": created_id, **req.model_dump()}


@app.get("/requests/{request_id}")
def get_request(request_id: int):
    if request_id not in _requests_db:
        raise HTTPException(status_code=404, detail="Request not found")
    return {"id": request_id, **_requests_db[request_id].model_dump()}


@app.get("/requests")
def list_requests():
    return [{"id": k, **v.model_dump()} for k, v in _requests_db.items()]


@app.put("/requests/{request_id}/approve")
def approve_request(request_id: int):
    if request_id not in _requests_db:
        raise HTTPException(status_code=404, detail="Request not found")
    _requests_db[request_id].status = "approved"
    return {"id": request_id, **_requests_db[request_id].model_dump()}
