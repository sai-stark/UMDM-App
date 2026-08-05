# Companion app policy entry

What the UEMB policy has to say about `com.cdotb.umdm.companion` for location
telemetry to survive a reboot. Nothing here is read by the app — it is applied
by Android Device Policy on the device, and the app only observes the result.

## Why this is needed

The tracking foreground service already restarts itself after a reboot: the
`flutter_background_service` `BOOT_COMPLETED` receiver starts it, and
`autoStartOnBoot: true` in `BackgroundTrackingService.initialize` arms it.

What it cannot do on its own is get a fix. Android withholds while-in-use
location from a foreground service that was started from the background, and a
`BOOT_COMPLETED` receiver is the background. Only `ACCESS_BACKGROUND_LOCATION`
("Allow all the time") works there.

The app asks for that grant itself on unmanaged installs, but the request lands
the user on an Android Settings page. Granting it from policy is silent, and is
the intended path for a managed fleet.

## The application policy entry

Added to `applicationPolicies` in the profile. Shape follows the existing
entries in that array.

```json
{
  "devicePolicyType": "AndroidApplicationPolicy",
  "packageName": "com.cdotb.umdm.companion",
  "applicationName": "CDOT UMDM",
  "installType": "FORCE_INSTALLED",
  "disabled": false,
  "defaultPermission": "GRANT",
  "permissionGrants": [
    { "permission": "android.permission.ACCESS_FINE_LOCATION", "policy": "GRANT" },
    { "permission": "android.permission.ACCESS_COARSE_LOCATION", "policy": "GRANT" },
    { "permission": "android.permission.ACCESS_BACKGROUND_LOCATION", "policy": "GRANT" },
    { "permission": "android.permission.POST_NOTIFICATIONS", "policy": "GRANT" },
    { "permission": "android.permission.CAMERA", "policy": "GRANT" },
    { "permission": "android.permission.READ_PHONE_STATE", "policy": "GRANT" }
  ],
  "config": {},
  "accessibleTrackIds": []
}
```

`ACCESS_BACKGROUND_LOCATION` is the one that matters for reboot-survival. The
rest are listed so the app never prompts: `POST_NOTIFICATIONS` keeps the
mandatory foreground-service disclosure visible, `CAMERA` is QR enrollment,
`READ_PHONE_STATE` is device identity in the payload.

`defaultPermission: "GRANT"` covers anything added later; the explicit list is
kept anyway so a reviewer can see what the app actually holds.

### Fleet-wide alternative

`commonSettingsPolicy.defaultAppPerms` is currently `"ASKALL"`. Setting it to
`"GRANTALL"` would auto-grant for every app in the policy. Prefer the per-app
`permissionGrants` above — `GRANTALL` also silently grants camera, microphone
and location to Paytm, PhonePe and Outlook, which is not the same decision.

## Setup action

`BOOT_COMPLETED` is never delivered to an app in the stopped state — installed
but never opened, or force-stopped. Until someone opens the companion app once,
reboot-resume cannot work at all, however the permissions are set.

Marking it required for setup makes provisioning launch it, which takes the app
out of the stopped state before the first reboot:

```json
"setupActions": [
  {
    "launchApp": { "packageName": "com.cdotb.umdm.companion" },
    "title": { "defaultMessage": "C-DoT UMDM" },
    "description": { "defaultMessage": "Finish device setup" }
  }
]
```

Under the raw Android Management API this is `policies.setupActions`; check the
UEMB profile schema for its equivalent field before publishing.

## Battery optimization

Not addressed by the above. On OEM builds that kill background services
aggressively (Xiaomi, Oppo, Vivo, Samsung) the tracking service can be killed
and stay dead until the next boot. The plugin's `WatchdogReceiver` re-arms every
5 seconds but falls back to `setAndAllowWhileIdle` on Android 13+, which the
system is free to defer.

If the fleet hits this, the fix is a policy-level battery exemption rather than
app code — the app holds no `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` permission
and asking for one from a managed app is the wrong layer.

## Verifying it landed

The device's `nonComplianceDetails` reports rejected grants — the sample device
in `tools/mock_uemb_server.py` already shows four entries against
`com.cdotb.umdm.launcher`'s `permissionGrants` with reason `API_LEVEL`. Check
that no equivalent entry appears for the companion package.

On the wire, telemetry now distinguishes the two grants in `locationStatus`:

| value | meaning |
| --- | --- |
| `granted` | background grant held — telemetry survives a reboot |
| `granted_foreground_only` | while-in-use only — reports on schedule, but a boot-started service will carry no coordinates |

A device sending `granted_foreground_only` is one this policy has not reached.
