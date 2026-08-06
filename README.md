# Smart Travel Recommender

Native **iOS** app for eco-friendly trip planning: Apple Maps routes, vehicle-specific EPA CO₂ rates, and on-device trip history.

> The former React web frontend still exists under `frontend/` until you confirm deletion. The product client is the Xcode app in `SmartTravel/`.

---

## Features

### Route Planner
- Address autocomplete via `MKLocalSearchCompleter` (no API key)
- Modes: **Driving**, **Walking**, **Transit**
- Route overlay on Apple Maps (`MKDirections` + SwiftUI `Map`)
- Optional **confirm-to-log** sheet after a route (never silent)

### Garage (vehicles)
- Add US-market vehicles via cascading Year → Make → Model → Trim (FuelEconomy.gov)
- Optional VIN entry / barcode scan (NHTSA vPIC) to pre-fill year/make/model
- Multiple vehicles; one **active** for default trip logging
- EPA-tested vs estimated-factor confidence for model year &lt; 2013

### CO₂ Savings & trip tracking
- Driving with a selected vehicle uses that car’s EPA `co2TailpipeGpm` (or EV grid estimate)
- Driving without a vehicle falls back to **192 g/km**
- Transit **105 g/km**, walking **0**
- EVs: labeled **estimated grid emissions** at **348 g CO₂/kWh** (EPA eGRID 2023 U.S. average)
- Local trip history + cumulative dashboard (Swift Charts) — **not synced** to the backend yet

### Notes
- Vehicle data is **US-only** (FuelEconomy.gov + NHTSA vPIC). Non-US VINs get a clear manual-entry fallback.
- Transit coverage depends on Apple Maps data.
- Location permission centers the map (Madison, WI fallback if denied).

---

## Tech Stack

| Layer | Technology |
|-------|------------|
| Client | SwiftUI, iOS 17+, MVVM, async/await |
| Persistence | SwiftData (local-only) |
| Maps / routing / search | MapKit |
| Vehicle CO₂ | FuelEconomy.gov Web Services (no key) |
| VIN decode | NHTSA vPIC (no key) |
| Charts | Swift Charts |
| Backend (scaffold) | FastAPI stubs — not used by the app yet |

---

## Project Structure

```
Smart-Travel-Project/
├── SmartTravel/
│   ├── SmartTravel.xcodeproj
│   ├── project.yml
│   ├── SmartTravel/          # App, Features, Models, Services
│   ├── SmartTravelTests/
│   └── SmartTravelUITests/
├── backend/                  # FastAPI scaffold
├── frontend/                 # Legacy web (pending deletion)
├── README.md
├── SECURITY.md
└── .gitignore
```

---

## Getting Started (iOS)

### Prerequisites
- macOS with **Xcode 16+** (iOS 17 SDK)
- iOS Simulator (e.g. iPhone 17)

### Open & run
1. Open `SmartTravel/SmartTravel.xcodeproj` in Xcode.
2. Select an iOS Simulator destination.
3. Press **Run** (⌘R).

Allow location (and camera if scanning a VIN).

### Regenerate the Xcode project (optional)

```bash
cd SmartTravel
xcodegen generate
```

### Tests

```bash
cd SmartTravel
xcodebuild test \
  -scheme SmartTravel \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:SmartTravelTests
```

---

## Emissions math

- MapKit distance is meters.
- ICE/hybrid with vehicle: `miles × co2TailpipeGpm`
- EV with efficiency data: `(kWhPer100Miles / 100) × miles × 348 g/kWh`
- No vehicle: `km × 192` for driving

---

## Backend scaffold (optional / future)

The iOS app does **not** call the backend for routing or trips. Trip history is local SwiftData. Account sync is a future decision.

```bash
cd backend
python -m venv venv
source venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload --port 8000
```

---

## Security

See [SECURITY.md](SECURITY.md).

---

## License / Author

Maintained by [Krish Patel](https://linkedin.com/in/12krishpatel).
