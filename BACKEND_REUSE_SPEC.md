# OTP SMS App — Backend Integration Specification

This document describes how to connect the Android app that sends OTP SMS messages through the phone's SIM card to another project. The current Atelyam client is a Flutter Android app; its backend uses a Go API and PostgreSQL. A new project can preserve the API contract below or update the app's API paths and base URL to match its own backend.

## Architecture

1. The main application requests an OTP from the backend. The backend securely generates the code, stores the phone/OTP record, and adds a short-lived SMS job to a queue.
2. The Android SMS app authenticates with a device key, atomically claims one job, and sends the SMS through the phone's default SIM.
3. The Android app reports the outcome for that job using its short-lived lease token.
4. The backend updates the OTP status, attempt/quota records, and admin dashboard.

The Android app must not generate or verify OTPs. OTP generation and verification belong to the main backend. The Android app is only an SMS delivery worker.

## API base URL and authentication

The current Flutter client builds requests as `baseUrl + /api/admin + path`. For example, if `baseUrl` is `https://api.example.com`, use the complete paths shown below. `api.example.com` is only a placeholder; configure the real address for each environment.

The SMS device app sends this header on every request:

```http
Authorization: Bearer <SMS_DEVICE_TOKEN>
Content-Type: application/json
```

### Keys and secrets

| Value | Issued/used by | Storage rules |
| --- | --- | --- |
| `SMS_DEVICE_TOKEN` | Backend issues one unique token per paired phone; SMS app uses it | Generate from 32 cryptographically random bytes and encode as unpadded Base64URL (43 characters). Store only its SHA-256 hash on the backend. Keep the token in app-private/encrypted storage; never put it in the APK, source code, or Git. Admins must be able to revoke a single device. |
| `leaseToken` | Backend issues one for each claimed job | Short-lived token for reporting the result of that job only. Store its hash in the database; it is not a permanent device key. |
| Admin session/password | Admin panel | Never include it in the SMS APK. The panel must use its own session cookie and CSRF protection. |
| Database credentials (`POSTGRES_*`) | Backend server | Store only in server-side secret/environment management; never give them to Android. |
| SMS provider API key | Backend only, if an external provider is used | Not needed by the current SIM-based design. If using a provider, keep its key in the backend secret store, never in the APK. |

Only authorized admins may pair, rotate, or revoke device tokens. Record pairing and revocation in an audit log. Each phone must have its own token.

## APIs expected by the current app

| Operation | Method and full path | Purpose |
| --- | --- | --- |
| Connection/queue summary | `GET /api/admin/sms/dashboard` | Returns pending/expired OTP counts, SMS quota, and campaign summary. The SMS app also uses it to check connectivity. |
| Claim OTP only | `POST /api/admin/sms/claim?kind=otp` | Never returns non-OTP jobs. Request body: `{}`. |
| Claim next SMS job | `POST /api/admin/sms/claim` | Returns OTP first, then an active campaign job. Use `kind=otp` when the app must send OTPs only. |
| Report send result | `POST /api/admin/sms/jobs/{jobId}/result` | Saves the result reported by Android using the lease token. |
| Requeue an OTP | `POST /api/admin/sms/otps/{TM\|UZ}/{otpId}/resend` | Only an authorized admin may start a new send window for the current, unused OTP. |
| SMS history | `GET /api/admin/sms/otps` | For an authorized SMS device/admin screen. Never expose OTP codes on a public API. |

The admin panel also uses `GET /api/admin/sms/users` and `POST /api/admin/sms/campaigns` for bulk SMS. These are not required for OTP delivery; keep them disabled or separately permissioned if bulk messaging is out of scope.

### `dashboard` response

```json
{
  "pendingOtp": 3,
  "olderOtp": 1,
  "eligibleUsers": 120,
  "usedThisHour": 4,
  "remainingThisHour": 46,
  "limitPerHour": 50,
  "nextAvailableAt": null,
  "campaign": null
}
```

`pendingOtp` is the number of unexpired OTPs eligible for sending. The dashboard must not return OTP codes or full phone numbers.

### Claim response

When a job is available:

```json
{
  "job": {
    "id": 481,
    "kind": "otp",
    "region": "TM",
    "phone": "+99361234567",
    "message": "ExampleApp code: 482731",
    "partCount": 1,
    "leaseToken": "<one-job-token>"
  },
  "remainingThisHour": 49,
  "nextAvailableAt": null
}
```

Return `job: null` when the queue is empty. If the quota is exhausted, set `nextAvailableAt` to the next eligible time. A phone must claim each job at most once: use a database transaction/row lock and `SKIP LOCKED` or an equivalent atomic mechanism. Do not blindly retry a job after its lease expires; track uncertain outcomes separately as `unknown`.

### Send result request

```http
POST /api/admin/sms/jobs/481/result
Authorization: Bearer <SMS_DEVICE_TOKEN>
Content-Type: application/json
```

```json
{
  "leaseToken": "<one-job-token>",
  "sent": true,
  "errorCode": ""
}
```

Example response: `{"state":"sent"}`. `sent=true` means Android's SMS API accepted the send request; it does not guarantee carrier delivery to the recipient. If confirmed delivery is required, integrate carrier/provider delivery receipts separately. Store uncertain outcomes as `unknown`; do not automatically send again and risk a duplicate.

