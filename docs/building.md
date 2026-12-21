# Build from source

## Requirements

- Flutter SDK with a bundled Dart SDK satisfying the `^3.11.0-200.1.beta` constraint in `pubspec.yaml`.
- Android SDK and toolchain installed for Android builds, including Java 17 support as configured in `android/app/build.gradle.kts`.
- A connected Android device or emulator for `flutter run`.

The repository contains Flutter platform folders beyond Android, but SMS Entry and the inspected installation guidance are Android-specific. The project uses `sqflite`; platform-specific storage support must be present for the target platform.

## Get dependencies and run

From the repository root:

```sh
flutter pub get
flutter run
```

## Build an Android APK

```sh
flutter build apk
```

Flutter places the generated APK under `build/app/outputs/flutter-apk/`. A release command can be used to create a release variant:

```sh
flutter build apk --release
```

However, the current Gradle `release` build type explicitly uses the debug signing configuration. That output is not signed with a production release key and is not ready for Play Store publishing or secure distribution. Configure a private release keystore and signing setup before publishing; do not commit keystore credentials.

## Project checks

The project includes Flutter tests under `test/` and uses `flutter_lints`. This guide does not claim the current tree has been built, analyzed or tested. Use `flutter analyze` and `flutter test` as part of your own development workflow after setting up the required SDK.
