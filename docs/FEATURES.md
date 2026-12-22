# RITDASH HMI V1.0 BETA - Features

## Implemented

- RITDASH identity: app name `RITDASH HMI`, version `V1.0 BETA`, logo bundled
  locally, launcher icons, boot screen, lock screen, dashboard and About.
- Glass/frosted purple-pink redesign of dashboard chrome, quick shade, app
  drawer, settings shell/rail, About, RIT Player and the startup welcome.
- Light / Dark / Auto appearance switch in Display and in the quick shade.
- Seven RITDASH theme packs bundled offline plus Classic; Apex is the
  fresh-install default. More Themes opens the local library; no download,
  gallery or companion is required.
- Rider Profile in Settings: save/clear the rider name, applied immediately
  (no reboot) and persisted locally.
- Startup welcome animation on every HMI start/restart, with the rider name.
- RIT Player for local audio files. While it is open or playing, the scooter's
  play/pause, next/previous (hold volume) and media volume keys drive it, with
  a top-centre audio popup for volume changes.
- Document Vault for local documents.
- RITDASH support links (Telegram/Instagram QR codes generated locally).
- One right-to-left gesture: cluster -> Apps -> Settings (and back); no Apps
  handle or cluster Settings key.
- Quick controls from every page, including Settings and the app drawer.
- Theme switching applies immediately from the theme list.
- Lock screen: purple-pink wash, framed clock, curved square keys, CONTACT
  OWNER (name and number saved in Settings), and a custom wallpaper.
- No user-facing OTA/update prompts.
- About keeps OpenDash attribution, with Credits below the developer details
  and no separate RITDASH software licence claimed.

## Preserved from OpenDash

Vehicle provider/AIDL/service architecture, telemetry bindings, lock/passcode,
quick controls, diagnostics, apps, charging, settings, theme engine, safety,
update and recovery internals, and all upstream GPL notices.

## Known limits

- No hardware verification on an Ola S1 HMI: media routing, hold-to-skip and
  volume sync are software-tested only.
- Debug-signed APK (no release key).
- Touch targets are designed for the 1280x768 panel; the 800x480 layout is
  covered by conformance tests but not by a physical device.
