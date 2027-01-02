<div align="center">

# RHS — Razer Headset Studio

**Мониторинг заряда, 64-bit студийный EQ, 7.1 Virtual Surround и DSP микрофона для DankMaterialShell**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#системные-требования)

[English](../../README.md) · **Русский** · [Українська](README.uk.md) · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · [Español](README.es.md) · [Português](README.pt_BR.md) · [Polski](README.pl.md) · [Français](README.fr.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## Обзор

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** превращает DankMaterialShell в полноценный центр управления гарнитурами **Razer BlackShark** и **Razer Kraken** под Linux — объединяя мониторинг заряда с бинауральным звуком PipeWire 7.1, 64-битным DSP в EasyEffects и прямым управлением USB HID.

## Возможности

| Раздел | Функции |
| :--- | :--- |
| **Заряд и телеметрия** | 2.4 GHz HyperSpeed HID, USB-C, UPower / `sysfs`, уведомления о заряде, расчёт остатка времени, компактный виджет DankBar |
| **Звук и студийный DSP** | Аппаратный 10-полосный EQ (`BlackShark V2 HS / V2 Pro 2023`), 64-bit параметрический/графический EQ в EasyEffects, импорт AutoEQ, Bass Boost, Voice Clarity, Air Clarity (Exciter), нормализация, BS2B Crossfeed, Pre-Limiter Boost (`0..+12 dB`) и режимы лимитера `Low-Latency (2 ms)` / `True Peak (5 ms)` |
| **7.1 Virtual Surround** | Конвольвер PipeWire HeSuVi с 9 встроенными профилями HRIR (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `sbx33`, `cmss`, `waves`, `sonic`) и тестом 8 каналов |
| **Микрофон и Sidetone** | Post-DSP самопрослушивание (`pw-loopback`), шумоподавление RNNoise, голосовой порог (Voice Gate), Autogain и 10-полосный EQ микрофона |
| **Несколько гарнитур и роутинг** | Приоритет `Game` над `Chat` для двойных DAC, автоподбор микрофона с той же USB-карты, переключение устройства через `audio-target` |
| **Кросс-дистрибутивная проверка** | Автоопределение ОС (`/etc/os-release`), проверка пакетов, поддержка Flatpak / EasyEffects v7 и v8, систем без systemd и прав `udev` |
| **12 языков** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (автовыбор по системной локали) |

## Поддерживаемые гарнитуры

| Линейка | Модели и USB ID | Возможности |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT и 3.5 мм | Аппаратный DSP EQ, заряд, таймер сна, LED донгла, DND (на HID-моделях) + Studio DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), USB/BT Kraken и Kitty | Студийный 64-bit DSP + 7.1 Spatial + приоритет Game/Chat (`TE`) |

## Системные требования

Необходимые компоненты аудиостека: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl` и `easyeffects` (нативный v7/v8 или Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> Не нужно вручную искать названия пакетов: откройте **Настройки RHS** или выполните `rhs-ctl doctor` — плагин сам определит ваш дистрибутив Linux и покажет готовую команду установки только для недостающих компонентов.

<details>
<summary>Шпаргалка пакетов по дистрибутивам</summary>

| Дистрибутив | Команда |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Установка

### Вариант 1: Через DankMaterialShell

```bash
dms plugins install blacksharkBattery
```
*(Либо через поиск **RHS** в Настройках DMS → Плагины → Каталог после публикации в реестре.)*

### Вариант 2: Через Git

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

Права USB HID без root (нужны для аппаратного DSP EQ, таймера сна, LED донгла и DND на BlackShark):

```bash
./install.sh --udev
```

Чтобы удалить ссылки плагина и пользовательские службы systemd:

```bash
./install.sh --uninstall
```

Перезагрузите плагин и добавьте **RHS** на панель DankBar:

```bash
dms ipc call plugins reload blacksharkBattery
```

## Справка по CLI (`rhs-ctl`)

`install.sh` создаёт в `~/.local/bin/` сразу обе ссылки — `rhs-ctl` и `blackshark-ctl`:

```bash
rhs-ctl status --json          # Полный статус гарнитуры, DSP, Spatial, audio_warnings и system_check
rhs-ctl doctor                 # Проверка дистрибутива, недостающих пакетов и прав udev
rhs-ctl air-clarity set 6      # Чёткость высоких частот Exciter (1-15 dB)
rhs-ctl crossfeed on|off       # Переключение BS2B Crossfeed (автобайпас в 7.1)
rhs-ctl dsp-quality hifi       # Режим лимитера: low-latency (2 ms) или hifi (5 ms True Peak)
rhs-ctl pre-limiter-boost 6    # Чистое усиление перед лимитером (0..+12 dB)
rhs-ctl spatial on|off|toggle  # Переключение 7.1 Virtual Surround
rhs-ctl spatial-profile sbx33  # Смена HRIR-профиля (razer_thx, gsx, atmos, dtshx, sbx100, sbx33, cmss, waves, sonic)
rhs-ctl export backup.json     # Экспорт настроек и профилей EQ в JSON-бэкап
rhs-ctl import backup.json     # Валидация и восстановление настроек из JSON-бэкапа с синхронизацией
rhs-ctl probe-hid              # Диагностика USB / HID / PipeWire устройств Razer
rhs-ctl sync                   # Восстановление всех сохранённых параметров
```

## Лицензия

Распространяется под лицензией [GNU General Public License v3.0 (GPL-3.0)](../../LICENSE).
