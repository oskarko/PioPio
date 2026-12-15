<p align="center">
  <img src="docs/icon.png" width="200" alt="PíoPío icon: an open eggshell">
</p>

<h1 align="center">PíoPío</h1>

<p align="center">
  <b>Keep your Mac awake, and your status green, without the cursor ever getting in your way.</b><br>
  A tiny menu bar app for macOS, written in Swift.
</p>

<p align="center">
  <a href="https://github.com/oskarko/PioPio/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/oskarko/PioPio/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2014%2B-lightgrey">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-6.2-orange">
  <img alt="Languages" src="https://img.shields.io/badge/languages-6-informational">
  <a href="https://github.com/oskarko/PioPio/releases/latest"><img alt="Version" src="https://img.shields.io/badge/version-0.3.1-yellow"></a>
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
- **Automation rules** (optional): keep the Mac awake on its own, and let it sleep again when no rule
  matches, while:
  - chosen **apps** are running (Zoom, Teams, Xcode, a game…);
  - chosen **processes** are running (`xcodebuild`, `ffmpeg`, `rsync`, or a PID);
  - the **CPU** or the **network** stays busy (a sustained threshold, so short spikes are ignored);
  - an event is under way in chosen **calendars** (read-only, on the Mac);
  - a **weekly schedule** says so, for example 9:00 to 17:30 on weekdays;
  - an **external display** is connected, or the Mac is on chosen **Wi-Fi networks**.

  Sessions you start yourself always win, and if you stop an automatic session the rules wait until
  they stop matching.
- **Shortcuts** actions through App Intents: start (optionally for some minutes), stop, toggle, and
  ask whether the Mac is being kept awake.
- **URL scheme** for scripts and launchers: `piopio://start`, `piopio://start?minutes=30`,
  `piopio://stop`, `piopio://toggle`.
- **Control Center and menu bar control** (macOS 26 and later).
- **Focus filter**: pause the cursor helper, or the whole session, in chosen Focus modes.
- **Usage history**: time kept awake per day, as a chart of the last two weeks. It is stored only on
  the Mac, kept for 90 days, and can be turned off or cleared.
- **Menu bar icon** styles: bird, bird in a circle, egg, dot, or the time left only.
- **Settings window** (SwiftUI) for everything above, and an **About** window.
- **English, Spanish, German, French, Italian and Portuguese**, following your macOS language.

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

## Download

