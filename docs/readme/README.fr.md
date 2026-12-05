<div align="center">

# RHS — Razer Headset Studio

**Télémétrie batterie, égaliseur studio 64 bits, 7.1 Virtual Surround et DSP micro pour DankMaterialShell**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#configuration-requise)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · [Español](README.es.md) · [Português](README.pt_BR.md) · [Polski](README.pl.md) · **Français** · [日本語](README.ja.md) · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## Aperçu

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** transforme DankMaterialShell en une suite complète de contrôle Linux pour les casques **Razer BlackShark** et **Razer Kraken**, combinant suivi de batterie, son binaural 7.1 PipeWire, DSP 64 bits EasyEffects et registres USB HID directs.

## Fonctionnalités

| Domaine | Capacités |
| :--- | :--- |
| **Batterie & télémétrie** | 2.4 GHz HyperSpeed HID, USB-C, UPower / `sysfs`, alertes de charge, autonomie estimée, pilule compacte DankBar |
| **Audio & DSP Studio** | EQ matériel 10 bandes (`BlackShark V2 HS / V2 Pro 2023`), EQ paramétrique/graphique 64 bits dans EasyEffects, import AutoEQ, Bass Boost, Voice Clarity, normalisation |
| **7.1 Virtual Surround** | Convolveur PipeWire HeSuVi avec 8 profils HRIR inclus (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`) et test 8 canaux |
| **Micro & Sidetone** | Retour micro post-DSP (`pw-loopback`), réduction de bruit RNNoise, Voice Gate, Autogain et EQ micro 10 bandes |
| **Multi-casques & routage** | Priorité `Game` sur `Chat` pour les DAC doubles, sélection auto du micro de la même carte USB, ciblage `audio-target` |
| **Diagnostic multi-distro** | Détecte la distribution (`/etc/os-release`), paquets manquants, EasyEffects v7/v8/Flatpak, systèmes sans systemd et règles `udev` |
| **12 langues** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (détection automatique de la locale) |

## Casques pris en charge

| Gamme | Modèles & IDs USB | Fonctions |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT & 3.5 mm | DSP EQ matériel, batterie, mise en veille, LED du dongle, DND (modèles HID) + DSP Studio + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), variantes USB/BT Kraken et Kitty | DSP Studio 64 bits + 7.1 Spatial + priorité Game/Chat (`TE`) |

## Configuration requise

Pile audio requise : `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl` et `easyeffects` (natif v7/v8 ou Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> Inutile de deviner les paquets : ouvrez les **Paramètres RHS** ou lancez `rhs-ctl doctor`, et le plugin affichera exactement la commande adaptée à votre distribution Linux si un composant manque.

<details>
<summary>Paquets rapides par distribution</summary>

| Distribution | Commande |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Installation

### Option 1 : Via DankMaterialShell

```bash
dms plugins install blacksharkBattery
```
*(Ou recherchez **RHS** dans Paramètres DMS → Plugins → Parcourir une fois publié dans le registre.)*

### Option 2 : Via Git

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

Activer les permissions USB HID sans root (requis pour l'EQ matériel, la veille, la LED et le DND BlackShark) :

```bash
./install.sh --udev
```

Rechargez le plugin et ajoutez **RHS** à DankBar :

```bash
dms ipc call plugins reload blacksharkBattery
```

## Référence CLI (`rhs-ctl`)

`install.sh` crée `rhs-ctl` et l'alias `blackshark-ctl` dans `~/.local/bin/` :

```bash
rhs-ctl status --json          # État complet du casque, DSP, Spatial et système
rhs-ctl doctor                 # Vérifie la distro Linux, paquets manquants et udev
rhs-ctl spatial on|off|toggle  # Activer/désactiver le 7.1 Virtual Surround
rhs-ctl spatial-profile atmos  # Changer de profil HRIR
rhs-ctl probe-hid              # Inspecter les nœuds USB / HID / PipeWire Razer
rhs-ctl sync                   # Restaurer tous les profils enregistrés
```

## Licence

Sous licence [GNU General Public License v3.0 (GPL-3.0)](../../LICENSE).
