# mainstnd

A new Flutter project.

## Android build requirements

The Android build is pinned to a stable, cross-platform toolchain
(Sanmith's macOS + Windows UI dev). Do not bump these without
validating `flutter build apk --debug` on this repo's Firebase
dependency set first:

- AGP `8.9.2` (`android/settings.gradle.kts`) — AGP 9 breaks the
  FlutterFire plugin Gradle scripts (`cloud_firestore`,
  `firebase_auth`) and older Flutter SDKs.
- Gradle `8.11.1` (`android/gradle/wrapper/gradle-wrapper.properties`)
- Kotlin `2.3.20` (`android/settings.gradle.kts`), JDK 17+
- `compileSdk`/`targetSdk` follow the Flutter SDK defaults
  (`flutter.compileSdkVersion` / `flutter.targetSdkVersion`,
  currently 36) — install that SDK platform + build-tools via the
  Android SDK Manager before building.
- `minSdk 24`, app ID `com.rgclabs.mainstnd`, and core-library
  desugaring are required (ML Kit OCR, notifications) — see
  `android/app/build.gradle.kts`.

After pulling: `flutter pub get`, then `flutter build apk --debug`.
`android/local.properties` (SDK path) is machine-local and untracked —
never commit it.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
