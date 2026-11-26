> **Language:** [Русский](README.md) | **English** | [中文](README.zh.md)

<div align="center">
  <img src="assets/social_preview.png" alt="JINX MuScriptor Studio" width="100%">
</div>
# JINX MuScriptor Studio
**Offline Multi-Instrument Audio-to-MIDI, Sheet Music & Guitar Tablature Workstation for Windows.**  
*Developed by **JINX Console Ltd.***
JINX MuScriptor Studio is a standalone desktop workstation and batch CLI tool powered by the **MuScriptor** neural transcription engine. Built on **PowerShell** with a lightweight native **WinAPI** windowing interface (zero Chromium/Electron overhead), it converts polyphonic and monophonic audio tracks (.mp3, .wav, .flac, .ogg, .m4a) into editable multi-track MIDI arrangements, sheet music, and interactive guitar fretboard tabs - 100% offline with zero cloud dependencies.
---
## Download (Portable - No Installation Required)
Choose the edition that fits your studio workflow (latest release: **`v.0.1.0a`**):
| Edition | Archive | Size | Description |
| :--- | :--- | :--- | :--- |
| **Studio Full (WinAPI GUI + CLI)** | [**Download Studio Full (.ZIP)**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases/download/v.0.1.0a/JINX-MuScriptor-Studio-Full.zip) | ~197 MB | Complete Windows desktop workstation with native WinAPI windowing interface, visual editors, multi-instrument presets, and embedded CLI. |
| **CLI Mini (Console)** | [**Download CLI Mini (.ZIP)**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases/download/v.0.1.0a/JINX-MuScriptor-CLI-Mini.zip) | ~160 MB | Lightweight standalone command-line tool for fast batch Audio-to-MIDI conversion and studio automation scripts. |
### Quick Start
1. Download and extract the .zip archive to any directory (avoid protected system folders like C:\Program Files).
2. Launch **JINX_MuScriptor_Studio.exe** (for the full native WinAPI workstation) or **muscriptor_cli.exe** (for command-line batch processing).
3. Load an audio track, select target instruments/presets, run AI transcription, and inspect or export your .mid / sheet music / tab results.
---
## Key Architecture & Features
* **Native WinAPI Windowing Interface:** Direct system-level Windows UI via WinAPI/P/Invoke - instant startup, responsive rendering, and minimal memory footprint without heavy web-engine wrappers.
* **PowerShell Core Orchestration:** Modular workflow management, preset routing, and high-speed batch queue processing engineered in PowerShell.
* **Multi-Instrument AI Transcription:** Separates and transcribes vocals, lead/rhythm guitars, bass, piano/keys, synths, and drums into distinct MIDI tracks.
* **Sheet Music & Guitar Fretboard Output:** Generates standard musical notation alongside 6-string guitar fretboard tablature with automatic string/fret position mapping.
* **100% Offline & Private:** All neural network weights and DSP engines execute locally on your workstation (CPU/GPU) - your audio assets never leave your machine.
---
## Minimum System Requirements
* **OS:** Windows 10 / Windows 11 (64-bit)
* **RAM:** 4 GB
* **Disk Space:** ~600 MB free space after extraction
* **GPU:** Optional (runs on CPU out of the box; CUDA-compatible NVIDIA GPU accelerates inference)
---
## Feedback & Bug Reports (Public Alpha)
This release is currently in **Public Alpha (.0.1.0a)**. If you encounter an issue, WinAPI UI anomaly, or transcription edge case, please submit a report in the [**Issues**](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues) tab with your Windows build and steps to reproduce.
---
## License & Copyright
Distributed under the **MIT License**. See [LICENSE](LICENSE) for details.  
© 2026 **JINX Console Ltd.** All rights reserved.

