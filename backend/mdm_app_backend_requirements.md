# MDM App — Backend Requirements

> **Scope:** All server-side endpoints, data models, and behaviours required to
> support the `com.cdotb.umdm.companion` Flutter companion app.
> Existing endpoints are noted as ✅ **Done**. Everything else is 🔲 **Pending**.

---

## 1. Authentication & Session

### 🔲 `POST /api/v1/auth/login`
Manual login for users who installed the app from the Play Store (not enrolled via IT profile).

**Request:**
```json
{
  "username": "john.doe",
  "password": "••••••••"
}
```

**Response:**
```json
{
  "access_token": "eyJhbGci...",
  "refresh_token": "eyJhbGci...",
  "user_id": "john.doe",
  "user_email": "john.doe@cdot.in",
  "display_name": "John Doe",
  "expires_in": 3600
}
```

**Notes:**
- On success the app stores `access_token` + `refresh_token` in memory.
- Token is bound via DPoP (RFC 9449) — the app sends a `DPoP` proof header on every subsequent request.

---

### ✅ `POST /api/v1/agent/handoff`
DPoP Hardened Handoff — already called by `PayloadService.performHandoff()`.

**Request:**
```json
{
  "agentId": "uuid-v4",
  "nonce": "integrity-nonce",
  "integrity_token": "play-integrity-token",
  "dpop_public_key_jwk": { "kty": "EC", "crv": "P-256", ... }
}
```

**Response:**
```json
{
  "access_token": "eyJhbGci...",
  "refresh_token": "eyJhbGci..."
}
```

---

### 🔲 `POST /api/v1/auth/refresh`
Refresh an expired access token using the refresh token.

**Request:** body `{ "refreshToken": "eyJhbGci...", "agentId": "uuid-v4" }`,
plus a `DPoP` proof header signed over `POST <this URL>`. No `Authorization`
header and no `ath` claim — the access token being replaced is the one that
stopped being accepted, so the grant is proven by the keystore key, not by it.

**Response:** same shape as the handoff response — `accessToken`,
`refreshToken`, `expiresIn`, `tokenType`, `dpopPublicKeyHash`. Fields the
response omits keep the value the handoff established.

**Notes:**
- **Client side is done and off by default.** `PayloadService._refreshSession()`
  calls this whenever the held token has expired or the server refuses it with a
  plain `401`, but only once an admin pushes the `agent_refresh_path` managed
  config key. Empty (the default) means "no such endpoint", and the app
  re-establishes with a full handoff instead. Ship the endpoint, push the path,
  and refresh starts being used with no app update.
- `dpopPublicKeyHash` is verified against the local keystore key before the
  tokens are adopted, exactly as on the handoff — a mismatch discards them.
- Answer `DPoP-Nonce` on a refusal if a nonce is required; the client re-signs
  and retries once with it.
- If refresh fails for any reason the client falls through to a full handoff,
  and only if *that* fails does the session expiry flow trigger (already wired
  via `PayloadService.onSessionExpired`).

---

### 🔲 `GET /api/v1/auth/validate`
Lightweight token validation used by `SilentEnrollmentService` to confirm the
`auth_token` injected via managed config is still valid before bypassing login.

**Request:** `Authorization: Bearer <auth_token>` header only.

**Response:**
```json
{
  "valid": true,
  "user_id": "john.doe",
  "user_email": "john.doe@cdot.in",
  "expires_at": "2026-06-01T00:00:00Z"
}
```

---

## 2. Silent Enrollment (Profile-Based Login)

When IT enrolls a device via UEM console, the backend must push identity
credentials into the app's managed configuration **before the user opens the app**.

### 🔲 `POST /api/v1/enrollment/provision`
Called by the IT Admin / UEM console to initiate silent enrollment for a user.

**Request:**
```json
{
  "user_id": "john.doe",
  "user_email": "john.doe@cdot.in",
  "device_serial": "ABC123XYZ",
  "enrollment_type": "managed_config"
}
```

**Response:**
```json
{
  "auth_token": "eyJhbGci...",
  "managed_config": {
    "user_email": "john.doe@cdot.in",
    "user_id": "john.doe",
    "auth_token": "eyJhbGci...",
    "enrollment_source": "managed_config",
    "backend_url": "https://mdm.cdot.in/telemetry"
  }
}
```

**Notes:**
- The `managed_config` object is then pushed to the device via the DPC (Google Device Policy / AMAPI).
- Keys map directly to `app_restrictions.xml` restriction keys in the app.
- `auth_token` here is short-lived (e.g. 24h). The app exchanges it for a full
  session via `/api/v1/agent/handoff` on first launch.

