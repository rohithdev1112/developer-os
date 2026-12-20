# React Native Advanced: Runtime Permissions & Privacy UX

> **Purpose:** Production runtime permission orchestration across iOS and Android (including Android 13+/14+ granular media & partial photo access, notification, location, camera, biometrics) with contextual pre-prompts, permanent-denial recovery, and App/Play Store declaration compliance.  
> **Companions:** [app-store.md](./app-store.md), [play-store.md](./play-store.md), [notifications.md](./notifications.md), [maps.md](./maps.md).

---

## 1. Non-Negotiable Principles

- **Least privilege.** Request only permissions strictly required for an active user feature — never bundle speculative "just in case" permissions (Google Play actively removes apps requesting broad storage, SMS, call log, or background location without core justification).
- **Never prompt on Cold Launch.** Request a permission **just-in-time** when the user taps the feature that needs it (e.g., tapping "Scan QR" triggers Camera rationale).
- **Use OS permission-less pickers wherever possible:**
  - Photo selection → **Android Photo Picker / iOS PHPicker** (`expo-image-picker` / `launchImageLibraryAsync`) requires **zero** broad storage/photo-library read permission!
  - Document selection → **OS Document Picker** (`expo-document-picker`).
  - One-time QR/barcode or location entry → graceful manual fallback.

---

## 2. Permission State Machine

Model every permission explicitly using a 4-state contract:

```text
UNDETERMINED  ──(contextual pre-prompt -> OS dialog)──►  GRANTED
      │                                                    │
      └──► DENIED (canAskAgain: true)                      └──► LIMITED (iOS Photos / Android 14+ Selected Photos)
                │
                └──(user denies again / Don't Ask Again)──► BLOCKED (canAskAgain: false -> Link to OS Settings)
```

### Handling Each State Cleanly
- **Contextual pre-prompt (before OS prompt):** Explain concretely **why** the permission helps *the user* and what happens if they decline. Offer a clear "Continue" + "Not now" button — **never** disguise an exit button or block the whole app if declined (unless the feature itself cannot function without it).
- **`LIMITED` / Partial Access (iOS 14+ & Android 14+):** Treat partial photo selection as **success**, not failure! Provide a subtle "Manage selected photos" button when user wants to add more items.
- **`BLOCKED` (`canAskAgain === false`):** OS will silently ignore repeated requests. Show a clear inline explanation and a button calling `Linking.openSettings()`.
- **Re-check on foreground (`AppState === 'active'`):** Users frequently grant/revoke permissions in OS Settings and switch back to the app. Refresh permission status automatically on foreground resume.

---

## 3. Platform-Specific Traps (iOS & Android 13–15)

| Permission | Gotcha | Required Action |
|---|---|---|
| **Notifications** | Android 13+ requires `POST_NOTIFICATIONS` runtime prompt | Gate behind contextual pre-prompt; gracefully degrade to in-app inbox |
| **Media / Photos** | Android 13 split `READ_EXTERNAL_STORAGE` into `READ_MEDIA_IMAGES` / `VIDEO` / `AUDIO`; Android 14+ adds `READ_MEDIA_VISUAL_USER_SELECTED`; Play restricts broad media perms | Prefer Android Photo Picker; audit manifest merged permissions from 3rd-party SDKs! |
| **Location** | Android 12+ lets users choose **Approximate** vs **Precise**; iOS allows **Once** + **Reduced Accuracy** | Support approximate/once cleanly; never loop-harass for Precise unless navigation/delivery strictly requires it |
| **Background Location** | Play Store manual review + video demo; iOS blue status indicator | Separate step **after** foreground location granted; prominent disclosure modal before OS dialog |
| **Camera / Mic** | Apple requires clear `NSCameraUsageDescription` / `NSMicrophoneUsageDescription` | State concrete user benefit (never generic `"App needs camera"`) |
| **Bluetooth** | Android 12+ split `BLUETOOTH_SCAN` / `CONNECT` (`neverForLocation` flag avoids forced location prompt!) | Add `usesPermissionFlags="neverForLocation"` when not inferring physical location |

---

## 4. Transitive Manifest Audit (CI Check)

Third-party SDKs frequently sneak unwanted permissions into the merged `AndroidManifest.xml` (e.g., `READ_PHONE_STATE`, `AD_ID`, `ACCESS_FINE_LOCATION`, `READ_EXTERNAL_STORAGE`).

- Inspect `android/app/build/outputs/logs/manifest-merger-prodRelease-report.txt` during CI/release reviews.
- Explicitly remove unwanted SDK-injected permissions using `tools:node="remove"` inside `AndroidManifest.xml` (or `blockedPermissions` in Expo `app.config.ts`).
- Ensure every remaining permission matches your **Apple Privacy Nutrition Labels** and **Google Play Data Safety Form** verbatim.