## Backend developer responsibilities

### 1. OTP request and verification APIs

- Normalize incoming phone numbers to E.164, for example TM `+993...` and UZ `+998...`.
- Generate OTPs with a cryptographically secure random generator. Make code length, purpose, lifetime, and supported regions configurable.
- Store the OTP record and send job in the same database transaction. Never return the OTP itself in the API response.
- Set a short expiration (for example 5–10 minutes), allow one successful use, limit verification attempts, and reject expired or superseded codes.
- Add per-phone and per-IP request/resend rate limits and cooldowns. Do not reveal whether a phone number is registered in login responses.
- Track incorrect verification attempts, apply temporary lockouts, and atomically mark a successfully verified OTP as used.
- Build the SMS message using the app name and locale. Never log the phone number, OTP, or full message body.

### 2. SMS queue and APIs

- Use job states such as `pending`, `leased`, `sent`, `failed`, `unknown`, and `cancelled`.
- Do not create two active send jobs for the same OTP. Concurrent polling or app restarts must not cause duplicate messages.
- Generate an unpredictable `leaseToken` for each claim, store only its hash, and expire the lease after a short interval.
- Validate the device token, lease token, job state, and lease expiration in the result endpoint. Make repeated result requests idempotent.
- Mark the OTP record `send=true` only after a `sent` result. Track failure/unknown separately; do not extend the OTP's verification lifetime when sending fails.
- Never claim expired OTPs. Cancel/expire old queued jobs. Admin resend must only accept the newest unused OTP.
- Enforce rolling SMS-part quotas inside a server-side transaction. A counter in the Android app is not a security limit.

### 3. Device keys and administration

- Pairing must be initiated by an admin. Generate a device token from 32 random bytes, transfer it once over a secure channel, and store only its hash in the database.
- Limit the token to SMS dashboard/claim/result routes. It must not grant access to general admin APIs, user data, or OTP verification APIs.
- Provide revocation and rotation for lost/compromised phones. A revoked token must receive `401` on the next request.
- Use clear status codes: `401` for invalid/revoked device keys, `403` for invalid leases, `409` for concurrent/invalid states, and `429` for rate limits.

### 4. Database and monitoring

- Add migrations for OTP, SMS job, job attempt, device token, and audit records. Index phone/identity, status, created/expiry, and queue lookup columns.
- Define retention rules for OTP/SMS jobs. Periodically delete or mask expired OTPs and message bodies.
- In the dashboard show queued/leased/sent/failed/unknown counts, last-send time, remaining quota, and the latest error code. Do not log secrets, OTPs, or full SMS bodies.
- Make `/health` check both API and database connectivity. Monitor queue delay, send failures, and each phone's last-seen time.
- Use HTTPS in production. The current Atelyam notes describe a live HTTP address; do not carry that unencrypted setup into a new project.

## Android app responsibilities

- Request SMS permission, use the configured/default SIM, and distinguish Android's sent callback from delivery receipts where available.
- Compare the backend's `partCount` with Android's `divideMessage` result. Do not send if the counts differ.
- Report the result after claiming a job. If the result cannot be reported, do not automatically resend the same SMS; reconcile according to the backend's lease/unknown policy.
- Use increasing polling delays and avoid frequent requests when the queue is empty. For background operation, implement an Android foreground service, notification, battery optimization guidance, and reboot behavior.
- Show SIM, connection, queue, sent/failed/unknown, and quota status in the UI. Never show OTPs in notifications or analytics logs.

## Production environment variables

Keep values only in backend server-side secret management; do not put real passwords/tokens in documentation:

```env
POSTGRES_HOST=...
POSTGRES_PORT=5432
POSTGRES_DB=...
POSTGRES_USER=...
POSTGRES_PASSWORD=...
LISTEN_ADDR=127.0.0.1:8080
ADMIN_COOKIE_SECURE=1
```

A TLS-enabled reverse proxy exposes HTTPS and forwards requests to the internal service. The API URL is not a secret; `SMS_DEVICE_TOKEN` is.

## Acceptance criteria

- OTPs never appear in request responses; only the correct, current, unexpired code can be verified.
- Per-phone rate limits, verification attempt limits, and resend cooldowns work.
- An invalid/revoked device token cannot access the SMS API; a device token never grants general admin access.
- Two devices cannot claim the same OTP concurrently; an invalid lease cannot report a result.
- Sent, failed, and uncertain outcomes are distinct; an unknown job is not automatically resent.
- The queue survives API restarts; expired OTPs are not sent; dashboard counts match database state.
- Integration tests use a fake SMS adapter; tests never send SMS to real users.

## Existing components in this repository

- Android SMS app: `mobile/sms/`.
- Go SMS/admin API: `backend/backend-go/cmd/api/`.
- SMS queue/device key migrations: `backend/db/migrations/0006_sms_dispatch.sql`, `0007_sms_device_tokens.sql`, and `0008_sms_multipart.sql`.
- Local debug phone pairing tool: `mobile/sms/tools/provision_local_device.py`. It is for development only; do not use it as production pairing.
- Current Django OTP creation/verification flow: `backend/mobile/views.py`. When porting, do not carry over its special-number bypass, phone-as-password behavior, non-cryptographic OTP generation, or missing verification attempt/expiry limits. Rework these securely for the new project.

