<div align="center">

# RHS — Razer Headset Studio

**Akku-Telemetrie, 64-Bit-Studio-EQ, 7.1 Virtual Surround & Mikrofon-DSP für DankMaterialShell**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#systemanforderungen)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · **Deutsch** · [简体中文](README.zh_CN.md) · [Español](README.es.md) · [Português](README.pt_BR.md) · [Polski](README.pl.md) · [Français](README.fr.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## Überblick

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** macht DankMaterialShell zu einer vollständigen Linux-Steuerzentrale für **Razer BlackShark**- und **Razer Kraken**-Headsets — mit Akku-Telemetrie, PipeWire 7.1 Binaural-Surround, EasyEffects 64-Bit-DSP und direktem USB-HID-Zugriff.

## Funktionen

| Bereich | Funktionen |
| :--- | :--- |
| **Akku & Telemetrie** | 2,4-GHz-HyperSpeed-HID, USB-C, UPower / `sysfs`, Ladebenachrichtigungen, Restlaufzeitschätzung, kompaktes DankBar-Widget |
| **Audio & Studio-DSP** | 10-Band-Hardware-EQ (`BlackShark V2 HS / V2 Pro 2023`), 64-Bit-EasyEffects-EQ, AutoEQ-Import, Bass Boost, Voice Clarity, Lautstärkenormalisierung |
| **7.1 Virtual Surround** | PipeWire-HeSuVi-Faltung mit 8 integrierten HRIR-Profilen (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`) & 8-Kanal-Test |
| **Mikrofon & Sidetone** | Post-DSP-Sidetone (`pw-loopback`), RNNoise-Rauschunterdrückung, Voice Gate, Autogain und 10-Band-Mikrofon-EQ |
| **Multi-Headset & Routing** | `Game`-Priorität vor `Chat` bei Dual-DACs, automatische USB-Karten-Mikrofonzuordnung, Gerätewahl über `audio-target` |
| **Distributions-Check** | Erkennt Host-OS (`/etc/os-release`), fehlende Audiopakete, Flatpak-/v7-/v8-EasyEffects, Non-systemd-Umgebungen und `udev`-Rechte |
| **12 Sprachen** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (automatisch nach System-Locale) |

## Unterstützte Headsets

| Serie | Modelle & USB-IDs | Funktionen |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT & 3,5 mm | Hardware-DSP-EQ, Akku, Sleep-Timer, Dongle-LED, DND (auf HID-Modellen) + Studio-DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), USB/BT Kraken & Kitty | Studio 64-Bit-DSP + 7.1 Spatial + Game/Chat-Priorität (`TE`) |

## Systemanforderungen

Benötigte Audio-Pakete: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl` und `easyeffects` (nativ v7/v8 oder Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> Sie müssen Paketnamen nicht manuell raten: Öffnen Sie die **RHS-Einstellungen** oder führen Sie `rhs-ctl doctor` aus — das Plugin erkennt Ihre Linux-Distribution und zeigt genau den passenden Installationsbefehl an.

<details>
<summary>Paketübersicht nach Distribution</summary>

| Distribution | Befehl |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Installation

### Option 1: Über DankMaterialShell

```bash
dms plugins install blacksharkBattery
```
*(Oder suchen Sie nach **RHS** in DMS Einstellungen → Plugins → Durchsuchen, sobald es im Registry veröffentlicht ist.)*

### Option 2: Über Git

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

USB-HID-Zugriff ohne Root aktivieren (für BlackShark-Hardware-EQ, Sleep-Timer, LED und DND):

```bash
./install.sh --udev
```

Plugin neu laden und **RHS** zur DankBar hinzufügen:

```bash
dms ipc call plugins reload blacksharkBattery
```

## CLI-Referenz (`rhs-ctl`)

`install.sh` verknüpft sowohl `rhs-ctl` als auch `blackshark-ctl` in `~/.local/bin/`:

```bash
rhs-ctl status --json          # Vollständiger Headset-, DSP-, Spatial- & System-Status
rhs-ctl doctor                 # Linux-Distribution, fehlende Pakete & udev-Rechte prüfen
rhs-ctl spatial on|off|toggle  # 7.1 Virtual Surround umschalten
rhs-ctl spatial-profile atmos  # HRIR-Profil wechseln
rhs-ctl probe-hid              # Verbundene Razer USB-/HID-/PipeWire-Geräte prüfen
rhs-ctl sync                   # Alle gespeicherten Profile wiederherstellen
```

## Lizenz

Lizenziert unter der [GNU General Public License v3.0 (GPL-3.0)](../../LICENSE).
