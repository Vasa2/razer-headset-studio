import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    // Localization (shared LocaleHelper.qml)
    LocaleHelper {
        id: i18n
        pluginId: "blacksharkBattery"
        pluginData: root.pluginData
    }
    property alias _savedLangFromFile: i18n.savedLangFromFile
    readonly property string sysLocale: i18n.sysLocale
    readonly property string languageMode: i18n.languageMode
    readonly property string activeLang: i18n.activeLang
    function resolveLang(mode) { return i18n.resolveLang(mode); }
    function getLanguageDisplayName(langId) { return i18n.getLanguageDisplayName(langId); }
    function tr(key, params) { return i18n.tr(key, params); }

    // Popout configuration
    popoutWidth: 420

    // User home directory, plugin directory, and config path (100% portable)
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configDir: homeDir + "/.config/blackshark"
    readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
    readonly property string ctlBin: pluginDir + "/bin/blackshark-ctl"

    // Right-click on bar pill directly launches / focuses EasyEffects
    pillRightClickAction: () => Quickshell.execDetached([root.ctlBin, "open-easyeffects"])

    // Reactive UPower device binding (Zero-fork D-Bus integration for 2.4GHz/USB/Bluetooth)
    readonly property var headsetDev: {
        const devs = UPower.devices.values;
        for (let i = 0; i < devs.length; i++) {
            const dev = devs[i];
            const modelLower = (dev && dev.model) ? dev.model.toLowerCase() : "";
            const pathLower = (dev && dev.nativePath) ? dev.nativePath.toLowerCase() : "";
            if (dev && dev.ready && (
                modelLower.indexOf("blackshark") !== -1 ||
                pathLower.indexOf("blackshark") !== -1 ||
                modelLower.indexOf("kraken") !== -1 ||
                pathLower.indexOf("kraken") !== -1 ||
                (modelLower.indexOf("razer") !== -1 && (modelLower.indexOf("headset") !== -1 || modelLower.indexOf("audio") !== -1))
            )) {
                return dev;
            }
        }
        return null;
    }

    signal eqCanvasRepaintRequested()

    // Active device identity & capabilities (populated by blackshark-ctl status --json)
    property string deviceSeries: "blackshark"
    property string deviceName: "Razer BlackShark"
    property string deviceTransport: ""
    property bool hasBattery: true
    property bool hasHwEq: true
    property int hwEqMin: -9
    property int hwEqMax: 6
    property bool devicePresentNoBattery: false
    property string targetAudioSink: "auto"

    // Dynamic settings from Settings.qml / plugin_settings.json
    readonly property int lowThreshold: (root.pluginData && root.pluginData.lowThreshold !== undefined) ? root.pluginData.lowThreshold : 20
    readonly property int criticalThreshold: (root.pluginData && root.pluginData.criticalThreshold !== undefined) ? root.pluginData.criticalThreshold : 5
    readonly property int heavyBaselineHours: (root.pluginData && root.pluginData.heavyBaselineHours !== undefined) ? root.pluginData.heavyBaselineHours : 50
    readonly property int lightBaselineHours: (root.pluginData && root.pluginData.lightBaselineHours !== undefined) ? root.pluginData.lightBaselineHours : 70
    readonly property bool notifyFullCharge: (root.pluginData && root.pluginData.notifyFullCharge !== undefined) ? root.pluginData.notifyFullCharge : true
    readonly property bool playSoundAlert: (root.pluginData && root.pluginData.playSoundAlert !== undefined) ? root.pluginData.playSoundAlert : false
    readonly property bool showEstimatedTimeInTray: {
        if (root.pluginData && root.pluginData.showEstimatedTimeInTray !== undefined) return root.pluginData.showEstimatedTimeInTray;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].showEstimatedTimeInTray !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].showEstimatedTimeInTray;
        }
        return true;
    }
    readonly property bool showBatteryPercentInTray: {
        if (root.pluginData && root.pluginData.showBatteryPercentInTray !== undefined) return root.pluginData.showBatteryPercentInTray;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].showBatteryPercentInTray !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].showBatteryPercentInTray;
        }
        return true;
    }
    readonly property bool showMicStatusInTray: {
        if (root.pluginData && root.pluginData.showMicStatusInTray !== undefined) return root.pluginData.showMicStatusInTray;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].showMicStatusInTray !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].showMicStatusInTray;
        }
        return true;
    }

    // Hardware status properties (bound reactively to persistent settings)
    property bool sidetoneEnabled: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].sidetoneEnabled !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].sidetoneEnabled;
        }
        return false;
    }
    property int sidetoneLevel: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].sidetoneLevel !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].sidetoneLevel;
        }
        return 10;
    }
    property bool bassBoostActive: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].bassBoostEnabled !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].bassBoostEnabled;
        }
        return false;
    }
    property bool voiceClarityActive: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].voiceClarityEnabled !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].voiceClarityEnabled;
        }
        return false;
    }
    property bool soundNormActive: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].soundNormalizationEnabled !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].soundNormalizationEnabled;
        }
        return false;
    }
    property bool spatialActive: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].spatialAudioEnabled !== undefined) {
            return SettingsData.pluginSettings["blacksharkBattery"].spatialAudioEnabled;
        }
        return false;
    }
    property string spatialProfile: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].spatialProfile) {
            return SettingsData.pluginSettings["blacksharkBattery"].spatialProfile;
        }
        return "razer_thx";
    }

    property string activePreset: {
        var fromFile = (activePresetWatcher && activePresetWatcher.text) ? (activePresetWatcher.text() || "").trim() : "";
        if (fromFile) return fromFile;
        if (root.pluginData && root.pluginData.hardwareEqPreset) return root.pluginData.hardwareEqPreset;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].hardwareEqPreset) {
            return SettingsData.pluginSettings["blacksharkBattery"].hardwareEqPreset;
        }
        return "AutoEQ (Harman)";
    }

    property string eqMode: {
        try {
            var data = JSON.parse(eqModeWatcher.text() || "{}");
            if (data.mode) return data.mode;
        } catch(_) {}
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].eqMode) {
            return SettingsData.pluginSettings["blacksharkBattery"].eqMode;
        }
        return "hardware";
    }

    property string activeSoftwarePreset: {
        try {
            var data = JSON.parse(eqModeWatcher.text() || "{}");
            if (data.software_preset) return data.software_preset;
        } catch(_) {}
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && SettingsData.pluginSettings["blacksharkBattery"].softwareEqPreset) {
            return SettingsData.pluginSettings["blacksharkBattery"].softwareEqPreset;
        }
        return "AutoEQ (Harman Studio)";
    }

    property var defaultSoftwarePresetConfig: [
        { "id": "AutoEQ (Harman Studio)", "label": "AutoEQ (Harman Studio)", "visible": true, "builtin": true, "bands": [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8], "defaultBands": [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8] },
        { "id": "Flat (0 dB)", "label": "Flat (0 dB)", "visible": true, "builtin": true, "bands": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "defaultBands": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] },
        { "id": "Acoustic & Vocal", "label": "Acoustic & Vocal", "visible": true, "builtin": true, "bands": [-1.0, 0.0, 1.0, 2.0, 3.0, 3.5, 2.5, 1.5, 2.0, 1.0], "defaultBands": [-1.0, 0.0, 1.0, 2.0, 3.0, 3.5, 2.5, 1.5, 2.0, 1.0] },
        { "id": "Bass Heavy (Electronic)", "label": "Bass Heavy (Electronic)", "visible": true, "builtin": true, "bands": [7.0, 6.0, 4.0, 1.5, 0.0, -1.0, 0.0, 1.5, 3.0, 4.0], "defaultBands": [7.0, 6.0, 4.0, 1.5, 0.0, -1.0, 0.0, 1.5, 3.0, 4.0] },
        { "id": "Competitive FPS (Spatial)", "label": "Competitive FPS (Spatial)", "visible": true, "builtin": true, "bands": [-3.0, -2.0, -1.0, 1.0, 2.0, 3.5, 5.0, 4.5, 1.0, -2.0], "defaultBands": [-3.0, -2.0, -1.0, 1.0, 2.0, 3.5, 5.0, 4.5, 1.0, -2.0] },
        { "id": "Cinema & Immersion", "label": "Cinema & Immersion", "visible": true, "builtin": true, "bands": [4.5, 3.5, 1.5, 0.0, 0.5, 1.5, 2.5, 3.5, 4.0, 3.5], "defaultBands": [4.5, 3.5, 1.5, 0.0, 0.5, 1.5, 2.5, 3.5, 4.0, 3.5] }
    ]

    readonly property var activeSoftwarePresetConfig: {
        if (root.pluginData && root.pluginData.softwarePresetConfig && Array.isArray(root.pluginData.softwarePresetConfig) && root.pluginData.softwarePresetConfig.length > 0)
            return root.pluginData.softwarePresetConfig;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && Array.isArray(SettingsData.pluginSettings["blacksharkBattery"].softwarePresetConfig) && SettingsData.pluginSettings["blacksharkBattery"].softwarePresetConfig.length > 0)
            return SettingsData.pluginSettings["blacksharkBattery"].softwarePresetConfig;
        return defaultSoftwarePresetConfig;
    }

    readonly property var visibleSoftwarePresets: {
        var res = [];
        var cfg = activeSoftwarePresetConfig;
        for (var i = 0; i < cfg.length; i++) {
            if (cfg[i].visible !== false) {
                res.push(cfg[i]);
            }
        }
        return res;
    }

    property var currentSoftwareBands: [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8]

    // --- МОДУЛЬНЫЙ КОНСТРУКТОР СЕКЦИЙ МЕНЮ ТРЕЯ ---
    property var defaultTraySections: [
        {
            "id": "batteryBar",
            "label": "Полоса заряда аккумулятора",
            "desc": "Цветной прогресс-бар уровня батареи гарнитуры",
            "icon": "battery_charging_full",
            "visible": true
        },
        {
            "id": "sinkWarning",
            "label": "Предупреждение о выводе звука",
            "desc": "Кнопка переключения, если звук направлен мимо гарнитуры",
            "icon": "volume_off",
            "visible": true
        },
        {
            "id": "volumeControl",
            "label": "Громкость и микрофон",
            "desc": "Регулятор громкости звука и кнопка отключения микрофона",
            "icon": "volume_up",
            "visible": true
        },
        {
            "id": "enhancements",
            "label": "Улучшения звука (Synapse)",
            "desc": "Быстрые кнопки Bass Boost, Voice Clarity и Normalization",
            "icon": "auto_fix_high",
            "visible": false
        },
        {
            "id": "sidetone",
            "label": "Самопрослушивание (Sidetone)",
            "desc": "Быстрое переключение и громкость мониторинга микрофона",
            "icon": "hearing",
            "visible": false
        },
        {
            "id": "eqSection",
            "label": "Аппаратный эквалайзер (DSP)",
            "desc": "Кнопки выбора пресетов и 10-полосный редактор частот",
            "icon": "equalizer",
            "visible": true
        },
        {
            "id": "easyEffects",
            "label": "Кнопка EasyEffects",
            "desc": "Кнопка быстрого запуска аудиопроцессора EasyEffects",
            "icon": "tune",
            "visible": true
        }
    ]

    readonly property var activeTraySectionsConfig: {
        var saved = null;
        if (root.pluginData && Array.isArray(root.pluginData.traySectionsConfig) && root.pluginData.traySectionsConfig.length > 0) {
            saved = root.pluginData.traySectionsConfig;
        } else if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && Array.isArray(SettingsData.pluginSettings["blacksharkBattery"].traySectionsConfig) && SettingsData.pluginSettings["blacksharkBattery"].traySectionsConfig.length > 0) {
            saved = SettingsData.pluginSettings["blacksharkBattery"].traySectionsConfig;
        }
        return root.normalizeTraySections(saved);
    }

    property var traySectionsConfig: activeTraySectionsConfig

    function normalizeTraySections(loaded) {
        var baseList = [];
        if (loaded && Array.isArray(loaded) && loaded.length > 0) {
            baseList = loaded.slice();
        } else {
            baseList = defaultTraySections.slice();
        }

        var normalized = [];
        var seenIds = {};

        for (var i = 0; i < baseList.length; i++) {
            var item = baseList[i];
            if (!item || !item.id) continue;
            if (seenIds[item.id]) continue;
            seenIds[item.id] = true;

            var def = null;
            for (var d = 0; d < defaultTraySections.length; d++) {
                if (defaultTraySections[d].id === item.id) {
                    def = defaultTraySections[d];
                    break;
                }
            }
            if (def) {
                normalized.push({
                    "id": def.id,
                    "label": def.label,
                    "desc": def.desc,
                    "icon": def.icon,
                    "visible": (item.visible !== undefined) ? item.visible : def.visible
                });
            }
        }

        for (var j = 0; j < defaultTraySections.length; j++) {
            var dItem = defaultTraySections[j];
            if (!seenIds[dItem.id]) {
                normalized.push(Object.assign({}, dItem));
                seenIds[dItem.id] = true;
            }
        }

        return normalized;
    }

    function loadTraySectionsConfig() {
        var saved = null;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && Array.isArray(SettingsData.pluginSettings["blacksharkBattery"].traySectionsConfig)) {
            saved = SettingsData.pluginSettings["blacksharkBattery"].traySectionsConfig;
        } else if (root.pluginData && Array.isArray(root.pluginData.traySectionsConfig)) {
            saved = root.pluginData.traySectionsConfig;
        }
        traySectionsConfig = normalizeTraySections(saved);
    }

    // Synapse hardware toggles
    function toggleBassBoost() {
        var next = !bassBoostActive;
        bassBoostActive = next;
        Quickshell.execDetached([root.ctlBin, "bass-boost", next ? "on" : "off"]);
        root.saveSetting("bassBoostEnabled", next);
        ToastService.showInfo("Bass Boost", next ? root.tr("Насыщение басов включено") : root.tr("Насыщение басов выключено"), "", "graphic_eq");
    }

    function toggleVoiceClarity() {
        var next = !voiceClarityActive;
        voiceClarityActive = next;
        Quickshell.execDetached([root.ctlBin, "voice-clarity", next ? "on" : "off"]);
        root.saveSetting("voiceClarityEnabled", next);
        ToastService.showInfo("Voice Clarity", next ? root.tr("Четкость речи включена") : root.tr("Четкость речи выключена"), "", "record_voice_over");
    }

    function toggleSoundNormalization() {
        var next = !soundNormActive;
        soundNormActive = next;
        Quickshell.execDetached([root.ctlBin, "sound-normalization", next ? "on" : "off"]);
        root.saveSetting("soundNormalizationEnabled", next);
        ToastService.showInfo("Sound Normalization", next ? root.tr("Нормализация звука включена") : root.tr("Нормализация звука выключена"), "", "compress");
    }

    function toggleSpatialAudio() {
        var next = !spatialActive;
        spatialActive = next;
        Quickshell.execDetached([root.ctlBin, "spatial", next ? "on" : "off"]);
        root.saveSetting("spatialAudioEnabled", next);
        ToastService.showInfo("7.1 Spatial Audio", next ? root.tr("Пространственный 7.1 звук включен") : root.tr("Пространственный 7.1 звук выключен"), "", "surround_sound");
    }

    function toggleSidetone() {
        var next = !sidetoneEnabled;
        sidetoneEnabled = next;
        Quickshell.execDetached([root.ctlBin, "sidetone", next ? "on" : "off", String(sidetoneLevel)]);
        root.saveSetting("sidetoneEnabled", next);
        ToastService.showInfo(root.tr("Самопрослушивание"), next ? root.tr("Sidetone включен (Post-DSP)") : root.tr("Sidetone выключен"), "", "hearing");
    }

    function setSidetoneLevel(lvl) {
        sidetoneLevel = lvl;
        Quickshell.execDetached([root.ctlBin, "sidetone-vol", String(lvl)]);
        root.saveSetting("sidetoneLevel", lvl);
    }

    Connections {
        target: SettingsData
        function onPluginSettingsChanged() {
            if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"]) {
                var s = SettingsData.pluginSettings["blacksharkBattery"];
                if (s.hardwareEqPreset !== undefined && s.hardwareEqPreset !== "" && s.hardwareEqPreset !== root.activePreset) {
                    root.selectPreset(s.hardwareEqPreset, false);
                }
                if (s.bassBoostEnabled !== undefined && s.bassBoostEnabled !== root.bassBoostActive) {
                    root.bassBoostActive = s.bassBoostEnabled;
                }
                if (s.voiceClarityEnabled !== undefined && s.voiceClarityEnabled !== root.voiceClarityActive) {
                    root.voiceClarityActive = s.voiceClarityEnabled;
                }
                if (s.soundNormalizationEnabled !== undefined && s.soundNormalizationEnabled !== root.soundNormActive) {
                    root.soundNormActive = s.soundNormalizationEnabled;
                }
                if (s.spatialAudioEnabled !== undefined && s.spatialAudioEnabled !== root.spatialActive) {
                    root.spatialActive = s.spatialAudioEnabled;
                }
                if (s.spatialProfile && s.spatialProfile !== root.spatialProfile) {
                    root.spatialProfile = s.spatialProfile;
                }
                if (s.sidetoneEnabled !== undefined && s.sidetoneEnabled !== root.sidetoneEnabled) {
                    root.sidetoneEnabled = s.sidetoneEnabled;
                }
                if (s.sidetoneLevel !== undefined && s.sidetoneLevel !== root.sidetoneLevel) {
                    root.sidetoneLevel = s.sidetoneLevel;
                }
                if (s.language !== undefined && s.language !== root._savedLangFromFile) {
                    root._savedLangFromFile = s.language;
                }
            }
            root.syncCurrentBandsFromPresetConfig();
            root.loadTraySectionsConfig();
        }
    }

    onPluginDataChanged: {
        if (root.pluginData && root.pluginData.hardwareEqPreset) {
            var targetPreset = root.pluginData.hardwareEqPreset;
            if (targetPreset !== root.activePreset) {
                root.selectPreset(targetPreset, false);
            }
        }
        root.syncCurrentBandsFromPresetConfig();
        root.loadTraySectionsConfig();
    }

    // EQ bands: 10 hardware bands [31, 62, 125, 250, 500, 1k, 2k, 4k, 8k, 16k]
    property var currentBands: [6, 6, -4, 2, 4, 0, -5, 2, -3, 6]
    readonly property var bandFreqs: ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    property bool livePreview: true
    property bool isEqExpanded: true

    // Presets configuration (Ordering & Visibility)
    readonly property var defaultPresetConfig: [
        { "id": "AutoEQ (Harman)", "label": "AutoEQ (Harman)", "visible": true },
        { "id": "flat", "label": "Flat (0 dB)", "visible": true },
        { "id": "music", "label": "Music", "visible": true },
        { "id": "game", "label": "Game", "visible": true },
        { "id": "movie", "label": "Movie", "visible": true },
        { "id": "FPS (Footsteps)", "label": "FPS (Шаги)", "visible": true }
    ]

    readonly property var activePresetConfig: {
        if (root.pluginData && root.pluginData.presetConfig && Array.isArray(root.pluginData.presetConfig) && root.pluginData.presetConfig.length > 0)
            return root.pluginData.presetConfig;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"] && Array.isArray(SettingsData.pluginSettings["blacksharkBattery"].presetConfig) && SettingsData.pluginSettings["blacksharkBattery"].presetConfig.length > 0)
            return SettingsData.pluginSettings["blacksharkBattery"].presetConfig;
        return defaultPresetConfig;
    }

    readonly property var visiblePresets: {
        var res = [];
        var cfg = activePresetConfig;
        for (var i = 0; i < cfg.length; i++) {
            if (cfg[i].visible !== false) {
                res.push(cfg[i]);
            }
        }
        return res;
    }

    // Fallback properties if UPower is re-enumerating or device has no battery
    property int fallbackLevel: -1
    property bool fallbackCharging: false

    readonly property bool isConnected: (!root.hasBattery && root.devicePresentNoBattery) || (headsetDev !== null && headsetDev.ready) || fallbackLevel >= 0
    readonly property int batteryLevel: {
        if (!root.hasBattery)
            return -1;
        if (headsetDev && headsetDev.ready) {
            const p = headsetDev.percentage;
            return p > 1.0 ? Math.round(p) : Math.round(p * 100);
        }
        return fallbackLevel;
    }
    readonly property bool isCharging: !root.hasBattery ? false : (headsetDev ? (headsetDev.state === UPowerDeviceState.Charging) : fallbackCharging)

    // Colors
    readonly property color colorWarning: Theme.warning
    readonly property color colorCritical: Theme.error

    // Remaining time calculations based on calibrated baselines:
    readonly property string heavyTimeText: {
        if (!root.isConnected || root.isCharging)
            return "";
        const minsPerPercent = (root.heavyBaselineHours * 60) / 100;
        const totalMinutes = Math.round(root.batteryLevel * minsPerPercent);
        const hours = Math.floor(totalMinutes / 60);
        const mins = totalMinutes % 60;
        return root.tr("~{h}ч {m}м", { h: hours, m: (mins < 10 ? "0" : "") + mins });
    }

    readonly property string lightTimeText: {
        if (!root.isConnected || root.isCharging)
            return "";
        const minsPerPercent = (root.lightBaselineHours * 60) / 100;
        const totalMinutes = Math.round(root.batteryLevel * minsPerPercent);
        const hours = Math.floor(totalMinutes / 60);
        return root.tr("~{h}ч", { h: hours });
    }

    // Dynamic bar icon based on state and thresholds
    readonly property string barIcon: {
        if (!root.isConnected)
            return "headphones";
        if (!root.hasBattery)
            return "headphones";
        if (root.isCharging)
            return "battery_charging_full";
        if (root.batteryLevel <= root.criticalThreshold)
            return "battery_0_bar";
        if (root.batteryLevel <= root.lowThreshold)
            return "battery_1_bar";
        return "headphones";
    }

    // Dynamic color for bar pill
    readonly property color barColor: {
        if (!root.isConnected)
            return Theme.surfaceTextAlpha;
        if (!root.hasBattery)
            return Theme.surfaceText;
        if (root.isCharging)
            return Theme.primary;
        if (root.batteryLevel <= root.criticalThreshold)
            return root.colorCritical;
        if (root.batteryLevel <= root.lowThreshold)
            return root.colorWarning;
        return Theme.surfaceText;
    }

    // Audio status bindings
    readonly property bool isMicMuted: AudioService.source && AudioService.source.audio ? AudioService.source.audio.muted : false
    readonly property real currentVolume: AudioService.sink && AudioService.sink.audio ? AudioService.sink.audio.volume : 0
    readonly property bool isSinkMuted: AudioService.sink && AudioService.sink.audio ? AudioService.sink.audio.muted : false
    readonly property bool isHeadsetActiveSink: {
        const sName = (AudioService.sink && AudioService.sink.name ? AudioService.sink.name : "").toLowerCase();
        const sDesc = (AudioService.sink && AudioService.sink.description ? AudioService.sink.description : "").toLowerCase();
        const tSink = (root.targetAudioSink || "auto").toLowerCase();
        return sName.indexOf("blackshark") !== -1 || sDesc.indexOf("blackshark") !== -1 ||
               sName.indexOf("kraken") !== -1 || sDesc.indexOf("kraken") !== -1 ||
               sName.indexOf("razer") !== -1 || sDesc.indexOf("razer") !== -1 ||
               (tSink !== "auto" && sName === tSink) ||
               sName === "easyeffects_sink" || sDesc.indexOf("easy effects") !== -1 ||
               sName.indexOf("spatial") !== -1 || sDesc.indexOf("spatial") !== -1;
    }

    function switchAudioToHeadset() {
        if (root.spatialActive) {
            Quickshell.execDetached([root.ctlBin, "spatial", "on"]);
        } else {
            Quickshell.execDetached([root.ctlBin, "spatial", "off"]);
        }
        ToastService.showInfo(root.tr("Аудио переключено"), root.tr("Основным выводом установлена гарнитура {name}", { name: root.deviceName }), "", "headphones");
    }

    function setBand(idx, db) {
        if (root.hasHwEq && root.eqMode === "hardware") {
            var clamped = Math.max(root.hwEqMin, Math.min(root.hwEqMax, Math.round(db)));
            var arr = root.currentBands.slice();
            arr[idx] = clamped;
            root.currentBands = arr;
            root.eqCanvasRepaintRequested();
            if (root.livePreview) {
                livePreviewDebounceTimer.restart();
            }
        } else {
            setSoftwareBand(idx, db);
        }
    }

    function isSoftwarePresetActiveInTray(id, label) {
        var act = (root.activeSoftwarePreset || "").toLowerCase().trim();
        var idLower = (id || "").toLowerCase().trim();
        var labelLower = (label || "").toLowerCase().trim();
        if (act === idLower || act === labelLower) return true;
        var cleanAct = act.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        var cleanId = idLower.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        var cleanLabel = labelLower.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        if (cleanAct === cleanId || cleanAct === cleanLabel) return true;
        return false;
    }

    function syncCurrentSoftwareBandsFromPresetConfig() {
        var nameLower = (root.activeSoftwarePreset || "").toLowerCase().trim();
        for (var i = 0; i < root.activeSoftwarePresetConfig.length; i++) {
            var item = root.activeSoftwarePresetConfig[i];
            if (item && (item.id === root.activeSoftwarePreset || item.label === root.activeSoftwarePreset || String(item.id).toLowerCase() === nameLower || String(item.label).toLowerCase() === nameLower)) {
                if (item.bands && item.bands.length === 10) {
                    if (JSON.stringify(root.currentSoftwareBands) !== JSON.stringify(item.bands)) {
                        root.currentSoftwareBands = item.bands.slice();
                        root.eqCanvasRepaintRequested();
                    }
                }
                break;
            }
        }
    }

    function setEqMode(mode) {
        if (mode !== "hardware" && mode !== "software") return;
        if (mode === "hardware" && !root.hasHwEq) mode = "software";
        root.eqMode = mode;
        root.saveSetting("eqMode", mode);
        Quickshell.execDetached([root.ctlBin, "eq-mode", mode]);
        if (mode === "software") {
            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Чип переведён в Flat (0 дБ) • 64-bit EQ активен"), "", "tune");
        } else {
            ToastService.showInfo(root.tr("Аппаратный EQ"), root.tr("Активирован DSP гарнитуры (0 мс) • EasyEffects EQ: Обход"), "", "headphones");
        }
        root.eqCanvasRepaintRequested();
    }

    function selectSoftwarePreset(name, shouldSave) {
        if (shouldSave === undefined) shouldSave = true;
        root.activeSoftwarePreset = name;
        Quickshell.execDetached([root.ctlBin, "software-eq", name]);
        if (shouldSave) {
            root.saveSetting("softwareEqPreset", name);
            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Активирован пресет: {name}", { name: root.tr(name) }), "", "tune");
        }

        var foundBands = null;
        var nameLower = (name || "").toLowerCase().trim();
        for (var i = 0; i < root.activeSoftwarePresetConfig.length; i++) {
            var item = root.activeSoftwarePresetConfig[i];
            if (item && (item.id === name || item.label === name || String(item.id).toLowerCase() === nameLower || String(item.label).toLowerCase() === nameLower)) {
                if (item.bands && item.bands.length === 10) {
                    foundBands = item.bands;
                }
                break;
            }
        }

        if (foundBands) {
            root.currentSoftwareBands = foundBands.slice();
            root.eqCanvasRepaintRequested();
        }
    }

    function applyCurrentSoftwareBands() {
        var targetName = root.activeSoftwarePreset || "Custom";
        var bandsCopy = root.currentSoftwareBands.slice();
        var bandsStr = bandsCopy.join(" ");

        Quickshell.execDetached([root.ctlBin, "software-eq-save", targetName, bandsStr]);

        var cfg = root.activeSoftwarePresetConfig.slice();
        var found = false;
        var nameLower = targetName.toLowerCase().trim();
        for (var i = 0; i < cfg.length; i++) {
            var item = Object.assign({}, cfg[i]);
            var itemId = String(item.id || "").toLowerCase().trim();
            var itemLabel = String(item.label || "").toLowerCase().trim();
            if (itemId === nameLower || itemLabel === nameLower) {
                item.bands = bandsCopy.slice();
                cfg[i] = item;
                found = true;
                break;
            }
        }
        if (!found) {
            cfg.push({
                "id": targetName,
                "label": targetName,
                "visible": true,
                "builtin": false,
                "bands": bandsCopy.slice(),
                "defaultBands": bandsCopy.slice()
            });
        }
        SettingsData.setPluginSetting("blacksharkBattery", "softwarePresetConfig", cfg);
        SettingsData.setPluginSetting("blacksharkBattery", "softwareEqPreset", targetName);
        if (root.pluginService && root.pluginService.savePluginData) {
            root.pluginService.savePluginData("blacksharkBattery", "softwarePresetConfig", cfg);
            root.pluginService.savePluginData("blacksharkBattery", "softwareEqPreset", targetName);
        } else if (PluginService && PluginService.savePluginData) {
            PluginService.savePluginData("blacksharkBattery", "softwarePresetConfig", cfg);
            PluginService.savePluginData("blacksharkBattery", "softwareEqPreset", targetName);
        }
        ToastService.showInfo(root.tr("Студийный EQ сохранен"), root.tr("Пресет «{name}» сохранен в EasyEffects", { name: root.tr(targetName) }), "", "check");
    }

    function resetSoftwareBandsToPresetDefault() {
        var def = null;
        var nameLower = (root.activeSoftwarePreset || "").toLowerCase().trim();
        for (var i = 0; i < root.activeSoftwarePresetConfig.length; i++) {
            var item = root.activeSoftwarePresetConfig[i];
            if (item && (item.id === root.activeSoftwarePreset || item.label === root.activeSoftwarePreset || String(item.id).toLowerCase() === nameLower || String(item.label).toLowerCase() === nameLower)) {
                if (item.defaultBands && item.defaultBands.length === 10) {
                    def = item.defaultBands.slice();
                }
                break;
            }
        }
        if (!def) {
            def = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
        }
        root.currentSoftwareBands = def.slice();
        if (root.livePreview && root.eqMode === "software") {
            var cmd = [root.ctlBin, "software-eq-custom"].concat(def.map(String));
            Quickshell.execDetached(cmd);
        }
        root.eqCanvasRepaintRequested();
        ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Сброшено к исходным значениям пресета"), "", "restore");
    }

    function setSoftwareBand(index, db) {
        if (index < 0 || index >= 10) return;
        var clamped = Math.round(Math.max(-15.0, Math.min(15.0, Number(db))) * 2) / 2.0;
        var newBands = root.currentSoftwareBands.slice();
        newBands[index] = clamped;
        root.currentSoftwareBands = newBands;
        if (root.livePreview && root.eqMode === "software") {
            softwareLivePreviewDebounceTimer.restart();
        }
        root.eqCanvasRepaintRequested();
    }

    function isPresetActiveInTray(id, label) {
        var act = (root.activePreset || "").toLowerCase().trim();
        var idLower = (id || "").toLowerCase().trim();
        var labelLower = (label || "").toLowerCase().trim();
        if (act === idLower || act === labelLower) return true;
        var cleanAct = act.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        var cleanId = idLower.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        var cleanLabel = labelLower.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        if (cleanAct === cleanId || cleanAct === cleanLabel) return true;
        if ((cleanAct === "flat" || cleanAct === "flat (0 db)") && (cleanId === "flat" || cleanId === "flat (0 db)")) return true;
        if ((cleanAct === "fps" || cleanAct === "fps (footsteps)" || cleanAct === "fps (шаги)") && (cleanId === "fps (footsteps)" || cleanId === "fps (шаги)" || cleanId === "fps")) return true;
        return false;
    }

    function getPresetIcon(presetId, presetLabel) {
        var s = ((presetId || "") + " " + (presetLabel || "")).toLowerCase();
        if (s.indexOf("autoeq") !== -1 || s.indexOf("harman") !== -1) return "adjust";
        if (s.indexOf("fps") !== -1 || s.indexOf("footstep") !== -1 || s.indexOf("шаги") !== -1) return "directions_walk";
        if (s.indexOf("game") !== -1 || s.indexOf("игра") !== -1 || s.indexOf("cs") !== -1) return "sports_esports";
        if (s.indexOf("movie") !== -1 || s.indexOf("cinema") !== -1 || s.indexOf("кино") !== -1 || s.indexOf("фильм") !== -1) return "movie";
        if (s.indexOf("music") !== -1 || s.indexOf("музык") !== -1 || s.indexOf("vocal") !== -1) return "music_note";
        if (s.indexOf("bass") !== -1 || s.indexOf("бас") !== -1) return "speaker";
        if (s.indexOf("flat") !== -1) return "linear_scale";
        return "equalizer";
    }

    function getSoftwarePresetIcon(presetId, presetLabel) {
        var s = ((presetId || "") + " " + (presetLabel || "")).toLowerCase();
        if (s.indexOf("autoeq") !== -1 || s.indexOf("harman") !== -1) return "adjust";
        if (s.indexOf("fps") !== -1 || s.indexOf("footstep") !== -1 || s.indexOf("шаги") !== -1 || s.indexOf("spatial") !== -1) return "directions_walk";
        if (s.indexOf("game") !== -1 || s.indexOf("игра") !== -1) return "sports_esports";
        if (s.indexOf("movie") !== -1 || s.indexOf("cinema") !== -1 || s.indexOf("immersion") !== -1 || s.indexOf("кино") !== -1) return "movie";
        if (s.indexOf("music") !== -1 || s.indexOf("vocal") !== -1 || s.indexOf("acoustic") !== -1) return "music_note";
        if (s.indexOf("bass") !== -1 || s.indexOf("electronic") !== -1) return "speaker";
        if (s.indexOf("flat") !== -1) return "linear_scale";
        return "tune";
    }

    function syncCurrentBandsFromPresetConfig() {
        var nameLower = (root.activePreset || "").toLowerCase().trim();
        for (var i = 0; i < root.activePresetConfig.length; i++) {
            var item = root.activePresetConfig[i];
            if (item && (item.id === root.activePreset || item.label === root.activePreset || String(item.id).toLowerCase() === nameLower || String(item.label).toLowerCase() === nameLower)) {
                if (item.bands && item.bands.length === 10) {
                    if (JSON.stringify(root.currentBands) !== JSON.stringify(item.bands)) {
                        root.currentBands = item.bands.slice();
                        root.eqCanvasRepaintRequested();
                    }
                }
                break;
            }
        }
    }

    function selectPreset(name, shouldSave) {
        if (shouldSave === undefined) shouldSave = true;
        root.activePreset = name;
        Quickshell.execDetached([root.ctlBin, "eq", name]);
        if (shouldSave) {
            root.saveSetting("hardwareEqPreset", name);
            ToastService.showInfo(root.tr("Эквалайзер (DSP)"), root.tr("Активирован пресет: {name}", { name: root.tr(name) }), "", "tune");
        }

        var foundBands = null;
        var nameLower = (name || "").toLowerCase().trim();
        for (var i = 0; i < root.activePresetConfig.length; i++) {
            var item = root.activePresetConfig[i];
            if (item && (item.id === name || item.label === name || String(item.id).toLowerCase() === nameLower || String(item.label).toLowerCase() === nameLower)) {
                if (item.bands && item.bands.length === 10) {
                    foundBands = item.bands;
                }
                break;
            }
        }

        if (foundBands) {
            root.currentBands = foundBands.slice();
            root.eqCanvasRepaintRequested();
        } else if (nameLower === "flat" || nameLower === "flat (0 db)") {
            root.currentBands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
            root.eqCanvasRepaintRequested();
        } else {
            fetchProfilesProc.running = true;
        }
    }

    function applyCurrentBands() {
        var targetName = root.activePreset || "Custom";
        var bandsCopy = root.currentBands.slice();
        var bandsStr = bandsCopy.join(" ");

        Quickshell.execDetached([root.ctlBin, "eq-save", targetName, bandsStr]);

        var cfg = root.activePresetConfig.slice();
        var found = false;
        var nameLower = targetName.toLowerCase().trim();
        for (var i = 0; i < cfg.length; i++) {
            var item = Object.assign({}, cfg[i]);
            var itemId = String(item.id || "").toLowerCase().trim();
            var itemLabel = String(item.label || "").toLowerCase().trim();
            if (itemId === nameLower || itemLabel === nameLower || (nameLower === "flat" && itemId === "flat")) {
                item.bands = bandsCopy.slice();
                cfg[i] = item;
                found = true;
                break;
            }
        }
        if (!found) {
            cfg.push({
                "id": targetName,
                "label": targetName,
                "visible": true,
                "builtin": false,
                "bands": bandsCopy.slice(),
                "defaultBands": bandsCopy.slice()
            });
        }
        SettingsData.setPluginSetting("blacksharkBattery", "presetConfig", cfg);
        SettingsData.setPluginSetting("blacksharkBattery", "hardwareEqPreset", targetName);
        if (root.pluginService && root.pluginService.savePluginData) {
            root.pluginService.savePluginData("blacksharkBattery", "presetConfig", cfg);
            root.pluginService.savePluginData("blacksharkBattery", "hardwareEqPreset", targetName);
        } else if (PluginService && PluginService.savePluginData) {
            PluginService.savePluginData("blacksharkBattery", "presetConfig", cfg);
            PluginService.savePluginData("blacksharkBattery", "hardwareEqPreset", targetName);
        }
        ToastService.showInfo(root.tr("Эквалайзер сохранен"), root.tr("Пресет «{name}» сохранен в памяти гарнитуры", { name: root.tr(targetName) }), "", "check");
    }

    function resetBandsToPresetDefault() {
        var def = null;
        var nameLower = (root.activePreset || "").toLowerCase().trim();
        for (var i = 0; i < root.activePresetConfig.length; i++) {
            var item = root.activePresetConfig[i];
            if (item && (item.id === root.activePreset || item.label === root.activePreset || String(item.id).toLowerCase() === nameLower || String(item.label).toLowerCase() === nameLower)) {
                if (item.defaultBands && item.defaultBands.length === 10) {
                    def = item.defaultBands.slice();
                }
                break;
            }
        }
        if (!def) {
            def = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        }
        root.currentBands = def.slice();
        if (root.livePreview) {
            var cmd = [root.ctlBin, "eq-custom"].concat(def.map(String));
            Quickshell.execDetached(cmd);
        }
        root.eqCanvasRepaintRequested();
        ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Сброшено к исходным значениям пресета"), "", "restore");
    }

    function resetBandsToZero() {
        resetBandsToPresetDefault();
    }

    function openImportFileDialog() {
        importDialogProc.running = true;
    }

    Timer {
        id: livePreviewDebounceTimer
        interval: 120
        repeat: false
        onTriggered: {
            var cmd = [root.ctlBin, "eq-custom"];
            for (var i = 0; i < 10; i++) {
                cmd.push(String(root.currentBands[i]));
            }
            Quickshell.execDetached(cmd);
        }
    }

    Timer {
        id: softwareLivePreviewDebounceTimer
        interval: 120
        repeat: false
        onTriggered: {
            var cmd = [root.ctlBin, "software-eq-custom"];
            for (var i = 0; i < 10; i++) {
                cmd.push(String(root.currentSoftwareBands[i]));
            }
            Quickshell.execDetached(cmd);
        }
    }

    Process {
        id: importDialogProc
        command: [root.ctlBin, "eq-import-dialog"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var out = (text || "").trim();
                    var s = out.indexOf("{");
                    var e = out.lastIndexOf("}");
                    if (s !== -1 && e > s) {
                        var res = JSON.parse(out.substring(s, e + 1));
                        if (res.success && res.imported && res.imported.length > 0) {
                            ToastService.showInfo(root.tr("Аппаратный EQ"), root.tr("Успешно добавлено профилей: {count}", { count: res.imported.length }), "", "file_download_done");
                            refreshStatusProc.running = true;
                        } else if (res.error_code === "no_file_dialog_tool") {
                            ToastService.showWarning(root.tr("Выбор файла недоступен"), root.tr("Установите zenity, kdialog или PySide6 для диалога импорта"), "", "warning");
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: softwareImportDialogProc
        command: [root.ctlBin, "software-eq-import-dialog"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var out = (text || "").trim();
                    var s = out.indexOf("{");
                    var e = out.lastIndexOf("}");
                    if (s !== -1 && e > s) {
                        var res = JSON.parse(out.substring(s, e + 1));
                        if (res.success && res.imported && res.imported.length > 0) {
                            var cfg = root.activeSoftwarePresetConfig.slice();
                            for (var i = 0; i < res.imported.length; i++) {
                                var imp = res.imported[i];
                                var found = false;
                                for (var j = 0; j < cfg.length; j++) {
                                    if (cfg[j].id.toLowerCase() === imp.name.toLowerCase()) {
                                        found = true;
                                        cfg[j] = Object.assign({}, cfg[j], {
                                            "bands": imp.bands,
                                            "defaultBands": imp.bands.slice()
                                        });
                                        break;
                                    }
                                }
                                if (!found) {
                                    cfg.push({
                                        "id": imp.name,
                                        "label": imp.name,
                                        "visible": true,
                                        "builtin": false,
                                        "bands": imp.bands,
                                        "defaultBands": imp.bands.slice()
                                    });
                                }
                            }
                            root.saveSetting("softwarePresetConfig", cfg);
                            var lastName = res.imported[res.imported.length - 1].name;
                            root.selectSoftwarePreset(lastName);
                            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Успешно добавлено профилей: {count}", { count: res.imported.length }), "", "file_download_done");
                            refreshStatusProc.running = true;
                        } else if (res.error_code === "no_file_dialog_tool") {
                            ToastService.showWarning(root.tr("Выбор файла недоступен"), root.tr("Установите zenity, kdialog или PySide6 для диалога импорта"), "", "warning");
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: fetchProfilesProc
        command: [root.ctlBin, "eq-profiles"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const profiles = JSON.parse(text || "{}");
                    if (profiles[root.activePreset]) {
                        root.currentBands = profiles[root.activePreset].slice();
                        root.eqCanvasRepaintRequested();
                    }
                } catch (e) {}
            }
        }
    }

    function saveSetting(key, val) {
        if (!key) return;
        SettingsData.setPluginSetting("blacksharkBattery", key, val);
        if (root.pluginService && root.pluginService.savePluginData) {
            root.pluginService.savePluginData("blacksharkBattery", key, val);
        } else if (typeof PluginService !== "undefined" && PluginService && PluginService.savePluginData) {
            PluginService.savePluginData("blacksharkBattery", key, val);
        }
    }

    FileView {
        id: eqModeWatcher
        path: root.configDir + "/eq_mode.json"
        watchChanges: true
        onFileChanged: eqModeReloadTimer.restart()
        onLoaded: {
            try {
                var em = JSON.parse(eqModeWatcher.text() || "{}");
                if (em.mode && em.mode !== root.eqMode) {
                    root.eqMode = em.mode;
                    root.saveSetting("eqMode", em.mode);
                }
                if (em.software_preset && em.software_preset !== root.activeSoftwarePreset) {
                    root.activeSoftwarePreset = em.software_preset;
                    root.saveSetting("softwareEqPreset", em.software_preset);
                    root.syncCurrentSoftwareBandsFromPresetConfig();
                }
                if (em.hardware_preset && em.hardware_preset !== root.activePreset) {
                    root.activePreset = em.hardware_preset;
                    root.saveSetting("hardwareEqPreset", em.hardware_preset);
                    root.syncCurrentBandsFromPresetConfig();
                }
                root.eqCanvasRepaintRequested();
            } catch(e) {}
        }
    }
    Timer { id: eqModeReloadTimer; interval: 100; repeat: false; onTriggered: eqModeWatcher.reload() }

    FileView {
        id: eqProfilesWatcher
        path: root.configDir + "/eq_profiles.json"
        watchChanges: true
        onFileChanged: eqProfilesReloadTimer.restart()
        onLoaded: {
            try {
                var profiles = JSON.parse(eqProfilesWatcher.text() || "{}");
                var cfg = root.activePresetConfig.slice();
                var changed = false;
                for (var name in profiles) {
                    if (!profiles.hasOwnProperty(name)) continue;
                    var trimmed = (name || "").trim();
                    var entry = profiles[name];
                    if (!trimmed || !Array.isArray(entry) || entry.length !== 10) continue;
                    var found = false;
                    for (var i = 0; i < cfg.length; i++) {
                        if (String(cfg[i].id || "").toLowerCase() === trimmed.toLowerCase()) {
                            found = true;
                            if (JSON.stringify(cfg[i].bands) !== JSON.stringify(entry)) {
                                cfg[i] = Object.assign({}, cfg[i], {
                                    "bands": entry.slice(),
                                    "defaultBands": entry.slice()
                                });
                                changed = true;
                            }
                            break;
                        }
                    }
                    if (!found) {
                        cfg.push({
                            "id": trimmed,
                            "label": trimmed,
                            "visible": true,
                            "builtin": false,
                            "bands": entry.slice(),
                            "defaultBands": entry.slice()
                        });
                        changed = true;
                    }
                }
                if (changed) {
                    root.saveSetting("presetConfig", cfg);
                }
                root.syncCurrentBandsFromPresetConfig();
            } catch(e) {}
        }
    }
    Timer { id: eqProfilesReloadTimer; interval: 100; repeat: false; onTriggered: eqProfilesWatcher.reload() }

    FileView {
        id: softwareProfilesWatcher
        path: root.configDir + "/software_eq_profiles.json"
        watchChanges: true
        onFileChanged: softwareProfilesReloadTimer.restart()
        onLoaded: {
            try {
                var profiles = JSON.parse(softwareProfilesWatcher.text() || "{}");
                var cfg = root.activeSoftwarePresetConfig.slice();
                var changed = false;
                for (var name in profiles) {
                    if (!profiles.hasOwnProperty(name)) continue;
                    var trimmed = (name || "").trim();
                    if (!trimmed) continue;

                    var entry = profiles[name];
                    var profBands = null;
                    var profPreamp = 0.0;
                    var profParametric = null;
                    if (Array.isArray(entry) && entry.length === 10) {
                        profBands = entry.slice();
                    } else if (entry && typeof entry === "object") {
                        if (Array.isArray(entry.bands) && entry.bands.length === 10) {
                            profBands = entry.bands.slice();
                        }
                        if (entry.preamp !== undefined) {
                            profPreamp = Number(entry.preamp);
                        }
                        if (Array.isArray(entry.parametric_bands)) {
                            profParametric = entry.parametric_bands.slice();
                        }
                    }
                    if (!profBands) continue;

                    var found = false;
                    for (var i = 0; i < cfg.length; i++) {
                        if (cfg[i].id.toLowerCase() === trimmed.toLowerCase()) {
                            found = true;
                            var bandsDiffer = JSON.stringify(cfg[i].bands) !== JSON.stringify(profBands);
                            var preampDiffer = cfg[i].preamp !== profPreamp;
                            var paramDiffer = JSON.stringify(cfg[i].parametricBands) !== JSON.stringify(profParametric);
                            if (bandsDiffer || preampDiffer || paramDiffer) {
                                var updated = Object.assign({}, cfg[i], {
                                    "bands": profBands.slice(),
                                    "defaultBands": profBands.slice(),
                                    "preamp": profPreamp
                                });
                                if (profParametric) updated.parametricBands = profParametric.slice();
                                cfg[i] = updated;
                                changed = true;
                            }
                            break;
                        }
                    }
                    if (!found) {
                        var newSwPreset = {
                            "id": trimmed,
                            "label": trimmed,
                            "visible": true,
                            "builtin": false,
                            "bands": profBands.slice(),
                            "defaultBands": profBands.slice(),
                            "preamp": profPreamp
                        };
                        if (profParametric) newSwPreset.parametricBands = profParametric.slice();
                        cfg.push(newSwPreset);
                        changed = true;
                    }
                }
                if (changed) {
                    root.saveSetting("softwarePresetConfig", cfg);
                }
            } catch(e) {}
        }
    }
    Timer { id: softwareProfilesReloadTimer; interval: 100; repeat: false; onTriggered: softwareProfilesWatcher.reload() }

    FileView {
        id: activePresetWatcher
        path: root.configDir + "/active_preset.txt"
        watchChanges: true
        onFileChanged: activePresetReloadTimer.restart()
        onLoaded: {
            var txt = (activePresetWatcher.text() || "").trim();
            if (txt && root.activePreset !== txt) {
                root.activePreset = txt;
                root.syncCurrentBandsFromPresetConfig();
                root.saveSetting("hardwareEqPreset", txt);
            }
        }
    }
    Timer { id: activePresetReloadTimer; interval: 100; repeat: false; onTriggered: activePresetWatcher.reload() }

    FileView {
        id: spatialWatcher
        path: root.configDir + "/spatial.json"
        watchChanges: true
        onFileChanged: spatialReloadTimer.restart()
        onLoaded: {
            try {
                var sp = JSON.parse(spatialWatcher.text() || "{}");
                if (sp.enabled !== undefined && root.spatialActive !== sp.enabled) {
                    root.spatialActive = sp.enabled;
                    root.saveSetting("spatialAudioEnabled", sp.enabled);
                }
                if (sp.profile && root.spatialProfile !== sp.profile) {
                    root.spatialProfile = sp.profile;
                    root.saveSetting("spatialProfile", sp.profile);
                }
            } catch(e) {}
        }
    }
    Timer { id: spatialReloadTimer; interval: 100; repeat: false; onTriggered: spatialWatcher.reload() }

    FileView {
        id: bassBoostWatcher
        path: root.configDir + "/bass_boost.json"
        watchChanges: true
        onFileChanged: bassBoostReloadTimer.restart()
        onLoaded: {
            try {
                var bb = JSON.parse(bassBoostWatcher.text() || "{}");
                if (bb.enabled !== undefined && root.bassBoostActive !== bb.enabled) {
                    root.bassBoostActive = bb.enabled;
                    root.saveSetting("bassBoostEnabled", bb.enabled);
                }
            } catch(e) {}
        }
    }
    Timer { id: bassBoostReloadTimer; interval: 100; repeat: false; onTriggered: bassBoostWatcher.reload() }

    FileView {
        id: voiceClarityWatcher
        path: root.configDir + "/voice_clarity.json"
        watchChanges: true
        onFileChanged: voiceClarityReloadTimer.restart()
        onLoaded: {
            try {
                var vc = JSON.parse(voiceClarityWatcher.text() || "{}");
                if (vc.enabled !== undefined && root.voiceClarityActive !== vc.enabled) {
                    root.voiceClarityActive = vc.enabled;
                    root.saveSetting("voiceClarityEnabled", vc.enabled);
                }
            } catch(e) {}
        }
    }
    Timer { id: voiceClarityReloadTimer; interval: 100; repeat: false; onTriggered: voiceClarityWatcher.reload() }

    FileView {
        id: soundNormWatcher
        path: root.configDir + "/sound_normalization.json"
        watchChanges: true
        onFileChanged: soundNormReloadTimer.restart()
        onLoaded: {
            try {
                var sn = JSON.parse(soundNormWatcher.text() || "{}");
                if (sn.enabled !== undefined && root.soundNormActive !== sn.enabled) {
                    root.soundNormActive = sn.enabled;
                    root.saveSetting("soundNormalizationEnabled", sn.enabled);
                }
            } catch(e) {}
        }
    }
    Timer { id: soundNormReloadTimer; interval: 100; repeat: false; onTriggered: soundNormWatcher.reload() }

    FileView {
        id: sidetoneWatcher
        path: root.configDir + "/sidetone.json"
        watchChanges: true
        onFileChanged: sidetoneReloadTimer.restart()
        onLoaded: {
            try {
                var st = JSON.parse(sidetoneWatcher.text() || "{}");
                if (st.enabled !== undefined && root.sidetoneEnabled !== st.enabled) {
                    root.sidetoneEnabled = st.enabled;
                    root.saveSetting("sidetoneEnabled", st.enabled);
                }
                if (st.level !== undefined && root.sidetoneLevel !== st.level) {
                    root.sidetoneLevel = st.level;
                    root.saveSetting("sidetoneLevel", st.level);
                }
            } catch(e) {}
        }
    }
    Timer { id: sidetoneReloadTimer; interval: 100; repeat: false; onTriggered: sidetoneWatcher.reload() }

    FileView {
        id: audioTargetWatcher
        path: root.configDir + "/audio_target.json"
        watchChanges: true
        onFileChanged: audioTargetReloadTimer.restart()
        onLoaded: {
            try {
                var at = JSON.parse(audioTargetWatcher.text() || "{}");
                if (at.sink !== undefined && at.sink !== root.targetAudioSink) {
                    root.targetAudioSink = at.sink;
                    refreshStatusProc.running = true;
                }
            } catch(e) {}
        }
    }
    Timer { id: audioTargetReloadTimer; interval: 150; repeat: false; onTriggered: { audioTargetWatcher.reload(); refreshStatusProc.running = true; } }

    // Refresh hardware state from blackshark-ctl
    Process {
        id: refreshStatusProc
        command: [root.ctlBin, "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text || "{}");
                    if (data.device) {
                        if (data.device.series) root.deviceSeries = data.device.series;
                        if (data.device.name) root.deviceName = data.device.name;
                        root.deviceTransport = data.device.transport || "";
                        const caps = data.device.capabilities || {};
                        root.hasBattery = caps.battery !== false;
                        root.hasHwEq = caps.hw_eq !== false;
                        root.hwEqMin = caps.hw_eq_min !== undefined ? caps.hw_eq_min : -9;
                        root.hwEqMax = caps.hw_eq_max !== undefined ? caps.hw_eq_max : 6;
                        if (!root.hasBattery) {
                            root.devicePresentNoBattery = !!data.connected;
                        } else {
                            root.devicePresentNoBattery = false;
                        }
                    }
                    if (data.audio_target && data.audio_target.sink)
                        root.targetAudioSink = data.audio_target.sink;
                    if (headsetDev === null && data.battery !== undefined && data.battery !== null) {
                        root.fallbackLevel = data.connected ? Number(data.battery) : -1;
                    } else if (headsetDev === null && (!data.connected || data.battery === undefined || data.battery === null)) {
                        root.fallbackLevel = -1;
                    }
                    if (data.charging !== undefined)
                        root.fallbackCharging = data.charging;
                    if (data.eq_mode)
                        root.eqMode = root.hasHwEq ? data.eq_mode : "software";
                    if (data.active_software_preset)
                        root.activeSoftwarePreset = data.active_software_preset;
                    if (data.software_eq_bands && data.software_eq_bands.length === 10)
                        root.currentSoftwareBands = data.software_eq_bands.slice();
                    if (data.eq_bands && data.eq_bands.length === 10) {
                        root.currentBands = data.eq_bands.slice();
                        root.eqCanvasRepaintRequested();
                    }
                } catch (e) {}
            }
        }
    }

    property double _lastSyncMs: 0

    Timer {
        id: syncDebounceTimer
        interval: 600
        repeat: false
        onTriggered: {
            root._lastSyncMs = Date.now();
            Quickshell.execDetached([root.ctlBin, "sync"]);
        }
    }

    Component.onCompleted: {
        loadTraySectionsConfig();
        refreshStatusProc.running = true;
        syncDebounceTimer.restart();
        startupDeferredTimer.start();
    }

    Timer {
        id: startupDeferredTimer
        interval: 3500
        repeat: false
        onTriggered: {
            if (root._lastSyncMs === 0) {
                syncDebounceTimer.restart();
            }
            if (root.isConnected) {
                refreshStatusProc.running = true;
            }
        }
    }

    onIsConnectedChanged: {
        if (root.isConnected) {
            if (Date.now() - root._lastSyncMs > 2500) {
                syncDebounceTimer.restart();
            }
            refreshStatusProc.running = true;
        }
    }

    onInteractionActiveChanged: {
        if (root.interactionActive) {
            refreshStatusProc.running = true;
        }
    }

    // Smart notifications with hysteresis suppression
    property bool warnedLow: false
    property bool warnedCritical: false
    property bool warnedFullCharge: false

    onBatteryLevelChanged: {
        if (!root.hasBattery || !root.isConnected) {
            warnedLow = false;
            warnedCritical = false;
            warnedFullCharge = false;
            return;
        }

        // Full charge notification
        if (root.isCharging && root.batteryLevel >= 100) {
            if (!warnedFullCharge && root.notifyFullCharge) {
                warnedFullCharge = true;
                ToastService.showInfo(root.deviceName, root.tr("Аккумулятор полностью заряжен (100%). Кабель можно отключить"), "", "battery_charging_full");
                Quickshell.execDetached(["dms", "notify", "-u", "normal", "-i", "battery-full-charged", root.deviceName, root.tr("Аккумулятор полностью заряжен (100%). Кабель можно отключить")]);
                if (root.playSoundAlert)
                    AudioService.playNormalNotificationSound();
            }
        } else if (root.batteryLevel < 98) {
            warnedFullCharge = false;
        }

        if (root.isCharging) {
            warnedLow = false;
            warnedCritical = false;
            return;
        }

        // Low / Critical thresholds
        if (root.batteryLevel > root.lowThreshold) {
            warnedLow = false;
            warnedCritical = false;
        } else if (root.batteryLevel > root.criticalThreshold) {
            warnedCritical = false;
            if (!warnedLow && root.batteryLevel > 0) {
                warnedLow = true;
                ToastService.showWarning(root.deviceName + ": " + root.batteryLevel + "%", root.tr("Низкий уровень заряда (осталось {time})", { time: root.heavyTimeText }));
                Quickshell.execDetached(["dms", "notify", "-u", "normal", "-i", "audio-headset", root.deviceName + ": " + root.batteryLevel + "%", root.tr("Низкий уровень заряда (осталось {time})", { time: root.heavyTimeText })]);
                if (root.playSoundAlert)
                    AudioService.playNormalNotificationSound();
            }
        } else if (root.batteryLevel > 0 && root.batteryLevel <= root.criticalThreshold) {
            if (!warnedCritical) {
                warnedCritical = true;
                warnedLow = true;
                ToastService.showError(root.deviceName + ": " + root.batteryLevel + "%", root.tr("Критический уровень! Подключите кабель питания"));
                Quickshell.execDetached(["dms", "notify", "-u", "critical", "-i", "battery-caution", root.deviceName + ": " + root.batteryLevel + "%", root.tr("Критический заряд! Подключите кабель питания")]);
                if (root.playSoundAlert)
                    AudioService.playCriticalNotificationSound();
            }
        }
    }

    Timer {
        id: fallbackWatchdog
        interval: root.interactionActive ? 15000 : 45000
        running: headsetDev === null
        repeat: true
        triggeredOnStart: false
        onTriggered: {
            if (headsetDev === null) {
                refreshStatusProc.running = true;
            }
        }
    }

    // --- DankBar Horizontal Pill Component ---
    horizontalBarPill: Component {
        Item {
            implicitWidth: pillRow.implicitWidth
            implicitHeight: root.widgetThickness

            Row {
                id: pillRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingXS

                DIcon {
                    name: (root.showMicStatusInTray && root.isMicMuted) ? "mic_off" : root.barIcon
                    size: root.iconSize
                    color: (root.showMicStatusInTray && root.isMicMuted) ? Theme.error : root.barColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    visible: root.showBatteryPercentInTray
                    text: {
                        if (!root.isConnected || !root.hasBattery || root.batteryLevel < 0)
                            return "RHS";
                        return root.batteryLevel + "%";
                    }
                    font.pixelSize: root.textSize
                    font.weight: Font.Medium
                    color: root.barColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    visible: root.hasBattery && root.showEstimatedTimeInTray && root.isConnected && !root.isCharging && root.heavyTimeText !== ""
                    text: root.heavyTimeText
                    font.pixelSize: root.textSize - 2
                    color: root.batteryLevel <= root.lowThreshold ? root.barColor : Theme.surfaceTextAlpha
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.MiddleButton
                onClicked: {
                    AudioService.toggleMicMute();
                    ToastService.showInfo(
                        root.tr("Микрофон гарнитуры"),
                        (AudioService.source && AudioService.source.audio && AudioService.source.audio.muted) ? root.tr("Заглушен (Muted)") : root.tr("Активен (Включен)"),
                        "",
                        (AudioService.source && AudioService.source.audio && AudioService.source.audio.muted) ? "mic_off" : "mic"
                    );
                }
            }
        }
    }

    // --- DankBar Popout Content (Deterministic Modular Layout Driven by Config) ---
    popoutContent: Component {
        PopoutComponent {
            id: popupRoot
            width: parent ? parent.width : (root.popoutWidth - 24)
            headerText: root.deviceName
            detailsText: {
                if (!root.isConnected)
                    return root.tr("Гарнитура не подключена");
                var trLabel = root.deviceTransport || "2.4 GHz";
                if (root.hasBattery && root.batteryLevel >= 0) {
                    return trLabel + " • " + root.batteryLevel + "%" + (root.heavyTimeText !== "" ? (" • " + root.heavyTimeText) : "");
                }
                return trLabel + " • " + root.tr("Подключено");
            }

            headerActions: Component {
                Item {
                    implicitWidth: settingsBtn.implicitWidth + Theme.spacingS
                    implicitHeight: settingsBtn.implicitHeight

                    DIconButton {
                        id: settingsBtn
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "settings"
                        size: "s"
                        variant: "standard"
                        tooltipText: root.tr("Настройки RHS (Razer Headset Studio)")
                        onClicked: {
                            if (popupRoot.closePopout) popupRoot.closePopout();
                            Quickshell.execDetached(["dms", "ipc", "call", "settings", "openWith", "plugin:blacksharkBattery"]);
                        }
                    }
                }
            }

            Item {
                id: bodyContainer
                width: parent.width
                property var sections: root.activeTraySectionsConfig
                property real calculatedHeight: 0
                implicitHeight: calculatedHeight
                height: calculatedHeight
                clip: true

                readonly property var itemsMap: ({
                    "batteryBar": sec_batteryBar,
                    "sinkWarning": sec_sinkWarning,
                    "volumeControl": sec_volumeControl,
                    "enhancements": sec_enhancements,
                    "sidetone": sec_sidetone,
                    "eqSection": sec_eqSection,
                    "easyEffects": sec_easyEffects
                })

                function relayout() {
                    var curY = 0;
                    var gap = Theme.spacingS;
                    var secList = sections || [];

                    for (var k in itemsMap) {
                        itemsMap[k].visible = false;
                    }

                    for (var i = 0; i < secList.length; i++) {
                        var conf = secList[i];
                        if (!conf || !conf.id) continue;
                        if (conf.visible === false) continue;

                        var it = itemsMap[conf.id];
                        if (it && it.shouldShow) {
                            it.visible = true;
                            it.y = curY;
                            curY += it.height + gap;
                        }
                    }

                    calculatedHeight = curY > 0 ? (curY - gap) : 0;
                }

                Component.onCompleted: relayout()
                onSectionsChanged: relayout()

                Connections {
                    target: root
                    function onIsConnectedChanged() { bodyContainer.relayout(); }
                    function onHasBatteryChanged() { bodyContainer.relayout(); }
                    function onIsHeadsetActiveSinkChanged() { bodyContainer.relayout(); }
                    function onBatteryLevelChanged() { bodyContainer.relayout(); }
                    function onTraySectionsConfigChanged() { bodyContainer.relayout(); }
                }

        // 1. Полоса заряда аккумулятора
        Item {
            id: sec_batteryBar
            width: parent.width
            implicitHeight: 8
            height: implicitHeight
            readonly property bool shouldShow: root.hasBattery && root.isConnected && root.batteryLevel >= 0
            onHeightChanged: bodyContainer.relayout()
            Rectangle {
                anchors.fill: parent
                radius: 4
                color: Theme.surfaceContainerHighest
                clip: true

                Rectangle {
                    id: batteryFill
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(0, Math.min(parent.width, Math.round(parent.width * (root.batteryLevel / 100.0))))
                    radius: 4
                    color: {
                        if (root.isCharging) return Theme.info;
                        if (root.batteryLevel <= root.criticalThreshold) return Theme.error;
                        if (root.batteryLevel <= root.lowThreshold) return root.colorWarning;
                        return Theme.primary;
                    }

                    Behavior on width {
                        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                    }
                }
            }

        }

        // 2. Предупреждение о перенаправлении аудиопотока
        Rectangle {
            id: sec_sinkWarning
            width: parent.width
            implicitHeight: 38
            height: implicitHeight
            radius: Theme.cornerRadius
            color: Theme.surfaceContainer
            border.color: Theme.error
            border.width: 1
            readonly property bool shouldShow: root.isConnected && !root.isHeadsetActiveSink
            onHeightChanged: bodyContainer.relayout()
            Row {
                anchors.fill: parent
                anchors.leftMargin: Theme.spacingS
                anchors.rightMargin: Theme.spacingS
                spacing: Theme.spacingS

                DIcon {
                    name: "volume_off"
                    size: Theme.fontSizeSmall
                    color: Theme.error
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    text: root.tr("Звук идет не в гарнитуру")
                    font.pixelSize: Theme.fontSizeSmall - 1
                    color: Theme.surfaceVariantText
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - btnSwitchSink.width - 40
                    elide: Text.ElideRight
                }

                DButton {
                    id: btnSwitchSink
                    text: root.tr("В гарнитуру")
                    variant: "filled"
                    buttonHeight: Theme.buttonHeightXS
                    onClicked: root.switchAudioToHeadset()
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

        }

        // 3. Управление громкостью наушников и мутом микрофона
        Rectangle {
            id: sec_volumeControl
            width: parent.width
            implicitHeight: audioRow.implicitHeight + Theme.spacingS * 2
            height: implicitHeight
            radius: Theme.cornerRadius
            color: Theme.surfaceContainer
            readonly property bool shouldShow: true
            onHeightChanged: bodyContainer.relayout()
            Column {
                id: audioRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingS
                spacing: Theme.spacingXS

                Row {
                    width: parent.width
                    spacing: Theme.spacingS

                    DIcon {
                        name: AudioService.volumeIcon(root.currentVolume, root.isSinkMuted)
                        size: Theme.fontSizeMedium
                        color: Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                        MouseArea {
                            anchors.fill: parent
                            onClicked: AudioService.toggleMute()
                        }
                    }

                    DSlider {
                        width: parent.width - 90
                        size: "s"
                        minimum: 0
                        maximum: 100
                        value: Math.round(root.currentVolume * 100)
                        onSliderValueChanged: val => AudioService.setVolume(val)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    StyledText {
                        text: Math.round(root.currentVolume * 100) + "%"
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                        width: 36
                        horizontalAlignment: Text.AlignRight
                    }
                }

                DButton {
                    width: parent.width
                    text: root.isMicMuted ? root.tr("Микрофон заглушен (Muted)") : root.tr("Микрофон активен (Говорите)")
                    iconName: root.isMicMuted ? "mic_off" : "mic"
                    variant: root.isMicMuted ? "filled" : "tonal"
                    danger: root.isMicMuted
                    buttonHeight: Theme.buttonHeightXS
                    onClicked: AudioService.toggleMicMute()
                }
            }

        }

        // 4. Улучшения звука гарнитуры (Synapse Quick Toggles)
        Rectangle {
            id: sec_enhancements
            width: parent.width
            implicitHeight: enhCol.implicitHeight + Theme.spacingS * 2
            height: implicitHeight
            radius: Theme.cornerRadius
            color: Theme.surfaceContainer
            readonly property bool shouldShow: true
            onHeightChanged: bodyContainer.relayout()
            Column {
                id: enhCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingS
                spacing: Theme.spacingXS

                Item {
                    width: parent.width
                    implicitHeight: 24

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS

                        DIcon {
                            name: "auto_fix_high"
                            size: Theme.fontSizeSmall
                            color: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: root.tr("Улучшения звука (Synapse)")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: Theme.spacingXS

                    DButton {
                        width: (parent.width - Theme.spacingXS * 3) / 4
                        text: "Bass"
                        iconName: "graphic_eq"
                        variant: root.bassBoostActive ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.toggleBassBoost()
                    }

                    DButton {
                        width: (parent.width - Theme.spacingXS * 3) / 4
                        text: "Clarity"
                        iconName: "record_voice_over"
                        variant: root.voiceClarityActive ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.toggleVoiceClarity()
                    }

                    DButton {
                        width: (parent.width - Theme.spacingXS * 3) / 4
                        text: "Normal"
                        iconName: "compress"
                        variant: root.soundNormActive ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.toggleSoundNormalization()
                    }

                    DButton {
                        width: (parent.width - Theme.spacingXS * 3) / 4
                        text: "Spatial"
                        iconName: "surround_sound"
                        variant: root.spatialActive ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.toggleSpatialAudio()
                    }
                }
            }

        }

        // 5. Самопрослушивание микрофона (Hardware Sidetone)
        Rectangle {
            id: sec_sidetone
            width: parent.width
            implicitHeight: sideCol.implicitHeight + Theme.spacingS * 2
            height: implicitHeight
            radius: Theme.cornerRadius
            color: Theme.surfaceContainer
            readonly property bool shouldShow: true
            onHeightChanged: bodyContainer.relayout()
            Column {
                id: sideCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingS
                spacing: Theme.spacingS

                Item {
                    width: parent.width
                    implicitHeight: 24

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS

                        DIcon {
                            name: "hearing"
                            size: Theme.fontSizeSmall
                            color: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: root.tr("Самопрослушивание")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    DButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.sidetoneEnabled ? root.tr("Вкл") : root.tr("Выкл")
                        variant: root.sidetoneEnabled ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.toggleSidetone()
                    }
                }

                Row {
                    width: parent.width
                    spacing: Theme.spacingS
                    visible: root.sidetoneEnabled

                    StyledText {
                        text: root.tr("Громкость:")
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DSlider {
                        width: parent.width - 120
                        size: "s"
                        minimum: 0
                        maximum: 15
                        value: root.sidetoneLevel
                        onSliderValueChanged: val => root.setSidetoneLevel(Math.round(val))
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    StyledText {
                        text: root.sidetoneLevel + "/15"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }

        }

        // 6. Двухрежимный эквалайзер: Аппаратный (Чип) и Студийный (EasyEffects)
        Rectangle {
            id: sec_eqSection
            width: parent.width
            implicitHeight: eqCol.implicitHeight + Theme.spacingS * 2
            height: implicitHeight
            radius: Theme.cornerRadius
            color: Theme.surfaceContainer
            readonly property bool shouldShow: true
            onHeightChanged: bodyContainer.relayout()
            Column {
                id: eqCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingS
                spacing: Theme.spacingS

                // EQ Header Bar
                Item {
                    width: parent.width
                    implicitHeight: 28

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS

                        DIcon {
                            name: "tune"
                            size: Theme.fontSizeSmall
                            color: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: root.tr("Эквалайзер")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: (root.eqMode === "hardware") ? ("(" + root.tr(root.activePreset) + ")") : ("(" + root.tr(root.activeSoftwarePreset) + ")")
                            font.pixelSize: Theme.fontSizeSmall - 1
                            color: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    DButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: root.isEqExpanded ? "expand_less" : "expand_more"
                        variant: "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.isEqExpanded = !root.isEqExpanded
                    }
                }

                // Вкладки режимов EQ (Аппаратный чип / Студийный EasyEffects)
                Row {
                    width: parent.width
                    spacing: Theme.spacingXS
                    visible: root.hasHwEq

                    DButton {
                        width: Math.floor((parent.width - Theme.spacingXS) / 2)
                        text: root.tr("Чип (0 мс)")
                        iconName: "memory"
                        variant: (root.eqMode === "hardware") ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.setEqMode("hardware")
                    }

                    DButton {
                        width: Math.floor((parent.width - Theme.spacingXS) / 2)
                        text: root.tr("Студийный 64-bit")
                        iconName: "equalizer"
                        variant: (root.eqMode === "software") ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.setEqMode("software")
                    }
                }

                // Статус-бейдж взаимного исключения
                Item {
                    width: parent.width
                    implicitHeight: 18
                    height: 18
                    clip: true

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: (root.hasHwEq && root.eqMode === "hardware")
                                ? root.tr("Чип: 10 полос (0 мс) • EasyEffects EQ: Обход")
                                : (root.hasHwEq ? root.tr("Чип: Flat (0 дБ) • EasyEffects EQ активен") : root.tr("Режим: Студийный 64-bit EQ (EasyEffects)"))
                            font.pixelSize: Theme.fontSizeXSmall
                            color: Theme.surfaceVariantText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                // Preset Pills Row (Configurable order & visibility)
                Flickable {
                    width: parent.width
                    height: 32
                    implicitHeight: 32
                    contentWidth: presetsRow.implicitWidth
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: presetsRow
                        spacing: Theme.spacingXS

                        Repeater {
                            model: (root.hasHwEq && root.eqMode === "hardware") ? root.visiblePresets : root.visibleSoftwarePresets

                            delegate: DButton {
                                text: {
                                    var lbl = modelData.label ? modelData.label : modelData.id;
                                    var cleanLbl = (lbl || "").replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
                                    return root.tr(cleanLbl);
                                }
                                iconName: (root.hasHwEq && root.eqMode === "hardware")
                                    ? root.getPresetIcon(modelData.id, modelData.label)
                                    : root.getSoftwarePresetIcon(modelData.id, modelData.label)
                                variant: (root.hasHwEq && root.eqMode === "hardware")
                                    ? (root.isPresetActiveInTray(modelData.id, modelData.label) ? "filled" : "tonal")
                                    : (root.isSoftwarePresetActiveInTray(modelData.id, modelData.label) ? "filled" : "tonal")
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: {
                                    if (root.hasHwEq && root.eqMode === "hardware") {
                                        root.selectPreset(modelData.id);
                                    } else {
                                        root.selectSoftwarePreset(modelData.id);
                                    }
                                }
                            }
                        }

                        DButton {
                            text: root.tr("Импорт EQ...")
                            iconName: "file_open"
                            variant: "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            onClicked: {
                                if (root.hasHwEq && root.eqMode === "hardware") {
                                    root.openImportFileDialog();
                                } else {
                                    softwareImportDialogProc.running = true;
                                }
                            }
                        }
                    }
                }

                // Expanded EQ Controls: Sliders + Smooth Curve
                Column {
                    width: parent.width
                    spacing: Theme.spacingXS
                    visible: root.isEqExpanded

                    Item {
                        width: parent.width
                        implicitHeight: 32

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingXS

                            DButton {
                                text: root.livePreview ? root.tr("Предпросмотр: Вкл") : root.tr("Предпросмотр: Выкл")
                                iconName: root.livePreview ? "check_box" : "check_box_outline_blank"
                                variant: root.livePreview ? "filled" : "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.livePreview = !root.livePreview
                            }

                            DButton {
                                text: root.tr("Сброс")
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: {
                                    if (root.eqMode === "hardware") {
                                        root.resetBandsToPresetDefault();
                                    } else {
                                        root.resetSoftwareBandsToPresetDefault();
                                    }
                                }
                            }
                        }

                        DButton {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.tr("Сохранить")
                            iconName: "save"
                            variant: "filled"
                            buttonHeight: Theme.buttonHeightXS
                            onClicked: {
                                if (root.eqMode === "hardware") {
                                    root.applyCurrentBands();
                                } else {
                                    root.applyCurrentSoftwareBands();
                                }
                            }
                        }
                    }

                    Loader {
                        id: eqCurveLoader
                        width: parent.width
                        height: 120
                        active: root.isEqExpanded
                        source: Qt.resolvedUrl("EqCurveEditor.qml")

                        readonly property bool isHw: (root.hasHwEq && root.eqMode === "hardware")

                        Binding { target: eqCurveLoader.item; property: "showBackground"; value: false; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "topY"; value: 18; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "trackHeight"; value: 74; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "repaintEnabled"; value: root.isEqExpanded; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "minDb"; value: eqCurveLoader.isHw ? root.hwEqMin : -15.0; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "maxDb"; value: eqCurveLoader.isHw ? root.hwEqMax : 15.0; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "integerMode"; value: eqCurveLoader.isHw; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "bands"; value: eqCurveLoader.isHw ? root.currentBands : root.currentSoftwareBands; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "freqLabels"; value: root.bandFreqs; when: eqCurveLoader.status === Loader.Ready }

                        Connections {
                            target: eqCurveLoader.item
                            ignoreUnknownSignals: true
                            function onBandEdited(bandIndex, dbVal) {
                                root.setBand(bandIndex, dbVal);
                            }
                        }

                        Connections {
                            target: root
                            function onEqCanvasRepaintRequested() {
                                if (eqCurveLoader.item) eqCurveLoader.item.requestCurvePaint();
                            }
                        }
                    }
                }
            }

        }

        // 7. Кнопка запуска EasyEffects
        DButton {
            id: sec_easyEffects
            width: parent.width
            text: "EasyEffects"
            iconName: "tune"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightS
            implicitHeight: buttonHeight
            height: implicitHeight
            readonly property bool shouldShow: true
            onHeightChanged: bodyContainer.relayout()
            onClicked: Quickshell.execDetached([root.ctlBin, "open-easyeffects"])
        }
            }
        }
    }
}
