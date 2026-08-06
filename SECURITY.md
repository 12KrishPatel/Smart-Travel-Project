# Security Policy

## Reporting Security Vulnerabilities

If you discover a security vulnerability in this project, please report it by:
1. Opening a GitHub issue with the `security` label
2. Or contacting the maintainer directly at [linkedin.com/in/12krishpatel](https://linkedin.com/in/12krishpatel)

Please do **not** publicly disclose the vulnerability until it has been addressed.

---

## Architecture overview

Smart Travel is an **iOS-only** client. Routing and maps use **Apple MapKit** on-device. Vehicle emissions use **FuelEconomy.gov** and VIN decode uses **NHTSA vPIC** — both public US government APIs with **no API keys**.

Trip and vehicle data are stored in **SwiftData on-device**. They are **not** synced to iCloud or the FastAPI scaffold in this build.

---

## iOS client

### App Transport Security (ATS)

- FuelEconomy.gov and vPIC are reached over HTTPS.
- Do not disable ATS globally. Narrow localhost exceptions only if you later call a local backend for development.

### Location & camera

- **When In Use** location for map centering (`NSLocationWhenInUseUsageDescription`).
- **Camera** only for optional VIN barcode scan (`NSCameraUsageDescription`). Scanned VINs are validated on-device, then sent to NHTSA vPIC over HTTPS; they are not uploaded to our backend.

### Secrets

- No Google Maps keys are required.
- Do not hardcode tokens. Future backend credentials belong in a gitignored `Secrets.xcconfig` or Keychain.

### Input validation

- VIN: 17 characters, no I/O/Q, ISO 3779 check digit before any network call.
- Origin/destination and trip distance validated before routing / logging.
- FuelEconomy menu responses decoded defensively (array vs single `menuItem`, `null` options).

### Local data

- SwiftData store is device-local. Deleting the app removes garage and trip history.
- Account/cloud sync is **not** enabled; treat that as a deliberate future decision point (backend scaffold exists but is unused).

---

## Third-party APIs

| API | Auth | Data |
|-----|------|------|
| FuelEconomy.gov | None | US EPA/DOE vehicle CO₂ / MPG |
| NHTSA vPIC | None | VIN → year/make/model (US) |
| MapKit | Apple platform | Directions / search / map |

Non-US VINs or vehicles missing from FuelEconomy.gov must fall back to manual entry — do not surface opaque decode errors.

---

## Backend scaffold (future)

When implementing users/route sync: HTTPS only, authentication, rate limits, and least-privilege tokens. CORS is irrelevant for the native client.

Until then, keep scaffold endpoints off the public internet or bind locally.

---

## Production checklist

- [ ] Accurate location and camera usage strings
- [ ] No secrets in git
- [ ] Privacy Nutrition Labels match collection (location for map; optional VIN to NHTSA; no trip upload today)
- [ ] When backend launches: auth, HTTPS, no debug ATS exceptions