---

### 🔲 Android Management API — Set Delegated Scopes
Not an HTTP endpoint on your server — but your backend must call the
**Google AMAPI** to grant `DELEGATION_APP_RESTRICTIONS` to the companion app
before delegate features work.

```
PATCH https://androidmanagement.googleapis.com/v1/{enterprise}/policies/{policyId}
```

```json
{
  "applications": [{
    "packageName": "com.cdotb.umdm.companion",
    "delegatedScopes": ["DELEGATED_SCOPE_APP_RESTRICTIONS"]
  }]
}
```

This is a **one-time policy update per enterprise**. Once set, the companion
app can read/write managed configs for any other app on enrolled devices.

---

## 3. Telemetry

### ✅ `POST /telemetry`
Device telemetry payload — already implemented in `PayloadService.post()`.

**Headers:** `Authorization: DPoP <proof>`, `DPoP: <proof-token>`

**Body:**
```json
{
  "device_type": "Android",
  "device_details": { ... },
  "timestamp": "2026-05-29T11:00:00Z",
  "location_timestamp": "2026-05-29T10:59:55Z",
  "geo_data": {
    "latitude": 28.6139,
    "longitude": 77.2090,
    "accuracy": 15.0,
    "address": "New Delhi, India"
  }
}
```

---

## 4. Managed App Configuration (Scope Delegation)

These endpoints support the **wildcard resolution pipeline** — the companion
app fetches these, resolves `$TOKEN` placeholders, and re-applies configs to
target apps on the device.

### 🔲 `GET /api/v1/managed-config/apps`
Returns the list of apps managed by the DPC and their raw config templates.

**Response:**
```json
{
  "apps": [
    {
      "packageName": "com.google.android.gm",
      "displayName": "Gmail",
      "config": {
        "email": "$USER_EMAIL",
        "domain": "$DOMAIN",
        "server": "mail.cdot.in"
      }
    },
    {
      "packageName": "com.microsoft.outlook",
      "displayName": "Outlook",
      "config": {
        "account_email": "$USER_EMAIL",
        "server_url": "https://mail.cdot.in/ews/exchange.asmx"
      }
    }
  ]
}
```

**Notes:**
- Wildcard tokens use `$` prefix (e.g. `$USER_EMAIL`, `$DOMAIN`, `$USERID`).
- The companion app resolves these at runtime using `/user-attributes`.
- Configs can be nested (maps within maps) — the app handles recursive resolution.

---

### 🔲 `GET /api/v1/managed-config/user-attributes`
Returns per-user values to substitute into wildcard tokens.
Called per-device using the enrolled user's session.

**Response:**
```json
{
  "USER_EMAIL": "john.doe@cdot.in",
  "USERID": "john.doe",
  "DOMAIN": "cdot.in",
  "DEVICE_SERIAL": "ABC123XYZ",
  "DISPLAY_NAME": "John Doe"
}
```

**Notes:**
- Keys must match the `$TOKEN` names used in managed config templates.
- Backend derives these from the authenticated user's enrollment record.
- Called every time `ACTION_APPLICATION_RESTRICTIONS_CHANGED` fires on device.

---

## 5. App Catalog

Currently the app catalog uses **mock/seed data** in `catalog_providers.dart`.
This needs to be replaced with a real backend.

### 🔲 `GET /api/v1/apps`
Returns the list of managed apps available to this device/user.

**Response:**
```json
{
  "apps": [
    {
      "id": "1",
      "packageName": "in.cdot.timesheet",
      "name": "Timesheet",
      "publisher": "C-DOT",
      "state": "required",
      "version": "2.3.1",
      "sizeBytes": 18874368,
      "iconUrl": "https://cdn.cdot.in/apps/timesheet/icon.png",
      "shortDescription": "Log your daily work hours.",
      "longDescription": "...",
      "permissions": ["Location", "Calendar"],
      "category": "Work"
    }
  ]
}
```

**App states:** `required` | `installed` | `available` | `update_available` | `installing`

---

### 🔲 `POST /api/v1/apps/{packageName}/install`
Triggers a silent push install of an app to the device via DPC.

**Response:**
```json
{ "status": "install_queued", "packageName": "in.cdot.timesheet" }
```

---

## 6. Messages / Notifications

Currently using **mock/seed data** in `messages_providers.dart`.

### 🔲 `GET /api/v1/messages`
Returns IT admin messages for this device/user.

**Response:**
```json
{
  "messages": [
    {
      "id": "m_1",
      "subject": "Quarterly security training due",
      "body": "Please complete the Q2 compliance training...",
      "sender": "IT — Compliance Team",
      "sentAt": "2026-05-29T08:00:00Z",
      "priority": "important",
      "requiresAcknowledgement": true,
      "read": false,
      "acknowledged": false
    }
  ]
}
```

