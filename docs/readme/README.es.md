<div align="center">

# RHS — Razer Headset Studio

**Telemetría de batería, EQ de estudio de 64 bits, sonido envolvente 7.1 y DSP de micrófono para DankMaterialShell**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#requisitos-del-sistema)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · **Español** · [Português](README.pt_BR.md) · [Polski](README.pl.md) · [Français](README.fr.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## Descripción

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** convierte a DankMaterialShell en una suite completa de control en Linux para auriculares **Razer BlackShark** y **Razer Kraken**, integrando batería, sonido binaural 7.1 con PipeWire, DSP de 64 bits en EasyEffects y acceso directo USB HID.

## Características

| Área | Funciones |
| :--- | :--- |
| **Batería y telemetría** | 2.4 GHz HyperSpeed HID, USB-C, UPower / `sysfs`, avisos de carga, tiempo restante estimado y pill compacto en DankBar |
| **Audio y DSP de estudio** | EQ hardware de 10 bandas (`BlackShark V2 HS / V2 Pro 2023`), EQ paramétrico/gráfico de 64 bits en EasyEffects, importación AutoEQ, Bass Boost, Voice Clarity, normalización |
| **7.1 Virtual Surround** | Convolver PipeWire HeSuVi con 8 perfiles HRIR integrados (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`) y prueba de 8 canales |
| **Micrófono y Sidetone** | Monitoreo post-DSP (`pw-loopback`), reducción de ruido RNNoise, Voice Gate, Autogain y EQ de 10 bandas para micrófono |
| **Multidispositivo y enrutado** | Prioridad de `Game` sobre `Chat` en DACs duales, emparejamiento automático de micrófono por tarjeta USB y selector `audio-target` |
| **Diagnóstico multi-distro** | Detecta el sistema (`/etc/os-release`), dependencias faltantes, EasyEffects v7/v8/Flatpak, entornos sin systemd y permisos `udev` |
| **12 idiomas** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (detección automática del idioma) |

## Auriculares compatibles

| Serie | Modelos e IDs USB | Funciones |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT y 3.5 mm | DSP EQ por hardware, batería, apagado automático, LED del dongle, DND (en modelos HID) + DSP de estudio + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), variantes USB/BT Kraken y Kitty | DSP de estudio de 64 bits + 7.1 Spatial + prioridad Game/Chat (`TE`) |

## Requisitos del sistema

Dependencias requeridas: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl` y `easyeffects` (nativo v7/v8 o Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> No necesitas adivinar nombres de paquetes: abre los **Ajustes de RHS** o ejecuta `rhs-ctl doctor` para ver el comando exacto para tu distribución Linux cuando falte algún componente.

<details>
<summary>Referencia rápida de paquetes por distribución</summary>

| Distribución | Comando |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Instalación

### Opción 1: Vía DankMaterialShell

```bash
dms plugins install blacksharkBattery
```
*(O busca **RHS** en Ajustes de DMS → Plugins → Explorar una vez publicado en el registro.)*

### Opción 2: Vía Git

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

Habilitar permisos USB HID sin root (necesario para EQ por hardware, temporizador, LED y DND en BlackShark):

```bash
./install.sh --udev
```

Recarga el plugin y añade **RHS** a DankBar:

```bash
dms ipc call plugins reload blacksharkBattery
```

## Referencia CLI (`rhs-ctl`)

`install.sh` enlaza `rhs-ctl` y el alias `blackshark-ctl` en `~/.local/bin/`:

```bash
rhs-ctl status --json          # Estado completo del auricular, DSP, Spatial y sistema
rhs-ctl doctor                 # Comprobar distribución Linux, paquetes faltantes y udev
rhs-ctl spatial on|off|toggle  # Activar/desactivar 7.1 Virtual Surround
rhs-ctl spatial-profile atmos  # Cambiar perfil HRIR
rhs-ctl probe-hid              # Inspeccionar nodos USB / HID / PipeWire de Razer
rhs-ctl sync                   # Restaurar todos los ajustes guardados
```

## Licencia

Distribuido bajo la licencia [GNU General Public License v3.0 (GPL-3.0)](../../LICENSE).
