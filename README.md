<p align="center">
  <img
    src="assets/images/logos/O2_Clinic_Logo_without_background.png"
    alt="O2 Clinic Logo"
    width="190"
  />
</p>

<h1 align="center">O2 Clinic</h1>

<p align="center">
  A cross-platform healthcare mobile application built with Flutter and Firebase for patient care, appointment scheduling, diagnostic inquiries, and real-time clinical communication.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-%5E3.10.4-0175C2?style=flat-square&logo=dart&logoColor=white" alt="Dart SDK ^3.10.4" />
  <img src="https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Web-3DDC84?style=flat-square" alt="Platforms" />
  <img src="https://img.shields.io/badge/Backend-Firebase-FFCA28?style=flat-square&logo=firebase&logoColor=black" alt="Firebase" />
  <img src="https://img.shields.io/badge/State%20Management-GetX-8A2BE2?style=flat-square" alt="GetX" />
  <img src="https://img.shields.io/badge/Localization-EN%20%7C%20AR%20%7C%20HE-0EA5E9?style=flat-square" alt="Localization" />
</p>

---

## Table of Contents

1. [Overview](#overview)
2. [Key Features](#key-features)
3. [User Roles](#user-roles)
4. [Application Screens & Routes](#application-screens--routes)
5. [Technology Stack](#technology-stack)
6. [Architecture](#architecture)
7. [Project Structure](#project-structure)
8. [Backend and Integrations](#backend-and-integrations)
9. [UI/UX and Design System](#uiux-and-design-system)
10. [Localization](#localization)
11. [Getting Started](#getting-started)
12. [Configuration & Firebase Setup](#configuration--firebase-setup)
13. [Running and Building](#running-and-building)
14. [Testing and Code Quality](#testing-and-code-quality)
15. [Security Considerations](#security-considerations)
16. [Screenshots](#screenshots)
17. [About the Developer](#about-the-developer)
18. [License](#license)

---

## Overview

**O2 Clinic** is a Flutter-based healthcare mobile application designed to connect patients and doctors through a unified digital experience. Built on top of Firebase services and a feature-first modular GetX architecture, the application streamlines:

- Discovering medical specialties, doctor profiles, and clinic services.
- Scheduling in-clinic visits and online consultations.
- Exploring diagnostic radiology and cosmetic/medical device catalogs.
- Communicating directly with clinic support and doctors using rich media chat (text, voice notes, images, and video).
- Navigating to the clinic via Google Maps and receiving timely local and push appointment reminders.

---

## Key Features

### Authentication & Account Management
- **Multi-Provider Patient Sign-In:** Supports Email/Password authentication, Google Sign-In (`google_sign_in`), and Sign in with Apple (`sign_in_with_apple`).
- **Patient Registration:** Account creation and profile initialization persisted in Cloud Firestore (`users`).
- **Dedicated Doctor Portal Login:** Separate authentication entry point (`doctorLogin`) that routes medical staff into the Doctor workspace (`doctorNavigation`).

### Patient Dashboard & Discovery
- **Dynamic Quick Actions:** Real-time visibility controls synced with Firestore (`main_buttons_settings/buttons`) to toggle dashboard actions dynamically.
- **Featured & Top-Rated Doctors:** Live doctor listings fetched from Cloud Firestore (`Doctors`) alongside cached specialty categories (`categories`).
- **Promotional Banners & Onboarding:** Dynamic onboarding slides (`onboarding_slides`) and promotional banners (`banners`) managed from the clinic backend.

### Appointment & Service Workflows
- **In-Clinic & Online Booking:** Service selection, doctor selection, and appointment submission persisted to Firestore (`bookings`), backed by an in-memory service cache (`BookingService`).
- **Radiology & Diagnostic Services:** Dedicated radiology catalog (`radiology_services`) with direct inquiry support (`radiologyChat`).
- **Cosmetic & Medical Devices:** Browse cosmetic procedures (`cosmetic_services`) and medical devices, with direct contextual inquiry linking into support chat.
- **Lab Tests Information:** Informational contact screen (`LabTestsScreen`) directing patients to clinic chat support or clinic phone/location details.

### Real-Time Communication
- **Unified Support & Doctor Chat:** Real-time messaging backed by Cloud Firestore (`chat_rooms`, `messages`).
- **Rich Media Support:** Voice note recording and playback (`record`, `just_audio`), image capture/compression (`image_picker`, `flutter_image_compress`), and video compression/playback (`video_compress`, `video_player`) stored in Firebase Storage.

### Notifications & Reminders
- **Push Notifications:** Firebase Cloud Messaging (`firebase_messaging`) with deep-link routing (`notification_router.dart`) for chat and booking updates.
- **Scheduled Local Reminders:** Automatic local notifications (`flutter_local_notifications` + `timezone`) scheduled **12 hours** and **3 hours** prior to booked appointments using deterministic notification IDs. *(Notification initialization is skipped on Web builds via `kIsWeb`.)*

### Location, Maps & Settings
- **Interactive Clinic Map:** Google Maps integration (`google_maps_flutter`), user geolocation (`geolocator`), and route polylines (`flutter_polyline_points`) in `OurLocationScreen`.
- **Theme & Language Preferences:** Light and Dark themes with Firestore `app_constants/default` fallback and `SharedPreferences` persistence.

---

## User Roles

| Role | Entry Point | Capabilities & Experience |
| :--- | :--- | :--- |
| **Patient** | `login` / `register` -> `mainNavigation` | Browse specialties and doctors, book in-clinic or online appointments, explore radiology/cosmetic/device catalogs, chat with support or doctors, view clinic location, manage profile and preferences. |
| **Doctor** | `doctorLogin` -> `doctorNavigation` | Access dedicated doctor dashboard, review assigned patient appointments, and communicate directly with patients via deep-linked chat (`doctor_chat_patient`). |

---

## Application Screens & Routes

Named routes are defined in `lib/core/routes/app_routes.dart` and bound in `lib/core/routes/app_pages.dart`:

| Route | Purpose |
| :--- | :--- |
| `/` (`splash`) | Initial bootstrap, auth state check, and onboarding/navigation routing |
| `onboarding` | Dynamic onboarding slides from Firestore `onboarding_slides` |
| `login` | Patient sign-in (Email/Password, Google, Apple) |
| `register` | New patient account registration |
| `mainNavigation` | Patient bottom-navigation shell (Home, Doctors/Services, Bookings, Chat, Profile) |
| `doctors` | Doctor directory |
| `doctorProfile` | Doctor bio, specialty, ratings, and booking entry |
| `departmentDoctors` | Doctors filtered by medical category |
| `allDoctors` | Full directory of clinic doctors |
| `radiologyChat` | Radiology inquiry and pricing support chat |
| `doctorLogin` | Doctor portal authentication |
| `doctorNavigation` | Doctor portal bottom-navigation shell |

Additional screens navigated via `Get.to(...)` include `ChatRoomScreen`, `OurLocationScreen`, and `LabTestsScreen`.

---

## Technology Stack

Verified from `pubspec.yaml` and native platform configuration:

| Category | Technology / Package | Version | Purpose |
| :--- | :--- | :--- | :--- |
| **Framework** | Flutter | `3.x` (Stable) | Cross-platform UI toolkit |
| **Language** | Dart SDK | `^3.10.4` | Application programming language |
| **State & Routing** | `get` | `^4.7.3` | Reactive state management, dependency injection, routing |
| **State (Secondary)** | `provider` | `^6.1.5+1` | Ancillary state management dependency |
| **Backend Core** | `firebase_core` | `^4.9.0` | Firebase initialization |
| **Database** | `cloud_firestore` | `^6.4.1` | Real-time NoSQL document store |
| **Authentication** | `firebase_auth` | `^6.5.1` | User & doctor authentication |
| **Social Auth** | `google_sign_in`, `sign_in_with_apple` | `^7.2.0`, `^7.0.1` | OAuth sign-in providers |
| **Storage** | `firebase_storage` | `^13.4.3` | Chat media & profile image storage |
| **Push Messaging** | `firebase_messaging` | `^16.2.2` | FCM push notifications |
| **Local Reminders** | `flutter_local_notifications`, `timezone` | `^17.2.2`, `^0.9.4` | Scheduled 12h/3h appointment reminders |
| **Maps & Location** | `google_maps_flutter`, `geolocator`, `flutter_polyline_points` | `^2.17.1`, `^14.0.2`, `^3.1.0` | Clinic map, user location, route polylines |
| **Media & Audio** | `record`, `just_audio`, `video_player`, `video_compress`, `flutter_image_compress`, `image_picker` | Latest in `pubspec.yaml` | Voice notes, image/video capture & compression |
| **UI & Formatting** | `cached_network_image`, `shimmer`, `flutter_svg`, `flutter_html`, `google_fonts`, `intl` | Latest in `pubspec.yaml` | Caching, skeletons, SVG/HTML rendering, typography, i18n |

---

## Architecture

The codebase follows a **feature-first modular architecture** with separation between `core`, `common`, and `features`:

```mermaid
flowchart TD
    Main["lib/main.dart\n(Firebase Init, Permanent Controllers, GetMaterialApp)"] --> Core["lib/core/\n(Routes, Theme, Tokens, Constants, NotificationService)"]
    Main --> Features["lib/features/\n(Auth, Dashboard, Doctors, Booking, Appointments, Chat, Profile)"]
    Features --> Presentation["presentation/\n(Bindings, GetxControllers, Screens, Widgets)"]
    Features --> Data["data/\n(Models, Firestore/Cache Services)"]
    Common["lib/common/\n(Shared Controllers & Reusable UI Widgets)"] --> Presentation
    Data --> Firebase["Firebase Backend\n(Auth, Cloud Firestore, Storage, FCM)"]
    Core --> Firebase
```

---

## Project Structure

```text
o2_clinic/
├── android/                        # Native Android Gradle config, AndroidManifest, Kotlin MainActivity
├── assets/
│   ├── images/logos/               # Official O2 Clinic brand logos
│   └── ...                         # App images, icons, fonts
├── functions/                      # Firebase Cloud Functions (Node.js)
├── ios/                            # Native iOS Runner, Info.plist, AppDelegate.swift
├── lib/
│   ├── common/                     # Shared controllers and reusable widgets
│   ├── core/                       # App routes, bindings, theme, tokens, constants, notifications
│   ├── features/                   # Feature modules (data + presentation)
│   │   ├── appointments/
│   │   ├── auth/
│   │   ├── booking/
│   │   ├── chat_support/
│   │   ├── contact_us/
│   │   ├── dashboard/
│   │   ├── doctor_dashboard/
│   │   ├── doctors/
│   │   ├── notifications/
│   │   ├── onboarding/
│   │   ├── profile/
│   │   └── splash/
│   ├── l10n/                       # Generated & ARB localization files (en, ar, he)
│   ├── firebase_options.dart       # FlutterFire multi-platform Firebase options
│   └── main.dart                   # Application entry point
├── test/                           # Unit/widget tests (widget_test.dart)
├── web/                            # Flutter Web manifest, index.html, FCM service worker
├── analysis_options.yaml           # Dart analyzer lint configuration (flutter_lints)
├── l10n.yaml                       # Flutter localization configuration
├── pubspec.yaml                    # Dependencies, assets, and font declarations
└── pubspec.lock                    # Locked dependency graph
```

---

## Backend and Integrations

- **Cloud Firestore Collections:** `users`, `Doctors`, `services`, `categories`, `bookings`, `notifications`, `chat_rooms`, `messages`, `onboarding_slides`, `banners`, `radiology_services`, `cosmetic_services`, `app_constants/default`, `main_buttons_settings/buttons`.
- **Firebase Storage:** Stores uploaded chat attachments (images, audio, compressed videos) and media assets.
- **Firebase Cloud Functions (`functions/`):** Handles server-side triggers such as welcome notifications (`sendWelcomeNotification`) and FCM push delivery.
- **Android & iOS Permissions:**
  - **Android (`AndroidManifest.xml`):** `INTERNET`, `RECORD_AUDIO`, `READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`.
  - **iOS (`Info.plist`):** Photo Library, Camera, Microphone, Location When In Use, Location Always usage descriptions.

---

## UI/UX and Design System

- **Dual Theme Support:** `AppTheme.light` and `AppTheme.dark` configured with centralized color and spacing tokens (`lib/core/theme/app_colors.dart`, `app_tokens.dart`, `app_fonts.dart`).
- **Typography:** Custom bundled fonts (`Poppins`, `Inter`, `Nunito`, `NunitoSans`, `IBMPlexSansArabic`, `DancingScript`, `GreatVibes`, `BroetownSignature`) alongside `google_fonts`.

---

## Localization

Internationalization is enabled via Flutter's `generate: true` (`l10n.yaml` + `intl`):

| Language | Code | Direction |
| :--- | :---: | :---: |
| English | `en` | LTR |
| Arabic | `ar` | RTL |
| Hebrew | `he` | RTL |

---

## Getting Started

### Prerequisites

- **Flutter SDK** compatible with Dart SDK `^3.10.4`
- **Dart SDK** `^3.10.4`
- **Android Studio / Android SDK** (Java 17, `compileSdk = 37`, core library desugaring enabled)
- **Xcode** (required for iOS builds on macOS)
- **FlutterFire CLI** (optional, for reconfiguring Firebase)

### Installation

```bash
git clone https://github.com/MahmoudAshraf19/o2-clinic.git
cd o2-clinic

flutter pub get
flutter doctor
```

---

## Configuration & Firebase Setup

1. **Application Identifier:** Configured as `com.o2clinic.platform` across Android (`android/app/build.gradle.kts`, `MainActivity.kt`), iOS (`project.pbxproj`), and Web (`web/manifest.json`).
2. **Firebase Client Configuration:**
   - Android uses `android/app/google-services.json` and `lib/firebase_options.dart`.
   - iOS and Web use `lib/firebase_options.dart` and `web/firebase-messaging-sw.js`.
   - When connecting your own Firebase project, register Android, iOS, and Web apps in Firebase Console, place your `google-services.json` under `android/app/` (and `GoogleService-Info.plist` under `ios/Runner/` if needed), and run `flutterfire configure`.
   - **Never** commit Firebase Admin SDK service account JSON files (`*-firebase-adminsdk-*.json`) or private server credentials.
3. **Android Release Signing:**
   - `android/app/build.gradle.kts` reads release signing properties from `android/key.properties` (`keyAlias`, `keyPassword`, `storeFile`, `storePassword`).
   - Both `android/key.properties` and keystore files (`*.jks`, `*.keystore`) are excluded from version control in `.gitignore`. Create `android/key.properties` locally before building a signed release.
4. **Google Maps API Key:**
   - Configured in `android/app/src/main/AndroidManifest.xml`, `ios/Runner/AppDelegate.swift`, `web/index.html`, and `our_location_screen.dart`. Ensure API keys are restricted in Google Cloud Console by package name/SHA-1, bundle ID, and HTTP referrer.

---

## Running and Building

```bash
# Run in debug mode on a connected device or emulator
flutter run

# Build Android APK / App Bundle (requires local android/key.properties for release signing)
flutter build apk --release
flutter build appbundle --release

# Build iOS release (macOS + Xcode required)
flutter build ios --release

# Build Web release
flutter build web --release
```

---

## Testing and Code Quality

```bash
# Run static analysis
flutter analyze

# Run tests
flutter test

# Format Dart code
dart format .
```

> **Note:** Currently, the `test/` directory contains `test/widget_test.dart`. Additional unit and integration test coverage is recommended as the codebase grows.

---

## Security Considerations

- **Client vs. Server Credentials:** Public Firebase client configuration (`apiKey`, `appId`, `projectId`) is designed for client-side SDK initialization and relies on **Firebase Security Rules** (`firestore.rules`, Storage rules) and **App Check** for data protection. Confidential server-side credentials (such as Firebase Admin SDK service account keys) must never be committed to Git or bundled into a Flutter client.
- **API Key Restrictions:** Restrict Google Maps and Firebase Web API keys in Google Cloud Console to authorized Android SHA-1 fingerprints, iOS bundle identifiers, and web domains.
- **Local Signing & Secrets:** `android/key.properties`, `android/local.properties`, `.env*`, `*.jks`, `*.keystore`, `*.p12`, `*.pem`, `*.key`, and `*-firebase-adminsdk-*.json` are excluded in `.gitignore`.
- **Vulnerability Reporting:** If you discover a security issue, please report it privately to the maintainer rather than opening a public issue.

---

## Screenshots

Application screenshots are not currently included in this repository and may be added in a future update.

---

## About the Developer

**Mahmoud Ashraf**  
Software Developer | Flutter Developer | Full-Stack Mobile Developer  
Location: Egypt

A Software Developer specializing in Flutter and cross-platform mobile application development, with experience building complete mobile solutions, integrating backend services, working with REST APIs, and developing scalable application architectures.

- **Portfolio:** [mahmoudashraf-portfolio.web.app](https://mahmoudashraf-portfolio.web.app)
- **GitHub:** [MahmoudAshraf19](https://github.com/MahmoudAshraf19)
- **LinkedIn:** [Mahmoud Ashraf](https://www.linkedin.com/in/mahmoud-ashraf199/)

---

## License

No open-source license has been declared for this repository at this time. All rights remain with the project owner unless a `LICENSE` file is added.
