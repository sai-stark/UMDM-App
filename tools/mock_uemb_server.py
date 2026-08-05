#!/usr/bin/env python3
"""Mock backend for the CDOT UMDM app.

Serves all four endpoints the app calls, off one host, while the real backend
is unavailable. `{platform}` is `android` or `ios`, matching whichever client
is calling:

    POST /{platform}/device/agent/handoff
    POST /{platform}/device/agent/telemetry
    GET  /{platform}/detailed-device-summary?pageNumber=&pageSize=&ids=
    GET  /{platform}/profiles/{id}
    GET  /api/admin/users/{userId}

The handoff returns the `deviceId` the app then uses for the summary call; the
summary carries the `profileId` used for the profile call. Nothing is
hardcoded on the client side any more — if an id can't be resolved the app
shows an error rather than falling back to a sample.

Zero dependencies — Python 3.8+ standard library only.

Run:
    python3 tools/mock_uemb_server.py                 # binds 0.0.0.0:8090
    python3 tools/mock_uemb_server.py --port 9000

Point the app at it by overriding the base URL (no trailing slash), either:
  • managed config key  base_url  = http://<host>:8090
  • or AppConstants.defaultBaseUrl in
    packages/cdot_companion_features/lib/src/device/config/constants.dart

Host to use:
  • Android emulator             -> http://10.0.2.2:8090
  • iOS simulator                -> http://127.0.0.1:8090
  • Physical device (same Wi-Fi)  -> http://<your-LAN-ip>:8090

A legacy `/uemb` prefix on the GET paths is still tolerated. Authorization
and DPoP headers are ignored. Whatever profile_id / device_id the app requests
is echoed back into the response body, so it always matches what it asked for.

The handoff computes the RFC 7638 thumbprint of the `dpopPublicKeyJwk` it is
sent and returns it as `dpopPublicKeyHash`, because the client verifies that
value against its own keystore key and refuses the tokens on a mismatch. DPoP
proof *signatures* are not verified — that needs ES256 and this stays
dependency-free — but the proof's header and claims are logged so a wrong
htm/htu or a key mismatch shows up while debugging.
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import socket
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

# ── Canned payloads (verbatim from the real backend) ─────────────────────────

PROFILE = json.loads(r'''
{"profileType":"AndroidFullProfile","creationTime":"2026-03-10T14:31:22.022861+05:30","modificationTime":"2026-07-09T11:44:04.616074+05:30","createdBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","lastModifiedBy":"b7a474b8-af23-4336-b1b3-16dd2b90dfc5","id":"471edf02-dd53-4616-8df9-a77eceba41ed","name":"test FMD","description":"fully managed device","status":"PUBLISHED","version":105,"deviceCount":0,"managementMode":"COBO","shortSupportMessage":"Some functionalities blocked","longSupportMessage":"contact your IT Administrator","commonSettingsPolicy":{"devicePolicyType":"AndroidCommonSettingsPolicy","defaultAppPerms":"ASKALL","disableScreenCapture":true,"systemUpdatePolicy":{"systemUpdate":"SCHEDULED","systemUpdateScheduleFrom":"02:00","systemUpdateScheduleTo":"05:00","freezePeriods":[{"startDate":{"day":20,"month":3},"endDate":{"day":10,"month":4}}]}},"deviceThemePolicy":{"devicePolicyType":"AndroidDeviceThemePolicy","appNamesColor":"#ffffff","iconSize":"MEDIUM","screenSignature":"property of C-DoT","screenOrientation":"LANDSCAPE"},"applicationPolicies":[{"devicePolicyType":"AndroidApplicationPolicy","creationTime":"2026-04-13T11:32:53.694228Z","modificationTime":"2026-04-13T11:38:05.749781Z","createdBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","lastModifiedBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","id":"cf3087b5-4ade-46e1-9853-ba2e07dc0743","applicationVersionId":"53d68df4-95cd-40d1-8dcc-5dbb7331413b","installType":"AVAILABLE","applicationName":"Paytm for Business","applicationVersion":"9.33.5","packageName":"com.paytm.business","config":{},"accessibleTrackIds":[],"disabled":false,"defaultPermission":"PROMPT","permissionGrants":[]},{"devicePolicyType":"AndroidApplicationPolicy","creationTime":"2026-07-08T11:20:43.339355088Z","modificationTime":"2026-07-08T11:20:43.339355088Z","createdBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","lastModifiedBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","id":"af12d6f7-5862-45c1-b72d-9722a3b713aa","applicationVersionId":"285281fd-1e1e-4d3d-9687-bfbff295b5f2","installType":"INSTALL_REMOVABLE","applicationName":"PhonePe Business: Merchant App","applicationVersion":"26.01.12.0","packageName":"com.phonepe.app.business","config":{},"accessibleTrackIds":[],"disabled":false,"defaultPermission":"PROMPT","permissionGrants":[]},{"devicePolicyType":"AndroidApplicationPolicy","creationTime":"2026-04-13T11:10:42.246946Z","modificationTime":"2026-04-13T11:38:05.750187Z","createdBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","lastModifiedBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","id":"7acb6ac9-79f6-455c-80a4-5b7d1f4de9fa","applicationVersionId":"01c21798-8229-4d60-a763-dbe1b5ff539d","installType":"AVAILABLE","applicationName":"Scientific calculator plus 991","applicationVersion":"7.4.7.69","packageName":"advanced.scientific.calculator.calc991.plus","config":{},"accessibleTrackIds":[],"disabled":false,"defaultPermission":"PROMPT","permissionGrants":[]},{"devicePolicyType":"AndroidApplicationPolicy","creationTime":"2026-04-01T09:37:30.924874Z","modificationTime":"2026-04-17T06:09:32.452235Z","createdBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","lastModifiedBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","id":"7b3f8f77-081f-4ea6-a8c1-4849917f39a0","applicationVersionId":"1d776a72-5220-41c6-a43c-26e4f5ff8424","installType":"AVAILABLE","applicationName":"Microsoft Outlook","applicationVersion":"5.2610.1","packageName":"com.microsoft.office.outlook","config":{},"accessibleTrackIds":[],"disabled":false,"defaultPermission":"PROMPT","permissionGrants":[]}],"webApplicationPolicies":[],"passcodePolicy":{"devicePolicyType":"AndroidDedicatedDevicePasscodePolicy","creationTime":"2026-04-13T16:42:11.193416+05:30","modificationTime":"2026-04-13T16:42:11.193416+05:30","createdBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","lastModifiedBy":"72afb815-5da6-47a0-8f4a-6472b237b3ee","id":"f751b0b8-f60b-420a-8a6c-9fa462c0a391","complexity":"LOW","strongAuthRequiredTimeout":"DEVICE_DEFAULT"},"restrictions":{"miscellaneous":{"devicePolicyType":"AndroidMiscellaneousRestriction","disableAddUser":true,"disableModifyAccounts":false,"disableFactoryReset":false},"network":{"devicePolicyType":"AndroidNetworkRestriction","disableAirplaneMode":true,"disableRoamingData":false,"disableVpnConfig":true,"disableWifiDirect":true,"wifi":"USER_CONTROLLED"}}}
''')

DEVICE = json.loads(r'''
{"platform":"Android","id":"c94d22c5-3da0-4c9e-9a2c-42380d913892","name":"enterprises/LC0123rq7u/devices/30c36749dc467d69","serialNo":"35091FDH2001V3","deviceUser":"enterprises/LC0123rq7u/users/113126822327673872752","enrollmentTime":"2026-07-16T13:41:13.893Z","status":"ONLINE","androidVersion":"16","apiLevel":36,"ownership":"COMPANY_OWNED","managementMode":"DEVICE_OWNER","policyCompliant":true,"aerProfileName":"enterprises/LC0123rq7u/policies/fmd1","securityPosture":"SECURE","modelInfo":{"deviceType":"SMART_PHONE","productName":"panther","manufacturer":"google","modelName":"Pixel 7"},"opSysInfo":{"osType":"ANDROID","name":"Android","version":"16","fullVersion":"CP1A.260405.005"},"hardwareInfo":{"brand":"google","model":"Pixel 7","hardware":"panther","manufacturer":"Google","serialNumber":"35091FDH2001V3","deviceBasebandVersion":"g5300q-251202-260127-B-14784800,g5300q-251202-260127-B-14784800","euiccChipInfo":[{"eid":"89033023427100000000009965254504"}]},"memoryInfo":{"totalRam":7826784256,"totalInternalStorage":1060671488,"ramUsed":3653132288,"ramUsedPercent":46,"externalStorageTotal":118015217664,"externalStorageFree":109734612992},"powerManagementInfo":{"batteryLevel":53,"isCharging":false,"isBatteryLow":false},"softwareInfo":{"androidVersion":"16","androidBuildNumber":"CP1A.260405.005","androidBuildTime":"2026-03-10T07:24:40Z","securityPatchLevel":"2026-04-05","bootloaderVersion":"cloudripper-16.4-14540572","deviceKernelVersion":"6.1.145-android14-11-gfa1d6308d1fe-ab14691759","primaryLanguageCode":"en-IN","androidDevicePolicyVersionName":"161.45.0 (10772060)","androidDevicePolicyVersionCode":10772060,"systemUpdateInfo":{"updateStatus":"UNKNOWN_UPDATE_AVAILABLE","updateReceivedTime":"2026-07-16T21:28:10.063Z"},"deviceBuildSignature":"f76b29d3728db38bf9368ebdaf6d3c3065e1f15019cf952d85d5fa0bfc4a0b24"},"networkInfo":{"imei":"358287587279028","wifiMacAddress":"24:95:2f:62:14:4f","networkOperatorName":"AirTel","telephonyInfos":[{"iccId":"8991000908565760291","carrierName":"airtel","activationState":"ACTIVATED","configMode":"USER_CONFIGURED"}]},"nonComplianceDetails":[{"packageName":"com.cdotb.umdm.launcher","settingName":"applications","fieldPath":"applications[1].permissionGrants","nonComplianceReason":"API_LEVEL"},{"packageName":"com.cdotb.umdm.launcher","settingName":"applications","fieldPath":"applications[1].permissionGrants","nonComplianceReason":"API_LEVEL"},{"packageName":"com.cdotb.umdm.launcher","settingName":"applications","fieldPath":"applications[1].permissionGrants","nonComplianceReason":"API_LEVEL"},{"packageName":"com.cdotb.umdm.launcher","settingName":"applications","fieldPath":"applications[1].permissionGrants","nonComplianceReason":"API_LEVEL"},{"settingName":"bluetoothContactSharingDisabled","nonComplianceReason":"MANAGEMENT_MODE"}],"displays":[{"name":"Built-in Screen","refreshRate":90,"state":"OFF","width":1080,"height":2400,"density":420}],"defaultApplicationInfo":[]}
''')


# The app reads the applied profile's UUID off the device summary rather than
# from a hardcoded constant, so the canned device must carry it.
DEVICE["profileId"] = PROFILE["id"]

# The Keycloak record behind the Settings account card. The device summary names
# the user id, the app then reads the person from the Keycloak admin service.
USER = json.loads(r'''
{"id":"72afb815-5da6-47a0-8f4a-6472b237b3ee","username":"johndoe","email":"john.doe@example.com","firstName":"John","lastName":"Doe","enabled":true,"emailVerified":true}
''')

# Which is only reachable because the device record says who holds the device.
DEVICE["userId"] = USER["id"]


def _now() -> str:
    return datetime.now(timezone.utc).strftime("%H:%M:%S")


def _as_json_dict(raw: str) -> dict:
    """Parse a request body, tolerating anything that isn't a JSON object."""
    try:
        parsed = json.loads(raw)
    except ValueError:
        return {}
    return parsed if isinstance(parsed, dict) else {}