Get the latest `PioPio-x.y.z.zip` from [Releases](https://github.com/oskarko/PioPio/releases/latest),
unzip it and move `PioPio.app` to `/Applications`.

The download is signed with a development certificate but **not notarized** yet, so macOS blocks it
the first time ("cannot verify the developer"). Try to open it once, then click **Open Anyway** in
System Settings → Privacy & Security.

## Requirements

- macOS 14 Sonoma or later (tested on macOS 27)
- Control Center control: macOS 26 or later
- To build: Xcode 26 or later (Swift 6.2) and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
  (`brew install xcodegen`)
- **Accessibility** permission, only if you enable the simulated cursor activity
  (System Settings → Privacy & Security → Accessibility)
- **Notifications** permission, only if you want the end-of-session alerts
- **Calendars** permission, only for the calendar rule; **Location**, only for the Wi-Fi rule (macOS
  hides the network name from apps without it; PíoPío never reads or stores where you are)

## Build and run

```sh
./build.sh                 # generates the Xcode project and builds build/PioPio.app
open build/PioPio.app
```

The Xcode project is generated from `project.yml` with XcodeGen and is not checked in. To work in
Xcode, run `xcodegen generate` and open `PioPio.xcodeproj`. The pure logic stays a Swift package,
`PioPioCore`, which the app links.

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

The icon is an icon set inside the asset catalog, `Resources/Assets.xcassets/AppIcon.appiconset`
(16 to 1024 px, already shaped as a macOS tile). Xcode compiles it into the app.

## Project layout

```
project.yml                XcodeGen spec: the app, the control extension and their settings
Package.swift              The PioPioCore package and its tests
Sources/PioPioCore/        Pure logic, covered by unit tests
  IdlePolicy.swift         When the cursor helper may act (injected clock, idle time and position)
  BatteryGuard.swift       Battery rules that stop a session
  Automation.swift         When rules start or stop a session; sustained thresholds; process lists
  WeeklySchedule.swift     Weekly time ranges, including overnight ones
  UsageHistory.swift       Seconds kept awake per day
  MenuBarIcon.swift        Menu bar icon styles
  SavedSession.swift       The session to resume on launch
  HotKeyPreset.swift       Emergency stop shortcuts
  DurationText.swift       "1 h 30 min" and "1:05:09" labels
  Preferences.swift        Observable, UserDefaults-backed preferences
Sources/PioPio/            The menu bar app
  main.swift               App entry point (accessory app, no Dock icon)
  AppDelegate.swift        Status item, menu, session lifecycle and URL scheme
  SleepBlocker.swift       IOKit power assertion
  CursorJiggler.swift      Runs the idle policy and posts the 1 px nudge
  PowerSource.swift        Battery level and power source (IOKit)
  Notifier.swift           Local notifications with "extend" actions
  HotKey.swift             Carbon global hot key
  ActionItem.swift         Closure-based menu items
  Automation/              Watches apps, processes, CPU, network, calendars, displays and Wi-Fi
  Intents/                 Shortcuts actions and the Focus filter (App Intents)
  Windows/                 SwiftUI settings, about, custom session and onboarding windows
Sources/PioPioControl/     Control Center and menu bar control (WidgetKit extension)
Tests/PioPioCoreTests/     Swift Testing suites
Resources/                 Info.plists, entitlements, asset catalog and String Catalogs
build.sh                   Generate the project, build a universal app and sign it
```

## Localization

English is the development language: the source strings are the keys. Translations live in
String Catalogs: `Resources/Localizable.xcstrings` for the app, `Resources/InfoPlist.xcstrings` for
the permission prompts and `Sources/PioPioControl/Localizable.xcstrings` for the control. Xcode
compiles them and adds new strings when it builds. To add a language, add its translations to the
catalogs (Xcode opens them as tables), then add the language code to `CFBundleLocalizations` in
`Resources/Info.plist`.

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

### ✅ v0.3: Automation and integration (done)

- [x] The cursor helper pauses while the Mac is locked and lets the display sleep until unlock
- [x] Keyboard, clicks and scroll count as real activity at once, even right after a nudge
- [x] A refused power assertion is shown in the menu; switching assertions never leaves a gap
- [x] Preferences are clamped on every change, not only on load
- [x] Open at login status shared by the menu and Settings, always up to date
- [x] Universal binary with the Hardened Runtime, ready for notarization
- [x] Keep awake while chosen apps or processes are running
- [x] Keep awake while the CPU or the network is busy
- [x] Keep awake during calendar events (EventKit)
- [x] Weekly schedule
- [x] Rules for an external display or chosen Wi-Fi networks
- [x] Shortcuts actions through App Intents (start, stop, toggle, status)
- [x] URL scheme for scripts and launchers
- [x] Control Center and menu bar control (WidgetKit)
- [x] Focus filter
- [x] Local usage history
- [x] German, French, Italian and Portuguese
- [x] VoiceOver labels for the new controls, the chart and the menu bar item
- [x] Alternative menu bar icons
- [x] About window
- [x] Xcode project generated with XcodeGen
- [x] GitHub Actions: build and test on every push

**v0.3.1**
- [x] About window: the tagline wraps instead of being cut off, and the links stack in a column when
      a translation is too long for one row

Tried and dropped: a permission-free mode with `IOPMAssertionDeclareUserActivity`. On current macOS
it does not reset the idle time that chat and meeting apps read, so the 1 px nudge stays.

### 🔭 v0.x: Future ideas

Ideas for upcoming releases, tracked in the
[v0.x milestone](https://github.com/oskarko/PioPio/milestone/4). Suggestions are welcome.

**Distribution**
- [ ] Notarized DMG on every release ([#26](https://github.com/oskarko/PioPio/issues/26))
- [ ] Homebrew cask ([#27](https://github.com/oskarko/PioPio/issues/27))
- [ ] Sparkle updates for the direct download ([#28](https://github.com/oskarko/PioPio/issues/28))

### 🚀 v1.0: Mac App Store

Tracked in the [v1.0 milestone](https://github.com/oskarko/PioPio/milestone/2):

- [ ] App Sandbox and sandbox-safe event posting ([#11](https://github.com/oskarko/PioPio/issues/11))
- [ ] App icon with light, dark and tinted variants (Icon Composer) ([#12](https://github.com/oskarko/PioPio/issues/12))
- [ ] Privacy manifest and App Privacy answers ([#13](https://github.com/oskarko/PioPio/issues/13))
- [ ] App Store Connect listing ([#14](https://github.com/oskarko/PioPio/issues/14))

The full list is in the [Mac App Store checklist](#mac-app-store-checklist) below.

## Mac App Store checklist

The app works today as a locally signed build. Shipping it on the Mac App Store needs the following
changes:

**Project and signing**
- [x] Move from the SwiftPM-and-script build to an Xcode project (XcodeGen)
- [ ] Register the bundle ID and sign with the distribution certificate
- [x] Universal binary (Apple silicon + Intel)
- [x] Enable **Hardened Runtime**

**Sandbox and permissions**
- [ ] Enable **App Sandbox** (required for the Mac App Store) ([#11](https://github.com/oskarko/PioPio/issues/11))
- [ ] Replace the `AXIsProcessTrusted` gate with `CGPreflightPostEventAccess()` /
      `CGRequestPostEventAccess()`, the sandbox-compatible way to post input events
- [ ] Verify inside the sandbox that `CGEventSource.secondsSinceLastEventType` and the Carbon hot key
      still work
- [ ] Check the automation rules inside the sandbox (process list, CPU and network counters, Wi-Fi
      name)
- [ ] Keep *Open at login* strictly opt-in (`SMAppService`), as App Review requires

**Assets and metadata**
- [x] Move the icon into an asset catalog
- [ ] Icon Composer file with light, dark and tinted variants for current macOS ([#12](https://github.com/oskarko/PioPio/issues/12))
- [ ] Privacy manifest (`PrivacyInfo.xcprivacy`) declaring the `UserDefaults` required-reason API
      ([#13](https://github.com/oskarko/PioPio/issues/13))
- [ ] App Privacy answers: **Data Not Collected**
- [ ] Reserve the name in App Store Connect (confirm *PíoPío* is accepted, or add a subtitle)
      ([#14](https://github.com/oskarko/PioPio/issues/14))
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
