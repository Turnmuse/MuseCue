<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/banner_dark.jpg" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/banner_light.jpg" />
    <img src="docs/images/banner_dark.jpg" alt="MuseCue — Truly scrolls exactly as you speak." width="100%" />
  </picture>
</p>

<h1 align="center">MuseCue</h1>

<p align="center">
  <strong>Truly scrolls exactly as you speak.</strong><br/>
  <sub>Ultra-lightweight model with zero performance impact, perfectly compatible with low-end devices.</sub>
</p>

<p align="center">
  English | <a href="README_ZH.md">简体中文</a>
</p>

<p align="center">
  <a href="https://github.com/Turnmuse/MuseCue/releases/latest">
    <img src="https://img.shields.io/github/v/release/Turnmuse/MuseCue?label=Download%20Android%20APK&color=6366F1&style=for-the-badge" alt="Download Android APK" />
  </a>
</p>

---

## Preview

<p align="center">
  <img src="docs/images/screenshot_home.png" alt="MuseCue Script Library" width="230" />
  &nbsp;&nbsp;
  <img src="docs/images/screenshot_prompter.png" alt="MuseCue Teleprompter Preview" width="540" />
</p>

---

## Why MuseCue?

Most teleprompter apps force speakers to adapt to the screen — constantly fighting rigid scroll speeds, sudden page jumps when paraphrasing, or tedious trips back and forth into nested settings menus.

**MuseCue** is designed for video creators, educators, presenters, and speakers who want a calm, distraction-free prompting experience that adapts to *their* voice and workflow:

### Problems Solved & Core Capabilities

* **Natural Voice-Following — Completely Offline**
  * Speaks at your pace: the script glides smoothly as you talk, pauses naturally when you stop to breathe or think, and stays immune to everyday background noise.
  * Freedom to improvise: you don't need to read word-for-word. Paraphrasing, adding filler words, or skipping ahead won't freeze the prompter or cause jarring page jumps.
  * Seamless manual override: adjust your place anytime via touchscreen drag or a Bluetooth remote/keyboard, and voice-following picks up right where you left off.
  * 100% offline privacy: your voice and scripts stay strictly on your device — no internet required, no cloud fees, no tracking.

* **Three Flexible Scrolling Modes**
  * **Voice-Follow Mode**: hands-free, speech-paced scrolling that keeps your current reading line centered.
  * **Volume-Triggered Mode**: scrolls only while you speak above your chosen volume threshold.
  * **Classic Auto-Scroll Mode**: steady, adjustable constant-speed scrolling.

* **Live Side-Panel Tuning Without Leaving the Prompter**
  * Adjust font size, line height, margins, mirroring (X/Y for beam-splitter rigs), colors, and scroll mode directly over the live teleprompter screen and see every change immediately — no more exiting to multi-level menus to guess settings.
  * Switch the floating panel between left and right sides with one tap, while status badges automatically move to the opposite side to stay out of your way.

* **Clean Script Library & Auto-Save Editor**
  * Launch directly into your script library with instant search, timestamps, content previews, one-tap launch into prompting, and safe delete confirmation.
  * Write or import `.txt` / `.md` scripts with automatic saving — no manual save button needed.

* **Flexible Offline Model Management**
  * Automatically recommends a suitable offline voice model for your device's hardware, supports downloading additional models or importing local model packages directly, and remembers all your preferences across restarts and updates.

---

## Supported Languages

MuseCue currently supports **6 interface languages** (100% localized):

- **English** (`en-US`)
- **简体中文 / Simplified Chinese** (`zh-CN`)
- **Deutsch / German** (`de-DE`)
- **Русский / Russian** (`ru`)
- **العربية / Arabic** (`ar`, with RTL support)
- **Pirate English** (`en@pirate`)

---

## Download

Currently supporting **Android (`arm64-v8a`)**:

1. Open the [**GitHub Releases**](https://github.com/Turnmuse/MuseCue/releases/latest) page.
2. Download `MuseCue-v1.0.0-android-arm64-v8a.apk` and install it on your Android device.

---

## Credits & License

MuseCue is built on top of the open-source project [TiefPrompt](https://github.com/Tiefseetauchner/tiefprompt) (MIT License).

Licensed under the [MIT License](LICENSE).
