# RITDASH HMI V1.0 BETA

**RITDASH HMI** is an independent, open-source electric scooter HMI built on the
original [OpenDash](https://github.com/abhijithvijayan/opendash) foundation and
redesigned with a RITDASH identity.

- **Application name:** RITDASH HMI
- **Version:** V1.0 BETA (`1.0.0-beta.0` in `pubspec.yaml`)
- **Developer:** Ritwik Dhawan
- **Brand:** RITDASH
- **Package id:** `in.abhijithvijayan.opendash` (kept so an install can replace an
  existing OpenDash-based HMI and keep its data)
- **Licence:** GNU GPL v3, as OpenDash. See `license` and `NOTICE`.

> OpenDash is an independent community project and is not made, endorsed or
> supported by Ola Electric. RITDASH HMI is also independent and not affiliated
> with Ola Electric.

## Installable build

The current build is a **debug-signed** APK (no release key exists for this
project), at:

- `build/app/outputs/flutter-apk/RITDASH-HMI-V1.0-BETA.apk`
- `deliverables/RITDASH-HMI-V1.0-BETA.apk`

- SHA-256: `92F37ED4B102442126842C6A3C5F8F789FBC64691A25200DA75CDA01B4797D40`
- Size: `225036439` bytes
- `aapt dump badging`: `in.abhijithvijayan.opendash`, versionName
  `1.0.0-beta.0`, label `RITDASH HMI`, minSdk 24, targetSdk 36

Debug signing is not a release signature: install it on a test unit, not as a
shipped product. See `docs/INSTALLATION.md`.

## What RITDASH adds

- A glass/frosted purple-pink UI across the dashboard, lock screen, quick shade,
  app drawer, settings and About, with RITDASH branding (logo, name, and
  "Developed by Ritwik." on the settings header and About page).
- One right-to-left gesture through the HMI: cluster -> Apps -> Settings, with
  left-to-right going back; the old bottom Apps handle and the cluster's
  Settings key are gone.
- The quick-controls panel opens from any page, Settings and the app drawer
  included.
- Themes apply at once from the theme list (no countdown), so switching
  between the bundled themes is direct.
- Lock screen: purple-pink wash, the time in a purple-pink frame, curved
  square passcode keys, and CONTACT OWNER showing the owner's name and
  number saved in Settings.
- Settings reads a little larger, with the search field at the top of the page.
- Custom wallpaper: pick a picture on the scooter for the dash and lock
  screen (stored in the same ground format the companion app will send).
- Light / Dark / Auto appearance, switchable in Display and in the quick shade.
- Seven RITDASH theme packs bundled inside the APK (`apex`, `blades`, `cockpit`,
  `ember`, `pulse`, `ribbon`, `terrain`) plus Classic. Apex is the fresh-install
  default. Themes are local and offline: no gallery, download or companion is
  needed to apply one.
- Rider Profile: save or clear the rider name, used by the startup welcome.
- A startup welcome animation on every HMI start/restart (tap or 3 s).
- RIT Player: local-file audio with its own screen; while it is open (or playing)
  the scooter's play/pause, next/previous and volume keys drive it. Next/previous
  by holding a volume direction is inferred from the volume steps the head unit
  reports, so it is software behaviour, not a hardware-verified protocol.
- Document Vault (local documents) and RITDASH support links.
- No user-facing OTA/update/download prompts. Underlying platform, companion and
  recovery safety code is kept.

Startup terms, access-setup, What's New, gallery, notice, theme-offer and hint
pop-ups are not shown on a fresh install. What's New, the theme guide, the
catalogue notice and a flagged-app review still exist as regular screens for
when there is something to show.

## Preserved from OpenDash

Vehicle provider/AIDL/service architecture, dashboard telemetry bindings,
lock/passcode flows, control panel and quick controls, diagnostics, apps,
charging, settings infrastructure, theme engine and the safety/update/recovery
internals. All upstream GPL notices and attribution stay.

## Attribution

- RITDASH branding, logo, UI redesign and RITDASH-specific features: the RITDASH
  project by Ritwik Dhawan.
- Original OpenDash codebase and upstream contributions: the OpenDash
  contributors, under GPL-3.0-or-later.
- No separate RITDASH software licence is claimed. Nothing here replaces or
  overrides the OpenDash or third-party licences.

## Build

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

`flutter analyze` is clean for this tree. The full legacy test suite is not fully
green: tests that still assume the old Classic startup, the removed startup
prompts or the pre-RITDASH visual design fail, and are recorded in
`docs/TEST_REPORT.md` rather than claimed as passing.

## Validation limits

- Software-only validation: no real Ola S1 HMI was available. Media-key routing,
  hold-to-skip and volume sync are implemented and covered by software tests
  only.
- Debug-signed APK, not a release build.
