# Firebase Setup

This branch wires Firebase into the iOS app: anonymous auth, Firestore save sync, and Analytics events. The integration code in `FirebaseFoundation.swift` uses `#if canImport(FirebaseCore)` guards so it compiles whether the SDK is added or not — but it only does anything once you complete the steps below.

## One-time setup (do this in Xcode)

### 1. Add Firebase SDK via Swift Package Manager

1. Open `StormlineSurvivor.xcodeproj` in Xcode.
2. **File → Add Package Dependencies…**
3. URL: `https://github.com/firebase/firebase-ios-sdk.git`
4. Dependency Rule: **Up to Next Major Version** — pick the latest stable (e.g. 12.0.0+).
5. When the package list appears, add these products to the **StormlineSurvivor** target:
   - `FirebaseAuth`
   - `FirebaseFirestore`
   - `FirebaseAnalytics`
   - `FirebaseCrashlytics` *(optional now, recommended before launch)*

   Do **not** add to the test target.

### 2. Add `GoogleService-Info.plist` to the app target

The plist is already at `ios/StormlineSurvivor/StormlineSurvivor/GoogleService-Info.plist` but is **not** in the Xcode target's Copy Bundle Resources phase yet.

1. In Xcode's Project Navigator, right-click the `StormlineSurvivor` group (folder icon, *not* the project root).
2. **Add Files to "StormlineSurvivor"…**
3. Select `GoogleService-Info.plist`.
4. **Important:** uncheck "Copy items if needed" (it's already in place), check the **StormlineSurvivor** target, leave the test target unchecked.
5. Confirm. The file should now show in the Project Navigator and in **Build Phases → Copy Bundle Resources**.

The file is gitignored — it stays local-only until App Check is configured (see § Hardening below).

### 3. Verify the bundle ID matches

- In Xcode: select the project → **Signing & Capabilities** → confirm **Bundle Identifier** is `com.bukmaxinfo.signalfall`.
- In Firebase Console: **Project Settings → General** → confirm the iOS app's bundle ID is `com.bukmaxinfo.signalfall`.

If they don't match, Firebase will fail to initialize at launch.

### 4. Enable Anonymous Auth in Firebase Console

1. Firebase Console → **Authentication → Sign-in method**.
2. Enable **Anonymous**.

Without this, `Auth.auth().signInAnonymously` returns `auth/admin-restricted-operation`.

### 5. Lock Firestore Security Rules

Before first run, **deploy this rule set** in Firebase Console → **Firestore Database → Rules**:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /relaySaves/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

This ensures each player can only read/write their own save. Without these rules, anyone with the API key (which is in any shipped app binary) can write spam data.

## First run: what to verify

Build & run on simulator. After the app launches and you tap Deploy on a chapter:

1. **Firebase Console → Authentication → Users** — a new anonymous user appears.
2. **Firebase Console → Firestore → Data** — after a run completes or a meta-upgrade, a `relaySaves/{uid}` document appears with the player's progression.
3. **Firebase Console → Analytics → DebugView** — events fire. Note: production Analytics has a 24h delay; DebugView is real-time but requires `-FIRDebugEnabled` launch arg in your Xcode scheme.

To enable DebugView during development:
- Xcode: **Product → Scheme → Edit Scheme → Run → Arguments → Arguments Passed On Launch**
- Add: `-FIRDebugEnabled`

## Events currently instrumented

| Event | Fired from | Parameters |
|---|---|---|
| `run_start` | `startGame()` | `chapter` |
| `run_complete` | `completeRun()` | `chapter`, `victory`, `duration_sec`, `score` |
| `level_up` | `applyUpgrade()` | `level`, `upgrade` |
| `meta_upgrade` | `purchaseMetaUpgrade()` | `type`, `tier` |
| `app_open` | (Firebase auto-logs) | — |

Add more in `FirebaseFoundation.swift → AnalyticsEvent` as features ship. Keep the names stable across releases — renaming an event resets its history in Analytics.

## Hardening (do before public launch, not now)

1. **Firebase App Check** with DeviceCheck attestation. Requires Apple Developer enrollment. Locks Firestore/Auth so only your shipped app can call them.
2. After App Check is live and Security Rules are tight, the `GoogleService-Info.plist` can be moved out of `.gitignore` and committed.
3. **Crashlytics** integration: add the `FirebaseCrashlytics` package product, add a Run Script build phase to upload dSYMs.
4. **Cloud Messaging (push)** for daily login reminders. Requires APNs key from Apple Developer Console.

## Troubleshooting

- **`FirebaseApp.configure() not called`** — the `StormlineSurvivorApp.init()` must call `FirebaseFoundation.configure()`. It does.
- **`No such module 'FirebaseCore'`** at build — SPM package not added yet, or not added to the **StormlineSurvivor** target. The `#if canImport` guards will let this branch compile without Firebase, but no events will fire.
- **Anonymous user appears but Firestore writes fail** — Security Rules not deployed, or rules deny the write. Check Console → Firestore → Rules and the rules tab logs.
- **Bundle ID mismatch** at launch — `[FIRApp] The provided GoogleService-Info.plist file is for the app with bundle id ... which doesn't match the current bundle id`. Re-run § 3.
