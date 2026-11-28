#!/usr/bin/env python3
"""Apply the tracked JARVIS Shizuku bridge to Flutter's generated Android project."""
from pathlib import Path
import re
import shutil

ROOT = Path(__file__).resolve().parents[1]
ANDROID = ROOT / "android"
APP = ANDROID / "app"
if not ANDROID.is_dir():
    raise SystemExit("Android project is missing; run flutter create first")

# Flutter creates this package path from --org com.jarvis --project-name jarvis_omega.
kotlin_dir = APP / "src/main/kotlin/com/jarvis/jarvis_omega"
kotlin_dir.mkdir(parents=True, exist_ok=True)
shutil.copy2(ROOT / "android-native/MainActivity.kt", kotlin_dir / "MainActivity.kt")
shutil.copy2(ROOT / "android-native/JarvisVoiceInteraction.kt", kotlin_dir / "JarvisVoiceInteraction.kt")
shutil.copy2(ROOT / "android-native/ShizukuCommandService.kt", kotlin_dir / "ShizukuCommandService.kt")
xml_dir = APP / "src/main/res/xml"
xml_dir.mkdir(parents=True, exist_ok=True)
voice_config = xml_dir / "jarvis_voice_interaction.xml"
voice_config.write_text("""<?xml version="1.0" encoding="utf-8"?>
<voice-interaction-service xmlns:android="http://schemas.android.com/apk/res/android"
    android:sessionService="com.jarvis.jarvis_omega.JarvisVoiceInteractionSessionService"
    android:supportsAssist="true"
    android:supportsLaunchFromKeyguard="false" />
""")
aidl_dir = APP / "src/main/aidl/com/jarvis/jarvis_omega"
aidl_dir.mkdir(parents=True, exist_ok=True)
shutil.copy2(ROOT / "android-native/aidl/com/jarvis/jarvis_omega/IJarvisCommandService.aidl", aidl_dir / "IJarvisCommandService.aidl")

manifest_path = APP / "src/main/AndroidManifest.xml"
manifest = manifest_path.read_text()
permission = '    <uses-permission android:name="android.permission.QUERY_ALL_PACKAGES" />'
if "android.permission.QUERY_ALL_PACKAGES" not in manifest:
    manifest, count = re.subn(r"(<manifest\b[^>]*>)", r"\1\n" + permission, manifest, count=1)
    if count != 1:
        raise SystemExit("Could not add package visibility permission to AndroidManifest.xml")
provider = '''        <provider
            android:name="rikka.shizuku.ShizukuProvider"
            android:authorities="${applicationId}.shizuku"
            android:enabled="true"
            android:exported="true"
            android:multiprocess="false"
            android:permission="android.permission.INTERACT_ACROSS_USERS_FULL">
            <meta-data android:name="rikka.shizuku.client.V3_SUPPORT" android:value="true" />
        </provider>'''
if "rikka.shizuku.ShizukuProvider" not in manifest:
    manifest, count = re.subn(r"(</application>)", provider + r"\n\1", manifest, count=1)
    if count != 1:
        raise SystemExit("Could not add Shizuku provider to AndroidManifest.xml")
voice_components = '''        <service
            android:name=".JarvisVoiceInteractionService"
            android:exported="true"
            android:permission="android.permission.BIND_VOICE_INTERACTION">
            <intent-filter><action android:name="android.service.voice.VoiceInteractionService" /></intent-filter>
            <meta-data android:name="android.service.voice" android:resource="@xml/jarvis_voice_interaction" />
        </service>
        <service
            android:name=".JarvisVoiceInteractionSessionService"
            android:exported="true"
            android:permission="android.permission.BIND_VOICE_INTERACTION">
            <intent-filter><action android:name="android.service.voice.VoiceInteractionSessionService" /></intent-filter>
        </service>'''
if "JarvisVoiceInteractionService" not in manifest:
    manifest, count = re.subn(r"(</application>)", voice_components + r"\n\1", manifest, count=1)
    if count != 1:
        raise SystemExit("Could not register JARVIS voice-interaction services")
home_filter = '''        <intent-filter>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.HOME" />
            <category android:name="android.intent.category.DEFAULT" />
        </intent-filter>'''
if "android.intent.category.HOME" not in manifest:
    activity = re.search(r'<activity\b[^>]*android:name="[^"]*MainActivity[^"]*"[^>]*>', manifest)
    if not activity:
        raise SystemExit("Could not locate Flutter MainActivity to register optional HOME launcher")
    end = re.search(r"</activity>", manifest[activity.end():])
    if not end:
        raise SystemExit("Could not locate end of Flutter MainActivity declaration")
    insert_at = activity.end() + end.start()
    manifest = manifest[:insert_at] + "\n" + home_filter + manifest[insert_at:]
manifest_path.write_text(manifest)

build_file = next((p for p in (APP / "build.gradle.kts", APP / "build.gradle") if p.exists()), None)
if build_file is None:
    raise SystemExit("Flutter app Gradle file not found")
text = build_file.read_text()
text, kts_min_count = re.subn(r"\bminSdk\s*=\s*[^\n}]+", "minSdk = 23", text, count=1)
if kts_min_count == 0:
    text = re.sub(r"\bminSdkVersion\s+[^\n}]+", "minSdkVersion 23", text, count=1)
if not re.search(r"(?m)^\s*aidl\s*(?:=|true)", text):
    features = re.search(r"(?m)^\s*buildFeatures\s*\{", text)
    if features:
        text = text[:features.end()] + "\n        aidl = true" + text[features.end():]
    else:
        android_block = re.search(r"(?m)^\s*android\s*\{", text)
        if not android_block:
            raise SystemExit("Could not enable AIDL in Android Gradle configuration")
        text = text[:android_block.end()] + "\n    buildFeatures {\n        aidl = true\n    }" + text[android_block.end():]
dependencies = []
if "dev.rikka.shizuku:api" not in text:
    dependencies.append('    implementation("dev.rikka.shizuku:api:13.1.5")\n')
if "dev.rikka.shizuku:provider" not in text:
    dependencies.append('    implementation("dev.rikka.shizuku:provider:13.1.5")\n')
if dependencies:
    dep = "".join(dependencies)
    match = re.search(r"(?m)^\s*dependencies\s*\{", text)
    if match:
        insert_at = match.end()
        text = text[:insert_at] + "\n" + dep + text[insert_at:]
    else:
        text = text.rstrip() + "\n\ndependencies {\n" + dep + "}\n"
build_file.write_text(text)

print("Prepared Android host with Shizuku, optional HOME launcher, and VoiceInteraction assistant services.")
