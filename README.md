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
  <strong>English</strong> | <a href="README_ZH.md">简体中文</a>
</p>

<p align="center">
  <a href="https://github.com/Turnmuse/MuseCue/releases/latest">
    <img src="https://img.shields.io/github/v/release/Turnmuse/MuseCue?label=Download%20macOS%20%2F%20Windows%20%2F%20Android&color=6366F1&style=for-the-badge" alt="Download MuseCue" />
  </a>
  <img src="https://img.shields.io/badge/100%25%20Offline-Privacy%20First-10B981?style=for-the-badge" alt="100% Offline" />
  <img src="https://img.shields.io/badge/Platforms-macOS%20%7C%20Windows%20%7C%20Android-0EA5E9?style=for-the-badge" alt="macOS | Windows | Android" />
  <img src="https://img.shields.io/badge/Languages-6%20Supported-0EA5E9?style=for-the-badge" alt="6 Languages" />
  <a href="LICENSE">
    <img src="https://img.shields.io/badge/License-Non--Commercial%20Only-EF4444?style=for-the-badge" alt="Non-Commercial License" />
  </a>
</p>

---

## Preview

<p align="center">
  <img src="docs/images/首页.png" alt="MuseCue Script Library" width="18%" />
  <img src="docs/images/设置界面.png" alt="MuseCue Settings" width="18%" />
  <img src="docs/images/模型选择.png" alt="MuseCue Offline Voice Models" width="18%" />
  <img src="docs/images/显示设置.png" alt="MuseCue Display Settings" width="18%" />
  <!-- <img src="docs/images/文本设置.png" alt="MuseCue Text Settings" width="18%" /> -->
  <img src="docs/images/滚动设置.png" alt="MuseCue Scroll Settings" width="18%" />
</p>

<p align="center">
  <img src="docs/images/screenshot_prompter.png" alt="MuseCue Landscape Teleprompter Preview" width="60%" />
</p>

<p align="center">
  <img src="docs/images/screenshot_web_remote.png" alt="MuseCue LAN Web Remote Control (PC Keyboard & Script Sync)" width="60%" />
</p>

---

## What Makes MuseCue Different?

> **All teleprompter essentials included**: custom font size/family/line height, automatic orientation handling, beam-splitter X/Y mirroring, countdown & elapsed timer, auto-saving script library with search & `.txt`/`.md` import, and a live side-panel overlay for real-time tuning without leaving the prompter.

On top of the essentials, **MuseCue** delivers 10 standout capabilities built for real-world speaking:

| Highlight                                  | What It Solves & Why It Stands Out                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| :----------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **1. Three Flexible Scrolling Modes**      | • **Offline Voice-Follow Mode (Signature Feature)**: Powered by our proprietary **Adaptive Semantic-Flow Alignment Engine** and ultra-lightweight local models — no more freezing on skipped words or jarring page jumps when improvising. Glides smoothly as you talk, pauses naturally when you stop, resists ambient noise, and runs effortlessly even on budget Android phones.<br>• **Volume-Triggered Mode**: Scrolls only while speaking above your custom decibel threshold, with live audio preview. Great for steady hands-free script reading.<br>• **Classic Auto-Scroll Mode**: Smooth constant-speed scrolling for rehearsed broadcasts and timed talks. |
| **2. Hands-Free Voice Scroll Commands**    | Stumbled on a line or want to skip ahead? **No remote or screen touch needed** — just speak a short repeated cue (e.g. `up up` / `back back` to rewind, `down down` / `next next` to skip ahead; or 「上上 / 回回」「下下 / 走走」 in Chinese):<br>• **Phonetic Tolerance & Zero False Triggers**: Homophone-tolerant matching prevents single everyday words from misfiring; repeating the cue scrolls continuously, consumes the command without interfering with pacing, and seamlessly re-anchors voice-follow at the new line.<br>• **Locale-Aware & Customizable**: Built-in cues automatically adapt to your app language, with a one-tap master switch and global custom keywords that stay active across all languages. |
| **3. LAN Web Remote & PC Script Sync**     | **Zero desktop installation required** — open the local address in any browser (Windows / macOS / Linux / spare phone) on the same Wi-Fi or hotspot:<br>• **Instant PC Keyboard Control**: `Space` to play/pause, `↑`/`↓` to scroll, `W`/`S` to nudge, `PgUp`/`PgDn` to page, `+`/`-` for speed, `R` to top.<br>• **Write on PC, Push to Phone**: Paste or edit your script directly on your computer and sync it straight to your phone in one click (keyboard shortcuts pause automatically while typing; press `Esc` to resume control).<br>• **Mobile-Friendly Minimalist Mode**: Opening the page on a second phone automatically switches to a giant one-hand thumb remote with press-and-hold continuous scrolling. |
| **4. Adjustable Side Margins**             | Narrow the text column directly in front of your camera lens with wide side-margin controls, dramatically reducing horizontal eye movement so your on-camera gaze looks natural and locked onto the audience.                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| **5. Universal Keybindings (Auto-Listen)** | Map play/pause, scroll jumps, and speed tweaks to **keyboards, Bluetooth clickers, or gamepads**. Tap **Add Binding** and simply press any key or button — MuseCue **automatically listens and captures the input** for instant pairing.                                                                                                                                                                                                                                                                                                                                                                                                                               |
| **6. Focused Markdown & Chapter Banner**   | Intentionally focused on the 4 most useful cues for speaking — keeping the prompter clean and distraction-free:<br>• `# Headings`: Section dividers (pairs with the floating **Current Chapter Banner** for long-form talks)<br>• `**Bold**`: Key takeaways, punchlines, and emphasis words (with a subtle matching tint so they stand out cleanly)<br>• `*Italic*`: Delivery cues, tone reminders, or pauses (e.g. *smile, pause 2s*)<br>• `__Underline__`: Proper nouns, numbers, or tricky transitions<br><sub>Note: Complex elements like tables, images, or raw HTML are intentionally omitted so the screen stays calm and readable. Have another syntax you need? Open an Issue and we'll gladly consider adding it!</sub> |
| **7. Rich Reading Aids**                   | Fine-tune a resizable **reading guide box**, top/bottom **fade focus masks**, and fully customizable background and text colors for studios, outdoors, or beam-splitter rigs.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| **8. Config Presets & Export / Import**    | Save multiple setting presets or export your entire configuration to a portable file. Switching phones or syncing a second device takes one tap — no re-tuning from scratch.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| **9. Native PC Desktop Experience (macOS & Windows)** | Built for screen recording, livestreams, and video calls without sacrificing mobile support:<br>• **Three Desktop Window Modes**: **Standard**, **Free Floating** (translucent, resizable anywhere), and **Top-Docked** (locks directly beneath your webcam so your gaze stays on-camera; supports MacBook notch-wrapping on macOS and top-center docking on Windows), with independent saved window bounds and per-mode reading/scrolling overrides.<br>• **Screen-Capture Invisible & Click-Through**: Hide the prompter from OBS, Zoom, Teams, or Tencent Meeting screen shares (`sharingType = .none` on macOS / `WDA_EXCLUDEFROMCAPTURE` on Windows), and toggle mouse click-through with global hotkeys (`Cmd/Ctrl+Shift+Space/P/H/M`) so you can operate apps right behind the script.<br>• **Desktop Ergonomics**: Integrated dark titlebar, hover-to-reveal controls, live parameter Undo (`Cmd/Ctrl+Z`), List/Grid script library view, resilient multi-mirror model downloads + desktop Paraformer flagship model, and full cross-platform Director Mode. |
| **10. Built-in Local MCP Server (AI Control)** | Enable the loopback-only MCP server (`http://127.0.0.1:8766/mcp`, plus optional stdio bridge `bin/musecue_mcp_bridge.dart`) so AI assistants can create/edit scripts, tune prompter settings, control playback & exact scroll position, and switch desktop window modes. |

