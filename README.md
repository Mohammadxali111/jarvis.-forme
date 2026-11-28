# JARVIS Omega

Personal AI Assistant built with Flutter.

## Android package manager (Shizuku)

The Android app includes a native Kotlin bridge for listing installed packages and, after the user grants Shizuku access, uninstalling a selected package for Android user 0 or restoring packages removed through JARVIS. This does **not** delete system APK files. Every change requires individual confirmation. A small protected-package list is only a guardrail, not a complete safety database; review package names carefully and do not remove unknown system components.

On first launch, start Shizuku on the phone and grant JARVIS permission. The app uses `QUERY_ALL_PACKAGES` to display installed apps. That permission is restricted for Google Play distribution; this repository's APK workflow is intended for personal sideloading/testing. No feature can guarantee zero game lag or safely remove every carrier/OEM app.

The Kotlin bridge is in `android-native/MainActivity.kt`; `tool/prepare_android.py` injects it into Flutter's generated Android project during CI.

## Build

The APK is built automatically via GitHub Actions when you push to `main`.

Download from the **Actions** tab → **Build JARVIS APK** → **Artifacts** → `jarvis-apk`
