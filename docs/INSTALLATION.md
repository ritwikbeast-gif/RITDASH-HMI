# Installation

## APK

- `deliverables/RITDASH-HMI-V1.0-BETA.apk`
- `build/app/outputs/flutter-apk/RITDASH-HMI-V1.0-BETA.apk`
- SHA-256: `21EC848EE6E5DC3DB0CB429A06C962FEAD6A74130129B20C660195D8571EDBA6`
- Package: `in.abhijithvijayan.opendash` (same as OpenDash-based builds, so it
  can replace one and keep its data)
- Signed with the Android **debug** key. There is no release key.

Install only on a unit you are prepared to test:

```powershell
adb install -r "deliverables\RITDASH-HMI-V1.0-BETA.apk"
```

Do not uninstall a working HMI without the owner's explicit approval: the
OpenDash-derived package keeps the scooter data, but a debug key may conflict
with an existing release-signed install.

## Build from source

Prerequisites: Flutter 3.50.x, Android SDK 36, JDK 17.

```powershell
$env:Path = "C:\src\flutter\bin;C:\src\flutter\bin\cache\dart-sdk\bin;C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot\bin;C:\Android\sdk\platform-tools;" + $env:Path
cd "C:\Users\Apple\Documents\Default Project\RITDASH-HMI-NEW"
flutter pub get
flutter analyze
flutter build apk --debug
```

Then copy `build\app\outputs\flutter-apk\app-debug.apk` over the two paths above.

A release-signed APK needs `android/key.properties` and a real keystore; it is
not included and must not be invented.

## Verification

```powershell
Get-FileHash "deliverables\RITDASH-HMI-V1.0-BETA.apk" -Algorithm SHA256
"C:\Android\sdk\build-tools\36.0.0\aapt.exe" dump badging "deliverables\RITDASH-HMI-V1.0-BETA.apk"
```
