# React Native Advanced: Push Notifications (APNs, FCM v1 & Notification Hygiene)

> **Purpose:** End-to-end push notification architecture across iOS (APNs) and Android (FCM HTTP v1), Android 13+ channels & permissions, token lifecycle, silent/data pushes, rich actions, deduplication, and security invariants.  
> **Companions:** [permissions.md](./permissions.md), [deep-links.md](./deep-links.md), [../auth.md](../auth.md), [../security.md](../security.md).

---

## 1. Architecture & Transport Standard

- **FCM HTTP v1 API only** (legacy FCM server keys are deprecated and removed). Use **APNs token-based `.p8` key** (never expires annually like `.p12` certs) stored securely on backend/Expo Push Service.
- **Stack options:** `expo-notifications` (standard for Expo SDK 52+) or `@react-native-firebase/messaging` + `@notifee/react-native` (advanced custom layouts, foreground actions, critical alerts, full-screen call UI).
- **Push delivery is best-effort and unencrypted at display layer.** Never transmit passwords, OTP codes, full account numbers, or sensitive medical/financial PII inside notification bodies or lock-screen titles. Send a lightweight identifier (`orderId`) and fetch sensitive details after the user authenticates in-app.

---

## 2. Device Token Lifecycle (Server Sync Invariants)

1. **Fetch token** only after user grants permission (or silently retrieve iOS provisional/Android pre-13 token if business-appropriate).
2. **Register idempotently:** `POST /api/v1/devices/push-token` with `{ token, platform, appVersion, deviceId, locale, timezone }`. Backend stores `(userId, tenantId, deviceId)` uniquely — **one row per physical install**.
3. **Refresh listener:** Always subscribe to `onTokenRefresh` / `addPushTokenListener`; OSes rotate tokens on app restore, reinstall, or Play Services updates.
4. **Logout / Account Switch:** **Immediately** dissociate `deviceId` / `pushToken` from the logged-out `userId` on the backend (prevents User B's confidential alerts arriving on a shared device still bound to User A).
5. **Invalid token pruning:** Backend deletes tokens returning APNs `410 Unregistered` / FCM `UNREGISTERED` automatically.

---

## 3. Android Channels & Runtime Permissions

Create explicit **Android Notification Channels** early during app startup (users can mute/customize per category; channel importance cannot be upgraded retroactively after creation):

| Channel ID | Importance | Use Case |
|---|---|---|
| `transactional_urgent` | `HIGH` | Delivery arrival, security alerts, MFA approvals |
| `messages` | `HIGH` | Direct messages / chats |
| `order_updates` | `DEFAULT` | Shipping progress, invoice paid |
| `marketing` | `LOW` | Promotions, digests (easy opt-out, never bundle with urgent!) |

- **Never request notification permission on cold launch frame 1.** Show a contextual pre-prompt explaining concrete value right after a relevant action (e.g., placing an order or joining a chat).
- Respect **in-app granular preferences** synced with backend so turning off "Marketing" doesn't force the user to revoke OS-level notifications altogether.

---

## 4. Handling All 3 App States

| App State | Notification Tap Behavior | Display Responsibility |
|---|---|---|
| **Foreground** | Handler decides whether to show banner/alert (`setNotificationHandler`) — suppress chat banner if user is already viewing that exact thread | App JS / Notifee |
| **Background** | `addNotificationResponseReceivedListener` fires → validate deep link → navigate | OS System Tray |
| **Killed (Cold Start)** | `getLastNotificationResponseAsync()` read **once** after auth & navigation ready (deduplicate by `notificationId` so relaunch doesn't re-open stale alert) | OS System Tray |

---

## 5. Rich Media, Badges & Silent Pushes

- **Badge Count Reconciliation:** Recompute unread badge count authoritatively from the server (or local synced unread count) on foreground & logout — never blindly increment `+1` without reset logic.
- **Silent / Background Data Pushes (`content-available: 1`):** Heavily rate-limited and throttled by iOS (Low Power Mode / user force-quit disables delivery completely). Treat silent pushes as a **best-effort cache-warm hint**, never a guaranteed sync trigger.
- **iOS Notification Service Extension (`UNNotificationServiceExtension`):** Required for image attachments, end-to-end payload decryption, or dynamic localization before lock-screen display.
- **Deduplication:** Include a unique `collapseId` / `apns-collapse-id` and `eventId` so retries or burst updates overwrite stale banners cleanly.