**Priority values:** `normal` | `info` | `important` | `critical`

---

### 🔲 `PATCH /api/v1/messages/{id}/read`
Mark a message as read.

### 🔲 `PATCH /api/v1/messages/{id}/acknowledge`
Mark a message as acknowledged (for `requiresAcknowledgement: true` messages).

---

## 7. Device Commands (UEM Console → Device)

Commands issued from the UEM console and delivered to the device via the backend.

### 🔲 `POST /api/v1/devices/{deviceId}/commands/lock`
Remotely lock the device.

### 🔲 `POST /api/v1/devices/{deviceId}/commands/wipe`
Remotely wipe the device (factory reset).

### 🔲 `POST /api/v1/devices/{deviceId}/commands/sync`
Force an immediate telemetry sync from the device.

### 🔲 `GET /api/v1/devices/{deviceId}/commands/pending`
The app polls this (or receives via FCM push) to fetch queued commands.

**Response:**
```json
{
  "commands": [
    { "id": "cmd_1", "type": "lock", "issuedAt": "2026-05-29T11:00:00Z" }
  ]
}
```

---

## 8. FCM Push (Device Command Delivery)

Instead of polling for commands, the backend should use **Firebase Cloud Messaging**
to push commands to the device in real-time.

### 🔲 `POST /api/v1/devices/{deviceId}/fcm-token`
The app registers its FCM token with the backend on startup / token refresh.

**Request:**
```json
{ "fcm_token": "fXxY..." }
```

The backend uses this token to push commands via Firebase Admin SDK.

---

## 9. User-Specific Enrollment URL

For the "IT sends URL to user" flow (Flow B enrollment).

### 🔲 `POST /api/v1/enrollment/generate-url`
IT admin calls this from the UEM console to generate a per-user enrollment link.

**Request:**
```json
{
  "user_id": "john.doe",
  "user_email": "john.doe@cdot.in",
  "enrollment_type": "work_profile",
  "expires_in_hours": 48
}
```

**Response:**
```json
{
  "enrollment_url": "https://enroll.cdot.in/e/abc123xyz",
  "qr_code_data": "base64-encoded-image",
  "expires_at": "2026-05-31T11:00:00Z"
}
```

**Notes:**
- The URL contains a signed token that identifies the user.
- When the user taps it, the app receives the token via deep link / intent,
  exchanges it for credentials, and auto-enrolls without a login screen.

---

## Summary Table

| # | Endpoint | Status | Priority |
|---|---|---|---|
| 1 | `POST /api/v1/auth/login` | 🔲 Pending | 🔴 High |
| 2 | `POST /api/v1/agent/handoff` | ✅ Done | — |
| 3 | `POST /api/v1/auth/refresh` | 🔲 Pending (client ready, awaiting server) | 🔴 High |
| 4 | `GET /api/v1/auth/validate` | 🔲 Pending | 🔴 High |
| 5 | `POST /api/v1/enrollment/provision` | 🔲 Pending | 🔴 High |
| 6 | AMAPI delegate scope grant | 🔲 Pending | 🔴 High |
| 7 | `POST /telemetry` | ✅ Done | — |
| 8 | `GET /api/v1/managed-config/apps` | 🔲 Pending | 🟠 Medium |
| 9 | `GET /api/v1/managed-config/user-attributes` | 🔲 Pending | 🟠 Medium |
| 10 | `GET /api/v1/apps` | 🔲 Pending | 🟠 Medium |
| 11 | `POST /api/v1/apps/{pkg}/install` | 🔲 Pending | 🟡 Low |
| 12 | `GET /api/v1/messages` | 🔲 Pending | 🟠 Medium |
| 13 | `PATCH /api/v1/messages/{id}/read` | 🔲 Pending | 🟠 Medium |
| 14 | `PATCH /api/v1/messages/{id}/acknowledge` | 🔲 Pending | 🟠 Medium |
| 15 | `POST /api/v1/devices/{id}/commands/lock` | 🔲 Pending | 🟡 Low |
| 16 | `POST /api/v1/devices/{id}/commands/wipe` | 🔲 Pending | 🟡 Low |
| 17 | `GET /api/v1/devices/{id}/commands/pending` | 🔲 Pending | 🟡 Low |
| 18 | `POST /api/v1/devices/{id}/fcm-token` | 🔲 Pending | 🟠 Medium |
| 19 | `POST /api/v1/enrollment/generate-url` | 🔲 Pending | 🟠 Medium |
