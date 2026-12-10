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

**[Скачать релиз на GitHub](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** • **[еркало SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/)** • **[фициальный сайт](https://jinx-muscriptor-studio.netlify.app/)**

</div>

---

**JINX MuScriptor Studio** — это портативная рабочая станция и консольная утилита пакетной обработки на базе нейросети **MuScriptor**. Программа построена на **PowerShell** с нативным оконным интерфейсом поверх системного **WinAPI** (без тяжеловесных Electron/Chromium-прослоек) и переводит полифонические и монофонические аудиотреки (.mp3, .wav, .flac, .ogg, .m4a) в многодорожечный MIDI, классический нотный стан и 6-струнные гитарные табулатуры.

> [!NOTE]
> **Полностью автономная работа:** все нейросетевые модели и синтезатор **FluidSynth** выполняются локально на вашем  (CPU или NVIDIA CUDA) без подписок и отправки аудио в облако.

---

## Скачать (Portable)

Актуальный выпуск: **0.1.0-alpha** — установка не требуется, достаточно распаковать архив.

| Редакция | Загрузка | Размер | Назначение |
| :--- | :--- | :---: | :--- |
| **Studio Full** *(GUI + CLI)* | [**GitHub Releases**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) / [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) | ~135  | **Рекомендуемая.** Полная станция с нативным интерфейсом WinAPI, пиано-роллом, нотным станом, грифом гитары и CLI. |
| **CLI Mini** *(Консоль)* | [**GitHub Releases**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) / [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) | ~160  | Облегчённая консольная версия для быстрой пакетной обработки папок с аудио и автоматизации. |

### Быстрый старт

1. **Скачайте** архив со страницы **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** и распакуйте в любую папку.
2. **Запустите** <kbd>JINX MuScriptor Studio.exe</kbd> *(графическая студия)* или <kbd>jinx-cli.exe</kbd> *(командная строка)*.
3. **Выберите** аудиотрек, модель (small, medium или large) и инструменты, затем экспортируйте результат в .mid, WAV, MP3 или OGG.

> [!TIP]
> Не распаковывайте портативную сборку в защищённые системные каталоги вроде C:\Program Files, чтобы программе не требовались права администратора для сохранения настроек и кэша моделей.

---

## Архитектура и ключевые возможности

| омпонент | писание |
| :--- | :--- |
| **Нативный WinAPI UI** | Прямые системные вызовы Windows (P/Invoke + GDI+) — мгновенный запуск, плавная отрисовка и минимальный расход У. |
| **Ядро на PowerShell** | Модульная оркестрация, пресеты, автосинхронизация тайминга и очередь пакетной обработки без лишних зависимостей. |
| **Мультинструментальный AI** | Разделение и транскрибация вокала, соло/ритм-гитары, баса, клавишных, синтезаторов и ударных (до **35** дорожек). |
| **Интерактивные редакторы** | Многодорожечный **Piano Roll**, классический **нотный стан** и **6-струнный гриф гитары** с автоподбором позиций и ладов. |
| **Встроенный синтез и A/B** | Синтезатор **FluidSynth** и режим **Split Ears** («по ушам») для мгновенного сравнения MIDI с оригиналом. |

---

## Минимальные системные требования

* **ОС:** Windows 10 / Windows 11 *(64-bit)*
* **ОУ:** от 4  RAM *(при использовании компактной модели small)*
* **Место на диске:** ~600  свободного пространства после распаковки
* **Видеокарта (GPU):** опционально *(работает на CPU «из коробки»; видеокарта NVIDIA с CUDA ускоряет распознавание)*

---

## Обратная связь и лицензия

* **Public Alpha (0.1.0-alpha):** если вы нашли ошибку или хотите предложить улучшение, создайте обращение во вкладке **[Issues](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)**.
* **Лицензия:** распространяется по лицензии **[MIT License](LICENSE)** • © 2026 **JINX Console Ltd.**
