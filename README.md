# OpenCode for iOS (iOS 18+)

A from-scratch, native SwiftUI client for [OpenCode](https://opencode.ai) servers, written for **iOS 18 and later** with no iOS 26-only APIs (no Liquid Glass, no `glassEffect`) and no third-party dependencies.

> This is an independent recreation of the OpenCode mobile client's interface and settings, built fresh as SwiftUI. It is not a port of the original codebase.

## Features

- **Pairing & servers** — scan the pairing QR code, open an `opencode-ios://` or `https://opencode.ai/pair` link, or type a server address (local HTTP or remote HTTPS). Optional server password and custom headers. Multiple servers with easy switching.
- **Conversation screen** — streaming-style transcript fed by the server's SSE event stream (`/api/event`) with REST re-fetch as the source of truth. Markdown, code blocks, reasoning, tool rows with progress, inline errors, working indicator, auto-scroll.
- **Composer** — model picker, optional agent picker, photo attachments and clipboard image paste, on-device dictation, stop button, and a per-conversation draft that survives switching sessions.
- **Session drawer** — Catch Up, search, pinned and recent sessions, unread markers, mute, hide, rename, delete, swipe-from-edge or button to open.
- **Settings** — every page from the full app is present:
  - Appearance (System / Light / Dark) and Theme with live preview: System, OpenCode, Tokyo Night, Catppuccin, Dracula, Rosé Pine, GitHub — each with light and dark palettes.
  - Sessions (new session start, agent selection, default agent, pinned/muted/hidden management, in-app notices).
  - Voice (engine, provider, OpenAI/xAI keys, call voice, raise to talk, call sounds, send voice as audio, call history).
  - Notifications (system permission, in-app notices, notify-plugin check).
  - Server Details (connection info, MCP servers, accounts, skills, copy debug info).
  - Experimental flags (11 flags, grouped, with reset).
  - Developer (developer mode, diagnostics, transcripts, motion watch, demo call audio, event log).
  - Controls & Shortcuts, What's New, Send Feedback.
- **Offline cache** — the last sessions and transcripts are cached in the app container and shown when the server can't be reached.

## What is settings-only in this build

These parts of the full app are represented in Settings and saved on-device, but their runtime features are **not** implemented here:

- Live voice calls (the Voice page stores preferences and keys; there is no call UI or audio pipeline).
- Siri, Shortcuts, widgets, Live Activities, and the share extension.
- Remote push notifications (the Notifications page can request the system permission and check for a server-side notify plugin, but no push is delivered while the app is closed).
- Managing plugins, MCP servers, or integrations from the phone (Server Details is read-only).

The in-app **What's New** sheet lists these so nothing looks broken.

## Server contract

The app speaks the OpenCode V2 server API with Basic auth (`opencode:<token>`):

| Purpose | Request |
| --- | --- |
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
project.yml                     XcodeGen spec (iOS 18.0, bundle id ai.opencode.mobilecode)
OpenCode/
  App/                          entry point, root view, data models
  Core/                         theme palettes, shared components
  Server/APIClient.swift        REST + SSE client, pairing, transcript builder
  Store/AppModel.swift          observable app state, persistence, event handling
  Onboarding/                   welcome, pairing, QR scanner
  Drawer/                       session drawer
  Session/                      session screen, transcript rows, composer, model picker
  Settings/                     every settings page
  Assets.xcassets/              app icon (real OpenCode mark), colors
  Info.plist                    permissions, URL schemes, ATS
.github/workflows/ios-release.yml
```

## Building locally

Requirements: macOS with Xcode 16 or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
python3 scripts/make_icon.py   # draws AppIcon1024.png (1024x1024, opaque)
xcodegen generate
open OpenCode.xcodeproj
```

The app icon PNG is generated by `scripts/make_icon.py` from the OpenCode logo geometry (no binary file is checked in); CI runs the same script before building.

Pick a simulator or your device. For a device build without a team, set `CODE_SIGNING_ALLOWED=NO` or sign with your own team in Xcode's Signing & Capabilities tab. The project target is iOS 18.0+.

## Getting the unsigned IPA from GitHub Actions

The workflow at `.github/workflows/ios-release.yml` builds an **unsigned IPA** on GitHub's macOS runners and attaches it to a GitHub Release.

1. Push this project to your GitHub repository (default branch `main`).
2. Tag a release and push the tag:

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

3. The **iOS Unsigned IPA** workflow runs, builds `OpenCode-unsigned.ipa`, and creates the GitHub Release `v1.0.0` with the IPA attached. The IPA is also uploaded as a workflow artifact for 30 days.
4. You can also run the workflow by hand from **Actions › iOS Unsigned IPA › Run workflow** and optionally give it a tag to publish a release; with no tag it only produces the artifact.
5. Pull requests against `main` run the same build to check that the code compiles, but they only upload the workflow artifact and never create a release.

The workflow uses the default `GITHUB_TOKEN` with `contents: write`, so no extra secrets are needed. Repository Settings › Actions › General must allow workflow permissions to "Read and write".

### Installing the unsigned IPA

The IPA carries no signature, so iOS will refuse it as-is. Re-sign it with your own Apple ID first:

- **AltStore / SideStore / Sideloadly** (Windows, macOS, Linux): import `OpenCode-unsigned.ipa` and sign with your Apple ID. Free accounts expire every 7 days.
- **macOS + Xcode**: unzip the IPA, sign `Payload/OpenCode.app` with `codesign` and a provisioning profile that matches a bundle id you own (the project's default is `ai.opencode.mobilecode`), then install.

## Known limits

- This repository was authored in a remote workspace without Xcode, so it has **not been compiled** here; the first real build happens when the workflow runs.
- Custom themes from a server's theme configuration are not imported; the seven built-in themes are.
- Voice/Siri/widgets/Live Activities/share extension/push are settings-only, as listed above.
