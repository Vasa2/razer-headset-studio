<div align="center">

# RHS — Razer Headset Studio

**Telemetria de bateria, EQ de estúdio de 64 bits, 7.1 Virtual Surround e DSP de microfone para DankMaterialShell**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#requisitos-do-sistema)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · [Español](README.es.md) · **Português** · [Polski](README.pl.md) · [Français](README.fr.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## Visão geral

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** transforma o DankMaterialShell em uma suíte completa de controle no Linux para headsets **Razer BlackShark** e **Razer Kraken**, combinando monitoramento de bateria, surround binaural 7.1 via PipeWire, DSP de 64 bits no EasyEffects e acesso direto USB HID.

## Recursos

| Área | Recursos |
| :--- | :--- |
| **Bateria e telemetria** | 2.4 GHz HyperSpeed HID, USB-C, UPower / `sysfs`, alertas de carga, tempo estimado restante e widget compacto na DankBar |
| **Áudio e DSP de estúdio** | EQ de hardware de 10 bandas (`BlackShark V2 HS / V2 Pro 2023`), EQ paramétrico/gráfico de 64 bits no EasyEffects, importação AutoEQ, Bass Boost, Voice Clarity, normalização |
| **7.1 Virtual Surround** | Convolver PipeWire HeSuVi com 8 perfis HRIR incluídos (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`) + teste de 8 canais |
| **Microfone e Sidetone** | Retorno pós-DSP (`pw-loopback`), cancelamento de ruído RNNoise, Voice Gate, Autogain e EQ de 10 bandas para microfone |
| **Multi-headset e roteamento** | Prioridade `Game` sobre `Chat` em DACs duplos, pareamento automático do microfone da mesma placa USB e seleção via `audio-target` |
| **Diagnóstico multi-distro** | Detecta a distro (`/etc/os-release`), pacotes ausentes, EasyEffects v7/v8/Flatpak, sistemas sem systemd e permissões `udev` |
| **12 idiomas** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (detecção automática pelo idioma do sistema) |

## Headsets compatíveis

| Linha | Modelos e IDs USB | Recursos |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT e 3.5 mm | DSP EQ de hardware, bateria, desligamento automático, LED do dongle, DND (nos modelos HID) + DSP de estúdio + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), variantes USB/BT Kraken e Kitty | DSP de estúdio 64 bits + 7.1 Spatial + prioridade Game/Chat (`TE`) |

## Requisitos do sistema

Componentes necessários: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl` e `easyeffects` (nativo v7/v8 ou Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> Você não precisa adivinhar os pacotes: abra as **Configurações do RHS** ou execute `rhs-ctl doctor` para obter exatamente o comando de instalação da sua distribuição Linux.

<details>
<summary>Pacotes rápidos por distribuição</summary>

| Distribuição | Comando |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## Instalação

### Opção 1: Via DankMaterialShell

```bash
dms plugins install blacksharkBattery
```
*(Ou pesquise por **RHS** em Configurações do DMS → Plugins → Navegar após a publicação no registro.)*

### Opção 2: Via Git

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

Habilitar acesso USB HID sem root (necessário para EQ de hardware, timer de suspensão, LED e DND no BlackShark):

```bash
./install.sh --udev
```

Recarregue o plugin e adicione **RHS** à DankBar:

```bash
dms ipc call plugins reload blacksharkBattery
```

## Referência CLI (`rhs-ctl`)

`install.sh` vincula tanto `rhs-ctl` quanto `blackshark-ctl` em `~/.local/bin/`:

```bash
rhs-ctl status --json          # Status completo do headset, DSP, Spatial e sistema
rhs-ctl doctor                 # Verifica distribuição Linux, pacotes ausentes e udev
rhs-ctl spatial on|off|toggle  # Alternar 7.1 Virtual Surround
rhs-ctl spatial-profile atmos  # Trocar perfil HRIR
rhs-ctl probe-hid              # Inspecionar nós Razer USB / HID / PipeWire
rhs-ctl sync                   # Restaurar todas as configurações salvas
```

## Licença

Licenciado sob a [GNU General Public License v3.0 (GPL-3.0)](../../LICENSE).
