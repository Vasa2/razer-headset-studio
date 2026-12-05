<div align="center">

# RHS — Razer Headset Studio

**Моніторинг заряду, 64-bit студійний EQ, 7.1 Virtual Surround та DSP мікрофона для DankMaterialShell**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#системні-вимоги)

[English](../../README.md) · [Русский](README.ru.md) · **Українська** · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · [Español](README.es.md) · [Português](README.pt_BR.md) · [Polski](README.pl.md) · [Français](README.fr.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## Огляд

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** перетворює DankMaterialShell на повноцінний центр керування гарнітурами **Razer BlackShark** та **Razer Kraken** у Linux — поєднуючи телеметрію батареї з бінауральним звуком PipeWire 7.1, 64-бітним DSP в EasyEffects та прямим керуванням USB HID.

## Можливості

| Розділ | Функції |
| :--- | :--- |
| **Заряд і телеметрія** | 2.4 GHz HyperSpeed HID, USB-C, UPower / `sysfs`, сповіщення про заряд, оцінка часу роботи, компактний віджет DankBar |
| **Звук і студійний DSP** | Апаратний 10-смуговий EQ (`BlackShark V2 HS / V2 Pro 2023`), 64-bit параметричний/графічний EQ в EasyEffects, імпорт AutoEQ, Bass Boost, Voice Clarity, нормалізація |
| **7.1 Virtual Surround** | Конвольвер PipeWire HeSuVi з 8 вбудованими профілями HRIR (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`) та 8-канальним тестом |
| **Мікрофон і Sidetone** | Post-DSP самопрослуховування (`pw-loopback`), шумозаглушення RNNoise, Voice Gate, Autogain та 10-смуговий EQ мікрофона |
| **Кілька гарнітур і роутинг** | Пріоритет `Game` над `Chat` для подвійних DAC, автопідбір мікрофона з тієї ж USB-карти, вибір пристрою через `audio-target` |
| **Крос-дистрибутивна діагностика** | Автовизначення ОС (`/etc/os-release`), перевірка пакунків, підтримка Flatpak / EasyEffects v7 та v8, систем без systemd і прав `udev` |
| **12 мов** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (автовибір за системною локаллю) |

## Підтримувані гарнітури

| Лінійка | Моделі та USB ID | Можливості |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT та 3.5 мм | Апаратний DSP EQ, заряд, таймер сну, LED донгла, DND (на HID-моделях) + Studio DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), USB/BT Kraken та Kitty | Студійний 64-bit DSP + 7.1 Spatial + пріоритет Game/Chat (`TE`) |

## Системні вимоги

Необхідні інструменти аудіостеку: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl` та `easyeffects` (нативний v7/v8 або Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> Не потрібно шукати назви пакунків вручну: відкрийте **Налаштування RHS** або запустіть `rhs-ctl doctor` — плагін сам визначить ваш дистрибутив Linux і покаже готову команду встановлення лише для відсутніх компонентів.

<details>
<summary>Короткий довідник пакунків за дистрибутивами</summary>

| Дистрибутив | Команда |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Встановлення

### Варіант 1: Через DankMaterialShell

```bash
dms plugins install blacksharkBattery
```
*(Або знайдіть **RHS** у Налаштуваннях DMS → Плагіни → Каталог після публікації в реєстрі.)*

### Варіант 2: Через Git

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

Права USB HID без root (потрібні для апаратного DSP EQ, таймера сну, LED та DND на BlackShark):

```bash
./install.sh --udev
```

Перезавантажте плагін і додайте **RHS** на панель DankBar:

```bash
dms ipc call plugins reload blacksharkBattery
```

## Довідка CLI (`rhs-ctl`)

`install.sh` створює у `~/.local/bin/` обидва посилання — `rhs-ctl` та `blackshark-ctl`:

```bash
rhs-ctl status --json          # Повний стан гарнитури, DSP, Spatial і system_check
rhs-ctl doctor                 # Перевірка дистрибутива, відсутніх пакунків та прав udev
rhs-ctl spatial on|off|toggle  # Перемикання 7.1 Virtual Surround
rhs-ctl spatial-profile atmos  # Зміна HRIR-профілю
rhs-ctl probe-hid              # Діагностика USB / HID / PipeWire вузлів Razer
rhs-ctl sync                   # Відновлення всіх збережених профілів
```

## Ліцензія

Поширюється під ліцензією [GNU General Public License v3.0 (GPL-3.0)](../../LICENSE).
