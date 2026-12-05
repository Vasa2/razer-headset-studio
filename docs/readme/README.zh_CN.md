<div align="center">

# RHS — Razer Headset Studio

**面向 DankMaterialShell 的硬件电量监测、64 位工作室均衡器、7.1 虚拟环绕声与麦克风 DSP 控制套件**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#系统要求)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · [Deutsch](README.de.md) · **简体中文** · [Español](README.es.md) · [Português](README.pt_BR.md) · [Polski](README.pl.md) · [Français](README.fr.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## 简介

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** 为 DankMaterialShell 提供完整的 Linux **Razer BlackShark** 与 **Razer Kraken** 耳机控制中心，集成零开销电量监测、PipeWire 7.1 双耳空间音效、EasyEffects 64 位 DSP 以及 USB HID 硬件寄存器直控。

## 核心功能

| 模块 | 功能特性 |
| :--- | :--- |
| **电量与遥测** | 2.4 GHz HyperSpeed HID、USB-C 有线、UPower / `sysfs`、充电提醒、续航估算、紧凑型 DankBar 状态栏组件 |
| **音频与工作室 DSP** | 10 段板载硬件均衡器（`BlackShark V2 HS / V2 Pro 2023`）、EasyEffects 64 位参量/图示均衡器、AutoEQ 导入、低音增强、人声清晰、音量标准化 |
| **7.1 虚拟环绕声** | PipeWire HeSuVi 卷积引擎，内置 8 套 HRIR 声场配置（`razer_thx`、`gsx`、`atmos`、`dtshx`、`sbx100`、`cmss`、`waves`、`sonic`）及 8 声道测试 |
| **麦克风与侧音** | 后置 DSP 实时耳返（`pw-loopback`）、RNNoise AI 降噪、语音门限（Voice Gate）、自动增益与 10 段麦克风 EQ |
| **多耳机与路由** | 双声卡自动优先 `Game` 而非 `Chat`，自动匹配同一 USB 声卡麦克风，支持 `audio-target` 手动切换 |
| **跨发行版诊断** | 自动识别系统（`/etc/os-release`）、检测缺失音频包、支持原生 v7/v8 及 Flatpak EasyEffects、无 systemd 系统与 `udev` 权限检测 |
| **12 种语言** | `en`、`ru`、`uk`、`de`、`zh_CN`、`es`、`pt_BR`、`pl`、`fr`、`ja`、`ko`、`tr`（自动匹配系统语言） |

## 支持的耳机型号

| 系列 | 型号与 USB ID | 支持功能 |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`)、V2 Pro 2023 (`0555` / `0556`)、V2 Pro PS (`1014`)、V2 Pro 2020 (`0528`)、V2 USB Sound Card (`0529`)、蓝牙与 3.5mm | 硬件 DSP EQ、电量、休眠定时、接收器 LED、蓝牙免打扰（HID 型号）+ 工作室 DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`)、Tournament Edition (`0520`)、Ultimate (`0527`)、V3 X (`0537`)、USB/蓝牙 Kraken 与 Kitty 系列 | 工作室 64 位 DSP + 7.1 空间音效 + Game/Chat 优先路由 (`TE`) |

## 系统要求

所需音频依赖：`python3`、`pipewire`（`pw-link`、`pw-dump`）、`wireplumber`（`wpctl`）、`pactl` 与 `easyeffects`（原生 v7/v8 或 Flatpak `com.github.wwmm.easyeffects`）。

> [!TIP]
> 无需手动猜测包名：打开 **RHS 设置** 或运行 `rhs-ctl doctor`，插件会自动识别你的 Linux 发行版并仅在缺少组件时给出可直接复制的安装命令。

<details>
<summary>各发行版安装命令速查</summary>

| 发行版 | 安装命令 |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## 安装方法

### 方式一：通过 DankMaterialShell 安装

```bash
dms plugins install blacksharkBattery
```
*（或收录后直接在 DMS 设置 → 插件 → 浏览中搜索 **RHS** 安装。）*

### 方式二：通过 Git 安装

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

配置普通用户 USB HID 写入权限（BlackShark 硬件 EQ、休眠、LED、DND 必需）：

```bash
./install.sh --udev
```

重载插件并将 **RHS** 添加到 DankBar：

```bash
dms ipc call plugins reload blacksharkBattery
```

## 命令行工具 (`rhs-ctl`)

`install.sh` 会在 `~/.local/bin/` 同时创建 `rhs-ctl` 与兼容别名 `blackshark-ctl`：

```bash
rhs-ctl status --json          # 输出耳机、DSP、空间音效与系统自检 JSON
rhs-ctl doctor                 # 检查当前发行版、缺失依赖与 udev 权限
rhs-ctl spatial on|off|toggle  # 开关 7.1 虚拟环绕声
rhs-ctl spatial-profile atmos  # 切换 HRIR 空间配置文件
rhs-ctl probe-hid              # 检查已连接的 Razer USB / HID / PipeWire 节点
rhs-ctl sync                   # 恢复所有已保存的硬件与 DSP 配置
```

## 开源协议

基于 [GNU General Public License v3.0 (GPL-3.0)](../../LICENSE) 协议开源。
