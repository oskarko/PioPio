<p align="center">
  <img src="docs/icon.png" width="200" alt="PíoPío icon: an open eggshell">
</p>

<h1 align="center">PíoPío</h1>

<p align="center">
  <b>Keep your Mac awake, and your status green, without the cursor ever getting in your way.</b><br>
  A tiny menu bar app for macOS, written in Swift.
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2014%2B-lightgrey">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-6-orange">
  <img alt="Status" src="https://img.shields.io/badge/status-v0.1%20personal%20build-yellow">
  <a href="LICENSE"><img alt="License: Apache 2.0" src="https://img.shields.io/badge/license-Apache%202.0-blue"></a>
</p>

---

## Why

Keep-awake utilities usually do two jobs: they stop the Mac from sleeping and, optionally, they
"jiggle" the mouse so chat and meeting apps don't flip you to *Away*.

The second job is where things go wrong. A badly behaved jiggler can start the moment it's enabled,
ignore its own interval and keep dragging the pointer around while you are trying to use it. The only
way out is a forced shutdown.

PíoPío is built around one rule: **the simulated activity must never be noticeable and must never
fight a real mouse.**

## Features

- **Keep awake** using an IOKit power assertion (the same mechanism as `caffeinate`). No hacks are
  needed to stop sleep.
- **Sessions**: run indefinitely or for 15 min, 30 min, 1 h, 2 h, 4 h or 8 h. Restart or stop at any time.
- **Allow display sleep** (optional): keep the system awake but let the screen turn off.
- **Simulated cursor activity** (optional), designed to be invisible:
  - moves the pointer **1 px and straight back** in the same instant, so you never see it jump;
  - waits for a configurable **idle threshold** (Immediately, 30 s, 1, 2, 5 or 10 min) before doing anything;
  - fires **no more often than the interval** you choose (10 s, 30 s, 1, 2 or 5 min) from a single timer;
  - **stops instantly** when you move the mouse, type, click or scroll, and only resumes after the full
    threshold has passed again;
  - even with *Immediately*, it never acts within 2 s of real input.
- **Emergency stop**: <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>S</kbd> ends everything, from anywhere.
- **Open at login** through `SMAppService`.
- **Live status** in the menu: session end time, and whether the cursor helper is waiting, active or
  missing permission.

## How the cursor helper decides when to act

Every second, a single timer:

1. reads the system idle time (`CGEventSource.secondsSinceLastEventType`, HID state) and treats any
   input that arrived after the helper's own last nudge as real user activity;
2. compares the pointer position with where it was left (each nudge returns to its starting point, so
   any difference is the user);
3. only if the user has been idle for at least `max(threshold, 2 s)` **and** at least `interval`
   seconds have passed since the last nudge, posts two `mouseMoved` events: +1 px, then back.

Those events reset the system idle timer, which is what chat and meeting apps read to decide when
you're away.

## Requirements

- macOS 14 Sonoma or later (tested on macOS 27)
- Xcode command line tools with Swift 6
- **Accessibility** permission, only if you enable the simulated cursor activity
  (System Settings → Privacy & Security → Accessibility)

## Build and run

```sh
./build.sh                 # builds build/PioPio.app
open build/PioPio.app
```

`build.sh` signs the app with the first *Apple Development* identity in your keychain. Signing with
the same identity every time means macOS keeps the Accessibility permission across rebuilds.
To choose another identity, or to sign ad hoc:

```sh
PIOPIO_SIGN_IDENTITY="-" ./build.sh
```

For everyday use, copy `PioPio.app` to `/Applications` and turn on **Open at login** from the menu.

### Regenerating the icon

The artwork lives in `docs/icon-source.png` (1024 × 1024, full bleed). The script fits it into the
standard macOS icon tile (rounded square, margin and shadow) and exports every size:

```sh
swift Tools/make-icon.swift   # writes docs/icon.png and Resources/AppIcon.icns
```

## Project layout

