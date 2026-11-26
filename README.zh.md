> **Language:** [Русский](README.md) | [English](README.en.md) | **中文**

<div align="center">
  <img src="assets/social_preview.png" alt="JINX MuScriptor Studio" width="100%">
</div>
# JINX MuScriptor Studio
**适用于 Windows 的离线多乐器音频转 MIDI、五线谱与吉他六线谱专业工作站。**  
*由 **JINX Console Ltd.** 研发*
JINX MuScriptor Studio 是一款基于 **MuScriptor** 神经网络转录引擎的独立桌面工作站及命令行批处理工具。该软件基于 **PowerShell** 与轻量级原生 **WinAPI** 窗口界面构建（无臃肿的 Chromium/Electron 内核），可将多声部和单声部音频文件（.mp3、.wav、.flac、.ogg、.m4a）转换为可编辑的多轨 MIDI 编曲、标准五线谱及吉他六线谱--全程 100% 离线运行，保障音频资产隐私安全。
---
## 下载（绿色便携版 - 无需安装）
请选择适合您工作流的版本（最新发布版本：**`v.0.1.0a`**）：
| 版本 | 压缩包 | 大小 | 说明 |
| :--- | :--- | :--- | :--- |
| **Studio Full (原生 WinAPI 界面 + CLI)** | [**下载 Studio Full (.ZIP)**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases/download/v.0.1.0a/JINX-MuScriptor-Studio-Full.zip) | ~197 MB | 完整的 Windows 桌面工作站，配备原生 WinAPI 窗口界面、可视化编辑工具、多乐器预设及内置命令行工具。 |
| **CLI Mini (纯命令行版)** | [**下载 CLI Mini (.ZIP)**](https://github.com/jinx-console/JINX-MuScriptor-Studio/releases/download/v.0.1.0a/JINX-MuScriptor-CLI-Mini.zip) | ~160 MB | 轻量级独立命令行工具，适用于快速批量音频转 MIDI 及自动化脚本处理。 |
### 快速开始
1. 下载 .zip 压缩包并解压到任意目录（请避开 C:\Program Files 等受系统权限保护的文件夹）。
2. 运行 **JINX_MuScriptor_Studio.exe**（启动完整原生 WinAPI 工作站）或 **muscriptor_cli.exe**（进行命令行批量处理）。
3. 加载音频文件，选择目标乐器或预设，运行 AI 音乐转录，随后即可查看、编辑或导出 .mid、五线谱及吉他谱结果。
---
## 核心架构与功能
* **原生 WinAPI 窗口界面：** 直接调用 Windows 系统级 WinAPI 构建交互界面，启动迅速、响应灵敏，内存占用极低。
* **PowerShell 核心调度：** 模块化工作流控制、预设路由与高速批量队列处理引擎均基于 PowerShell 打造。
* **多乐器 AI 智能转录：** 自动分离并转录人声、主音/节奏吉他、贝斯、钢琴/键盘、合成器及鼓组为独立的 MIDI 轨道。
* **五线谱与吉他指板输出：** 生成标准五线谱与六弦吉他六线谱，自动计算合理的品位与弦位指法。
* **100% 离线与数据安全：** 所有神经网络权重与数字信号处理（DSP）引擎均在本地工作站（CPU/GPU）运行，音频文件绝不会上传至云端。
---
## 最低系统要求
* **操作系统：** Windows 10 / Windows 11（64位）
* **内存：** 4 GB
* **硬盘空间：** 解压后需约 600 MB 可用空间
* **显卡 (GPU)：** 可选（开箱即用支持纯 CPU 运行；配备支持 CUDA 的 NVIDIA 显卡可大幅加速推理）
---
## 反馈与错误报告（Public Alpha）
本项目目前处于 **Public Alpha (.0.1.0a)** 阶段。如果您在使用过程中遇到程序异常、WinAPI 界面兼容问题或特定音频转录问题，欢迎前往 [**Issues**](https://github.com/jinx-console/JINX-MuScriptor-Studio/issues) 页面提交反馈，并附上您的 Windows 版本及复现步骤。
---
## 开源许可证与版权
本项目基于 **MIT License** 开源发布，详情请参阅 [LICENSE](LICENSE) 文件。  
© 2026 **JINX Console Ltd.** 保留所有权利。

