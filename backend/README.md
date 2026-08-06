# Backend scaffold for Smart Travel

This FastAPI app is a **placeholder** for future user accounts and saved-route history.

The iOS client uses **MapKit on-device** for routing and does not call these endpoints yet.

## Run locally

```bash
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8000
```

## Endpoints

| Method | Path | Status |
|--------|------|--------|
| GET | `/` | 200 health / scaffold note |
| POST | `/api/users` | 501 Not Implemented |
| POST | `/api/routes` | 501 Not Implemented |
| GET | `/api/routes/{user_id}` | 501 Not Implemented |

Copy `.env.example` to `.env` when you add a database.
