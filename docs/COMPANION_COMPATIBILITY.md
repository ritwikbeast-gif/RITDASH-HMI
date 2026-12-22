# Companion Compatibility (RITDASH)

## Current state
- Existing OpenDash companion-related package names/permissions/channels were preserved in source where possible.
- No new unsupported document-transfer protocol was invented.

## Existing compatibility considerations
- Android manifest/package IDs remain OpenDash-compatible (`in.abhijithvijayan.opendash`) in this checkpoint to avoid breaking helper/link/companion integrations.
- User-facing OTA UI was removed from RITDASH HMI screens, but underlying platform/update-related services were not blindly deleted to avoid breaking companion/recovery behavior.

## Future RITDASH Companion (planned)
The future separate RITDASH Companion phone app should connect to RITDASH HMI and support local document transfer/management.

### Required future interface (to implement)
- Local-only transport (existing supported local connectivity mechanism; no cloud).
- Authenticated/approved pairing/session (reuse existing security model).
- Document manifest exchange: id, name, type, size, hash, timestamp, pages (if known).
- Operations: list, upload, replace, delete metadata, transfer status/progress.
- Chunked transfer with checksum verification and resume-safe status.
- Explicit user-visible transfer state on HMI.
- No automatic exposure of sensitive documents.

## Document Vault independence
HMI Document Vault must function locally without companion app. Companion integration is additive.
