<div align="center">

**Язык:** [English](README.md) • **Русский**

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

**[Скачать на GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** • **[Зеркало SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/)** • **[Официальный сайт](https://jinx-muscriptor-studio.netlify.app/)**

</div>

---

**JINX MuScriptor Studio** — это портативная рабочая станция для Windows на базе нейросети **MuScriptor**. Программа построена на **PowerShell** с нативным оконным интерфейсом поверх системного **WinAPI** (без тяжеловесных Electron/Chromium-прослоек) и переводит полифонические и монофонические аудиотреки (.mp3, .wav, .flac, .ogg, .m4a) в многодорожечный MIDI, классический нотный стан и 6-струнные гитарные табулатуры.

> [!NOTE]
> **Полностью автономная работа:** все нейросетевые модели и встроенный синтезатор **FluidSynth** выполняются локально на вашем ПК (CPU или NVIDIA CUDA) без подписок и отправки аудио в облако.

---

## Скачать и установить (Portable)

Актуальный выпуск: **0.1.0-alpha** — установка не требуется, достаточно распаковать архив.

* **Основная загрузка:** **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)**
* **Резервное зеркало:** **[SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/)**

``text
JINX-MuScriptor-Studio/
├── JINX MuScriptor Studio.exe   # Графическая рабочая станция (WinAPI GUI)
├── cli/                         # Лёгкая консольная утилита (можно запускать отдельно при наличии Python)
├── CORE/                        # Ядро PowerShell, WinAPI, FluidSynth и синхронизация
└── config/                      # Темы оформления, локализация и настройки моделей
``

> [!TIP]
> **(u.K)онсольный режим (CLI) уже в комплекте:** лёгкая утилита командной строки расположена в отдельной папке внутри дистрибутива. (u.E)ё также можно скопировать и запускать автономно на любой системе, где установлен **Python**.

### Быстрый старт

1. **(u.S)качайте** архив со страницы **[GitHub Releases](\https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** и распакуйте его в любую удобную папку *(избегайте системных каталогов вроде C:\Program Files)*.
2. **(u.Z)апустите** графическую станцию или воспользуйтесь консольной утилитой для пакетной обработки:

``powershell
# Запуск графической студии
.\JINX MuScriptor Studio.exe

# Пакетная транскрибация через CLI
.\cli\jinx-cli.exe transcribe "track.mp3" -o "track.mid"
``

3. **Выберите** модель нейросети (small, medium или large) и нужные инструменты, затем экспортируйте результат в .mid, WAV, MP3 или OGG.

---

## Архитектура и ключевые возможности

| Компонент | Описание |
| :--- | :--- |
| **Нативный WinAPI UI** | Прямые системные вызовы Windows (P/Invoke + GDI+) — мгновенный запуск, плавная отрисовка и минимальный расход ОЗУ. |
| **Ядро на PowerShell** | Модульная оркестрация, пресеты, автосинхронизация тайминга и очередь пакетной обработки без лишних зависимостей. |
| **Мультинструментальный AI** | Разделение и транскрибация вокала, соло/ритм-гитары, баса, клавишных, синтезаторов и ударных (до **35** дорожек). |
| **Интерактивные редакторы** | Многодорожечный **Piano Roll**, классический **нотный стан** и **6-струнный гриф гитары** с автоподбором позиций и ладов. |
| **Встроенный синтез и A/B** | Синтезатор **FluidSynth** и режим **Split Ears** («по ушам») для мгновенного сравнения MIDI с оригиналом. |

---

## Минимальные системные требования

``yaml
OS:        Windows 10 / Windows 11 (64-bit)
RAM:       от 4 ГБ (при использовании компактной модели small)
Storage:   ~600 МБ свободного места после распаковки
GPU:       Опционально (работает на CPU; NVIDIA CUDA ускоряет распознавание)
``

---

## Обратная связь и лицензия

* **Public Alpha (0.1.0-alpha):** если вы нашли ошибку или хотите предложить улучшение, создайте обращение во вкладке **[Issues](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)**.
* **Лицензия:** распространяется по лицензии **[MIT License](LICENSE)** • © 2026 **JINX Console Ltd.**
