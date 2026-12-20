# React Native: Bare CLI Setup & Native Build Workflows

> **Purpose:** Engineering specification for bare React Native CLI (`@react-native-community/cli`) project initialization, native iOS/Android toolchain pinning, Metro/Hermes/New Architecture configuration, signing, and Fastlane CI builds.  
> **Companions:** [react-native-cli.md](./react-native-cli.md) (CLI-vs-Expo decision matrix & RN upgrade playbooks), [expo.md](./expo.md), [native-modules.md](./native-modules.md), [project-structure.md](./project-structure.md).

---

## 1. Scope & When This File Applies

Use this guide when maintaining or bootstrapping a **bare React Native CLI** repository (`ios/` and `android/` committed and hand-managed). For Expo-managed / Continuous Native Generation (CNG) workflows, use [expo.md](./expo.md). To decide between Expo and Bare CLI or plan major RN upgrades, see [react-native-cli.md](./react-native-cli.md).

---

## 2. Deterministic Toolchain Pinning

Drift between developer laptops and CI runners causes 80% of native build failures. Commit version files at repo root:

| Tool | Version Pin File | Baseline |
|---|---|---|
| Node.js | `.nvmrc` / `.node-version` | `22.x` LTS |
| Package Manager | `package.json#packageManager` | `pnpm@9.x` (with `node-linker=hoisted` in `.npmrc` for autolinking compatibility) |
| Ruby (CocoaPods / Fastlane) | `.ruby-version` + `Gemfile` / `Gemfile.lock` | `3.3.x` + Bundler |
| JDK | `.java-version` / Gradle toolchain | `17` (exact match for AGP 8.x / RN 0.76+) |
| CocoaPods | `Gemfile` | `~> 1.15` (always run via `bundle exec pod install`) |
| Xcode | `.xcode-version` / CI image tag | Latest App Store required SDK (Xcode 16+) |
| Watchman | Homebrew / CI setup | Latest stable |

### pnpm `.npmrc` Requirement for RN CLI
```ini
node-linker=hoisted
public-hoist-pattern[]=*react-native*
public-hoist-pattern[]=*@react-native*
```
> Always verify Gradle/CocoaPods autolinking resolves cleanly after package upgrades (`npx react-native config`).

---

## 3. Bootstrap & New Architecture Configuration

```bash
npx @react-native-community/cli@latest init MyApp --version 0.77.x --pm npm
```

### Android (`android/gradle.properties`)
```properties
# New Architecture (Fabric + TurboModules + Bridgeless) — default on 0.76+
newArchEnabled=true
hermesEnabled=true

# ABI splits / targets — include arm64-v8a & armeabi-v7a for release; add x86_64 for emulators
reactNativeArchitectures=armeabi-v7a,arm64-v8a,x86,x86_64

# Performance & build cache
org.gradle.jvmargs=-Xmx4096m -XX:MaxMetaspaceSize=1024m -XX:+HeapDumpOnOutOfMemoryError -Dfile.encoding=UTF-8
org.gradle.parallel=true
org.gradle.caching=true
org.gradle.configureondemand=false
android.useAndroidX=true
android.enableJetifier=false
```

### Android Build Variants (`android/app/build.gradle`)
Isolate `dev`, `staging`, and `prod` side-by-side on the same device using `productFlavors` with distinct `applicationIdSuffix` (`.dev`, `.staging`), app names, deep-link hosts, and Firebase configs (`src/dev/google-services.json`, `src/staging/...`, `src/prod/...`).

Enable release hardening:
- `minifyEnabled true` (R8) + `shrinkResources true`
- Maintain explicit ProGuard keep rules for reflection-heavy SDKs, Hermes, Reanimated, and TurboModules in `proguard-rules.pro`.
- Strip debug symbols cleanly while archiving `mapping.txt` and native `.so` symbols for Sentry/Crashlytics.

### iOS (`ios/Podfile`)
```ruby
# Resolve react_native_pods.rb with node to allow hoisting
require Pod::Executable.execute_command('node', ['-p',
  'require.resolve("react-native/scripts/react_native_pods.rb", {paths: [process.argv[1]]})',
  __dir__]).strip

platform :ios, min_ios_version_supported
prepare_react_native_project!

target 'MyApp' do
  config = use_native_modules!

  use_react_native!(
    :path => config[:reactNativePath],
    :app_path => "#{Pod::Config.instance.installation_root}/..",
    :hermes_enabled => true,
    :fabric_enabled => true,
    :new_arch_enabled => true
  )

  post_install do |installer|
    react_native_post_install(
      installer,
      config[:reactNativePath],
      :mac_catalyst_enabled => false,
      :ccache_enabled => ENV['USE_CCACHE'] == '1'
    )
    # Enforce consistent deployment target across all pods
    installer.pods_project.targets.each do |target|
      target.build_configurations.each do |cfg|
        cfg.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = min_ios_version_supported
      end
    end
  end
end
```

---

## 4. Metro Bundler Configuration (`metro.config.js`)

```js
const { getDefaultConfig, mergeConfig } = require('@react-native/metro-config');
const path = require('path');

const projectRoot = __dirname;
const defaultConfig = getDefaultConfig(projectRoot);

/** @type {import('@react-native/metro-config').MetroConfig} */
const config = {
  resolver: {
    sourceExts: [...defaultConfig.resolver.sourceExts, 'cjs', 'mjs'],
    // Prevent duplicate React instances in monorepos
    unstable_enablePackageExports: true,
  },
  transformer: {
    getTransformOptions: async () => ({
      transform: {
        experimentalImportSupport: false,
        inlineRequires: true, // Significant cold-start TTI improvement
      },
    }),
  },
};

module.exports = mergeConfig(defaultConfig, config);
```

---

## 5. Signing, Secrets & Reproducible Native Builds

- **Android Upload Keystore:** Never commit `.jks` / `.keystore` or passwords. Inject via CI encrypted secrets decoded to a temp runner path, referenced via environment variables inside `signingConfigs.release`. Enable **Play App Signing** so upload key rotation stays recoverable.
- **iOS Code Signing:** Use **Fastlane Match** backed by a private encrypted git repo (or App Store Connect API key `.p8` in CI) with `readonly: true` on CI runners. Never store personal developer certs in CI.
- **Clean Rebuild Commands:**
  - Android: `cd android && ./gradlew clean && ./gradlew bundleProdRelease`
  - iOS: `bundle exec pod install --repo-update` + Xcode Archive via `bundle exec fastlane ios beta`
- **Source Map Upload:** Always generate and upload JS source maps + Hermes bytecode map (`index.android.bundle.map` / `main.jsbundle.map`) and iOS dSYMs during CI builds; **never** bundle `.map` files inside the shipped `.ipa`/`.aab`.

---

## 6. Native CI Pipeline Stages

1. **JS Checks (Linux, fast):** `pnpm lint`, `pnpm typecheck`, `pnpm test`, `pnpm exec react-native bundle` dry-run.
2. **Android Build (Linux + Gradle cache):** Decode keystore → `./gradlew testProdReleaseUnitTest bundleProdRelease` → upload AAB + ProGuard mapping + source maps → publish to Play Internal Testing.
3. **iOS Build (macOS + CocoaPods/ccache):** `bundle exec pod install --deployment` → `fastlane match` (readonly) → `gym` archive → upload dSYMs + source maps → upload `.ipa` to TestFlight.
4. **Native Sanity Gate:** Run Maestro/Detox smoke tests against the compiled release/profile artifact before promoting out of internal testing (see [advanced/testing.md](./advanced/testing.md)).