---

## Quick Start (3 Steps)

1. **Create or Import a Script**: Tap `+` on the home screen (auto-saved continuously) or import local `.txt` / `.md` files.
2. **Pick Your Scroll Mode**: Tap Play on any script card, slide open the live side panel, and switch between Voice-Follow, Volume-Triggered, or Auto-Scroll (for first-time Voice-Follow use, download the device-recommended lightweight model or import one locally in *Offline Voice Models*).
3. **Tune Live & Roll Camera**: Drag sliders directly over the live teleprompter for font size, line height, side margins, and guide box, then hit Play and speak naturally.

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

Open the [**GitHub Releases**](https://github.com/Turnmuse/MuseCue/releases/latest) page and download the package for your platform:

| Platform | Package | Notes |
| :------- | :------ | :---- |
| **macOS** | `MuseCue-v1.1.0-macos.zip` | Unzip and drag `MuseCue.app` to Applications. For first launch on unsigned builds, right-click → Open (or run `xattr -cr /Applications/MuseCue.app`). |
| **Windows (x64)** | `MuseCue-v1.1.0-windows-x64.zip` | Unzip and run `musecue.exe`. Supports Standard, Translucent Floating, Top-Docked, Capture-Exclusion, and Click-Through window modes. |
| **Android (arm64-v8a)** | `MuseCue-v1.0.0-android-arm64-v8a.apk` | Compatible with almost all modern 64-bit Android devices (~43 MB). |

> **Looking for another platform or architecture?**  
> If you need **32-bit Android (`armeabi-v7a`), iOS, or Linux** builds, please open a request in [**GitHub Issues**](https://github.com/Turnmuse/MuseCue/issues)!

---

## FAQ

<details>
<summary><strong>Q: Does Voice-Follow require an internet connection or upload my audio?</strong></summary>

No. All scripts and voice recognition run 100% offline on your device — no internet required, no tracking, no subscriptions. Returning to the home screen automatically stops the microphone and frees all model memory so your phone stays fast.
</details>

<details>
<summary><strong>Q: How do I pair a Bluetooth remote, keyboard, or gamepad?</strong></summary>

Connect your controller to your device, open **Settings → Keybindings**, tap any action → **Add Binding**, and press the desired button on your controller — MuseCue captures it automatically.
</details>

<details>
<summary><strong>Q: How do I move my settings to a new phone?</strong></summary>

Go to **Settings → Settings Backup & Restore**, export your settings file, transfer it to your new phone, and import it on the same screen.
</details>

---

## Credits & License

MuseCue is built on top of the open-source project [TiefPrompt](https://github.com/Tiefseetauchner/tiefprompt) (MIT License).

MuseCue's additions, redesign, and brand assets are licensed under the **[MuseCue Non-Commercial License (NC-1.0)](LICENSE)**:
- ✅ **Permitted**: Free personal use, learning, and personal non-commercial development by individuals.
- ❌ **Prohibited**: Any commercial or corporate use, paid/ad-monetized redistribution, or bundling with hardware devices or commercial products without prior written permission from Turnmuse.
