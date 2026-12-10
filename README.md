<div align="center">

**Language:** **English** · [Русский](README_ru.md)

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

**[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** · **[SourceForge Mirror](https://sourceforge.net/projects/jinx-muscriptor-studio/)** · **[Official Website](https://jinx-console.github.io/JINX-MuScriptor-Studio/)** · **[Netlify Mirror](https://jinx-muscriptor-studio.netlify.app/)** · **[Report an Issue](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)**

</div>

---

**JINX MuScriptor Studio** is a portable desktop workstation for Windows powered by the **MuScriptor** neural transcription engine. Built on **PowerShell** with a lightweight native **WinAPI** windowing interface (zero Chromium/Electron overhead), it converts polyphonic and monophonic audio tracks (`.mp3`, `.wav`, `.flac`, `.ogg`, `.m4a`) into editable multi-track MIDI arrangements, standard sheet music, and interactive 6-string guitar fretboard tabs.

> [!NOTE]
> **100% Offline & Private:** All neural network weights and the **FluidSynth** engine run locally on your workstation (CPU or NVIDIA CUDA) — zero subscriptions and zero cloud uploads.

---

## Download & Setup (Portable)

Current release: **`v0.1.0-alpha`** — no installer required. Download the archive from **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** (or **[SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/)**), extract it, and run.

```text
JINX-MuScriptor-Studio/
├── MuScriptor.bat       # Main launcher (WinAPI Desktop Studio)
├── TOOLS/               # Lightweight CLI utility (also runs standalone with Python)
├── CORE/                # PowerShell engine, WinAPI, FluidSynth & sync aligner
├── PAGES/               # Studio workflow pages
├── widgets/             # Piano Roll, Track List, Sheet Music & Guitar Fretboard
└── config/              # UI themes, localization & model configurations
```

> [!TIP]
> **CLI Included in a Separate Folder:** A lightweight command-line utility is bundled inside the `TOOLS/` directory. It has a tiny footprint and can also be copied and run standalone on any machine with **Python** installed.

### Quick Start

1. **Download** the release archive from **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** and extract it to any folder *(avoid protected system directories like `C:\Program Files`)*.
2. **Launch** the graphical studio by double-clicking <kbd>MuScriptor.bat</kbd>, or run the CLI from terminal:

```powershell
# Launch the graphical workstation
.\MuScriptor.bat

# Batch audio-to-MIDI transcription via Python CLI
jinx-cli.exe "C:\Music\Album" -m medium -o ".\midi_out"
```

3. **Choose** a neural model (`small`, `medium`, or `large`) and target instruments, then export to `.mid`, `WAV`, `MP3`, or `OGG`.

---

## Key Architecture & Features

| Component | Highlights |
| :--- | :--- |
| **Native WinAPI UI** | Direct Windows system calls (`P/Invoke` + `GDI+`) — instant startup, responsive rendering, and minimal RAM usage. |
| **PowerShell Core** | Modular orchestration, preset routing, automatic timing alignment, and high-speed batch queue processing. |
| **Multi-Instrument AI** | Separates and transcribes vocals, lead/rhythm guitars, bass, piano/keys, synths, and drums (up to **35** tracks). |
| **Interactive Editors** | Multi-track **Piano Roll**, standard **sheet music**, and **6-string guitar fretboard** with automatic string/fret mapping. |
| **Built-in Synth & A/B** | Embedded **FluidSynth** synthesizer and **Split Ears** mode for instant A/B comparison against the original audio. |

---

## Minimum System Requirements

```yaml
OS:        Windows 10 / Windows 11 (64-bit)
RAM:       4 GB (when using the compact small model)
Storage:   ~600 MB free disk space after extraction
GPU:       Optional (runs on CPU out of the box; NVIDIA CUDA accelerates inference)
```

---

## Feedback & License

* **Public Alpha (`v0.1.0-alpha`):** If you encounter an issue or UI anomaly, please open a ticket in **[GitHub Issues](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)**.
* **Links:** [GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) · [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) · [Official Website](https://jinx-console.github.io/JINX-MuScriptor-Studio/) · [Netlify](https://jinx-muscriptor-studio.netlify.app/)
* **License:** Distributed under the **[MIT License](LICENSE)** · © 2026 **JINX Console Ltd.**