def _pretty(raw: str) -> str:
    """Re-indent JSON for readability; pass anything else through untouched."""
    try:
        return json.dumps(json.loads(raw), indent=2, sort_keys=False)
    except ValueError:
        return raw


def _indent(text: str, limit: int, pad: str = "           ") -> str:
    """Indent a block under the log prefix, truncating past `limit` chars."""
    if limit and len(text) > limit:
        text = f"{text[:limit]}\n… truncated, {len(text) - limit} more chars (--max-body 0 for all)"
    return "\n".join(pad + line for line in text.splitlines())


def _b64url_decode(segment: str) -> bytes:
    """Decode a base64url segment that may have had its padding stripped."""
    return base64.urlsafe_b64decode(segment + "=" * (-len(segment) % 4))


def _jwk_thumbprint(jwk: dict) -> str | None:
    """RFC 7638 §3 thumbprint of an EC public JWK, base64url without padding.

    The client verifies the `dpopPublicKeyHash` we return against the key it
    holds, so this has to be computed from the JWK it actually sent — a canned
    value would (correctly) be rejected as key substitution.
    """
    try:
        canonical = json.dumps(
            {"crv": jwk["crv"], "kty": jwk["kty"], "x": jwk["x"], "y": jwk["y"]},
            separators=(",", ":"),
            sort_keys=True,
        )
    except (KeyError, TypeError):
        return None
    digest = hashlib.sha256(canonical.encode("utf-8")).digest()
    return base64.urlsafe_b64encode(digest).decode("ascii").rstrip("=")


