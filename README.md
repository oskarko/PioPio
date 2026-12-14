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
  <img alt="Swift" src="https://img.shields.io/badge/Swift-6.2-orange">
  <img alt="Languages" src="https://img.shields.io/badge/languages-English%20%C2%B7%20Espa%C3%B1ol-informational">
  <img alt="Version" src="https://img.shields.io/badge/version-0.2.0-yellow">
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
- **Sessions**: run indefinitely, for 15 min to 8 h, or for any **custom** length. Restart or stop at
  any time.
- **Countdown** (optional): the time left next to the menu bar icon.
- **Notifications** when a timed session ends, with *Keep awake 15 min more* and *1 h more* actions,
  and when a battery rule stops a session.
- **Honest status**: if macOS refuses the power assertion, the menu says so instead of pretending the
  Mac is being kept awake.
- **Battery rules** (optional): stop when the Mac switches to battery power, or when the battery drops
  to a level you choose.
- **Resume the last session** when PíoPío opens again (opt-in), for example after a restart.
- **Allow display sleep** (optional): keep the system awake but let the screen turn off.
- **Simulated cursor activity** (optional), designed to be invisible:
  - moves the pointer **1 px and straight back** in the same instant, so you never see it jump;
  - waits for a configurable **idle threshold** (Immediately, 30 s to 10 min, or any custom value up
    to 1 h) before doing anything;
  - fires **no more often than the interval** you choose (10 s to 5 min, or any custom value from 5 s
    to 1 h) from a single timer;
  - **stops instantly** when you move the mouse, type, click or scroll, and only resumes after the full
    threshold has passed again;
  - **pauses while the Mac is locked**, and lets the display sleep until you unlock it;
  - even with *Immediately*, it never acts within 2 s of real input.
- **Onboarding** for the Accessibility permission: a short window that explains why it is needed and
  notices the moment you grant it.
- **Emergency stop** from anywhere, with a shortcut you choose (<kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>S</kbd>
  by default, or <kbd>P</kbd>, <kbd>.</kbd>, <kbd>Esc</kbd>, or none). PíoPío tells you if another app
  already owns it.
- **Open at login** through `SMAppService`.
- **Settings window** (SwiftUI) for everything above.
- **English and Spanish**, following your macOS language.

## How the cursor helper decides when to act

Every second, a single timer:

1. reads the system idle time (`CGEventSource.secondsSinceLastEventType`, HID state). Keyboard,
   clicks and scroll always count as real activity at once; mouse movement counts too, except during
   a short grace window right after the helper's own nudge;
2. compares the pointer position with where it was left (each nudge returns to its starting point, so
   any difference is the user);
3. only if the user has been idle for at least `max(threshold, 2 s)` **and** at least `interval`
   seconds have passed since the last nudge, posts two `mouseMoved` events: +1 px, then back.

Those events reset the system idle timer, which is what chat and meeting apps read to decide when
you're away.

## Requirements

- macOS 14 Sonoma or later (tested on macOS 27)
- Xcode 26 or its command line tools (Swift 6.2)
- **Accessibility** permission, only if you enable the simulated cursor activity
  (System Settings → Privacy & Security → Accessibility)
- **Notifications** permission, only if you want the end-of-session alerts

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

Run the unit tests (Swift Testing) with:

```sh
swift test
```

The app is a **universal binary** (Apple silicon and Intel) signed with the **Hardened Runtime**.
When the identity is a *Developer ID* certificate, the signature also gets a secure timestamp, as
notarization requires; development builds skip it, so they work offline.

For everyday use, copy `PioPio.app` to `/Applications` and turn on **Open at login** from the menu.

### The icon

The icon is an Xcode icon set, `Resources/AppIcon.appiconset` (16 to 1024 px, already shaped as a
macOS tile). `build.sh` turns it into `AppIcon.icns` with `iconutil`, and the set drops straight into
an Xcode asset catalog when the project moves to Xcode for the App Store.

## Project layout

