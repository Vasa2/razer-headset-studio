<div align="center">

# RHS — Razer Headset Studio

**DankMaterialShell 向け バッテリー監視・64-bit スタジオ EQ・7.1 バーチャルサラウンド・マイク DSP コントロールスイート**

[![Version](https://img.shields.io/badge/version-2.0.0-blue?style=flat-square)](../../plugin.json)
[![DMS](https://img.shields.io/badge/DMS-%3E%3D2.0.0-7C3AED?style=flat-square)](https://github.com/duxlabs-dev/dux-shell)
[![License](https://img.shields.io/badge/license-GPL--3.0-green?style=flat-square)](../../LICENSE)
[![Audio](https://img.shields.io/badge/audio-PipeWire%20%7C%20EasyEffects-0EA5E9?style=flat-square)](#動作要件)

[English](../../README.md) · [Русский](README.ru.md) · [Українська](README.uk.md) · [Deutsch](README.de.md) · [简体中文](README.zh_CN.md) · [Español](README.es.md) · [Português](README.pt_BR.md) · [Polski](README.pl.md) · [Français](README.fr.md) · **日本語** · [한국어](README.ko.md) · [Türkçe](README.tr.md)

</div>

---

## 概要

<p align="center">
  <img src="../../assets/screenshot.png" alt="RHS — Razer Headset Studio" width="620" />
</p>

**RHS (Razer Headset Studio)** は、Linux 環境の DankMaterialShell 上で **Razer BlackShark** および **Razer Kraken** ヘッドセットを一括管理する統合スイートです。バッテリー残量監視、PipeWire 7.1 バイノーラルサラウンド、EasyEffects 64-bit DSP、USB HID レジスタ制御をひとつにまとめています。

## 主な機能

| 分野 | 機能内容 |
| :--- | :--- |
| **バッテリー・テレメトリ** | 2.4 GHz HyperSpeed HID、USB-C、UPower / `sysfs`、充電通知、残り稼働時間推定、DankBar コンパクト表示 |
| **オーディオ・スタジオ DSP** | 10バンド ハードウェア EQ（`BlackShark V2 HS / V2 Pro 2023`）、EasyEffects 64-bit パラメトリック/グラフィック EQ、AutoEQ インポート、Bass Boost、Voice Clarity、音量正規化 |
| **7.1 Virtual Surround** | 8種類の内蔵 HRIR プロファイル（`razer_thx`, `gsx`, `atmos`, `dtshx`, `sbx100`, `cmss`, `waves`, `sonic`）を備えた PipeWire HeSuVi コンボルバ + 8ch テスト |
| **マイク・サイドトーン** | Post-DSP サイドトーン（`pw-loopback`）、RNNoise ノイズ抑制、Voice Gate、Autogain、10バンド マイク EQ |
| **複数ヘッドセット・ルーティング** | デュアル DAC における `Game` 優先ルーティング、同一 USB カードのマイク自動選択、`audio-target` 切替 |
| **ディストロ自動診断** | OS 判定（`/etc/os-release`）、不足パッケージ検出、Flatpak / EasyEffects v7・v8 対応、非 systemd 環境および `udev` 権限チェック |
| **12言語対応** | `en`, `ru`, `uk`, `de`, `zh_CN`, `es`, `pt_BR`, `pl`, `fr`, `ja`, `ko`, `tr`（システムロケールから自動選択） |

## 対応ヘッドセット

| シリーズ | モデル・USB ID | 対応機能 |
| :--- | :--- | :--- |
| **Razer BlackShark** | V2 HyperSpeed (`1532:0565` / `056E`)、V2 Pro 2023 (`0555` / `0556`)、V2 Pro PS (`1014`)、V2 Pro 2020 (`0528`)、V2 USB Sound Card (`0529`)、Bluetooth・3.5mm | ハードウェア DSP EQ、バッテリー、スリープタイマー、ドングル LED、DND（HIDモデル）+ スタジオ DSP + 7.1 |
| **Razer Kraken** | 7.1 V2 (`1532:0510`)、Tournament Edition (`0520`)、Ultimate (`0527`)、V3 X (`0537`)、USB/BT Kraken・Kitty 各モデル | スタジオ 64-bit DSP + 7.1 Spatial + Game/Chat 優先（`TE`） |

## 動作要件

必須コンポーネント：`python3`、`pipewire`（`pw-link`, `pw-dump`）、`wireplumber`（`wpctl`）、`pactl`、`easyeffects`（ネイティブ v7/v8 または Flatpak `com.github.wwmm.easyeffects`）。

> [!TIP]
> パッケージ名を手動で調べる必要はありません。**RHS 設定**を開くか `rhs-ctl doctor` を実行すると、お使いの Linux ディストリビューションに最適なインストールコマンドだけが自動表示されます。

<details>
<summary>ディストリビューション別パッケージ早見表</summary>

| ディストリビューション | コマンド |
| :--- | :--- |
| **Arch / CachyOS / EndeavourOS** | `sudo pacman -S --needed pipewire pipewire-pulse wireplumber easyeffects` |
| **Fedora / Nobara** | `sudo dnf install -y pipewire pipewire-utils pulseaudio-utils wireplumber easyeffects` |
| **Fedora Atomic / Bazzite** | `flatpak install -y flathub com.github.wwmm.easyeffects` |
| **Ubuntu / Debian / Mint / Pop!_OS** | `sudo apt update && sudo apt install -y pipewire pipewire-bin pulseaudio-utils wireplumber easyeffects` |
| **openSUSE Tumbleweed / Leap** | `sudo zypper install -y pipewire pipewire-tools pipewire-pulseaudio wireplumber easyeffects` |
| **Void Linux** | `sudo xbps-install -S pipewire pipewire-pulse wireplumber easyeffects` |

</details>

## インストール

### 方法 1：DankMaterialShell から

```bash
dms plugins install blacksharkBattery
```
*（またはレジストリ公開後、DMS 設定 → プラグイン → ブラウズから **RHS** を検索）*

### 方法 2：Git から

```bash
git clone https://github.com/Vasa2/razer-headset-studio.git ~/.config/dms/plugins/blacksharkBattery
cd ~/.config/dms/plugins/blacksharkBattery
./install.sh
```

一般ユーザーでの USB HID アクセスを有効化（BlackShark のハードウェア EQ・スリープ・LED・DND に必要）：

```bash
./install.sh --udev
```

プラグインを再読み込みし、DankBar に **RHS** を追加：

```bash
dms ipc call plugins reload blacksharkBattery
```

## CLI リファレンス (`rhs-ctl`)

`install.sh` により `~/.local/bin/` へ `rhs-ctl` と互換エイリアス `blackshark-ctl` の両方がリンクされます：

```bash
rhs-ctl status --json          # ヘッドセット・DSP・Spatial・システム診断の JSON 出力
rhs-ctl doctor                 # Linux ディストリビューション・不足パッケージ・udev 権限確認
rhs-ctl spatial on|off|toggle  # 7.1 バーチャルサラウンド切替
rhs-ctl spatial-profile atmos  # HRIR プロファイル変更
rhs-ctl probe-hid              # 接続中の Razer USB / HID / PipeWire ノード確認
rhs-ctl sync                   # 保存済み設定をすべて復元
```

## ライセンス

[GNU General Public License v3.0 (GPL-3.0)](../../LICENSE) の下で公開されています。
