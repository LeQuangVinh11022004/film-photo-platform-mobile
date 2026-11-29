<div align="center">
  <img src="assets/images/logo.png" alt="AnalogAI Logo" width="140"/>
  <h1>AnalogAI — Film Photography Platform</h1>
  <p><strong>The Mobile Ecosystem for Film Photographers & Lab Experts</strong></p>

  <p>
    <a href="https://flutter.dev/"><img src="https://img.shields.io/badge/Flutter-3.47.2-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter"></a>
    <a href="https://dart.dev/"><img src="https://img.shields.io/badge/Dart-3.13.2+-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart"></a>
    <a href="https://dotnet.microsoft.com/"><img src="https://img.shields.io/badge/Backend-ASP.NET_Core_9.0-512BD4?style=for-the-badge&logo=dotnet&logoColor=white" alt="ASP.NET Core"></a>
    <a href="https://azure.microsoft.com/"><img src="https://img.shields.io/badge/Cloud-Microsoft_Azure-0078D4?style=for-the-badge&logo=microsoftazure&logoColor=white" alt="Azure"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge" alt="License: MIT"></a>
    <a href="CODE_OF_CONDUCT.md"><img src="https://img.shields.io/badge/Contributor%20Covenant-2.1-4baaaa.svg?style=for-the-badge" alt="Code of Conduct"></a>
    <a href="https://github.com/LeQuangVinh11022004/film-photo-platform-mobile"><img src="https://img.shields.io/badge/Capstone-GFA26SE169__FA26SE091-2ea44f?style=for-the-badge&logo=github&logoColor=white" alt="Capstone Project"></a>
  </p>
</div>

---

