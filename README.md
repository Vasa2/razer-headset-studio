<div align="center">

# RHS — Razer Headset Studio

**Hardware telemetry, 64-bit Studio EQ, 7.1 Virtual Surround & Mic DSP for DankMaterialShell**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#system-requirements)

**English** · [Русский](docs/readme/README.ru.md) · [Українська](docs/readme/README.uk.md) · [Deutsch](docs/readme/README.de.md) · [简体中文](docs/readme/README.zh_CN.md) · [Español](docs/readme/README.es.md) · [Português](docs/readme/README.pt_BR.md) · [Polski](docs/readme/README.pl.md) · [Français](docs/readme/README.fr.md) · [日本語](docs/readme/README.ja.md) · [한국어](docs/readme/README.ko.md) · [Türkçe](docs/readme/README.tr.md)

</div>

---

## Overview

<p align="center">
  <img src="assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** turns DankMaterialShell into a full Linux control suite for **Razer BlackShark** and **Razer Kraken** headsets — combining zero-overhead battery telemetry with PipeWire 7.1 binaural surround, EasyEffects 64-bit DSP, and direct USB HID hardware registers.

## Features

| Area | Capabilities |
| :--- | :--- |
| **Battery & Telemetry** | 2.4 GHz HyperSpeed HID, USB-C wired, UPower / `sysfs`, charging alerts, remaining time estimate, compact DankBar pill |
| **Audio & Studio DSP** | 10-band onboard hardware EQ (`BlackShark V2 HS / V2 Pro 2023`), 64-bit EasyEffects parametric/graphic EQ, AutoEQ import, Bass Boost, Voice Clarity, Air Clarity (Exciter), Sound Normalization, BS2B Crossfeed, Pre-Limiter Boost (`0..+12 dB`), and `Low-Latency (2 ms)` / `True Peak (5 ms)` limiter modes |
| **7.1 Virtual Surround** | PipeWire HeSuVi convolver with 9 bundled HRIR profiles (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `sbx33`, `cmss`, `waves`, `sonic`) + 8-channel test |
| **Microphone & Sidetone** | Post-DSP `pw-loopback` sidetone, RNNoise suppression, Voice Gate, Autogain, and 10-band mic EQ |
| **Multi-Headset & Routing** | Auto-priority for dual-endpoint DACs (`Game` over `Chat`), automatic USB card mic matching, per-target switching via `audio-target` |
| **Cross-Distro Diagnostics** | Auto-detects host OS (`/etc/os-release`), missing audio packages, Flatpak/v7/v8 EasyEffects, non-systemd setups, and missing `udev` permissions |
| **12 Languages** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (auto-detected from system locale) |

## Supported Headsets

| Family | Models & USB IDs | Features |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT & 3.5mm Analog | Hardware DSP EQ, battery, sleep timer, dongle LED, DND (on HID models) + Studio DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), USB/BT Kraken & Kitty variants | Studio 64-bit DSP + 7.1 Spatial + Game/Chat priority (`TE`) |

## System Requirements

Required audio stack tools: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl`, and `easyeffects` (native v7/v8 or Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> You do not need to guess package names manually: open **RHS Settings** or run `rhs-ctl doctor`, and the plugin shows a single copy-pasteable install command strictly for your detected Linux distribution (only if something is missing).

<details>
<summary>Quick package reference by distribution</summary>

| Distribution | Command |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Installation

### Option 1: Via DankMaterialShell

```bash
dms plugins install blacksharkBattery
```
*(Or search **RHS** in DMS Settings → Plugins → Browse once published in the registry.)*

### Option 2: Via Git

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

Enable non-root USB HID permissions (needed for BlackShark onboard DSP EQ, sleep timer, LED, and DND):

```bash
./install.sh --udev
```

To remove the plugin symlinks, systemd user units, and optionally config files:

```bash
./install.sh --uninstall
```

Reload DMS and add **RHS** to DankBar:

```bash
dms ipc call plugins reload blacksharkBattery
```

## CLI Reference (`rhs-ctl`)

`install.sh` links both `rhs-ctl` and `blackshark-ctl` into `~/.local/bin/`:

```bash
rhs-ctl status --json          # Full headset, DSP, spatial, audio_warnings & system check JSON
rhs-ctl doctor                 # Check Linux distro, missing packages & udev permissions
rhs-ctl air-clarity set 6      # Set high-frequency Exciter clarity (1-15 dB)
rhs-ctl crossfeed on|off       # Toggle BS2B stereo crossfeed (auto-bypassed in 7.1)
rhs-ctl dsp-quality hifi       # Switch limiter mode: low-latency (2 ms) or hifi (5 ms True Peak)
rhs-ctl pre-limiter-boost 6    # Set clean gain before limiter (0 to +12 dB)
rhs-ctl spatial on|off|toggle  # Toggle 7.1 Virtual Surround
rhs-ctl spatial-profile sbx33  # Switch HRIR profile (razer_thx, gsx, atmos, dtshx, sbx100, sbx33, cmss, waves, sonic)
rhs-ctl export backup.json     # Export RHS settings and EQ profiles to a JSON backup
rhs-ctl import backup.json     # Validate and restore RHS settings from backup, then sync
rhs-ctl probe-hid              # Inspect connected Razer USB / HID / PipeWire nodes
rhs-ctl sync                   # Restore all saved hardware & DSP profiles
```

## License

Licensed under the [GNU General Public License v3.0 (GPL-3.0)](LICENSE).