```
Sources/PioPio/
  main.swift            App entry point (accessory app, no Dock icon)
  AppDelegate.swift     Status item, menu and session lifecycle
  SleepBlocker.swift    IOKit power assertion
  CursorJiggler.swift   Idle detection and the 1 px nudge
  HotKey.swift          Carbon global hot key (emergency stop)
  Settings.swift        UserDefaults-backed preferences
Resources/              Info.plist and AppIcon.icns
Tools/make-icon.swift   Builds the icon from docs/icon-source.png
build.sh                Build, bundle and sign
```

## Roadmap

### ✅ v0.1: Personal build (done)

- [x] Menu bar app with no Dock icon
- [x] Keep awake through a power assertion, with optional display sleep
- [x] Indefinite and timed sessions
- [x] Invisible cursor helper with idle threshold, interval and real-input detection
- [x] *Immediately* option, still guarded by a 2 s quiet window
- [x] Emergency stop hot key
- [x] Open at login
- [x] App icon and menu bar symbol
- [x] Reproducible build script with stable code signing

### 🛠 v0.2: Polish

- [ ] English UI with a Spanish localization (String Catalog); the current UI is Spanish only
- [ ] Unit tests for the idle and interval logic (inject a clock and an input source)
- [ ] Notification when a timed session ends
- [ ] Optional countdown next to the menu bar icon
- [ ] Custom session length and custom interval or threshold values
- [ ] Configurable emergency hot key
- [ ] Optional auto-stop on battery or below a battery level
- [ ] Remember and restore the last session on launch (opt-in)
- [ ] Onboarding window that explains the Accessibility permission

### 🚀 v1.0: Mac App Store

See [Mac App Store checklist](#mac-app-store-checklist) below.

## Mac App Store checklist

The app works today as a locally signed build. Shipping it on the Mac App Store needs the following
changes:

**Project and signing**
- [ ] Move from the SwiftPM-and-script build to an Xcode project (archive, upload, versioning)
- [ ] Register the bundle ID and sign with the distribution certificate
- [ ] Universal binary (Apple silicon + Intel)
- [ ] Enable **Hardened Runtime**

**Sandbox and permissions**
- [ ] Enable **App Sandbox** (required for the Mac App Store)
- [ ] Replace the `AXIsProcessTrusted` gate with `CGPreflightPostEventAccess()` /
      `CGRequestPostEventAccess()`, the sandbox-compatible way to post input events
- [ ] Verify inside the sandbox that `CGEventSource.secondsSinceLastEventType` and the Carbon hot key
      still work
- [ ] Keep *Open at login* strictly opt-in (`SMAppService`), as App Review requires

**Assets and metadata**
- [ ] Move the icon into an asset catalog or Icon Composer file (light, dark and tinted variants for
      current macOS)
- [ ] Privacy manifest (`PrivacyInfo.xcprivacy`) declaring the `UserDefaults` required-reason API
- [ ] App Privacy answers: **Data Not Collected**
- [ ] Reserve the name in App Store Connect (confirm *PíoPío* is accepted, or add a subtitle)
- [ ] Screenshots, description, keywords, category (*Utilities* or *Productivity*), pricing
- [ ] Support URL and privacy policy URL
- [ ] Review notes that explain why the app posts mouse events and how the user controls it

## A note on workplace policies

Some organizations don't allow activity simulators on managed machines. Check the policy that applies
to your Mac before turning on the cursor helper. Keep-awake on its own is just a power assertion.

## License

PíoPío is open source under the [Apache License 2.0](LICENSE), provided **as is**, without warranties
or conditions of any kind.

You may use, study, modify and redistribute the code, including in forks and commercial work, as long
as you keep the copyright and license notices and state your changes.

**The name and the icon are reserved.** *PíoPío* and its icon are not part of the license (see
Section 6 of the Apache License and the [NOTICE](NOTICE) file). Forks are welcome, but a redistributed
version must use its own name and icon and must not present itself as the official app.

© 2026 Óscar R. Garrucho