## 📖 Table of Contents
- [📸 Overview](#-overview)
- [✨ Key Features](#-key-features)
- [🏗️ System Architecture](#️-system-architecture)
- [🛠️ Tech Stack](#️-tech-stack)
- [🌐 Backend & API Integration](#-backend--api-integration)
- [🚀 Getting Started](#-getting-started)
  - [Prerequisites](#prerequisites)
  - [Installation & Build](#installation--build)
- [📦 Release CI/CD & In-App Auto-Update](#-release-cicd--in-app-auto-update)
- [🧪 Automated Testing & Diagnostics](#-automated-testing--diagnostics)
- [🤝 GitHub Community Standards & Contributing](#-github-community-standards--contributing)
- [📄 License & Credits](#-license--credits)

---

## 📸 Overview
**AnalogAI** is a Flutter mobile application connecting analog film photographers and darkroom experts with studios, darkrooms, rental equipment, and community knowledge. All data is powered live by the deployed ASP.NET Core 9.0 backend on Microsoft Azure (with no mock/sample data fallbacks).

---

## ✨ Key Features

| Feature | Description |
|---|---|
| 🏢 **Studio, Darkroom & Equipment Discovery** | Browse live Studios, Darkrooms, and rentable Equipment across 3 dedicated tabs with search, date-range filtering, clean amenity parsing, and **5-items-per-page pagination**. |
| 📅 **3-Step Booking Flow (with Equipment & Darkroom Chemicals)** | Pick live availability slots, attach space equipment (`GET /spaces/{id}/equipment`), select darkroom chemicals with stock-aware quantities (`GET /darkrooms/{id}/chemicals`), or redeem active package subscriptions. |
| 💳 **VNPay Payments & Combo Service Packages** | Purchase monthly combo service packages or pay booking deposits via VNPay Sandbox WebView with verified return confirmation and receipt tracking. |
| ⭐ **Verified Space Reviews & Popularity Ranking** | Submit ratings/reviews for confirmed bookings (enforced 1 review per user per space). Home screen **Popular & Favorites** ranks spaces by real review count, booking count, and average rating. |
| ⚖️ **Same-Type Space Comparison** | Compare **Studio vs Studio** or **Darkroom vs Darkroom** side-by-side (pricing, dimensions, lighting, supported processes, ventilation, hours, and amenities). |
| 💬 **Community Forum (Photographer & Expert)** | Shared community feed with server-side pagination (5 posts/page), image uploads (`POST /api/community/posts/images/upload`), likes, nested comments, and full post CRUD. |
| 🤖 **AI Photography Guide** | Structured AI-assisted shooting concepts, composition tips, lighting setup, camera settings, and shot lists via `POST /api/ai/photography-guide`. |
| 🔄 **Event-Driven Silent Data Sync** | Lightweight `AppDataSyncService` silently refreshes affected screens only when new data occurs (booking, review, post, package, or app resume after ≥15s) with fingerprint diffing—no polling and no loading flicker. |
| 🌗 **Full Light & Dark Mode** | Consistent theme-aware colors across all screens, modals, bottom sheets, and inputs using `AppTheme` and `AppThemeExtension`. |
| 📲 **In-App Release Update Checker** | Automatically checks GitHub Releases (`/releases/latest`) on launch/resume and lets users download & update the signed APK in-place without losing data. |

---

## 🏗️ System Architecture

The project follows a **Feature-First Modular Architecture** with screens split into reusable feature widgets:

```text
film_photography_platform/
├── .github/workflows/
│   ├── release-apk.yml          # Fast tagged Android arm64 APK build + GitHub Release
│   └── warm-build-cache.yml     # Shared Flutter/Pub/Gradle cache warmer on main
├── android/                     # Android native config, Gradle, Keystore signing
├── ios/                         # iOS Xcode project & configuration
├── assets/                      # Brand logos, icons, vector assets
├── tools/api_test/
│   └── run_api_tests.ps1        # Pure PowerShell API test suite
├── test/                        # Flutter unit, widget & API contract tests (27 tests)
└── lib/
    ├── app/                     # Entry point (main.dart) & named routes
    ├── core/
    │   ├── network/             # ApiClient singleton, Bearer token management
    │   ├── services/            # AppUpdateService, AppDataSyncService, FavoriteService, NotificationService
    │   ├── theme/               # AppColors, AppTheme (Light & Dark), context extensions
    │   ├── utils/               # SafeNetworkImage & image helpers
    │   └── widgets/             # PaginationBar, CustomTextField, PrimaryButton, DeviceImagePicker
    └── features/
        ├── ai_tools/            # AI Photography Guide assistant
        ├── auth/                # Login, Register (Photographer), Session persistence
        ├── booking/
        │   ├── models/          # Booking, Equipment, Chemical, Package, Review DTOs
        │   ├── presentation/    # ItemList, ItemDetail, BookingFlow, Schedule, Payment, Packages, Comparison
        │   ├── services/        # BookingApiService, PaymentApiService, ReviewApiService
        │   └── widgets/         # Modular booking, schedule, payment, package & comparison widgets
        ├── community/           # Forum feed, My Posts, comments, image upload & modular widgets
        ├── expert/              # Expert workspace (Home, Schedule, Q&A, Community, Profile)
        ├── home/                # MainNavigationScreen, HomeScreen & modular home widgets
        ├── notifications/       # In-app notification center
        └── profile/             # ProfileScreen (with direct navigation to Bookings, Packages, Posts, Reviews)
```

---

## 🛠️ Tech Stack

### Mobile Client
- **Framework:** [Flutter](https://flutter.dev/) (SDK 3.47.2) & [Dart](https://dart.dev/) (`>= 3.13.2`)
- **UI & Motion:** Material 3 (Light & Dark), `google_fonts`, `flutter_animate`, `toastification`, `carousel_slider`
- **Networking & Media:** `http`, `cached_network_image`, `image_picker`, `webview_flutter`, `url_launcher`
- **Local State & Notifications:** `shared_preferences`, `flutter_local_notifications`

### Cloud Backend
- **Platform:** ASP.NET Core 9.0 Web API (`GFA26SE169_FA26SE091`)
- **Deployment:** Microsoft Azure App Services
- **Payment Gateway:** VNPay Sandbox API

---

## 🌐 Backend & API Integration

- **Production Base URL:**
  ```text
  https://filmbooking-api-h7bghwcydwb8eecn.japaneast-01.azurewebsites.net
  ```
- **Configuration:** [`lib/core/network/api_client.dart`](lib/core/network/api_client.dart)
- **Supported Mobile Roles:**
  - `PHOTOGRAPHER`: Studios, Darkrooms, Equipment, Darkroom Chemicals, Bookings, VNPay Deposits, Service Packages & Subscriptions, Space Reviews, Community Forum, AI Photography Guide.
  - `EXPERT`: Community Forum (Feed, My Posts, Image Upload, Likes, Comments), AI Photography Guide, Expert Workspace.

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.47.2`)
- Java 17+ & Android SDK (with Android NDK)
- Physical Android device (USB Debugging enabled) or Emulator

### Installation & Build

1. **Clone the repository:**
   ```bash
   git clone https://github.com/LeQuangVinh11022004/film-photo-platform-mobile.git
   cd film-photo-platform-mobile
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Run in Debug mode:**
   ```bash
   flutter run -t lib/app/main.dart
   ```

4. **Build Release APK (arm64):**
   ```bash
   flutter build apk --release --target-platform android-arm64 -t lib/app/main.dart
   ```
   Output: `build/app/outputs/flutter-apk/app-release.apk`

---

## 📦 Release CI/CD & In-App Auto-Update

Pushing a semantic version tag automatically builds a signed `arm64` release APK and publishes it to GitHub Releases:

```bash
git tag v1.0.x
git push origin v1.0.x
```

- **Automated Versioning:** `release-apk.yml` derives `--build-name`, monotonic `--build-number`, and `--dart-define=APP_VERSION` directly from the tag so Android allows in-place updates over older versions.
- **Required GitHub Repository Secrets (for consistent APK signing):**
  - `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`
- **Build Speed Optimization:** Uses pre-installed runner Android NDK across all subprojects, shared cache warmed on `main` (`warm-build-cache.yml`), `cache-read-only` on tags, and `android-arm64` target.

---

## 🧪 Automated Testing & Diagnostics

### Flutter Unit, Widget & Contract Tests
```bash
flutter analyze
flutter test
```

### PowerShell End-to-End Backend API Test Suite
```powershell
powershell -ExecutionPolicy Bypass -File tools\api_test\run_api_tests.ps1
```

---

## 🤝 GitHub Community Standards & Contributing

- 📜 **[Code of Conduct](CODE_OF_CONDUCT.md)** — Contributor Covenant v2.1
- 🛠️ **[Contributing Guidelines](CONTRIBUTING.md)** — Branch naming, coding style, and PR workflow
- 🐛 **[Bug Reports](.github/ISSUE_TEMPLATE/bug_report.md)** & 💡 **[Feature Requests](.github/ISSUE_TEMPLATE/feature_request.md)**
- 🔀 **[Pull Request Template](.github/PULL_REQUEST_TEMPLATE.md)**
- 🔒 **[Security Policy](SECURITY.md)**

---

## 📄 License & Credits

- **License:** [MIT License](LICENSE)
- **Capstone Project:** GFA26SE169 — FA26SE091
- **Developed by:** AnalogAI Mobile Development Team

<div align="center">
  <sub>Built with ❤️ for the analog photography and darkroom community.</sub>
</div>