def _inspect_dpop_proof(proof: str) -> tuple[dict, dict] | None:
    """Split a DPoP proof JWT into (header, claims) without verifying it.

    Signature verification needs ES256, which would mean a third-party crypto
    library — out of scope for a zero-dependency mock. The real backend must
    verify it; here we only surface the claims so mismatches are visible while
    debugging.
    """
    try:
        header_b64, claims_b64, _sig = proof.split(".")
        return (
            json.loads(_b64url_decode(header_b64)),
            json.loads(_b64url_decode(claims_b64)),
        )
    except (ValueError, KeyError, UnicodeDecodeError):
        return None


def _lan_ip() -> str:
    """Best-effort primary LAN IP, for the startup hint."""
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        s.close()


class Handler(BaseHTTPRequestHandler):
    server_version = "mock-uemb/1.0"

    # Truncation limit for logged bodies; set from --max-body. 0 = unlimited.
    max_body_log = 2000

    # ── routing ──────────────────────────────────────────────────────────────
    def do_GET(self) -> None:  # noqa: N802 (stdlib naming)
        parsed = urlparse(self.path)
        path = parsed.path.rstrip("/")
        query = parse_qs(parsed.query)

        self._log_request()

        if "/profiles/" in path:
            profile_id = path.rsplit("/", 1)[-1]
            body = dict(PROFILE)
            if profile_id:
                body["id"] = profile_id  # echo requested id back
            return self._json(200, body)

        if path.endswith("/detailed-device-summary"):
            return self._device_summary(query)

        if "/users/" in path:
            user_id = path.rsplit("/", 1)[-1]
            body = dict(USER)
            if user_id:
                body["id"] = user_id  # echo requested id back
            return self._json(200, body)

        if path in ("", "/health", "/uemb"):
            return self._json(200, {"status": "ok", "service": "mock-uemb"})

        return self._json(404, {"error": "not found", "path": self.path})

    def do_POST(self) -> None:  # noqa: N802 (stdlib naming)
        path = urlparse(self.path).path.rstrip("/")
        raw = self._read_raw_body()
        self._log_request(raw)
        body = _as_json_dict(raw)

        if path.endswith("/device/agent/handoff"):
            return self._handoff(body)

        if path.endswith("/device/agent/telemetry"):
            return self._telemetry(body)

        return self._json(404, {"error": "not found", "path": self.path})

    # ── responses ────────────────────────────────────────────────────────────
    def _handoff(self, body: dict) -> None:
        """Mint fake DPoP-bound tokens and hand back the device UUID.

        Mirrors `AgentHandoffRequest` / `AgentHandoffResponse`. The app keys
        every console call off the returned `deviceId`, so this returns the
        same id the canned device summary carries.
        """
        missing = [
            f
            for f in ("agentId", "nonce", "integrityToken", "dpopPublicKeyJwk", "dpopProof")
            if not body.get(f)
        ]
        if missing:
            print(f"[{_now()}] handoff REJECTED — missing {', '.join(missing)}")
            return self._json(400, {"error": "invalid_request", "missing": missing})

        jwk = body["dpopPublicKeyJwk"]
        print(f"[{_now()}] handoff for agentId={body['agentId']} nonce={body['nonce']}")

        # Echo back what the proof claims, so a bad htm/htu or a proof signed
        # by a different key than the body advertises is obvious in the log.
        parsed = _inspect_dpop_proof(body["dpopProof"])
        if parsed is None:
            print("           dpopProof: unparseable")
        else:
            header, claims = parsed
            print(
                f"           dpopProof: typ={header.get('typ')} alg={header.get('alg')} "
                f"htm={claims.get('htm')} htu={claims.get('htu')} jti={claims.get('jti')}"
            )
            if header.get("jwk") != jwk:
                print("           ⚠ proof header jwk != dpopPublicKeyJwk in body")

        key_hash = _jwk_thumbprint(jwk)
        if key_hash is None:
            print(f"           ⚠ dpopPublicKeyJwk is not a usable EC JWK: {jwk}")
            return self._json(400, {"error": "invalid_dpop_public_key_jwk"})
        print(f"           binding tokens to key thumbprint {key_hash}")

        self._json(
            200,
            {
                "accessToken": "eyJhbGciOi...<device_access_jwt>",
                "refreshToken": "eyJhbGciOi...<device_refresh_jwt>",
                "expiresIn": 300,
                "tokenType": "DPoP",
                "dpopPublicKeyHash": key_hash,
                "deviceId": DEVICE["id"],
            },
        )

    def _telemetry(self, body: dict) -> None:
        """Accept an `AgentTelemetryRequest` and summarise it on the console."""
        missing = [f for f in ("agentId", "timestamp", "locationStatus") if not body.get(f)]
        if missing:
            print(f"[{_now()}] telemetry REJECTED — missing {', '.join(missing)}")
            return self._json(400, {"error": "invalid_request", "missing": missing})

        geo = body.get("geoData") or {}
        where = (
            f"{geo['latitude']}, {geo['longitude']} (±{geo.get('accuracy', '?')}m"
            f"{', MOCKED' if geo.get('isMocked') else ''})"
            if "latitude" in geo and "longitude" in geo
            else "no fix"
        )
        print(
            f"[{_now()}] telemetry accepted: agentId={body['agentId']} "
            f"status={body['locationStatus']} at={body['timestamp']} → {where}"
        )
        self._json(200, {"status": "accepted"})

    def _read_raw_body(self) -> str:
        length = int(self.headers.get("Content-Length") or 0)
        if not length:
            return ""
        try:
            return self.rfile.read(length).decode("utf-8")
        except UnicodeDecodeError:
            return "<non-utf8 body>"

    # ── logging ──────────────────────────────────────────────────────────────
    def _log_request(self, raw_body: str = "") -> None:
        """Print the request line, every header, and the body as sent."""
        print(f"\n[{_now()}] ──▶ {self.command} {self.path}  from {self.address_string()}")
        for name, value in self.headers.items():
            print(f"           {name}: {value}")
        if raw_body:
            print(f"           request body ({len(raw_body)} bytes):")
            print(_indent(_pretty(raw_body), self.max_body_log))

    def _log_response(self, status: int, body: str) -> None:
        print(f"[{_now()}] ◀── {status}  ({len(body)} bytes)")
        print(_indent(_pretty(body), self.max_body_log))

    def _device_summary(self, query: dict) -> None:
        ids = query.get("ids", [""])[0]
        try:
            size = int(query.get("pageSize", ["1"])[0])
            number = int(query.get("pageNumber", ["0"])[0])
        except ValueError:
            size, number = 1, 0

        device = dict(DEVICE)
        if ids:
            device["id"] = ids.split(",")[0]  # echo requested id back

        envelope = {
            "page": {
                "size": size,
                "number": number,
                "totalElements": 1,
                "totalPages": 1,
            },
            "content": [device],
        }
        self._json(200, envelope)

    def _json(self, status: int, payload: dict) -> None:
        body = json.dumps(payload).encode("utf-8")
        self._log_response(status, body.decode("utf-8"))
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    # The default access line would duplicate what _log_request already prints.
    def log_message(self, fmt: str, *args) -> None:
        pass


def main() -> None:
    ap = argparse.ArgumentParser(description="Mock CDOT UMDM backend")
    ap.add_argument("--host", default="0.0.0.0", help="bind address")
    ap.add_argument("--port", type=int, default=8090, help="port (default 8090)")
    ap.add_argument(
        "--max-body",
        type=int,
        default=2000,
        help="truncate logged bodies past this many chars (0 = log in full)",
    )
    args = ap.parse_args()

    Handler.max_body_log = args.max_body
    httpd = ThreadingHTTPServer((args.host, args.port), Handler)
    ip = _lan_ip()
    print("Mock backend listening — point the app's base_url at:")
    print(f"    Android emulator : http://10.0.2.2:{args.port}")
    print(f"    iOS simulator    : http://127.0.0.1:{args.port}")
    print(f"    Physical device  : http://{ip}:{args.port}")
    print("Endpoints ({platform} = android | ios):")
    print("    POST /{platform}/device/agent/handoff")
    print("    POST /{platform}/device/agent/telemetry")
    print("    GET  /{platform}/detailed-device-summary?ids={id}")
    print("    GET  /{platform}/profiles/{id}")
    print("Ctrl-C to stop.\n")
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
        httpd.shutdown()


if __name__ == "__main__":
    main()
