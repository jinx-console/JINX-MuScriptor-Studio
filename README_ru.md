<div align="center">

**Язык:** [English](README.md) · **Русский**

<br>

<img src="assets/social_preview.png" alt="JINX MuScriptor Studio" width="100%">

# JINX MuScriptor Studio

**Автономная Windows-станция для AI-транскрипции аудио в многодорожечный MIDI, ноты и гитарные табулатуры**  
*Разработано **JINX Console Ltd.***

[![Release](https://img.shields.io/badge/release-v0.1.0--alpha-blue?style=flat-square)](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-0078D6?style=flat-square)](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)
[![Offline](https://img.shields.io/badge/mode-100%25%20Offline-2ea44f?style=flat-square)](#архитектура-и-ключевые-возможности)
[![License](https://img.shields.io/badge/license-MIT-lightgrey?style=flat-square)](LICENSE)

[Скачать на GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) · [Зеркало на SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) · [Официальный сайт](https://jinx-muscriptor-studio.netlify.app/)

</div>

---

**JINX MuScriptor Studio** — это портативная настольная рабочая станция и консольная утилита пакетной обработки на базе нейросети **MuScriptor**. Программа построена на **PowerShell** с лёгким нативным оконным интерфейсом поверх системного **WinAPI** (без тяжеловесных Electron/Chromium-прослоек) и переводит полифонические и монофонические аудиотреки (.mp3, .wav, .flac, .ogg, .m4a) в редактируемый многодорожечный MIDI, классический нотный стан и 6-струнные гитарные табулатуры — **100% оффлайн**, без подписок и отправки файлов в облако.

---

## Скачать (Portable — установка не требуется)

Актуальная сборка доступна на странице **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** (актуальная версия: **0.1.0-alpha**):

| Редакция | Загрузка | Размер | Описание |
| :--- | :---: | :---: | :--- |
| **Studio Full** *(WinAPI GUI + CLI)* | [**GitHub Releases**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) · [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) | ~135 МБ | Полная рабочая станция с нативным интерфейсом WinAPI, пиано-роллом, нотным станом, грифом гитары и встроенным CLI *(рекомендуемая)*. |
| **CLI Mini** *(Консоль)* | [**GitHub Releases**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases) · [SourceForge](https://sourceforge.net/projects/jinx-muscriptor-studio/) | ~160 МБ | Облегчённая консольная сборка для быстрой пакетной конвертации целых папок с аудио в MIDI и автоматизации. |

### Быстрый старт

1. Скачайте нужный архив со страницы **[GitHub Releases](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases)** и распакуйте его в любую удобную папку *(избегайте системных каталогов вроде C:\Program Files)*.
2. Запустите **JINX MuScriptor Studio.exe** для работы в графической студии или **jinx-cli.exe** для пакетной обработки из команд строки.
3. Загрузите аудиотрек, выберите модель нейросети (small, medium или large) и целевые инструменты, запустите транскрибацию и экспортируйте результат в .mid, WAV, MP3 или OGG.

---

## Архитектура и ключевые возможности

* **Нативный оконный интерфейс через WinAPI:** прямое использование системных вызовов Windows (P/Invoke и GDI+) обеспечивает мгновенный запуск, плавную отрисовку и минимальное потребление оперативной памяти.
* **Ядро на PowerShell:** модульная архитектура, управление пресетами, автосинхронизация тайминга и очередь пакетной обработки реализованы без лишних зависимостей.
* **Мультинструментальный AI-разбор:** разделение и транскрипция вокала, соло- и ритм-гитары, баса, клавишных, синтезаторов и ударных в отдельные дорожки (до 35 инструментов).
* **Интерактивные редакторы и синтез:** многодорожечный Piano Roll, классический нотный стан, 6-струнный гитарный гриф с подбором ладов, встроенный синтезатор **FluidSynth** и режим сравнения с оригиналом **Split Ears** («по ушам»).
* **100% оффлайн и конфиденциальность:** все веса моделей и DSP-алгоритмы выполняются локально на вашем ПК (CPU или NVIDIA CUDA) — ваши аудиофайлы никогда не покидают компьютер.

---

## Минимальные системные требования

* **ОС:** Windows 10 / Windows 11 (64-bit)
* **ОЗУ:** от 4 ГБ RAM *(при использовании компактных моделей)*
* **Место на диске:** ~600 МБ свободного пространства после распаковки
* **Видеокарта (GPU):** опционально *(работает на CPU «из коробки»; видеокарта NVIDIA с поддержкой CUDA ускоряет обработку)*

---

## Обратная связь и баг-репорты (Public Alpha)

Проект находится в стадии публичного альфа-тестирования (**0.1.0-alpha**). Если вы столкнулись с ошибкой, особенностью работы WinAPI-интерфейса на вашей сборке Windows или сложным случаем распознавания партий — создайте обращение во вкладке **[Issues](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues)** с описанием шагов воспроизведения.

---

## Лицензия и авторские права

Распространяется под лицензией **MIT License** — подробности в файле [LICENSE](LICENSE).  
© 2026 **JINX Console Ltd.** All rights reserved.
