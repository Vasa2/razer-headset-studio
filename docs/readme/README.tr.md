<div align="center">

# RHS — Razer Headset Studio

**DankMaterialShell için pil telemetrisi, 64-bit stüdyo EQ, 7.1 Virtual Surround ve mikrofon DSP paketi**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#sistem-gereksinimleri)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · [Español](README.es.md) · [Português](README.pt_BR.md) · [Polski](README.pl.md) · [Français](README.fr.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · **Türkçe**

</div>

---

## Genel Bakış

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)**, DankMaterialShell'i Linux üzerinde **Razer BlackShark** ve **Razer Kraken** kulaklıklar için tam kapsamlı bir kontrol merkezine dönüştürür — pil izleme, PipeWire 7.1 binaural surround, EasyEffects 64-bit DSP ve doğrudan USB HID kontrolünü bir araya getirir.

## Özellikler

| Alan | Özellikler |
| :--- | :--- |
| **Pil ve telemetri** | 2.4 GHz HyperSpeed HID, USB-C, UPower / `sysfs`, şarj bildirimleri, tahmini kalan süre, kompakt DankBar bileşeni |
| **Ses ve Stüdyo DSP** | 10 bantlı donanım EQ (`BlackShark V2 HS / V2 Pro 2023`), EasyEffects 64-bit parametrik/grafik EQ, AutoEQ içe aktarma, Bass Boost, Voice Clarity, ses normalizasyonu |
| **7.1 Virtual Surround** | 8 yerleşik HRIR profili (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`) ve 8 kanallı test ile PipeWire HeSuVi konvolveri |
| **Mikrofon ve Sidetone** | Post-DSP kendi sesini duyma (`pw-loopback`), RNNoise gürültü engelleme, Voice Gate, Autogain ve 10 bantlı mikrofon EQ |
| **Çoklu kulaklık ve yönlendirme** | Çift DAC cihazlarda `Game` önceliği, aynı USB karttaki mikrofonu otomatik eşleştirme, `audio-target` seçici |
| **Dağıtım dostu teşhis** | Dağıtımı otomatik algılar (`/etc/os-release`), eksik paketleri, Flatpak / EasyEffects v7-v8 uyumluluğunu, systemd olmayan sistemleri ve `udev` izinlerini denetler |
| **12 dil** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (sistem diline göre otomatik seçim) |

## Desteklenen Kulaklıklar

| Seri | Modeller ve USB ID'ler | Özellikler |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT ve 3.5mm | Donanım DSP EQ, pil, uyku zamanlayıcısı, alıcı LED'i, DND (HID modellerde) + Stüdyo DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), USB/BT Kraken ve Kitty modelleri | Stüdyo 64-bit DSP + 7.1 Spatial + Game/Chat önceliği (`TE`) |

## Sistem Gereksinimleri

Gerekli ses bileşenleri: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl` ve `easyeffects` (yerel v7/v8 veya Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> Paket adlarını tahmin etmenize gerek yok: **RHS Ayarları**'nı açın veya `rhs-ctl doctor` çalıştırın; eklenti Linux dağıtımınızı otomatik algılayıp yalnızca eksik bileşenler için hazır kurulum komutunu gösterir.

<details>
<summary>Dağıtıma göre hızlı paket listesi</summary>

| Dağıtım | Komut |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Kurulum

### Yöntem 1: DankMaterialShell ile

```bash
dms plugins install blacksharkBattery
```
*(Veya kayıt defterinde yayınlandıktan sonra DMS Ayarları → Eklentiler → Gözat üzerinden **RHS** arayın.)*

### Yöntem 2: Git ile

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

Root olmadan USB HID yazma izinlerini etkinleştirin (BlackShark donanım EQ, uyku, LED ve DND için gerekir):

```bash
./install.sh --udev
```

Eklentiyi yenileyin ve **RHS**'yi DankBar'a ekleyin:

```bash
dms ipc call plugins reload blacksharkBattery
```

## CLI Başvurusu (`rhs-ctl`)

`install.sh`, `~/.local/bin/` içine hem `rhs-ctl` hem de uyumluluk bağlantısı `blackshark-ctl` ekler:

```bash
rhs-ctl status --json          # Tam kulaklık, DSP, Spatial ve sistem teşhis JSON çıktısı
rhs-ctl doctor                 # Linux dağıtımını, eksik paketleri ve udev izinlerini denetler
rhs-ctl spatial on|off|toggle  # 7.1 Virtual Surround aç/kapat
rhs-ctl spatial-profile atmos  # HRIR profilini değiştir
rhs-ctl probe-hid              # Bağlı Razer USB / HID / PipeWire düğümlerini inceler
rhs-ctl sync                   # Kayıtlı tüm profilleri geri yükler
```

## Lisans

[GNU General Public License v3.0 (GPL-3.0)](../../LICENSE) kapsamında lisanslanmıştır.
