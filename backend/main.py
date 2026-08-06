"""
Smart Travel backend scaffold.

Routing and maps run on-device in the iOS app via MapKit.
This FastAPI service is a placeholder for future user accounts and route history.
It is not used by the iOS client today.
"""

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
from typing import Optional
import os

app = FastAPI(
    title="Smart Travel API",
    description="Scaffold for future user accounts and saved routes. Not used by the iOS app yet.",
    version="0.1.0-scaffold",
)


class CreateUserRequest(BaseModel):
    display_name: str = Field(..., min_length=1, max_length=100)


class SaveRouteRequest(BaseModel):
    user_id: str = Field(..., min_length=1, max_length=100)
    origin: str = Field(..., min_length=1, max_length=500)
    destination: str = Field(..., min_length=1, max_length=500)
    mode: str = Field(..., pattern="^(driving|walking|transit)$")
    distance_meters: float = Field(..., gt=0)
    duration_seconds: float = Field(..., gt=0)


@app.get("/")
def root():
    return {
        "message": "Smart Travel API scaffold is running",
        "status": "scaffold",
        "note": "User DB and route tracking are not implemented yet. The iOS app uses MapKit on-device.",
    }


@app.post("/api/users", status_code=501)
def create_user(request: CreateUserRequest):
    """TODO: Persist user accounts when a database is wired up."""
    raise HTTPException(
        status_code=501,
        detail="User accounts are not implemented yet.",
    )


@app.post("/api/routes", status_code=501)
def save_route(request: SaveRouteRequest):
    """TODO: Persist saved routes / trip history when a database is wired up."""
    raise HTTPException(
        status_code=501,
        detail="Route tracking is not implemented yet.",
    )


@app.get("/api/routes/{user_id}", status_code=501)
def list_routes(user_id: str):
    """TODO: Return saved routes for a user when a database is wired up."""
    raise HTTPException(
        status_code=501,
        detail="Route history is not implemented yet.",
    )


# Reserved for future configuration (do not put secrets in source).
# DATABASE_URL will be read from the environment when persistence is added.
_ = os.getenv("DATABASE_URL")