```
Sources/PioPioCore/        Pure logic, covered by unit tests
  IdlePolicy.swift         When the cursor helper may act (injected clock, idle time and position)
  BatteryGuard.swift       Battery rules that stop a session
  SavedSession.swift       The session to resume on launch
  HotKeyPreset.swift       Emergency stop shortcuts
  DurationText.swift       "1 h 30 min" and "1:05:09" labels
  Preferences.swift        Observable, UserDefaults-backed preferences
Sources/PioPio/            The menu bar app
  main.swift               App entry point (accessory app, no Dock icon)
  AppDelegate.swift        Status item, menu and session lifecycle
  SleepBlocker.swift       IOKit power assertion
  CursorJiggler.swift      Runs the idle policy and posts the 1 px nudge
  PowerSource.swift        Battery level and power source (IOKit)
  Notifier.swift           Local notifications with "extend" actions
  HotKey.swift             Carbon global hot key
  ActionItem.swift         Closure-based menu items
  Windows/                 SwiftUI settings, custom session and onboarding windows
Tests/PioPioCoreTests/     Swift Testing suites
Resources/                 Info.plist, AppIcon.appiconset and Localizable.xcstrings
build.sh                   Build, bundle, compile strings and sign
```

## Localization

English is the development language: the source strings are the keys. Translations live in
`Resources/Localizable.xcstrings`, a String Catalog that `build.sh` compiles with `xcstringstool`.
To add a language, add its translations to the catalog (Xcode opens it as a table), then add the
language code to `CFBundleLocalizations` in `Resources/Info.plist`.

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

### ✅ v0.2: Polish (done)

- [x] English UI with a Spanish localization (String Catalog)
- [x] Unit tests for the idle and interval logic (injected clock and input source)
- [x] Notification when a timed session ends, with actions to extend it
- [x] Optional countdown next to the menu bar icon
- [x] Custom session length and custom interval or threshold values
- [x] Configurable emergency hot key
- [x] Optional auto-stop on battery or below a battery level
- [x] Remember and restore the last session on launch (opt-in)
- [x] Onboarding window that explains the Accessibility permission

### 🛠️ Since 0.2.0 (on `main`, next release)

- [x] The cursor helper pauses while the Mac is locked and lets the display sleep until unlock
- [x] Keyboard, clicks and scroll count as real activity at once, even right after a nudge
- [x] A refused power assertion is shown in the menu; switching assertions never leaves a gap
- [x] Preferences are clamped on every change, not only on load
- [x] Open at login status shared by the menu and Settings, always up to date
- [x] Universal binary with the Hardened Runtime, ready for notarization

### 🔭 v0.x: Future ideas

Ideas for upcoming releases, tracked in the
[v0.x milestone](https://github.com/oskarko/PioPio/milestone/4). Suggestions are welcome.

**Smarter activity**
- [ ] Permission-free mode: try `IOPMAssertionDeclareUserActivity` instead of moving the pointer
- [ ] Keep awake while chosen apps are running (Zoom, Teams, Xcode, a game…)
- [ ] Keep awake while a download, a build or a high-CPU process is running
- [ ] Keep awake during calendar events (EventKit), such as meetings
- [ ] Weekly schedule, for example 9:00 to 17:30 on weekdays
- [ ] Rules for an external display or a specific Wi-Fi network

**System integration**
- [ ] Shortcuts actions through App Intents (start, stop, status)
- [ ] URL scheme, such as `piopio://start?minutes=30`, for scripts and launchers
- [ ] Control Center and menu bar control (WidgetKit controls)
- [ ] Focus filter: pause the cursor helper in chosen Focus modes

**Distribution**
- [ ] GitHub Actions: build and test on every push
- [ ] Notarized DMG on every release
- [ ] Homebrew cask
- [ ] Sparkle updates for the direct download

**Polish**
- [ ] Local usage history (time kept awake per day), never leaving the Mac
- [ ] More languages: German, French, Portuguese, Italian
- [ ] VoiceOver and keyboard navigation audit
- [ ] Alternative menu bar icons

### 🚀 v1.0: Mac App Store

See [Mac App Store checklist](#mac-app-store-checklist) below.

## Mac App Store checklist

The app works today as a locally signed build. Shipping it on the Mac App Store needs the following
changes:

**Project and signing**
- [ ] Move from the SwiftPM-and-script build to an Xcode project (archive, upload, versioning)
- [ ] Register the bundle ID and sign with the distribution certificate
- [x] Universal binary (Apple silicon + Intel)
- [x] Enable **Hardened Runtime**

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
