<div align="center">

**Language:** **English** • [Русский](README_ru.md)

<br>

<img src="assets/social_preview.png" alt="JINX MuScriptor Studio" width="100%">

# JINX MuScriptor Studio

**Offline Multi-Instrument Audio-to-MIDI, Sheet Music & Guitar Tablature Workstation for Windows**  
*Developed by **JINX Console Ltd.***

<p>
  <a href="https://github.com/jinx-console/JINX-MuScriptor-Studio/releases"><img src="https://img.shields.io/badge/Release-v0.1.0--alpha-7c3aed?style=for-the-badge&logo=github" alt="Release"></a>
  <a href="https://github.com/jinx-console/JINX-MuScriptor-Studio/releases"><img src="https://img.shields.io/badge/Windows-10%20%7C%2011%20(x64)-0078D6?style=for-the-badge&logo=windows" alt="Windows"></a>
  <a href="#key-architecture--features"><img src="https://img.shields.io/badge/AI%20Engine-100%25%20Offline-16a34a?style=for-the-badge" alt="Offline"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-475569?style=for-the-badge" alt="License"></a>
</p>

**[Download on GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** • **[SourceForge Mirror](https://sourceforge.net/projects/jinx-muscriptor-studio/)** • **[Official Website](https://jinx-muscriptor-studio.netlify.app/)**

</div>

---

**JINX MuScriptor Studio** is a portable desktop workstation and batch CLI tool powered by the **MuScriptor** neural transcription engine. Built on **PowerShell** with a lightweight native **WinAPI** windowing interface (zero Chromium/Electron overhead), it converts polyphonic and monophonic audio tracks (.mp3, .wav, .flac, .ogg, .m4a) into editable multi-track MIDI arrangements, standard sheet music, and interactive 6-string guitar fretboard tabs.

> [!NOTE]
> **100% Offline & Private:** All neural network weights and the **FluidSynth** engine run locally on your workstation (CPU or NVIDIA CUDA) — zero subscriptions and zero cloud uploads.

---

## Download (Portable)

Current release: **0.1.0-alpha** — no installer required, simply extract and run.

| Edition | Download | Size | Description |
| :--- | :--- | :---: | :--- |
| **Studio Full** *(GUI + CLI)* | [**GitHub Releases**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) / [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) | ~135 MB | **Recommended.** Complete workstation with native WinAPI GUI, Piano Roll, Sheet Music, Guitar Fretboard, and embedded CLI. |
| **CLI Mini** *(Console)* | [**GitHub Releases**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) / [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) | ~160 MB | Lightweight standalone command-line tool for fast batch Audio-to-MIDI conversion and automation scripts. |

### Quick Start

1. **Download** the desired archive from **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** and extract it to any folder.
2. **Launch** <kbd>JINX MuScriptor Studio.exe</kbd> *(graphical workstation)* or <kbd>jinx-cli.exe</kbd> *(command-line interface)*.
3. **Load** an audio track, pick a neural model (small, medium, or large) and target instruments, then export to .mid, WAV, MP3, or OGG.

> [!TIP]
> Avoid extracting the portable build into protected system directories like C:\Program Files so the app can store settings and model caches without administrator privileges.

---

## Key Architecture & Features

| Component | Highlights |
| :--- | :--- |
| **Native WinAPI UI** | Direct Windows system calls (P/Invoke + GDI+) — instant startup, responsive rendering, and minimal RAM usage. |
| **PowerShell Core** | Modular orchestration, preset routing, automatic timing alignment, and high-speed batch queue processing. |
| **Multi-Instrument AI** | Separates and transcribes vocals, lead/rhythm guitars, bass, piano/keys, synths, and drums (up to **35** tracks). |
| **Interactive Editors** | Multi-track **Piano Roll**, standard **sheet music**, and **6-string guitar fretboard** with automatic string/fret mapping. |
| **Built-in Synth & A/B** | Embedded **FluidSynth** synthesizer and **Split Ears** mode for instant A/B comparison against the original audio. |

---

## Minimum System Requirements

* **OS:** Windows 10 / Windows 11 *(64-bit)*
* **RAM:** 4 GB *(when using the compact small model)*
* **Disk Space:** ~600 MB free space after extraction
* **GPU:** Optional *(runs on CPU out of the box; CUDA-compatible NVIDIA GPU accelerates inference)*

---

## Feedback & License

* **Public Alpha (0.1.0-alpha):** If you encounter an issue or UI anomaly, please open a ticket in the **[Issues](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)** tab.
* **License:** Distributed under the **[MIT License](LICENSE)** • © 2026 **JINX Console Ltd.**
