# OpenCode for iOS (iOS 18+)

A from-scratch, native SwiftUI client for [OpenCode](https://opencode.ai) servers, **iOS 18.0+**. No iOS 26-only APIs (no Liquid Glass, no `glassEffect`) and no third-party dependencies.

> An independent recreation of the OpenCode mobile client's interface and settings, not a port of its codebase.

## Features

| Area | What it does |
|---|---|
| Pairing & servers | Scan the pairing QR code, open an `opencode-ios://` or `https://opencode.ai/pair` link, or type a server address (local HTTP or remote HTTPS). Optional password and custom headers; multiple servers. |
| Conversation screen | Transcript fed by SSE `/api/event` with REST re-fetch as the source of truth. Markdown, code blocks, reasoning, tool rows, inline errors, working indicator, auto-scroll. |
| Composer | Model picker, optional agent picker, photo attachments, clipboard image paste, on-device dictation, stop button, per-conversation drafts. |
| Session drawer | Catch Up, search, pinned and recent sessions, unread markers, mute, hide, rename, delete. Opened by edge-swipe or button. |
| Offline cache | Last sessions and transcripts are cached in the app container for when the server is unreachable. |

**Settings pages:** Appearance (System/Light/Dark); Theme with live preview (System, OpenCode, Tokyo Night, Catppuccin, Dracula, Rosé Pine, GitHub — each light and dark); Sessions; Voice; Notifications; Server Details; Experimental (11 flags, with reset); Developer (developer mode, diagnostics, transcripts, motion watch, demo call audio, event log); Controls & Shortcuts; What's New; Send Feedback.

## What is settings-only

Saved on device, but the runtime is **not implemented** here; the in-app **What's New** sheet and the Voice and Notifications pages say so.

- Live voice calls (preferences and keys are stored; no call UI or audio pipeline).
- Siri, Shortcuts, widgets, Live Activities, and the share extension.
- Remote push notifications: the permission can be requested and a server notify plugin checked, but nothing is delivered while the app is closed.
- Managing plugins, MCP servers, or integrations from the phone; Server Details is read-only.

## Server contract

OpenCode V2 server API with Basic auth `opencode:<token>`:

| Purpose | Request |
|---|---|
| Health & version | `GET /api/info` |
| Pairing | `GET /auth/connect/{code}` → `{ token, device: { name } }` |
| Sessions | `GET/POST /api/session`, `DELETE/PATCH /api/session/{id}` |
| Transcript | `GET /api/session/{id}/message?order=desc&limit=200` |
| Prompt | `POST /api/session/{id}/prompt` `{ id, text, files? }` |
| Model / agent | `POST /api/session/{id}/model`, `POST /api/session/{id}/agent` |
| Interrupt | `POST /api/session/{id}/interrupt` |
| Catalog | `GET /api/model`, `/api/agent`, `/api/location`, `/api/plugin`, `/api/mcp`, `/api/integration`, `/api/skill` |
| Events | `GET /api/event` (SSE `{ type, properties }`) |

Pairing links accepted: `opencode pair` JSON, `opencode-ios://pair?code=…&url=…&name=…`, `https://opencode.ai/pair#<base64url>`, and `https://<host>/auth/connect/<code>`.

## Project layout

```
project.yml                       XcodeGen spec (iOS 18.0, bundle id ai.opencode.mobilecode)
OpenCode/App/                     entry point, root view, data models
OpenCode/Core/                    theme palettes, shared components
OpenCode/Server/APIClient.swift   REST + SSE client, pairing, transcript builder
OpenCode/Store/AppModel.swift     app state, persistence, event handling
OpenCode/Onboarding/              welcome, pairing, QR scanner
OpenCode/Drawer/                  session drawer
OpenCode/Session/                 session screen, transcript rows, composer, model picker
OpenCode/Settings/                settings hub and every page
OpenCode/Assets.xcassets/         colors; the icon PNG is generated (see below)
OpenCode/Info.plist               permissions, URL schemes, ATS
scripts/make_icon.py              draws the 1024x1024 AppIcon1024.png (standard library only)
.github/workflows/ios-release.yml unsigned IPA build and release
AGENTS.md                         project notes
```

## Building locally

Requires macOS, Xcode 16 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
python3 scripts/make_icon.py   # draws AppIcon1024.png from the OpenCode logo geometry
xcodegen generate
open OpenCode.xcodeproj
```

The 1024x1024 PNG is not checked in: `scripts/make_icon.py` generates it into `OpenCode/Assets.xcassets/AppIcon.appiconset/AppIcon1024.png`, and CI runs the same script. Pick a simulator or device (iOS 18.0+); for a device build without a team, set `CODE_SIGNING_ALLOWED=NO` or sign with your own team in Xcode's Signing & Capabilities.

## Unsigned IPA via GitHub Actions

The **iOS Unsigned IPA** workflow (`.github/workflows/ios-release.yml`) runs on `macos-15-intel`, installs XcodeGen if missing, generates the project, builds for `generic/platform=iOS` with signing disabled, and packages `build/OpenCode-unsigned.ipa`.

| Trigger | What happens |
|---|---|
| Push a `v*` tag | Builds, uploads the artifact `OpenCode-unsigned-ipa` (30 days), and creates or updates the GitHub Release with the IPA attached. |
| Manual run (`workflow_dispatch`) | Same as above when the `tag` input is set (for example `v1.0.0`); with no tag it only produces the artifact. |
| Pull request against `main`, or a push to `main` / `feat/ios18-swiftui` | Same build to check compilation; uploads the artifact only and never creates a release. |

`xcodebuild.log` is uploaded on failure. The workflow uses the default `GITHUB_TOKEN` with `contents: write`, so no extra secrets are needed; repository Settings › Actions › General must allow workflow permissions **Read and write**.

To get the IPA, push a tag (`git tag v1.0.0 && git push origin v1.0.0`) or run **Actions › iOS Unsigned IPA › Run workflow** with tag `v1.0.0`. The IPA is attached to the release and as an artifact.

**Installing the unsigned IPA.** iOS refuses it unsigned, so re-sign it with your own Apple ID first:

- **AltStore / SideStore / Sideloadly** — import the IPA and sign with your Apple ID; free accounts expire every 7 days.
- **macOS** — unzip the IPA and sign `Payload/OpenCode.app` with `codesign` and a provisioning profile for a bundle id you own (default `ai.opencode.mobilecode`).

## Known limits

- The code was authored in a remote workspace without Xcode and has **not been compiled** there; the first real build happens when the workflow runs.
- Custom server-side themes are not imported; only the seven built-in themes are.
- Settings-only features above are saved on device only.
