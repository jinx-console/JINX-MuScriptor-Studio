<div align="center">

**Language:** **English** · [Русский](README_ru.md)

<br>

<img src="assets/social_preview.png" alt="JINX MuScriptor Studio" width="100%">

# JINX MuScriptor Studio

**Offline Multi-Instrument Audio-to-MIDI, Sheet Music & Guitar Tablature Workstation for Windows**  
*Developed by **JINX Console Ltd.***

[![Release](https://img.shields.io/badge/release-v0.1.0--alpha-blue?style=flat-square)](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-0078D6?style=flat-square)](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)
[![Offline](https://img.shields.io/badge/mode-100%25%20Offline-2ea44f?style=flat-square)](#key-architecture--features)
[![License](https://img.shields.io/badge/license-MIT-lightgrey?style=flat-square)](LICENSE)

[Download on GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) · [SourceForge Mirror](https://sourceforge.net/projects/jinx-muscriptor-studio/) · [Official Website](https://jinx-muscriptor-studio.netlify.app/)

</div>

---

**JINX MuScriptor Studio** is a standalone portable desktop workstation and batch CLI tool powered by the **MuScriptor** neural transcription engine. Built on **PowerShell** with a lightweight native **WinAPI** windowing interface (zero Chromium/Electron overhead), it converts polyphonic and monophonic audio tracks (.mp3, .wav, .flac, .ogg, .m4a) into editable multi-track MIDI arrangements, standard sheet music, and interactive 6-string guitar fretboard tabs — **100% offline** with zero subscriptions or cloud dependencies.

---

## Download (Portable — No Installation Required)

Latest builds are hosted on **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** (current release: **0.1.0-alpha**):

| Edition | Download | Size | Description |
| :--- | :---: | :---: | :--- |
| **Studio Full** *(WinAPI GUI + CLI)* | [**GitHub Releases**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) · [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) | ~135 MB | Complete Windows desktop workstation with native WinAPI GUI, Piano Roll, Sheet Music, Guitar Fretboard, and embedded CLI *(recommended)*. |
| **CLI Mini** *(Console)* | [**GitHub Releases**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) · [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) | ~160 MB | Lightweight standalone command-line tool for fast batch Audio-to-MIDI conversion and studio automation scripts. |

### Quick Start

1. Download the desired archive from **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** and extract it to any folder *(avoid protected system directories like C:\Program Files)*.
2. Launch **JINX MuScriptor Studio.exe** for the full graphical workstation or **jinx-cli.exe** for command-line batch processing.
3. Load an audio track, pick a neural model (small, medium, or large) and target instruments, run AI transcription, and export to .mid, WAV, MP3, or OGG.

---

## Key Architecture & Features

* **Native WinAPI Windowing Interface:** Direct system-level Windows UI via WinAPI/P/Invoke and GDI+ delivers instant startup, responsive rendering, and a minimal memory footprint.
* **PowerShell Core Orchestration:** Modular workflow management, preset routing, automatic timing alignment, and high-speed batch queue processing engineered in PowerShell.
* **Multi-Instrument AI Transcription:** Separates and transcribes vocals, lead/rhythm guitars, bass, piano/keys, synths, and drums into distinct MIDI tracks (up to 35 instruments).
* **Interactive Editors & Built-in Synth:** Multi-track Piano Roll, standard musical notation, 6-string guitar fretboard with automatic string/fret mapping, embedded **FluidSynth** synthesizer, and **Split Ears** A/B comparison mode.
* **100% Offline & Private:** All neural network weights and DSP engines execute locally on your machine (CPU or NVIDIA CUDA) — your audio files never leave your workstation.

---

## Minimum System Requirements

* **OS:** Windows 10 / Windows 11 (64-bit)
* **RAM:** 4 GB *(when using compact models)*
* **Disk Space:** ~600 MB free space after extraction
* **GPU:** Optional *(runs on CPU out of the box; CUDA-compatible NVIDIA GPU accelerates inference)*

---

## Feedback & Bug Reports (Public Alpha)

This release is currently in **Public Alpha (0.1.0-alpha)**. If you encounter an issue, WinAPI UI anomaly, or transcription edge case, please submit a report in the **[Issues](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)** tab with your Windows build and steps to reproduce.

---

## License & Copyright

Distributed under the **MIT License** — see [LICENSE](LICENSE) for details.  
© 2026 **JINX Console Ltd.** All rights reserved.
