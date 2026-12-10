<div align="center">

**Язык:** [English](README.md) · **Русский**

<br>

<img src="assets/social_preview.png" alt="JINX MuScriptor Studio" width="100%">

# JINX MuScriptor Studio

**Автономная Windows-станция для AI-транскрипции аудио в MIDI, ноты и гитарные табулатуры**  
*Разработано **JINX Console Ltd.***

<p>
  <a href="https://github.com/jinx-console/JINX-MuScriptor-Studio/releases"><img src="https://img.shields.io/badge/Release-v0.1.0--alpha-7c3aed?style=for-the-badge&logo=github" alt="Release"></a>
  <a href="https://github.com/jinx-console/JINX-MuScriptor-Studio/releases"><img src="https://img.shields.io/badge/Windows-10%20%7C%2011%20(x64)-0078D6?style=for-the-badge&logo=windows" alt="Windows"></a>
  <a href="#архитектура-и-ключевые-возможности"><img src="https://img.shields.io/badge/AI%20Engine-100%25%20Offline-16a34a?style=for-the-badge" alt="Offline"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-475569?style=for-the-badge" alt="License"></a>
</p>

**[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** · **[SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/)** · **[GitHub Pages](https://jinx-console.github.io/JINX-MuScriptor-Studio/)** · **[Netlify](https://jinx-muscriptor-studio.netlify.app/)** · **[Issues](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)**

</div>

---

**JINX MuScriptor Studio** — это портативная рабочая станция для Windows на базе нейросети **MuScriptor**. Программа построена на **PowerShell** с нативным оконным интерфейсом поверх системного **WinAPI** (без тяжеловесных Electron/Chromium-прослоек) и переводит полифонические и монофонические аудиотреки (`.mp3`, `.wav`, `.flac`, `.ogg`, `.m4a`) в многодорожечный MIDI, классический нотный стан и 6-струнные гитарные табулатуры.

> [!NOTE]
> **Полностью автономная работа:** все нейросетевые модели и встроенный синтезатор **FluidSynth** выполняются локально на вашем ПК (CPU или NVIDIA CUDA) без подписок и отправки аудио в облако.

---

## Скачать и запустить (Portable)

Актуальный выпуск: **`v0.1.0-alpha`** — установка не требуется. Скачайте архив со страницы **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** (или с **[SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/)**), распакуйте и запустите.

```text
JINX-MuScriptor-Studio/
├── MuScriptor.bat       # Главный запуск графической студии (WinAPI GUI)
├── TOOLS/               # Лёгкая консольная утилита (работает и отдельно с Python)
├── CORE/                # Ядро PowerShell, WinAPI, FluidSynth и синхронизация
├── PAGES/               # Экраны рабочего процесса студии
├── widgets/             # Piano Roll, список дорожек, нотный стан и гриф гитары
└── config/              # Темы оформления, локализация и настройки моделей
```

> [!TIP]
> **Консольный режим (CLI) в отдельной папке:** лёгкая утилита командной строки расположена внутри папки `TOOLS/`. Она занимает минимум места, и её можно скопировать и запускать отдельно на любой системе, где установлен **Python**.

### Быстрый старт

1. **Скачайте** архив со страницы **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** и распакуйте его в любую удобную папку *(избегайте системных каталогов вроде `C:\Program Files`)*.
2. **Запустите** графическую станцию двойным кликом по <kbd>MuScriptor.bat</kbd> или используйте CLI в терминале:

```powershell
# Запуск графической студии
.\MuScriptor.bat

# Пакетная транскрибация через Python CLI
jinx-cli.exe "C:\Music\Album" -m medium -o ".\midi_out"
```

3. **Выберите** модель нейросети (`small`, `medium` или `large`) и нужные инструменты, затем экспортируйте результат в `.mid`, `WAV`, `MP3` или `OGG`.

---

## Архитектура и ключевые возможности

| Компонент | Описание |
| :--- | :--- |
| **Нативный WinAPI UI** | Прямые системные вызовы Windows (`P/Invoke` + `GDI+`) — мгновенный запуск, плавная отрисовка и минимальный расход ОЗУ. |
| **Ядро на PowerShell** | Модульная оркестрация, пресеты, автосинхронизация тайминга и очередь пакетной обработки без лишних зависимостей. |
| **Мультинструментальный AI** | Разделение и транскрибация вокала, соло/ритм-гитары, баса, клавишных, синтезаторов и ударных (до **35** дорожек). |
| **Интерактивные редакторы** | Многодорожечный **Piano Roll**, классический **нотный стан** и **6-струнный гриф гитары** с автоподбором позиций и ладов. |
| **Встроенный синтез и A/B** | Синтезатор **FluidSynth** и режим **Split Ears** («по ушам») для мгновенного сравнения MIDI с оригиналом. |

---

## Минимальные системные требования

```yaml
OS:        Windows 10 / Windows 11 (64-bit)
RAM:       от 4 ГБ (при использовании компактной модели small)
Storage:   ~600 МБ свободного места после распаковки
GPU:       Опционально (работает на CPU; NVIDIA CUDA ускоряет распознавание)
```

---

## Обратная связь и лицензия

* **Public Alpha (`v0.1.0-alpha`):** если вы нашли ошибку или хотите предложить улучшение, создайте обращение во вкладке **[GitHub Issues](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)**.
* **Ссылки:** [GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) · [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) · [Официальный сайт](https://jinx-console.github.io/JINX-MuScriptor-Studio/) · [Netlify](https://jinx-muscriptor-studio.netlify.app/)
* **Лицензия:** распространяется по лицензии **[MIT License](LICENSE)** · © 2026 **JINX Console Ltd.**

