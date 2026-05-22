# CDOT Launcher Overview

This document provides a high-level summary of the CDOT Launcher architecture, required permissions, and potential performance bottlenecks.

## 1. Broad Application Flow
The CDOT Launcher is a Flutter-based custom home screen designed for Enterprise/MDM use cases.
- **Home Screen Replacement:** It acts as the default Android Launcher, querying installed apps and displaying them in a grid.
- **MDM Managed Configurations:** Settings like SSO authentication methods (Local vs. OIDC), session timeouts, and the specific apps to monitor (`sso_monitored_apps`) are pushed remotely by an MDM administrator via Android App Restrictions.
- **SSO Gating Engine:** A native Kotlin Foreground Service (`KioskOverlayService`) constantly monitors which app the user is launching. 
- **Interception:** If the user attempts to launch a gated app without a valid session (or if the session expires), the native service forces the app into the background and pushes the Flutter `SsoAuthScreen` to the foreground via a MethodChannel event.
- **Kiosk Pinning:** Users can pin specific apps into Kiosk mode using a native floating action button overlay, protected by a PIN code.

## 2. Potential Battery Draining APIs

> **WARNING**
> The application uses several background paradigms that are known to consume significant battery life and may be flagged by Google Play Protect.

- **Background Network Polling:** `KioskOverlayService` runs a continuous `Thread` loop that makes an HTTP request to the OIDC server every 30 seconds to validate token expiration. This prevents the device radio from sleeping.
- **Foreground Service (`specialUse`):** The overlay service runs indefinitely. Keeping a persistent foreground service active forces the OS to allocate memory and CPU priority continuously.
- **Usage Stats Polling:** The service frequently polls `UsageStatsManager` to determine the current foreground application, requiring constant CPU cycles.

## 3. Required Android Permissions & Purposes

> **IMPORTANT**
> The launcher requires highly privileged system permissions to function as a security gate.

| Permission | Android Name | Purpose |
| :--- | :--- | :--- |
| **Display Over Other Apps** | `SYSTEM_ALERT_WINDOW` | Required to draw the floating "Enter Kiosk" / "Unpin" button and the native PIN entry dialog directly on top of launched applications. |
| **Usage Access** | `PACKAGE_USAGE_STATS` | Required by the `KioskOverlayService` to detect exactly which application the user has brought to the foreground so it can apply SSO gating rules. |
| **Foreground Service** | `FOREGROUND_SERVICE` <br> `..._SPECIAL_USE` | Required to keep the `KioskOverlayService` alive in the background indefinitely, ensuring security policies are enforced even when the launcher UI is not visible. |
| **Query All Packages** | `QUERY_ALL_PACKAGES` | Required to scan the device for installed applications so they can be displayed on the launcher home screen grid. |
| **Internet** | `INTERNET` | Required to communicate with the OIDC/Active Directory identity provider for authentication and periodic token validation. |

## 4. Managed Configurations (App Restrictions)

The Launcher is configurable remotely by an MDM administrator via Android App Restrictions. The following keys are supported:

| Configuration Key | Type | Default Value | Purpose |
| :--- | :--- | :--- | :--- |
| `sso_enabled` | Boolean | `true` | When enabled, users must authenticate before launching gated applications. |
| `sso_auth_method` | Choice | `oidc` | Authentication method for the SSO gate. Options: `local`, `oidc`, `ad`. |
| `sso_session_timeout_seconds` | Integer | `60` | Duration (in seconds) an authenticated session remains valid. |
| `oidc_discovery_url` | String | `.../.well-known/openid-configuration` | OpenID Connect discovery endpoint URL. |
| `oidc_client_id` | String | `test_client` | Application/Client ID registered with the identity provider. |
| `oidc_redirect_uri` | String | `cdot.launcher.oauth://oauth2redirect` | Redirect URI for the OIDC callback. |
| `oidc_scopes` | String | `openid profile email` | Space-separated list of OIDC scopes to request. |
| `local_username` | String | `mdm` | Username used when `sso_auth_method` is set to `local`. |
| `local_password` | String | `mdm123` | Password used when `sso_auth_method` is set to `local`. |
| `organization_name` | String | `C-DOT` | Organization name shown in the SSO branding header. |
| `config_scope` | String | `all` | Set to `all` to apply SSO to all apps, or provide a comma-separated list of package names. |
| `sso_monitored_apps` | String | `""` (Empty) | Comma-separated list of specific package names to strictly monitor for SSO. If provided, this overrides `config_scope`. |
| `ad_server_url` | String | `ldap://ad.company.local:389` | Server URL for Custom AD (LDAP). |
| `ad_base_dn` | String | `DC=company,DC=local` | Base Distinguished Name for LDAP queries. |
| `ad_bind_dn_pattern` | String | `{username}@company.local` | Pattern for binding user credentials (e.g. `{username}@company.local`). |
