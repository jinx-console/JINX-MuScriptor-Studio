> 🌐 **Язык / Language / 语言:** [🇷🇺 Русский](README.md) | **🇬🇧 English** | [🇨🇳 中文](README.zh.md)
# JINX MuScriptor Studio
**Offline Multi-Instrument Audio-to-MIDI, Sheet Music & Guitar Tablature Studio for Windows.**
JINX MuScriptor Studio is a standalone desktop workstation and batch CLI tool powered by the **MuScriptor** neural transcription engine. It converts polyphonic and monophonic audio tracks (.mp3, .wav, .flac, .ogg, .m4a) into editable MIDI arrangements, sheet music, and interactive guitar fretboard tabs - completely offline with zero cloud dependencies.
---
## 📦 Download (Portable - No Installation Required)
Choose the edition that fits your workflow (latest release: **`v.0.1.0a`**):
| Edition | Archive | Size | Description |
| :--- | :--- | :--- | :--- |
| **Studio Full (GUI + CLI)** | [**⬇ Download Studio Full (.ZIP)**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases/download/v.0.1.0a/JINX-MuScriptor-Studio-Full.zip) | ~197 MB | Complete Windows desktop app with native Piano Roll, Sheet Music viewer, Guitar Fretboard, stem-aware transcription, and embedded CLI. |
| **CLI Mini (Console)** | [**⚡ Download CLI Mini (.ZIP)**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases/download/v.0.1.0a/JINX-MuScriptor-CLI-Mini.zip) | ~160 MB | Lightweight standalone command-line tool for fast batch Audio-to-MIDI conversion and automation scripts. |
### Quick Start
1. Download and extract the .zip archive to any folder (avoid protected system folders like C:\Program Files).
2. Run **JINX_MuScriptor_Studio.exe** (for the full visual workstation) or **muscriptor_cli.exe** (for command-line batch processing).
3. Load an audio file, select target instruments/presets, run AI transcription, and inspect or export your .mid / sheet music / tab results.
---
## ✨ Key Features
* **Multi-Instrument AI Transcription:** Separates and transcribes vocals, lead/rhythm guitars, bass, piano/keys, synths, and drums into distinct MIDI tracks.
* **Native Interactive Piano Roll:** Edit note pitch, timing, duration, velocity, and track routing with real-time playback preview.
* **Sheet Music & Guitar Fretboard View:** Synchronized standard musical notation alongside an interactive 6-string guitar fretboard with automatic string/fret position mapping.
* **100% Offline & Portable:** All neural network weights and DSP engines run locally on your machine (CPU/GPU) - your audio never leaves your PC.
* **Batch CLI Automation:** Process entire folders of audio files into clean MIDI stems via terminal or scripts.
---
## 💻 System Requirements
* **OS:** Windows 10 / Windows 11 (64-bit)
* **RAM:** 8 GB minimum (16 GB recommended for long multi-stem tracks)
* **Disk Space:** ~600 MB free space after extraction
* **GPU:** Optional (runs on CPU out of the box; CUDA-compatible NVIDIA GPU accelerates inference)
---
## 💬 Feedback & Bug Reports (Public Alpha)
This project is currently in **Public Alpha (.0.1.0a)**. If you encounter a bug, UI issue, or transcription edge case, please open an issue in the [**Issues**](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues) tab with your Windows version and steps to reproduce.
---
## 📄 License
Distributed under the **MIT License**. See [LICENSE](LICENSE) for more information.
