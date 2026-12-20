# React Native: Custom Native Modules (TurboModules, Fabric & Expo Modules API)

> **Purpose:** Principal-level standards for writing native iOS (Swift/Obj-C++), Android (Kotlin), and C++ JSI modules under React Native New Architecture (TurboModules + Fabric) and Expo Modules API, including threading, memory safety, and contract generation.  
> **Companions:** [expo.md](./expo.md), [cli.md](./cli.md), [security.md](./security.md), [advanced/performance.md](./advanced/performance.md).

---

## 1. Decision Tree: Which Native Path?

1. **Pure JS/TS possible?** Always exhaust JS/existing maintained packages first (zero native maintenance cost).
2. **Existing maintained package exists?** Verify New Architecture support, license, bundle size, maintenance cadence (commits/PR response), and privacy manifest before adding.
3. **Custom native needed inside Expo (or library consumed by Expo + Bare)?** Prefer **Expo Modules API** (ergonomic Swift + Kotlin DSL, autolinked, zero Obj-C++ boilerplate, works in both Expo and Bare CLI).
4. **Custom ultra-low-latency / C++ shared engine / pure Bare CLI?** Build a **TurboModule** (with Codegen TypeScript spec) or **Fabric Native Component**.

---

## 2. TurboModule Spec Rules (Codegen)

Define a single strict TypeScript spec (`Native<Name>.ts`) consumed by Codegen to guarantee ABI safety across JS, C++, Kotlin, and Obj-C++:

```ts
// specs/NativeCryptoDigest.ts
import type { TurboModule } from 'react-native';
import { TurboModuleRegistry } from 'react-native';

export interface Spec extends TurboModule {
  // Async preferred for CPU/IO work so the JS thread never stalls
  sha256Async(inputBase64: string): Promise<string>;
  // Sync ONLY for O(1) micro-reads (< 0.1ms), e.g., reading cached OS constant
  getHardwareTier(): string;
}

export default TurboModuleRegistry.getEnforcing<Spec>('CryptoDigest');
```

### Contract Invariants
- Never pass large binary buffers as JS `number[]` or base64 JSON strings in hot loops (60fps audio/camera/video). Use **ArrayBuffer / JSI HostObject** or direct native file URIs.
- Codegen specs forbid union string literals in older RN versions, arbitrary `any`, and complex recursive types — stick to flat primitives, `Object` shapes, `Array`, and `Promise<T>`.
- Handle **nullability and platform errors** explicitly: reject Promises with structured error codes (`ERR_BIOMETRY_LOCKOUT`, `ERR_DISK_FULL`), never swallow exceptions or crash the host app with `fatalError()` / unchecked Kotlin `!!`.

---

## 3. Expo Modules API (Recommended Modern Swift/Kotlin Pattern)

```swift
// ios/CryptoDigestModule.swift
import CryptoKit
import ExpoModulesCore

public final class CryptoDigestModule: Module {
  public func definition() -> ModuleDefinition {
    Name("CryptoDigest")

    AsyncFunction("sha256Async") { (inputBase64: String) -> String in
      guard let data = Data(base64Encoded: inputBase64) else {
        throw Exception(name: "ERR_INVALID_BASE64", description: "Input is not valid base64")
      }
      let digest = SHA256.hash(data: data)
      return digest.map { String(format: "%02x", $0) }.joined()
    }

    Function("getHardwareTier") { () -> String in
      ProcessInfo.processInfo.physicalMemory >= 6_000_000_000 ? "high" : "standard"
    }
  }
}
```

```kotlin
// android/src/main/java/com/company/cryptodigest/CryptoDigestModule.kt
package com.company.cryptodigest

import android.app.ActivityManager
import android.content.Context
import android.util.Base64
import expo.modules.kotlin.exception.CodedException
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition
import java.security.MessageDigest

class CryptoDigestModule : Module() {
  override fun definition() = ModuleDefinition {
    Name("CryptoDigest")

    AsyncFunction("sha256Async") { inputBase64: String ->
      val bytes = try {
        Base64.decode(inputBase64, Base64.DEFAULT)
      } catch (_: IllegalArgumentException) {
        throw CodedException("ERR_INVALID_BASE64", "Input is not valid base64")
      }
      MessageDigest.getInstance("SHA-256")
        .digest(bytes)
        .joinToString("") { "%02x".format(it) }
    }

    Function("getHardwareTier") {
      val ctx = appContext.reactContext ?: return@Function "unknown"
      val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
      val info = ActivityManager.MemoryInfo()
      am.getMemoryInfo(info)
      if (info.totalMem >= 6_000_000_000L) "high" else "standard"
    }
  }
}
```

---

## 4. Threading & Lifecycle Safety Rules

- **Never block the UI/Main thread** with disk I/O, crypto on large buffers, SQLite writes, or synchronous IPC → triggers **Android ANR (>5s)** or **iOS Watchdog kills (`0x8badf00d`)**.
- **Never touch UIKit / Android View hierarchies off the main thread.** Dispatch UI updates via `DispatchQueue.main.async` / `runOnUiThread`.
- **Guard against Activity/Fragment nullability on Android.** Background callbacks can fire after an Activity is destroyed; use `WeakReference` and detach listeners in `onDestroy` / `invalidate()` to avoid memory leaks.
- **Keep references weakly in event emitters** (`weak self` in Swift closures) and remove observers on `OnDestroy` / `deinit`.
- **Clean up C++/JSI resources** deterministically; never hold raw `jsi::Runtime*` pointers across asynchronous threads (UB / SIGSEGV).

---

## 5. Security, Packaging & Testing

- **Validate every argument crossing JS → native** (size caps, allowed path prefixes to prevent path traversal, URL scheme allowlists).
- **Ship `PrivacyInfo.xcprivacy`** inside the module podspec if it invokes Apple Required Reason APIs.
- **Add native unit tests** (XCTest for Swift, JUnit for Kotlin) for parsing, error paths, and edge cases; verify JS contract via Jest mocks + physical-device Maestro test.
- **ProGuard / R8 consumer rules:** Ship `consumer-rules.pro` in Android library modules so release minification never strips reflective entry points.
