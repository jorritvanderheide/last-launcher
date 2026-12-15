# <img src="fastlane/metadata/android/en-US/images/icon.png" width="48" align="absmiddle" /> Last Launcher

**The last launcher you'll ever need.**

A home screen for Android with your apps as plain text. A few letters open any
app, a task list is a swipe away, and nothing else on the screen asks for your
attention. See [Getting started](#2-getting-started).

<br/>

[![Checks](https://github.com/jorritvanderheide/last-launcher/actions/workflows/ci.yml/badge.svg)](https://github.com/jorritvanderheide/last-launcher/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/jorritvanderheide/last-launcher?style=flat-square&color=111111)](https://github.com/jorritvanderheide/last-launcher/releases)
[![F-Droid](https://img.shields.io/f-droid/v/nl.bw20.last_launcher?style=flat-square&color=111111)](https://f-droid.org/packages/nl.bw20.last_launcher/)
![Android 7 and newer](https://img.shields.io/badge/platform-android%207%2B-111111?style=flat-square)
[![License: EUPL-1.2](https://img.shields.io/badge/license-EUPL--1.2-blue?style=flat-square)](LICENSE)

<p>
  <img src="images/home.png" width="250" alt="The home screen in dark mode: Phone, Messages, Camera, Chrome, Maps and Mail as plain white text on black" />
  <img src="images/search.png" width="250" alt="The app drawer with c typed: Clock, Contacts and Calendar, with the letters that open each one in bright white, and two weaker matches dimmed" />
  <img src="images/tasks.png" width="250" alt="The task list next to home: Buy coffee beans, Call the plumber and Return library books, and Plan weekend hike ticked off" />
</p>

Your phone's home screen is built to be looked at. Icons in colours picked to
catch your eye, badges counting what you missed, widgets with news you didn't
ask for. You pick up your phone to send one message, and look up twenty
minutes later.

Last Launcher shows your apps as words on a quiet screen. Swipe up and type a
few letters: as soon as one app is left, it opens, and after a week your
fingers know the way by themselves. Pin the handful you use most to the home
screen, give them the names you think of them by, and keep a task list, or
one more app, a swipe to the side. It has no internet permission, so
everything you set up stays on your phone, unless you choose to sync your
tasks through another app.

<br/>

## 1 Installation

[F-Droid](https://f-droid.org/packages/nl.bw20.last_launcher/) builds Last
Launcher from this source. It's also on
[Google Play](https://play.google.com/store/apps/details?id=nl.bw20.last_launcher),
and the APKs are on the
[releases](https://github.com/jorritvanderheide/last-launcher/releases) page:
`last-launcher-arm64-v8a.apk` fits almost every phone, `armeabi-v7a` is for
older 32-bit ones. It needs Android 7.0 or newer.

Each source signs the app with its own key, so one can't update another. To
switch, see the [FAQ](FAQ.md#can-i-switch-between-f-droid-google-play-and-the-apk-from-the-releases).

To build it yourself, see [Development](docs/development.md).

<br/>

## 2 Getting started

1. **Make it your home app.** Open Last Launcher and it offers to become one.
   Pressing home now brings you here.
2. **Find an app.** Swipe up and start typing. As soon as only one app
   matches, it opens.
3. **Pin your favourites.** In the app drawer, press and hold an app and choose
   **Pin**. On the home screen, press and hold it to **Rename** it, or hold and
   drag it to a new place.
4. **Add a module.** Press and hold an empty spot on the home screen for the
   settings. Under **Home**, set the **Left module** or **Right module** to
   **Tasks**, and swipe that way for your task list.
5. **Make it yours.** Under **Appearance**, pick light or dark, the text size
   or the retro **Extra** style.

The hints on the home screen tell you where things are. Once you know, turn off
**Show hints** under **Appearance**.

<br/>

## 3 Safety and quality

Last Launcher has no internet permission and connects to nothing. Your
settings, pinned apps and tasks are kept on your phone, and only leave it in a
backup you export yourself, or when you choose a task list in Tasks.org or
OpenTasks that syncs it. The accessibility service, the one permission that
could see more, does a single thing: lock the screen when you double tap, and
only if you turn it on. [Section 9](#9-permissions-and-data-disclosure)
lists exactly what it reads, stores and opens.

Every push is checked: formatting, static analysis with every lint turned on,
and over 300 tests of search, hints, gestures, tasks, settings and backups.
Releases are built in the open with a signed attestation, so you can check
that the APK you downloaded is the one that was built.
[Section 9.4](#94-how-releases-are-built) says how.

<br/>

## Table of contents

- [4 Documentation](#4-documentation)
- [5 Features](#5-features)
- [6 Search prefixes](#6-search-prefixes)
- [7 Gestures](#7-gestures)
- [8 Settings](#8-settings)
- [9 Permissions and data disclosure](#9-permissions-and-data-disclosure)
- [10 Questions or issues?](#10-questions-or-issues)
- [11 Support](#11-support)
- [12 License](#12-license)

<br/>

## 4 Documentation

If you want to work on Last Launcher, or know how it keeps your data:

- [**Data model**](docs/data-model.md) - Every key Last Launcher stores, what
  is in it, and the backup file.
- [**Compatibility**](docs/compatibility.md) - What a release may change:
  stored settings, backups and a synced task list. Changes are in
  [CHANGELOG.md](CHANGELOG.md).
- [**Architecture**](docs/architecture.md) - How the code is laid out, and how
  a few letters become an open app.
- [**Development**](docs/development.md) - Setup, checks, tests, languages and
  releases.

<br/>

## 5 Features

### 5.1 Search

Swipe up for the app drawer. The keyboard is already open, with the search
field right above it, so you just type. Search ignores accents and spaces,
ranks apps that start with what you typed first, and opens an app once it's
the only match.

- **Quick launch hints** mark the fewest letters that open each app, so you
  learn the shortest way.
- **Extra character** waits for one more letter before opening, if apps with
  similar names keep opening too early.
- **Search only** shows no list at all: just the field, until you type.
- **Search at the bottom** is on to start with: while you type, the results
  sit right above the field, so the best match is near your thumb. Turn it
  off to have the field at the top of the drawer instead.
- **Match original name** finds an app you renamed by its own name too.

### 5.2 The home screen

Up to 10 pinned apps, as large or small as you like, under the names you give
them. Press and hold one to rename or unpin it, or hold it and drag it to a new
place. **Alignment** puts them on the left, in the middle or on the right,
**Vertical alignment** at the top, in the middle or at the bottom, and **Lock
layout** keeps everything where it is. Pull down for quick settings, and
double tap to lock your phone.

### 5.3 Modules

The left and right of home can each hold a module:

- **Tasks:** a plain task list. Type to add a task, or to find one. Tap to
  rename it, tick it off, and hold it to drag it. Drag it to the right as you
  do, and it's a subtask of the task above, which takes it along when it's
  moved, ticked off or removed. Done tasks can be removed right away, or at
  the end of the day.
  Under **Tasks from**, it can show a list from Tasks.org or OpenTasks
  instead, such as one that DAVx⁵ syncs with your own CalDAV server. What you
  change in either place shows up in the other.
- **Launch app:** opens an app of your choice when you swipe that way, such as
  your camera or your notes.

### 5.4 Looks

<p>
  <img src="images/extra.png" width="250" alt="The home screen in the Extra style: glowing monospace text over faint scanlines" />
  <img src="images/settings.png" width="250" alt="The settings page: Appearance, Home with the Tasks module, App drawer, Backup and restore, Support and About" />
  <img src="images/light.png" width="250" alt="The home screen in light mode: the same apps in black on white" />
</p>

System, light or dark, with a pure black dark mode for OLED screens. Choose
the font and text size, and let **Accent color** tint it all in your
system's colours. Turn off **Tint background** to keep the accent on the text
only, with the background still pure black. The **Extra** style turns on a
retro terminal: a monospace font, scanlines, a glow and a blinking cursor,
each of which you can also turn on by itself.

### 5.5 Work profile

Work apps show up with your other apps, marked with a small dot, and can be
pinned. Start a search with `.` for work apps only, or with a space for
personal ones. While the work profile is paused its apps step aside, and
pinned ones keep their place.

### 5.6 Backups

**Backup & restore** saves your settings, labels, hidden and pinned apps to a
file, and your tasks if you want them too. Restore it on the same phone or on
a new one. Android's own backup doesn't include Last Launcher, so this is the
way to move.

### 5.7 Languages

English, Dutch and Simplified Chinese, following your phone's language. A phone
set to Traditional Chinese gets Simplified Chinese too. In any other language,
it's in English.

<br/>

## 6 Search prefixes

A search prefix turns the search field into a shortcut. Type the prefix, then
what you're looking for, and press enter:

- **Open a link:** a web search, a map, the Play Store. The link has `%s`
  where your search goes, such as `https://duckduckgo.com/?q=%s`. **Start
  from** offers DuckDuckGo, Google, Wikipedia, YouTube, Maps and the Play
  Store. Android opens the link in the app it always uses, or in the one you
  choose under **Open with**.
- **Search in an app:** hands your search to an app with a search of its own,
  such as a notes or music app.

With a work profile, two prefixes are there from the start: `.` for work apps
and a space for personal ones. Set them up under **App drawer → Search
prefixes**.

A prefix that starts like an app's name hides that app from search: with `g`
for Google, typing `g` for Gmail searches the web. End the prefix with a space
(`g `), or start it with a symbol (`!g`), and both work.

<br/>

## 7 Gestures

| Gesture | What it does |
| --- | --- |
| Swipe up on home | The app drawer |
| Swipe right or left on home | The left or right module |
| Pull down on home | Quick settings |
| Pull down on the search field, or at the top of the drawer's list | Closes the app drawer |
| Double tap on home | Locks the screen (**Double tap to sleep**) |
| Press and hold an empty spot on home | Settings |
| Press and hold an app | Its actions: **Rename**, **Pin** or **Unpin**, **Hide**, **App info** |
| Press and hold a row, then drag | Moves it, on home and in the task list |
| Press and hold a task, then drag right or left | Makes it a subtask of the task above, or a task again |
| Press and hold a task, and let go | Its actions: **Make subtask** or **Make main task**, **Remove** |
| Enter in the search field | Opens the first result, or runs the prefix |
| Home button | Back to the home screen, from anywhere |

<br/>

## 8 Settings

Press and hold an empty spot on the home screen to open the settings.

| Page | Setting | What it does |
| --- | --- | --- |
| Appearance | **Theme** | System, Light or Dark. |
| | **Style** | Standard, Extra (the retro terminal look), or Custom once you change one of the options below. |
| | **Font**, **Text size** | How the app names look. |
| | **Accent color** | Tint text and background with your system accent. |
| | **Tint background** | With Accent color on, turn this off to keep the background black, for OLED screens. |
| | **Terminal prompt** | Show search as a command line. |
| | **Glow**, **Scanlines**, **Animations** | The retro effects, in dark mode only. |
| | **Fullscreen** | Hide the status bar and navigation. |
| | **Show hints** | Show usage hints throughout the app. |
| Home | **Lock layout** | Turn off pinning and long press on the home screen. |
| | **Double tap to sleep** | Lock the screen with a double tap. Needs the accessibility service. |
| | **Alignment** | Left, Center or Right: where the apps on the home screen line up. Everything else stays on the left. |
| | **Vertical alignment** | Top, Middle or Bottom: where the apps sit on the home screen. |
| | **Left module**, **Right module** | What a swipe to either side shows: none, Tasks or Launch app. |
| App drawer | **Drawer mode** | List, or Search only. |
| | **Search at the bottom** | Keep the search field at the bottom, above the keyboard. Off puts it at the top. |
| | **Hidden apps** | The apps you hid, to unhide or rename them. |
| | **Hide pinned apps** | Leave pinned apps out of the drawer. |
| | **Search prefixes** | See [section 6](#6-search-prefixes). |
| | **Include hidden in search** | Let search find hidden apps too. |
| | **Match original name** | Find renamed apps by their own name. |
| | **Show keyboard** | Open the keyboard when the drawer opens. |
| | **Auto-launch on match** | Open an app when it's the only match. |
| | **Extra character** | Wait for one more letter before opening it. |
| | **Quick launch hints** | Mark the fewest letters that open each app. |
| Tasks | **Tasks from** | This phone, or a list in Tasks.org or OpenTasks. See [the FAQ](FAQ.md#can-i-sync-my-tasks). |
| | **Show keyboard**, **Remove on complete**, **Clear completed daily** | How the task list behaves. |
| | **Delete done tasks everywhere** | For a list from another app: whether Remove on complete and Clear completed daily delete done tasks there too, or only hide them here. |
| Launch app | **Left app**, **Right app** | Which app each side opens. |
| Work profile | **Don't show non-work apps**, **Show work app dot**, **Show work dot on home screen** | How work apps show. Only there with a work profile. |
| Backup & restore | **Export backup**, **Restore backup** | See [Backups](#56-backups). |

<br/>

## 9 Permissions and data disclosure

Last Launcher has no internet permission, no analytics, no crash reporting, no
ads and no Google Play Services. The [privacy policy](PRIVACY_POLICY.md) says
the same for the stores.

### 9.1 Permissions

- **See all apps** (`QUERY_ALL_PACKAGES`): to list your apps, which is what a
  launcher is for.
- **Expand the status bar** (`EXPAND_STATUS_BAR`): to open quick settings when
  you pull down on home.
- **Accessibility service**, off until you turn it on: to lock the screen when
  you double tap. It can't read what's on the screen or what you type, and
  does nothing else.
- **Read and write tasks** in Tasks.org or OpenTasks
  (`org.tasks.permission.READ_TASKS` and `WRITE_TASKS`, or the same from
  `org.dmfs.permission`), only asked for when you choose a list from one under
  **Tasks from**: to show that list and change it as you do. Last Launcher
  reads the names of the app's lists, so you can choose one, and the tasks in
  the list you chose, and changes only those. Syncing them is up to that app
  and DAVx⁵; Last Launcher connects to nothing.

### 9.2 What it stores

On your phone only, in the app's own storage: your settings, pinned apps,
custom names, hidden apps, search prefixes and tasks. Android's backup to the
cloud is turned off for it. A backup is written only when you export one, to a
file and a place you pick. Uninstalling removes everything. Every key is
listed in [Data model](docs/data-model.md).

A task list you choose from Tasks.org or OpenTasks stays in that app. Last
Launcher only keeps its order, and which done tasks it hides, and leaves both
out of backups.

### 9.3 What it opens

- **Your apps,** their App info page, and the system settings pages it sends
  you to: default apps, accessibility.
- **Links and app searches** from your search prefixes, in another app.
- **Shortcuts** that another app asks to add, such as a website you add to the
  home screen from your browser, once you say yes. They're kept by Android,
  and listed with your apps.
- **From the settings:** Help opens the [FAQ](FAQ.md), Send feedback your
  email app, and Rate or Donate the Play Store or Liberapay, each in your
  browser or the app that handles it.

### 9.4 How releases are built

Every push is checked by GitHub Actions: formatting, `flutter analyze` with
infos as errors, and the tests.

Releases are built by GitHub Actions from the tagged source, after the same
checks, with every action pinned to an exact version. The APKs and the App
Bundle are signed with the release key, listed with their checksums in
`SHA256SUMS`. Releases after 1.3.0 also come with a signed build provenance
attestation, so you can check that what you downloaded is what was built:

```sh
gh attestation verify last-launcher-arm64-v8a.apk --repo jorritvanderheide/last-launcher
```

F-Droid builds its copy from the same source on its own servers, and signs it
with its own key.

<br/>

## 10 Questions or issues?

Have a look at the [FAQ](FAQ.md) first: it covers the most common surprises,
like an app that's missing from the drawer or the accessibility service. If
something still doesn't work, or you have an idea, please
[open an issue](https://codeberg.org/BW20/last-launcher/issues/new/choose), or
use **Send feedback** in the settings. Found a security problem? Please report
it privately, as described in the [security policy](SECURITY.md).

The source and the issues live on
[Codeberg](https://codeberg.org/BW20/last-launcher). The source is mirrored to
[GitHub](https://github.com/jorritvanderheide/last-launcher), where the releases
are built.

<br/>

## 11 Support

Last Launcher is free. If you find it useful, you can support its development
on Liberapay:

[![Donate](https://liberapay.com/assets/widgets/donate.svg)](https://liberapay.com/BW20)

<br/>

## 12 License

Copyright © 2026 Jorrit van der Heide. Licensed under the [EUPL-1.2](LICENSE).

Bundled: the JetBrains Mono typeface (SIL Open Font License 1.1).
