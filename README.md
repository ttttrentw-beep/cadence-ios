# Cadence for iOS (SwiftUI) — Cross-Platform with Android v1.9

Native iOS 16+ SwiftUI companion to Cadence Android. Both Android and iPhone connect to the exact same live Postgres + Netlify backend (`https://cadence-habits-api.netlify.app`), so Android and iOS users share:
- Live `@username` accounts & real friend requests
- Live **1-on-1 Friend Chat** (Android ↔ iPhone)
- Live **Friend Vouching** (send a live camera photo from iPhone, approve or Call BS from Android — and vice versa!)
- **AI Photo Judge** (server-side Gemini Vision, zero API keys in app)
- **Accountability Feed** (break passes & verified proofs) & **Global Weekly XP Leaderboard**
- **Active-Lock Tamper Protection** (cannot delete/edit a locked habit or weaken rules while an app is blocked)
- **Apple Shortcuts App Blocker** (`cadence://block?app=instagram` — zero paid Apple Developer entitlement required!)

## How to Build the `.ipa` File (Free, No Mac Needed!)

This repo includes a pre-configured **GitHub Actions macOS workflow** (`.github/workflows/build-ipa.yml`) that compiles `Cadence-v1.9.ipa` automatically on `macos-15`.
Download the `Cadence-iOS-v1.9-IPA` artifact from the **Actions** tab and sideload onto any iPhone with **AltStore**, **SideStore**, **Sideloadly**, or **TrollStore**.
