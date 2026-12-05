<div align="center">

# RHS — Razer Headset Studio

**Telemetria baterii, 64-bitowy studyjny EQ, 7.1 Virtual Surround i DSP mikrofonu dla DankMaterialShell**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#wymagania-systemowe)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · [Español](README.es.md) · [Português](README.pt_BR.md) · **Polski** · [Français](README.fr.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## Przegląd

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** zmienia DankMaterialShell w pełne centrum sterowania dla słuchawek **Razer BlackShark** i **Razer Kraken** na Linuksie — łącząc monitorowanie baterii z binauralnym dźwiękiem 7.1 PipeWire, 64-bitowym DSP EasyEffects oraz bezpośrednim dostępem USB HID.

## Funkcje

| Obszar | Możliwości |
| :--- | :--- |
| **Bateria i telemetria** | 2.4 GHz HyperSpeed HID, USB-C, UPower / `sysfs`, powiadomienia o ładowaniu, szacowany czas pracy, kompaktowy widżet DankBar |
| **Dźwięk i studyjny DSP** | 10-pasmowy sprzętowy EQ (`BlackShark V2 HS / V2 Pro 2023`), 64-bitowy EQ w EasyEffects, import AutoEQ, Bass Boost, Voice Clarity, normalizacja głośności |
| **7.1 Virtual Surround** | Konwolwer PipeWire HeSuVi z 8 wbudowanymi profilami HRIR (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`) i testem 8 kanałów |
| **Mikrofon i Sidetone** | Odsłuch post-DSP (`pw-loopback`), tłumienie szumów RNNoise, Voice Gate, Autogain i 10-pasmowy EQ mikrofonu |
| **Wiele słuchawek i routing** | Priorytet `Game` nad `Chat` dla podwójnych DAC, automatyczne dopasowanie mikrofonu z tej samej karty USB, przełącznik `audio-target` |
| **Diagnostyka między dystrybucjami** | Wykrywa system (`/etc/os-release`), brakujące pakiety, EasyEffects v7/v8/Flatpak, środowiska bez systemd oraz uprawnienia `udev` |
| **12 języków** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (automatyczne dopasowanie do języka systemu) |

## Obsługiwane słuchawki

| Seria | Modele i identyfikatory USB | Funkcje |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT i 3.5 mm | Sprzętowy DSP EQ, bateria, timer uśpienia, LED nadajnika, DND (w modelach HID) + Studyjny DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), warianty USB/BT Kraken i Kitty | Studyjny 64-bit DSP + 7.1 Spatial + priorytet Game/Chat (`TE`) |

## Wymagania systemowe

Wymagane narzędzia audio: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl` oraz `easyeffects` (natywny v7/v8 lub Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> Nie musisz zgadywać nazw pakietów: otwórz **Ustawienia RHS** lub uruchom `rhs-ctl doctor`, a wtyczka rozpozna Twoją dystrybucję Linuksa i wyświetli gotową komendę instalacji brakujących składników.

<details>
<summary>Pakiety według dystrybucji</summary>

| Dystrybucja | Polecenie |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Instalacja

### Opcja 1: Przez DankMaterialShell

```bash
dms plugins install blacksharkBattery
```
*(Lub wyszukaj **RHS** w Ustawieniach DMS → Wtyczki → Przeglądaj po publikacji w rejestrze.)*

### Opcja 2: Przez Git

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

Uprawnienia USB HID bez roota (wymagane dla sprzętowego EQ, timera uśpienia, LED i DND w BlackShark):

```bash
./install.sh --udev
```

Przeładuj wtyczkę i dodaj **RHS** do DankBar:

```bash
dms ipc call plugins reload blacksharkBattery
```

## Referencja CLI (`rhs-ctl`)

`install.sh` tworzy w `~/.local/bin/` zarówno `rhs-ctl`, jak i alias `blackshark-ctl`:

```bash
rhs-ctl status --json          # Pełny status słuchawek, DSP, Spatial i systemu
rhs-ctl doctor                 # Sprawdza dystrybucję Linux, brakujące pakiety i udev
rhs-ctl spatial on|off|toggle  # Przełączanie 7.1 Virtual Surround
rhs-ctl spatial-profile atmos  # Zmiana profilu HRIR
rhs-ctl probe-hid              # Inspekcja urządzeń USB / HID / PipeWire Razer
rhs-ctl sync                   # Przywrócenie wszystkich zapisanych profili
```

## Licencja

Udostępniono na licencji [GNU General Public License v3.0 (GPL-3.0)](../../LICENSE).
