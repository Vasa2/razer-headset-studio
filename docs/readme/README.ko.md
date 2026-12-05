<div align="center">

# RHS — Razer Headset Studio

**DankMaterialShell용 배터리 모니터링, 64-bit 스튜디오 EQ, 7.1 가상 서라운드 및 마이크 DSP 통합 컨트롤러**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#시스템-요구-사항)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · [Español](README.es.md) · [Português](README.pt_BR.md) · [Polski](README.pl.md) · [Français](README.fr.md) · [日本語](README.ja.md) · **한국어** · [Türkçe](README.tr.md)

</div>

---

## 개요

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** 는 리눅스 환경의 DankMaterialShell에서 **Razer BlackShark** 및 **Razer Kraken** 헤드셋을 완벽히 제어할 수 있는 통합 스위트입니다. 배터리 텔레메트리, PipeWire 7.1 바이노럴 서라운드, EasyEffects 64-bit DSP 및 직접 USB HID 제어를 하나로 통합했습니다.

## 주요 기능

| 영역 | 기능 |
| :--- | :--- |
| **배터리 및 텔레메트리** | 2.4 GHz HyperSpeed HID, USB-C, UPower / `sysfs`, 충전 알림, 예상 잔여 시간, 컴팩트 DankBar 위젯 |
| **오디오 및 스튜디오 DSP** | 10밴드 하드웨어 EQ (`BlackShark V2 HS / V2 Pro 2023`), EasyEffects 64-bit 파라메트릭/그래픽 EQ, AutoEQ 가져오기, Bass Boost, Voice Clarity, 음량 정규화 |
| **7.1 Virtual Surround** | 8가지 내장 HRIR 프로파일 (`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`) 및 8채널 테스트 지원 PipeWire HeSuVi 컨볼버 |
| **마이크 및 사이드톤** | Post-DSP 실시간 모니터링 (`pw-loopback`), RNNoise 소음 제거, Voice Gate, Autogain 및 10밴드 마이크 EQ |
| **멀티 헤드셋 및 라우팅** | 듀얼 DAC 환경에서 `Game` 우선 라우팅, 동일 USB 사운드 카드 마이크 자동 매칭, `audio-target` 전환 |
| **배포판 자동 진단** | OS 감지 (`/etc/os-release`), 누락 패키지 확인, Flatpak / EasyEffects v7·v8 지원, 비-systemd 환경 및 `udev` 권한 검사 |
| **12개 언어 지원** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr` (시스템 로캘 자동 감지) |

## 지원 헤드셋

| 시리즈 | 모델 및 USB ID | 지원 기능 |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`), V2 Pro 2023 (`0555` / `0556`), V2 Pro PS (`1014`), V2 Pro 2020 (`0528`), V2 USB Sound Card (`0529`), BT 및 3.5mm | 하드웨어 DSP EQ, 배터리, 절전 타이머, 동글 LED, DND (HID 모델) + 스튜디오 DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`), Tournament Edition (`0520`), Ultimate (`0527`), V3 X (`0537`), USB/BT Kraken 및 Kitty 모델 | 스튜디오 64-bit DSP + 7.1 Spatial + Game/Chat 우선 (`TE`) |

## 시스템 요구 사항

필수 오디오 구성 요소: `python3`, `pipewire` (`pw-link`, `pw-dump`), `wireplumber` (`wpctl`), `pactl`, `easyeffects` (네이티브 v7/v8 또는 Flatpak `com.github.wwmm.easyeffects`).

> [!TIP]
> 패키지 이름을 직접 찾을 필요가 없습니다. **RHS 설정**을 열거나 `rhs-ctl doctor`를 실행하면 현재 사용 중인 리눅스 배포판에 맞는 정확한 설치 명령만 바로 복사할 수 있도록 표시됩니다.

<details>
<summary>배포판별 패키지 안내</summary>

| 배포판 | 명령어 |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## 설치 방법

### 방법 1: DankMaterialShell에서 설치

```bash
dms plugins install blacksharkBattery
```
*(또는 레지스트리 등록 후 DMS 설정 → 플러그인 → 찾아보기에서 **RHS** 검색)*

### 방법 2: Git으로 설치

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

일반 사용자 USB HID 권한 설정 (BlackShark 하드웨어 EQ, 절전 타이머, LED, DND에 필요):

```bash
./install.sh --udev
```

플러그인을 다시 불러오고 DankBar에 **RHS** 추가:

```bash
dms ipc call plugins reload blacksharkBattery
```

## CLI 사용법 (`rhs-ctl`)

`install.sh` 실행 시 `~/.local/bin/` 경로에 `rhs-ctl` 및 호환 별칭 `blackshark-ctl`이 모두 생성됩니다:

```bash
rhs-ctl status --json          # 헤드셋, DSP, Spatial 및 시스템 진단 JSON 출력
rhs-ctl doctor                 # 리눅스 배포판, 누락 패키지 및 udev 권한 점검
rhs-ctl spatial on|off|toggle  # 7.1 가상 서라운드 전환
rhs-ctl spatial-profile atmos  # HRIR 프로파일 변경
rhs-ctl probe-hid              # 연결된 Razer USB / HID / PipeWire 노드 확인
rhs-ctl sync                   # 저장된 모든 설정 복원
```

## 라이선스

[GNU General Public License v3.0 (GPL-3.0)](../../LICENSE) 라이선스로 배포됩니다.
