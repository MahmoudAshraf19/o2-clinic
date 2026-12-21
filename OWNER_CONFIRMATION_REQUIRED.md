# OWNER CONFIRMATION REQUIRED — O2 CLINIC

Items below cannot be verified from source code alone and require explicit confirmation or external configuration by the clinic owner / administrator before App Store submission:

## 1. Legal & Privacy Policy Confirmations (`app_constants/privacyPolicy`, `app_constants/termsAndConditions`)
- **Data Retention Periods:** Confirm the exact legal retention duration for medical/administrative appointment records, chat logs, and audit logs under local Palestinian healthcare/commercial regulations.
- **Privacy Contact Email (`privacy@o2clinic.ps`):** Confirm that `privacy@o2clinic.ps` is actively monitored and receives patient privacy/deletion requests.
- **Cancellation, Rescheduling & No-Show Policy:** Confirm exact cut-off windows (e.g., hours before appointment) and any applicable clinic fee/refund rules in `app_constants/termsAndConditions`.
- **Governing Law & Jurisdiction:** Confirm the exact governing law and competent court jurisdiction in the Terms & Conditions.
- **Account Deletion vs Historical Records:** Confirm that anonymizing PII (`"Deleted User"`) on historical `bookings` while deleting `Users/{uid}`, `notifications`, `users/{uid}/` Storage files, and Firebase Auth account matches your legal policy.
- **Legal Translation Review:** Arabic, English, and Hebrew UI/legal texts should be reviewed by a qualified legal/medical translator before final publishing.

## 2. Apple Developer & App Store Connect External Setup
- **Apple Developer Team & Signing:** Set `DEVELOPMENT_TEAM` and Distribution Signing/Provisioning Profile in Xcode (`ios/Runner.xcodeproj/project.pbxproj`) on macOS with **Xcode 26 / iOS 26 SDK**.
- **APNs Authentication Key (`.p8`):** Generate in Apple Developer Portal and upload to **Firebase Console → Project Settings → Cloud Messaging → Apple app configuration** for Bundle ID `com.o2clinic.platform`.
- **Apple Sign-In Service / Firebase Auth:** Enable the **Apple** provider in Firebase Authentication Console.
- **Apple DeviceCheck Credentials (Firebase Secrets):** Configure `APPLE_TEAM_ID`, `APPLE_DEVICECHECK_KEY_ID`, and `APPLE_DEVICECHECK_PRIVATE_KEY` in Firebase Functions environment/secrets so `welcomeDiscount.js` performs live Apple DeviceCheck verification.
- **App Store Connect Metadata:**
  - Public Privacy Policy URL: `https://o2-clinic.web.app/privacy`
  - Public Terms URL: `https://o2-clinic.web.app/terms`
  - Account Deletion URL: `https://o2-clinic.web.app/delete-account`
  - **Demo Account** (non-real patient test credentials) + Review Notes for App Review.

## 3. Google Cloud Console & Firebase Deployment
- **Google Maps API Key Separation & Rotation:**
  - Restrict a dedicated iOS Maps key to **Maps SDK for iOS** + Bundle ID `com.o2clinic.platform` (update `ios/Runner/AppDelegate.swift`).
  - Restrict a dedicated Android Maps key to **Maps SDK for Android** + Package Name + SHA-1 (`android/app/src/main/AndroidManifest.xml`).
  - Configure `GOOGLE_MAPS_DIRECTIONS_API_KEY` as a Firebase Functions secret for `getDirectionsRoute`, then rotate/revoke the old shared key `AIzaSyBNKXP...`.
- **Deploy Backend Changes:**
  - `firebase deploy --only functions,firestore:rules`
