import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "blacksharkBattery"

    // User home directory, plugin directory, and config path (100% portable)
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configDir: homeDir + "/.config/blackshark"
    readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
    readonly property string ctlBin: pluginDir + "/bin/blackshark-ctl"

    // Localization (shared LocaleHelper.qml)
    LocaleHelper {
        id: i18n
        pluginId: root.pluginId || "blacksharkBattery"
        fallbackLanguage: root.loadValue("language", "auto")
    }
    property alias _savedLangFromFile: i18n.savedLangFromFile
    readonly property string sysLocale: i18n.sysLocale
    readonly property string languageMode: i18n.languageMode
    readonly property string activeLang: i18n.activeLang
    function resolveLang(mode) { return i18n.resolveLang(mode); }
    function getLanguageDisplayName(langId) { return i18n.getLanguageDisplayName(langId); }
    function tr(key, params) { return i18n.tr(key, params); }

    signal softwareCanvasRepaintRequested()
    signal micCanvasRepaintRequested()

    property alias importDialogProc: importDialogProc
    property alias softwareImportDialogProc: softwareImportDialogProc
    property alias syncFromEEProc: syncFromEEProc
    property alias micImportDialogProc: micImportDialogProc
    property alias syncFromEEMicProc: syncFromEEMicProc


    property int selectedTab: 0
    property string deviceSeries: "blackshark"
    property string deviceName: "Razer BlackShark"
    property string deviceTransport: ""
    property bool devicePresent: false
    property bool hasBattery: true
    property bool hasHwEq: true
    property bool hasDongleLed: true
    property bool hasSleepTimer: true
    property bool hasDnd: true
    property bool hasHaptics: false
    property bool hasGameChatMix: false
    property int hwEqMin: -9
    property int hwEqMax: 6
    property var audioSinksList: []
    property var audioSourcesList: []
    property string targetAudioSink: "auto"
    property string targetAudioSource: "auto"
    property bool sysNeedsAttention: false
    property string sysDistroName: ""
    property string sysDistroFamily: ""
    property var sysMissingKeys: []
    property string sysInstallCommand: ""
    property string sysUdevCommand: ""
    property bool sysUdevOk: true
    property string sysEasyEffectsBackend: "native"
    property bool sysSystemdUser: true

    function copyCommand(cmdText) {
        if (!cmdText) return;
        Quickshell.execDetached(["dms", "clipboard", "copy", cmdText]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Команда скопирована"), cmdText, "", "content_copy");
        }
    }

    function refreshDeviceAndAudioLists() {
        settingsStatusProc.running = true;
        audioDevicesProc.running = true;
    }

    function setAudioTarget(sinkName, sourceName) {
        var s = sinkName || "auto";
        var src = sourceName !== undefined ? sourceName : root.targetAudioSource;
        root.targetAudioSink = s;
        root.targetAudioSource = src;
        Quickshell.execDetached([root.ctlBin, "audio-target", s, src]);
        deviceRefreshDelayTimer.restart();
    }

    Timer {
        id: deviceRefreshDelayTimer
        interval: 250
        repeat: false
        onTriggered: root.refreshDeviceAndAudioLists()
    }

    Process {
        id: settingsStatusProc
        command: [root.ctlBin, "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse((text || "").trim());
                    if (data.device) {
                        root.deviceSeries = data.device.series || "blackshark";
                        root.deviceName = data.device.name || "Razer BlackShark";
                        root.deviceTransport = data.device.transport || "";
                        root.devicePresent = !!data.device.present || !!data.connected;
                        var caps = data.device.capabilities || {};
                        root.hasBattery = caps.battery !== false;
                        root.hasHwEq = caps.hw_eq !== false;
                        root.hasDongleLed = caps.dongle_led !== false;
                        root.hasSleepTimer = caps.sleep_timer !== false;
                        root.hasDnd = caps.dnd !== false;
                        root.hasHaptics = !!caps.haptics;
                        root.hasGameChatMix = !!caps.game_chat_mix;
                        root.hwEqMin = caps.hw_eq_min !== undefined ? caps.hw_eq_min : -9;
                        root.hwEqMax = caps.hw_eq_max !== undefined ? caps.hw_eq_max : 6;
                        if (!root.hasHwEq) {
                            root.currentEqMode = "software";
                            root.selectedEqTab = 1;
                        }
                    }
                    if (data.audio_target) {
                        if (data.audio_target.sink) root.targetAudioSink = data.audio_target.sink;
                        if (data.audio_target.source) root.targetAudioSource = data.audio_target.source;
                    }
                    if (data.system_check) {
                        var sc = data.system_check;
                        root.sysNeedsAttention = !!sc.needs_attention;
                        root.sysDistroName = (sc.distro && sc.distro.name) ? sc.distro.name : "";
                        root.sysDistroFamily = (sc.distro && sc.distro.family) ? sc.distro.family : "";
                        root.sysMissingKeys = Array.isArray(sc.missing_keys) ? sc.missing_keys : [];
                        root.sysInstallCommand = sc.install_command || "";
                        root.sysUdevCommand = sc.udev_command || "";
                        root.sysUdevOk = sc.udev_ok !== false;
                        root.sysEasyEffectsBackend = sc.ee_backend || "native";
                        root.sysSystemdUser = sc.systemd_user !== false;
                    }
                } catch (_) {}
            }
        }
    }

    Process {
        id: audioDevicesProc
        command: [root.ctlBin, "list-audio-devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = JSON.parse((text || "").trim());
                    if (Array.isArray(res.sinks)) root.audioSinksList = res.sinks;
                    if (Array.isArray(res.sources)) root.audioSourcesList = res.sources;
                    if (res.current) {
                        if (res.current.sink) root.targetAudioSink = res.current.sink;
                        if (res.current.source) root.targetAudioSource = res.current.source;
                    }
                } catch (_) {}
            }
        }
    }

    function reloadTab(container) {
        if (!container || !container.children) return;
        for (var i = 0; i < container.children.length; i++) {
            var c = container.children[i];
            if (c.loadValue) c.loadValue();
            if (c.children && c.children.length > 0) reloadTab(c);
        }
    }

    readonly property var bandFreqLabels: ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]

    property var defaultPresets: [
        {
            "id": "AutoEQ (Harman)",
            "label": "AutoEQ (Harman)",
            "visible": true,
            "builtin": true,
            "bands": [6, 6, -4, 2, 4, 0, -5, 2, -3, 6],
            "defaultBands": [6, 6, -4, 2, 4, 0, -5, 2, -3, 6]
        },
        {
            "id": "flat",
            "label": "Flat (0 dB)",
            "visible": true,
            "builtin": true,
            "bands": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            "defaultBands": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        },
        {
            "id": "music",
            "label": "Music",
            "visible": true,
            "builtin": true,
            "bands": [4, 2, 0, 0, 1, 2, 3, 4, 3, 2],
            "defaultBands": [4, 2, 0, 0, 1, 2, 3, 4, 3, 2]
        },
        {
            "id": "game",
            "label": "Game",
            "visible": true,
            "builtin": true,
            "bands": [-2, -1, 0, 1, 2, 3, 4, 3, 1, 0],
            "defaultBands": [-2, -1, 0, 1, 2, 3, 4, 3, 1, 0]
        },
        {
            "id": "movie",
            "label": "Movie",
            "visible": true,
            "builtin": true,
            "bands": [5, 4, 2, 0, 0, 1, 2, 3, 4, 4],
            "defaultBands": [5, 4, 2, 0, 0, 1, 2, 3, 4, 4]
        },
        {
            "id": "FPS (Footsteps)",
            "label": "FPS (Шаги)",
            "visible": true,
            "builtin": true,
            "bands": [-2, -2, -1, 0, 1, 2, 4, 5, 2, -1],
            "defaultBands": [-2, -2, -1, 0, 1, 2, 4, 5, 2, -1]
        }
    ]

    property var currentPresetConfig: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && Array.isArray(SettingsData.pluginSettings[root.pluginId].presetConfig) && SettingsData.pluginSettings[root.pluginId].presetConfig.length > 0) {
            return SettingsData.pluginSettings[root.pluginId].presetConfig;
        }
        return defaultPresets;
    }
    property int editingIndex: -1
    property var editingBands: []
    property bool isCreatingPreset: false
    property string currentActivePreset: {
        var fromFile = (activePresetWatcher && activePresetWatcher.text) ? (activePresetWatcher.text() || "").trim() : "";
        if (fromFile) return fromFile;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && SettingsData.pluginSettings[root.pluginId].hardwareEqPreset) {
            return SettingsData.pluginSettings[root.pluginId].hardwareEqPreset;
        }
        return "AutoEQ (Harman)";
    }

    readonly property var defaultSoftwarePresets: [
        {
            "id": "AutoEQ (Harman Studio)",
            "label": "AutoEQ (Harman Studio)",
            "visible": true,
            "builtin": true,
            "preamp": -8.4,
            "bands": [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8],
            "defaultBands": [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8],
            "parametricBands": [
                {"frequency": 105.0, "gain": 7.9, "q": 0.70, "type": "Low-shelf", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 67.7, "gain": 3.9, "q": 3.08, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 103.3, "gain": -3.8, "q": 0.90, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 397.0, "gain": 6.0, "q": 1.22, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 1768.1, "gain": -1.0, "q": 3.05, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 2380.3, "gain": -2.7, "q": 1.94, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 4470.2, "gain": 5.3, "q": 2.77, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 5905.9, "gain": -8.4, "q": 1.76, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 9143.3, "gain": -3.3, "q": 2.79, "type": "Bell", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false},
                {"frequency": 10000.0, "gain": 1.8, "q": 0.70, "type": "High-shelf", "mode": "RLC (BT)", "slope": "x1", "mute": false, "solo": false}
            ]
        },
        {
            "id": "Flat (0 dB)",
            "label": "Flat (0 dB)",
            "visible": true,
            "builtin": true,
            "preamp": 0.0,
            "bands": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            "defaultBands": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
        },
        {
            "id": "Acoustic & Vocal",
            "label": "Acoustic & Vocal",
            "visible": true,
            "builtin": true,
            "preamp": 0.0,
            "bands": [-1.0, 0.0, 1.0, 2.0, 3.0, 3.5, 2.5, 1.5, 2.0, 1.0],
            "defaultBands": [-1.0, 0.0, 1.0, 2.0, 3.0, 3.5, 2.5, 1.5, 2.0, 1.0]
        },
        {
            "id": "Bass Heavy (Electronic)",
            "label": "Bass Heavy (Electronic)",
            "visible": true,
            "builtin": true,
            "preamp": 0.0,
            "bands": [7.0, 6.0, 4.0, 1.5, 0.0, -1.0, 0.0, 1.5, 3.0, 4.0],
            "defaultBands": [7.0, 6.0, 4.0, 1.5, 0.0, -1.0, 0.0, 1.5, 3.0, 4.0]
        },
        {
            "id": "Competitive FPS (Spatial)",
            "label": "Competitive FPS (Spatial)",
            "visible": true,
            "builtin": true,
            "preamp": 0.0,
            "bands": [-3.0, -2.0, -1.0, 1.0, 2.0, 3.5, 5.0, 4.5, 1.0, -2.0],
            "defaultBands": [-3.0, -2.0, -1.0, 1.0, 2.0, 3.5, 5.0, 4.5, 1.0, -2.0]
        },
        {
            "id": "Cinema & Immersion",
            "label": "Cinema & Immersion",
            "visible": true,
            "builtin": true,
            "preamp": 0.0,
            "bands": [4.5, 3.5, 1.5, 0.0, 0.5, 1.5, 2.5, 3.5, 4.0, 3.5],
            "defaultBands": [4.5, 3.5, 1.5, 0.0, 0.5, 1.5, 2.5, 3.5, 4.0, 3.5]
        }
    ]

    property var currentSoftwarePresetConfig: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && Array.isArray(SettingsData.pluginSettings[root.pluginId].softwarePresetConfig) && SettingsData.pluginSettings[root.pluginId].softwarePresetConfig.length > 0) {
            return SettingsData.pluginSettings[root.pluginId].softwarePresetConfig;
        }
        return defaultSoftwarePresets;
    }
    property int editingSoftwareIndex: -1
    property var editingSoftwareBands: []
    property int softwareEditorViewMode: 0
    property real editingSoftwarePreamp: 0.0
    property var editingSoftwareParametricBands: []
    property bool isCreatingSoftwarePreset: false
    property int selectedEqTab: 0
    property string currentEqMode: {
        var fromFile = "";
        try {
            var em = JSON.parse(eqModeWatcher.text() || "{}");
            if (em.mode) fromFile = em.mode;
        } catch(_) {}
        if (fromFile) return fromFile;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && SettingsData.pluginSettings[root.pluginId].eqMode) {
            return SettingsData.pluginSettings[root.pluginId].eqMode;
        }
        return "hardware";
    }
    property string currentActiveSoftwarePreset: {
        var fromFile = "";
        try {
            var em = JSON.parse(eqModeWatcher.text() || "{}");
            if (em.software_preset) fromFile = em.software_preset;
        } catch(_) {}
        if (fromFile) return fromFile;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && SettingsData.pluginSettings[root.pluginId].softwareEqPreset) {
            return SettingsData.pluginSettings[root.pluginId].softwareEqPreset;
        }
        return "AutoEQ (Harman Studio)";
    }
    property string activeSpatialProfile: {
        var fromFile = "";
        try {
            var sp = JSON.parse(spatialWatcher.text() || "{}");
            if (sp.profile) fromFile = sp.profile;
        } catch(_) {}
        if (fromFile) return fromFile;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && SettingsData.pluginSettings[root.pluginId].spatialProfile) {
            return SettingsData.pluginSettings[root.pluginId].spatialProfile;
        }
        return "razer_thx";
    }

    // Модульные блоки меню трея (Конструктор интерфейса)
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

    // Пресеты эквалайзера микрофона по умолчанию
    readonly property var defaultMicPresets: [
        {
            "id": "По умолчанию (Чистый голос)",
            "label": "По умолчанию (Чистый голос)",
            "visible": true,
            "builtin": true,
            "bands": [-6.0, -3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            "defaultBands": [-6.0, -3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
        },
        {
            "id": "Усиление микрофона (Mic Boost)",
            "label": "Усиление микрофона (Mic Boost)",
            "visible": true,
            "builtin": true,
            "bands": [-6.0, -2.0, 2.0, 3.0, 2.0, 3.0, 4.0, 4.0, 3.0, 0.0],
            "defaultBands": [-6.0, -2.0, 2.0, 3.0, 2.0, 3.0, 4.0, 4.0, 3.0, 0.0]
        },
        {
            "id": "Вещание (Broadcast / Стрим)",
            "label": "Вещание (Broadcast / Стрим)",
            "visible": true,
            "builtin": true,
            "bands": [-8.0, -4.0, 3.5, 2.5, -2.0, 1.0, 3.5, 4.0, 3.0, 1.0],
            "defaultBands": [-8.0, -4.0, 3.5, 2.5, -2.0, 1.0, 3.5, 4.0, 3.0, 1.0]
        },
        {
            "id": "Конференция (Conference)",
            "label": "Конференция (Conference)",
            "visible": true,
            "builtin": true,
            "bands": [-10.0, -6.0, -3.0, -1.0, 0.0, 3.0, 4.0, 4.5, 2.0, 0.0],
            "defaultBands": [-10.0, -6.0, -3.0, -1.0, 0.0, 3.0, 4.0, 4.5, 2.0, 0.0]
        }
    ]

    property var currentMicPresetConfig: {
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && Array.isArray(SettingsData.pluginSettings[root.pluginId].micPresetConfig) && SettingsData.pluginSettings[root.pluginId].micPresetConfig.length > 0) {
            return SettingsData.pluginSettings[root.pluginId].micPresetConfig;
        }
        return defaultMicPresets;
    }
    property int editingMicIndex: -1
    property var editingMicBands: []
    property bool isCreatingMicPreset: false
    property string currentActiveMicPreset: {
        var fromFile = "";
        try {
            var ms = JSON.parse(micSettingsWatcher.text() || "{}");
            if (ms.eq_preset) fromFile = ms.eq_preset;
        } catch(_) {}
        if (fromFile) return fromFile;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && SettingsData.pluginSettings[root.pluginId].micEqPreset) {
            return SettingsData.pluginSettings[root.pluginId].micEqPreset;
        }
        return "По умолчанию (Чистый голос)";
    }
    readonly property var micFreqLabels: ["32 Hz", "64 Hz", "125 Hz", "250 Hz", "500 Hz", "1 kHz", "2 kHz", "4 kHz", "8 kHz", "16 kHz"]

    property var currentTraySectionsConfig: []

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

    function initTraySectionsConfig() {
        var loaded = null;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && Array.isArray(SettingsData.pluginSettings[root.pluginId].traySectionsConfig)) {
            loaded = SettingsData.pluginSettings[root.pluginId].traySectionsConfig;
        } else {
            loaded = root.loadValue("traySectionsConfig", null);
        }
        var norm = normalizeTraySections(loaded);
        currentTraySectionsConfig = norm;
        if (JSON.stringify(norm) !== JSON.stringify(loaded)) {
            saveTraySectionsConfig(norm);
        }
    }

    function saveTraySectionsConfig(copy) {
        currentTraySectionsConfig = copy;
        root.saveValue("traySectionsConfig", copy);
        SettingsData.setPluginSetting(root.pluginId, "traySectionsConfig", copy);
        if (root.pluginService && root.pluginService.savePluginData) {
            root.pluginService.savePluginData(root.pluginId, "traySectionsConfig", copy);
        } else if (typeof PluginService !== "undefined" && PluginService && PluginService.savePluginData) {
            PluginService.savePluginData(root.pluginId, "traySectionsConfig", copy);
        }
    }

    function toggleTraySectionVisibility(idx) {
        var copy = currentTraySectionsConfig.slice();
        var item = Object.assign({}, copy[idx]);
        item.visible = !item.visible;
        copy[idx] = item;
        saveTraySectionsConfig(copy);
    }

    function moveTraySectionUp(idx) {
        if (idx <= 0) return;
        var copy = currentTraySectionsConfig.slice();
        var temp = copy[idx];
        copy[idx] = copy[idx - 1];
        copy[idx - 1] = temp;
        saveTraySectionsConfig(copy);
    }

    function moveTraySectionDown(idx) {
        if (idx >= currentTraySectionsConfig.length - 1) return;
        var copy = currentTraySectionsConfig.slice();
        var temp = copy[idx];
        copy[idx] = copy[idx + 1];
        copy[idx + 1] = temp;
        saveTraySectionsConfig(copy);
    }

    function resetTraySections() {
        var copy = defaultTraySections.slice();
        saveTraySectionsConfig(copy);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Интерфейс трея"), root.tr("Порядок блоков меню сброшен к исходному"), "", "restore");
        }
    }

    function loadActivePreset() {
        var fromFile = (activePresetWatcher.text() || "").trim();
        var p = fromFile ? fromFile : ((SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && SettingsData.pluginSettings[root.pluginId].hardwareEqPreset)
            ? SettingsData.pluginSettings[root.pluginId].hardwareEqPreset
            : root.loadValue("hardwareEqPreset", "AutoEQ (Harman)"));
        if (p && currentActivePreset !== p) {
            currentActivePreset = p;
        }
    }

    function setActivePreset(presetId) {
        if (!presetId) return;
        currentActivePreset = presetId;
        root.saveSetting("hardwareEqPreset", presetId);
        Quickshell.execDetached([root.ctlBin, "eq", presetId]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Эквалайзер (DSP)"), root.tr("Активирован пресет «{name}»", { name: root.tr(presetId) }), "", "tune");
        }
    }

    function isPresetActive(presetId, presetLabel) {
        var act = (currentActivePreset || "").toLowerCase().trim();
        var idLower = (presetId || "").toLowerCase().trim();
        var labelLower = (presetLabel || "").toLowerCase().trim();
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

    function savePresetConfig(copy) {
        currentPresetConfig = copy;
        root.saveValue("presetConfig", copy);
        SettingsData.setPluginSetting(root.pluginId, "presetConfig", copy);
        if (root.pluginService && root.pluginService.savePluginData) {
            root.pluginService.savePluginData(root.pluginId, "presetConfig", copy);
        } else if (typeof PluginService !== "undefined" && PluginService && PluginService.savePluginData) {
            PluginService.savePluginData(root.pluginId, "presetConfig", copy);
        }
    }

    Connections {
        target: SettingsData
        function onPluginSettingsChanged() {
            root.loadActivePreset();
            var loaded = (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId])
                ? SettingsData.pluginSettings[root.pluginId].presetConfig : null;
            if (loaded && JSON.stringify(loaded) !== JSON.stringify(root.currentPresetConfig)) {
                root.initPresetConfig();
            }
            var loadedTray = (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId])
                ? SettingsData.pluginSettings[root.pluginId].traySectionsConfig : null;
            if (loadedTray && JSON.stringify(loadedTray) !== JSON.stringify(root.currentTraySectionsConfig)) {
                root.initTraySectionsConfig();
            }
            var loadedMic = (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId])
                ? SettingsData.pluginSettings[root.pluginId].micPresetConfig : null;
            if (loadedMic && JSON.stringify(loadedMic) !== JSON.stringify(root.currentMicPresetConfig)) {
                root.initMicPresetConfig();
            }
            root.loadActiveMicPreset();

            if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId]) {
                var s = SettingsData.pluginSettings[root.pluginId];
                if (s.hardwareEqPreset !== undefined && s.hardwareEqPreset !== "") {
                    root.currentActivePreset = s.hardwareEqPreset;
                }
                if (s.bassBoostEnabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.bassBoostToggle) {
                    tabAudio.bassBoostToggle.checked = s.bassBoostEnabled;
                    tabAudio.bassBoostToggle.value = s.bassBoostEnabled;
                }
                if (s.bassBoostLevel !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.bassBoostSlider) {
                    tabAudio.bassBoostSlider.value = s.bassBoostLevel;
                }
                if (s.voiceClarityEnabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.voiceClarityToggle) {
                    tabAudio.voiceClarityToggle.checked = s.voiceClarityEnabled;
                    tabAudio.voiceClarityToggle.value = s.voiceClarityEnabled;
                }
                if (s.voiceClarityLevel !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.voiceClaritySlider) {
                    tabAudio.voiceClaritySlider.value = s.voiceClarityLevel;
                }
                if (s.soundNormalizationEnabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.soundNormToggle) {
                    tabAudio.soundNormToggle.checked = s.soundNormalizationEnabled;
                    tabAudio.soundNormToggle.value = s.soundNormalizationEnabled;
                }
                if (s.soundNormalizationLevel !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.soundNormSlider) {
                    tabAudio.soundNormSlider.value = root.normalizeSoundNormLevel(s.soundNormalizationLevel);
                }
                if (s.spatialAudioEnabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.spatialAudioToggle) {
                    tabAudio.spatialAudioToggle.checked = s.spatialAudioEnabled;
                    tabAudio.spatialAudioToggle.value = s.spatialAudioEnabled;
                }
                if (s.spatialProfile && s.spatialProfile !== root.activeSpatialProfile) {
                    root.activeSpatialProfile = s.spatialProfile;
                }
                if (s.sidetoneEnabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.sidetoneToggle) {
                    tabMic.sidetoneToggle.checked = s.sidetoneEnabled;
                    tabMic.sidetoneToggle.value = s.sidetoneEnabled;
                }
                if (s.sidetoneLevel !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.sidetoneSlider) {
                    tabMic.sidetoneSlider.value = s.sidetoneLevel;
                }
                if (s.micNoiseGateEnabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNoiseGateToggle) {
                    tabMic.micNoiseGateToggle.checked = s.micNoiseGateEnabled;
                    tabMic.micNoiseGateToggle.value = s.micNoiseGateEnabled;
                }
                if (s.micNoiseGateThreshold !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNoiseGateSlider) {
                    tabMic.micNoiseGateSlider.value = s.micNoiseGateThreshold;
                }
                if (s.micClearVoiceEnabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micClearVoiceToggle) {
                    tabMic.micClearVoiceToggle.checked = s.micClearVoiceEnabled;
                    tabMic.micClearVoiceToggle.value = s.micClearVoiceEnabled;
                }
                if (s.micNormalizationEnabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNormToggle) {
                    tabMic.micNormToggle.checked = s.micNormalizationEnabled;
                    tabMic.micNormToggle.value = s.micNormalizationEnabled;
                }
            }
        }
    }

    Connections {
        target: root.pluginService
        enabled: root.pluginService !== null

        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId) {
                root.loadActivePreset();
                root.loadActiveMicPreset();
                root.initPresetConfig();
                root.initMicPresetConfig();
                root.initTraySectionsConfig();
            }
        }
    }

    property bool isSyncingFromDisk: false

    function normalizeSoundNormLevel(v) {
        var n = Math.round(Number(v));
        if (isNaN(n)) return 8;
        if (n > 15) return Math.max(1, Math.min(15, Math.round((n / 100.0) * 15.0)));
        return Math.max(1, Math.min(15, n));
    }

    function saveSetting(key, val) {
        if (!key) return;
        root.saveValue(key, val);
        SettingsData.setPluginSetting(root.pluginId, key, val);
        if (root.pluginService && root.pluginService.savePluginData) {
            root.pluginService.savePluginData(root.pluginId, key, val);
        } else if (typeof PluginService !== "undefined" && PluginService && PluginService.savePluginData) {
            PluginService.savePluginData(root.pluginId, key, val);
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
                if (em.mode && em.mode !== root.currentEqMode) {
                    root.currentEqMode = em.mode;
                    root.saveSetting("eqMode", em.mode);
                }
                if (em.software_preset && em.software_preset !== root.currentActiveSoftwarePreset) {
                    root.currentActiveSoftwarePreset = em.software_preset;
                    root.saveSetting("softwareEqPreset", em.software_preset);
                }
                if (em.hardware_preset && em.hardware_preset !== root.currentActivePreset) {
                    root.currentActivePreset = em.hardware_preset;
                    root.saveSetting("hardwareEqPreset", em.hardware_preset);
                }
            } catch(e) {}
        }
    }
    Timer { id: eqModeReloadTimer; interval: 100; repeat: false; onTriggered: eqModeWatcher.reload() }

    FileView {
        id: activePresetWatcher
        path: root.configDir + "/active_preset.txt"
        watchChanges: true
        onFileChanged: activePresetReloadTimer.restart()
        onLoaded: {
            var txt = (activePresetWatcher.text() || "").trim();
            if (txt) {
                root.currentActivePreset = txt;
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
                var s = JSON.parse(spatialWatcher.text() || "{}");
                if (s.profile && root.activeSpatialProfile !== s.profile) {
                    root.activeSpatialProfile = s.profile;
                    root.saveSetting("spatialProfile", s.profile);
                }
                if (s.enabled !== undefined) {
                    root.isSyncingFromDisk = true;
                    if (typeof tabAudio !== "undefined" && tabAudio && tabAudio.spatialAudioToggle) {
                        tabAudio.spatialAudioToggle.checked = s.enabled;
                        tabAudio.spatialAudioToggle.value = s.enabled;
                    }
                    root.isSyncingFromDisk = false;
                    root.saveSetting("spatialAudioEnabled", s.enabled);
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
                root.isSyncingFromDisk = true;
                if (bb.enabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.bassBoostToggle) {
                    tabAudio.bassBoostToggle.checked = bb.enabled;
                    tabAudio.bassBoostToggle.value = bb.enabled;
                    root.saveSetting("bassBoostEnabled", bb.enabled);
                }
                if (bb.level !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.bassBoostSlider && tabAudio.bassBoostSlider.value !== bb.level) {
                    tabAudio.bassBoostSlider.value = bb.level;
                    root.saveSetting("bassBoostLevel", bb.level);
                }
                root.isSyncingFromDisk = false;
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
                root.isSyncingFromDisk = true;
                if (vc.enabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.voiceClarityToggle) {
                    tabAudio.voiceClarityToggle.checked = vc.enabled;
                    tabAudio.voiceClarityToggle.value = vc.enabled;
                    root.saveSetting("voiceClarityEnabled", vc.enabled);
                }
                if (vc.level !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.voiceClaritySlider && tabAudio.voiceClaritySlider.value !== vc.level) {
                    tabAudio.voiceClaritySlider.value = vc.level;
                    root.saveSetting("voiceClarityLevel", vc.level);
                }
                root.isSyncingFromDisk = false;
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
                root.isSyncingFromDisk = true;
                if (sn.enabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.soundNormToggle) {
                    tabAudio.soundNormToggle.checked = sn.enabled;
                    tabAudio.soundNormToggle.value = sn.enabled;
                    root.saveSetting("soundNormalizationEnabled", sn.enabled);
                }
                if (sn.level !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.soundNormSlider) {
                    var snLvl = root.normalizeSoundNormLevel(sn.level);
                    if (tabAudio.soundNormSlider.value !== snLvl) {
                        tabAudio.soundNormSlider.value = snLvl;
                    }
                    if (sn.level > 15 || root.loadValue("soundNormalizationLevel", 8) !== snLvl) {
                        root.saveSetting("soundNormalizationLevel", snLvl);
                    }
                }
                root.isSyncingFromDisk = false;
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
                root.isSyncingFromDisk = true;
                if (st.enabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.sidetoneToggle) {
                    tabMic.sidetoneToggle.checked = st.enabled;
                    tabMic.sidetoneToggle.value = st.enabled;
                    root.saveSetting("sidetoneEnabled", st.enabled);
                }
                if (st.level !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.sidetoneSlider && tabMic.sidetoneSlider.value !== st.level) {
                    tabMic.sidetoneSlider.value = st.level;
                    root.saveSetting("sidetoneLevel", st.level);
                }
                root.isSyncingFromDisk = false;
            } catch(e) {}
        }
    }
    Timer { id: sidetoneReloadTimer; interval: 100; repeat: false; onTriggered: sidetoneWatcher.reload() }

    FileView {
        id: micSettingsWatcher
        path: root.configDir + "/mic_settings.json"
        watchChanges: true
        onFileChanged: micSettingsReloadTimer.restart()
        onLoaded: {
            try {
                var ms = JSON.parse(micSettingsWatcher.text() || "{}");
                root.isSyncingFromDisk = true;
                if (ms.gate_enabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNoiseGateToggle) {
                    tabMic.micNoiseGateToggle.checked = ms.gate_enabled;
                    tabMic.micNoiseGateToggle.value = ms.gate_enabled;
                    root.saveSetting("micNoiseGateEnabled", ms.gate_enabled);
                }
                if (ms.gate_threshold !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNoiseGateSlider && tabMic.micNoiseGateSlider.value !== ms.gate_threshold) {
                    tabMic.micNoiseGateSlider.value = ms.gate_threshold;
                    root.saveSetting("micNoiseGateThreshold", ms.gate_threshold);
                }
                if (ms.clarity_enabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micClearVoiceToggle) {
                    tabMic.micClearVoiceToggle.checked = ms.clarity_enabled;
                    tabMic.micClearVoiceToggle.value = ms.clarity_enabled;
                    root.saveSetting("micClearVoiceEnabled", ms.clarity_enabled);
                }
                if (ms.norm_enabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNormToggle) {
                    tabMic.micNormToggle.checked = ms.norm_enabled;
                    tabMic.micNormToggle.value = ms.norm_enabled;
                    root.saveSetting("micNormalizationEnabled", ms.norm_enabled);
                }
                if (ms.eq_preset && root.currentActiveMicPreset !== ms.eq_preset) {
                    root.currentActiveMicPreset = ms.eq_preset;
                    root.saveSetting("micEqPreset", ms.eq_preset);
                }
                root.isSyncingFromDisk = false;
            } catch(e) {}
        }
    }
    Timer { id: micSettingsReloadTimer; interval: 100; repeat: false; onTriggered: micSettingsWatcher.reload() }

    function syncInitialStateFromDisk() {
        root.isSyncingFromDisk = true;
        try {
            var txt = (activePresetWatcher.text() || "").trim();
            if (txt) {
                root.currentActivePreset = txt;
                root.saveSetting("hardwareEqPreset", txt);
            }
            var bb = JSON.parse(bassBoostWatcher.text() || "{}");
            if (bb.enabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.bassBoostToggle) {
                tabAudio.bassBoostToggle.checked = bb.enabled;
                tabAudio.bassBoostToggle.value = bb.enabled;
            }
            if (bb.level !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.bassBoostSlider) {
                tabAudio.bassBoostSlider.value = bb.level;
            }
            var vc = JSON.parse(voiceClarityWatcher.text() || "{}");
            if (vc.enabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.voiceClarityToggle) {
                tabAudio.voiceClarityToggle.checked = vc.enabled;
                tabAudio.voiceClarityToggle.value = vc.enabled;
            }
            if (vc.level !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.voiceClaritySlider) {
                tabAudio.voiceClaritySlider.value = vc.level;
            }
            var sn = JSON.parse(soundNormWatcher.text() || "{}");
            if (sn.enabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.soundNormToggle) {
                tabAudio.soundNormToggle.checked = sn.enabled;
                tabAudio.soundNormToggle.value = sn.enabled;
            }
            if (sn.level !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.soundNormSlider) {
                tabAudio.soundNormSlider.value = root.normalizeSoundNormLevel(sn.level);
            }
            var sp = JSON.parse(spatialWatcher.text() || "{}");
            if (sp.enabled !== undefined && typeof tabAudio !== "undefined" && tabAudio && tabAudio.spatialAudioToggle) {
                tabAudio.spatialAudioToggle.checked = sp.enabled;
                tabAudio.spatialAudioToggle.value = sp.enabled;
            }
            if (sp.profile) {
                root.activeSpatialProfile = sp.profile;
            }
            var st = JSON.parse(sidetoneWatcher.text() || "{}");
            if (st.enabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.sidetoneToggle) {
                tabMic.sidetoneToggle.checked = st.enabled;
                tabMic.sidetoneToggle.value = st.enabled;
            }
            if (st.level !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.sidetoneSlider) {
                tabMic.sidetoneSlider.value = st.level;
            }
            var ms = JSON.parse(micSettingsWatcher.text() || "{}");
            if (ms.gate_enabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNoiseGateToggle) {
                tabMic.micNoiseGateToggle.checked = ms.gate_enabled;
                tabMic.micNoiseGateToggle.value = ms.gate_enabled;
            }
            if (ms.gate_threshold !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNoiseGateSlider) {
                tabMic.micNoiseGateSlider.value = ms.gate_threshold;
            }
            if (ms.clarity_enabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micClearVoiceToggle) {
                tabMic.micClearVoiceToggle.checked = ms.clarity_enabled;
                tabMic.micClearVoiceToggle.value = ms.clarity_enabled;
            }
            if (ms.norm_enabled !== undefined && typeof tabMic !== "undefined" && tabMic && tabMic.micNormToggle) {
                tabMic.micNormToggle.checked = ms.norm_enabled;
                tabMic.micNormToggle.value = ms.norm_enabled;
            }
        } catch(e) {}
        if (root.pluginService && typeof tabGeneral !== "undefined" && tabGeneral && !tabGeneral.dongleLedSetting._hwReady) {
            tabGeneral.loadValue();
        }
        root.isSyncingFromDisk = false;
    }

    FileView {
        id: profilesWatcher
        path: root.configDir + "/eq_profiles.json"
        watchChanges: true
        onFileChanged: {
            profilesReloadTimer.restart();
        }
        onLoaded: {
            root.syncFromProfilesJson(profilesWatcher.text());
        }
    }

    Timer {
        id: profilesReloadTimer
        interval: 120
        repeat: false
        onTriggered: {
            profilesWatcher.reload();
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
                            var copy = root.currentPresetConfig.slice();
                            for (var i = 0; i < res.imported.length; i++) {
                                var imp = res.imported[i];
                                if (root.isBuiltinPresetId(imp.name)) continue;
                                var found = false;
                                for (var j = 0; j < copy.length; j++) {
                                    if (copy[j].id.toLowerCase() === imp.name.toLowerCase()) {
                                        found = true;
                                        copy[j] = Object.assign({}, copy[j], {
                                            "bands": imp.bands,
                                            "defaultBands": imp.bands.slice()
                                        });
                                        break;
                                    }
                                }
                                if (!found) {
                                    copy.push({
                                        "id": imp.name,
                                        "label": imp.name,
                                        "visible": true,
                                        "builtin": false,
                                        "bands": imp.bands,
                                        "defaultBands": imp.bands.slice()
                                    });
                                }
                            }
                            root.savePresetConfig(copy);
                            var names = res.imported.map(function(x) { return x.name; }).join(", ");
                            ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Импортирован пресет: {name}", { name: names }), "", "file_download_done");
                        } else if (res.error_code === "no_file_dialog_tool" && typeof ToastService !== "undefined") {
                            ToastService.showWarning(root.tr("Выбор файла недоступен"), root.tr("Установите zenity, kdialog или PySide6 для диалога импорта"), "", "warning");
                        }
                    }
                } catch (e) {
                    console.error("Import parse error: " + e);
                }
                profilesWatcher.reload();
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
                            var copy = root.currentSoftwarePresetConfig.slice();
                            for (var i = 0; i < res.imported.length; i++) {
                                var imp = res.imported[i];
                                if (root.isBuiltinSoftwarePresetId(imp.name)) continue;
                                var found = false;
                                for (var j = 0; j < copy.length; j++) {
                                    if (copy[j].id.toLowerCase() === imp.name.toLowerCase()) {
                                        found = true;
                                        var updatedItem = Object.assign({}, copy[j], {
                                            "bands": imp.bands,
                                            "defaultBands": imp.bands.slice(),
                                            "preamp": imp.preamp !== undefined ? imp.preamp : (copy[j].preamp || 0.0)
                                        });
                                        if (imp.parametric_bands) {
                                            updatedItem["parametricBands"] = imp.parametric_bands.slice();
                                        }
                                        copy[j] = updatedItem;
                                        break;
                                    }
                                }
                                if (!found) {
                                    var newImpPreset = {
                                        "id": imp.name,
                                        "label": imp.name,
                                        "visible": true,
                                        "builtin": false,
                                        "bands": imp.bands,
                                        "defaultBands": imp.bands.slice(),
                                        "preamp": imp.preamp !== undefined ? imp.preamp : 0.0
                                    };
                                    if (imp.parametric_bands) {
                                        newImpPreset["parametricBands"] = imp.parametric_bands.slice();
                                    }
                                    copy.push(newImpPreset);
                                }
                            }
                            root.saveSoftwarePresetConfig(copy);
                            var names = res.imported.map(function(x) { return x.name; }).join(", ");
                            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Импортирован пресет: {name}", { name: names }), "", "file_download_done");
                        } else if (res.error_code === "no_file_dialog_tool" && typeof ToastService !== "undefined") {
                            ToastService.showWarning(root.tr("Выбор файла недоступен"), root.tr("Установите zenity, kdialog или PySide6 для диалога импорта"), "", "warning");
                        }
                    }
                } catch (e) {
                    console.error("Software import parse error: " + e);
                }
                if (typeof softwareProfilesWatcher !== "undefined" && softwareProfilesWatcher) {
                    softwareProfilesWatcher.reload();
                }
            }
        }
    }

    FileView {
        id: softwareProfilesWatcher
        path: root.configDir + "/software_eq_profiles.json"
        watchChanges: true
        onFileChanged: {
            softwareProfilesReloadTimer.restart();
        }
        onLoaded: {
            root.syncFromSoftwareProfilesJson(softwareProfilesWatcher.text());
        }
    }

    Timer {
        id: softwareProfilesReloadTimer
        interval: 120
        repeat: false
        onTriggered: {
            softwareProfilesWatcher.reload();
        }
    }

    Process {
        id: syncFromEEProc
        command: [root.ctlBin, "software-eq-sync-ee"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var out = (text || "").trim();
                    var s = out.indexOf("{");
                    var e = out.lastIndexOf("}");
                    if (s !== -1 && e > s) {
                        var res = JSON.parse(out.substring(s, e + 1));
                        if (res.success && res.bands) {
                            var copy = root.currentSoftwarePresetConfig.slice();
                            var targetId = res.preset;
                            var foundIdx = -1;
                            for (var i = 0; i < copy.length; i++) {
                                if (copy[i].id === targetId || copy[i].label === targetId ||
                                    (root.cleanPresetName && root.cleanPresetName(copy[i].label) === root.cleanPresetName(targetId))) {
                                    foundIdx = i;
                                    break;
                                }
                            }
                            if (foundIdx === -1 && root.editingSoftwareIndex >= 0 && root.editingSoftwareIndex < copy.length) {
                                foundIdx = root.editingSoftwareIndex;
                            }
                            if (foundIdx >= 0 && foundIdx < copy.length) {
                                var item = Object.assign({}, copy[foundIdx], {
                                    "bands": res.bands.slice(),
                                    "preamp": res.preamp
                                });
                                if (res.parametric_bands) item["parametricBands"] = res.parametric_bands.slice();
                                copy[foundIdx] = item;
                                root.saveSoftwarePresetConfig(copy);
                            }
                            root.editingSoftwareBands = res.bands.slice();
                            root.editingSoftwarePreamp = res.preamp;
                            if (res.parametric_bands) root.editingSoftwareParametricBands = res.parametric_bands.slice();

                            root.currentActiveSoftwarePreset = res.preset;
                            root.saveSetting("softwareEqPreset", res.preset);
                            if (root.currentEqMode !== "software") {
                                root.currentEqMode = "software";
                                root.saveSetting("eqMode", "software");
                            }

                            root.softwareCanvasRepaintRequested();

                            if (typeof ToastService !== "undefined") {
                                ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Считано, сохранено и применено: «{name}» ({filters} фильтров, Pre-Amp: {preamp} dB)", { name: root.tr(res.preset), filters: (res.num_filters || 10), preamp: res.preamp }), "", "check_circle");
                            }
                        } else if ((res.error_code || res.error) && typeof ToastService !== "undefined") {
                            var errText = res.error_code === "ee_output_eq_not_found"
                                ? root.tr("В EasyEffects не найден эквалайзер вывода")
                                : (res.error || "");
                            ToastService.showError(root.tr("Ошибка"), errText);
                        }
                    }
                } catch (err) {
                    console.error("Sync EE error: " + err);
                }
            }
        }
    }

    FileView {
        id: eeOutputPresetWatcher
        path: root.sysEasyEffectsBackend === "flatpak"
              ? (root.homeDir + "/.var/app/com.github.wwmm.easyeffects/data/easyeffects/output/BlackSharkOutput.json")
              : (root.homeDir + "/.local/share/easyeffects/output/BlackSharkOutput.json")
        watchChanges: true
        onFileChanged: {
            eeOutputReloadTimer.restart();
        }
    }

    Timer {
        id: eeOutputReloadTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (root.currentEqMode === "software") {
                if (typeof softwareProfilesWatcher !== "undefined" && softwareProfilesWatcher) {
                    softwareProfilesWatcher.reload();
                }
            }
        }
    }

    Process {
        id: syncFromEEMicProc
        command: [root.ctlBin, "mic-eq-sync-ee"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var out = (text || "").trim();
                    var s = out.indexOf("{");
                    var e = out.lastIndexOf("}");
                    if (s !== -1 && e > s) {
                        var res = JSON.parse(out.substring(s, e + 1));
                        if (res.success && res.bands) {
                            var copy = root.currentMicPresetConfig.slice();
                            var targetId = res.preset;
                            var foundIdx = -1;
                            for (var i = 0; i < copy.length; i++) {
                                if (copy[i].id === targetId || copy[i].label === targetId ||
                                    (root.cleanPresetName && root.cleanPresetName(copy[i].label) === root.cleanPresetName(targetId))) {
                                    foundIdx = i;
                                    break;
                                }
                            }
                            if (foundIdx === -1 && root.editingMicIndex >= 0 && root.editingMicIndex < copy.length) {
                                foundIdx = root.editingMicIndex;
                            }
                            if (foundIdx >= 0 && foundIdx < copy.length) {
                                var item = Object.assign({}, copy[foundIdx], {
                                    "bands": res.bands.slice()
                                });
                                copy[foundIdx] = item;
                                root.saveMicPresetConfig(copy);
                            }
                            root.editingMicBands = res.bands.slice();

                            root.currentActiveMicPreset = res.preset;
                            root.saveValue("micEqPreset", res.preset);
                            SettingsData.setPluginSetting(root.pluginId, "micEqPreset", res.preset);
                            if (root.pluginService && root.pluginService.savePluginData) {
                                root.pluginService.savePluginData(root.pluginId, "micEqPreset", res.preset);
                            } else if (typeof PluginService !== "undefined" && PluginService && PluginService.savePluginData) {
                                PluginService.savePluginData(root.pluginId, "micEqPreset", res.preset);
                            }

                            root.micCanvasRepaintRequested();

                            if (typeof ToastService !== "undefined") {
                                ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Считано, сохранено и применено: «{name}» ({filters} полос)", { name: root.tr(res.preset), filters: (res.num_filters || 10) }), "", "check_circle");
                            }
                        } else if ((res.error_code || res.error) && typeof ToastService !== "undefined") {
                            var micErr = res.error_code === "ee_mic_eq_not_found"
                                ? root.tr("В EasyEffects не найден эквалайзер микрофона")
                                : (res.error || "");
                            ToastService.showError(root.tr("Ошибка"), micErr);
                        }
                    }
                } catch (err) {
                    console.error("Sync EE Mic error: " + err);
                }
            }
        }
    }

    FileView {
        id: micProfilesWatcher
        path: root.configDir + "/mic_eq_profiles.json"
        watchChanges: true
        onFileChanged: {
            micProfilesReloadTimer.restart();
        }
        onLoaded: {
            root.syncFromMicProfilesJson(micProfilesWatcher.text());
        }
    }

    Timer {
        id: micProfilesReloadTimer
        interval: 120
        repeat: false
        onTriggered: {
            micProfilesWatcher.reload();
        }
    }

    Timer {
        id: liveMicEqDebounce
        interval: 90
        repeat: false
        onTriggered: {
            root.applyLiveMicEq();
        }
    }

    Process {
        id: micImportDialogProc
        command: [root.ctlBin, "mic-eq-import-dialog"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var out = (text || "").trim();
                    var s = out.indexOf("{");
                    var e = out.lastIndexOf("}");
                    if (s !== -1 && e > s) {
                        var res = JSON.parse(out.substring(s, e + 1));
                        if (res.success && res.imported && res.imported.length > 0) {
                            var copy = root.currentMicPresetConfig.slice();
                            for (var i = 0; i < res.imported.length; i++) {
                                var imp = res.imported[i];
                                if (root.isBuiltinMicPresetId(imp.name)) continue;
                                var found = false;
                                for (var j = 0; j < copy.length; j++) {
                                    if (copy[j].id.toLowerCase() === imp.name.toLowerCase()) {
                                        found = true;
                                        copy[j] = Object.assign({}, copy[j], {
                                            "bands": imp.bands,
                                            "defaultBands": imp.bands.slice()
                                        });
                                        break;
                                    }
                                }
                                if (!found) {
                                    copy.push({
                                        "id": imp.name,
                                        "label": imp.name,
                                        "visible": true,
                                        "builtin": false,
                                        "bands": imp.bands,
                                        "defaultBands": imp.bands.slice()
                                    });
                                }
                            }
                            root.saveMicPresetConfig(copy);
                            var lastImp = res.imported[res.imported.length - 1];
                            root.setActiveMicPreset(lastImp.name);
                            var names = res.imported.map(function(x) { return x.name; }).join(", ");
                            if (typeof ToastService !== "undefined") {
                                ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Импортирован профиль: {name}", { name: names }), "", "file_download_done");
                            }
                        } else if (res.error_code === "no_file_dialog_tool" && typeof ToastService !== "undefined") {
                            ToastService.showWarning(root.tr("Выбор файла недоступен"), root.tr("Установите zenity, kdialog или PySide6 для диалога импорта"), "", "warning");
                        }
                    }
                } catch (e) {
                    console.error("Mic import parse error: " + e);
                }
                micProfilesWatcher.reload();
            }
        }
    }

    function getCanonicalBuiltinId(id) {
        var lower = (id || "").toLowerCase().trim();
        if (lower === "autoeq (harman)" || lower === "autoeq" || lower === "autoeq (harman) 🎯") return "AutoEQ (Harman)";
        if (lower === "flat" || lower === "flat (0 db)" || lower === "flat (0db)") return "flat";
        if (lower === "music") return "music";
        if (lower === "game") return "game";
        if (lower === "movie") return "movie";
        if (lower === "fps (footsteps)" || lower === "fps (шаги)" || lower === "fps") return "FPS (Footsteps)";
        if (lower === "voice clarity") return "voice clarity";
        return null;
    }

    function isBuiltinPresetId(id) {
        return getCanonicalBuiltinId(id) !== null;
    }

    function getBuiltinLabel(canonicalId) {
        if (canonicalId === "AutoEQ (Harman)") return "AutoEQ (Harman)";
        if (canonicalId === "flat") return "Flat (0 dB)";
        if (canonicalId === "music") return "Music";
        if (canonicalId === "game") return "Game";
        if (canonicalId === "movie") return "Movie";
        if (canonicalId === "FPS (Footsteps)") return "FPS (Шаги)";
        return canonicalId;
    }

    function getDefaultBandsForId(id) {
        var canonical = getCanonicalBuiltinId(id);
        if (canonical === "AutoEQ (Harman)") return [6, 6, -4, 2, 4, 0, -5, 2, -3, 6];
        if (canonical === "flat") return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        if (canonical === "music") return [4, 2, 0, 0, 1, 2, 3, 4, 3, 2];
        if (canonical === "game") return [-2, -1, 0, 1, 2, 3, 4, 3, 1, 0];
        if (canonical === "movie") return [5, 4, 2, 0, 0, 1, 2, 3, 4, 4];
        if (canonical === "FPS (Footsteps)") return [-2, -2, -1, 0, 1, 2, 4, 5, 2, -1];
        return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    }

    function initPresetConfig() {
        var loaded = null;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && Array.isArray(SettingsData.pluginSettings[root.pluginId].presetConfig)) {
            loaded = SettingsData.pluginSettings[root.pluginId].presetConfig;
        } else {
            loaded = root.loadValue("presetConfig", null);
        }
        var baseList = [];
        if (loaded && Array.isArray(loaded) && loaded.length > 0) {
            baseList = loaded.slice();
        } else {
            baseList = defaultPresets.slice();
        }

        var normalized = [];
        var seenBuiltinCanonical = {};
        var seenCustomIds = {};

        for (var i = 0; i < baseList.length; i++) {
            var rawItem = baseList[i];
            if (!rawItem || typeof rawItem !== "object") continue;
            var item = Object.assign({}, rawItem);
            var canonical = getCanonicalBuiltinId(item.id) || getCanonicalBuiltinId(item.label);

            if (canonical !== null) {
                if (canonical === "voice clarity") continue;

                if (seenBuiltinCanonical[canonical]) {
                    continue;
                }
                seenBuiltinCanonical[canonical] = true;
                item.id = canonical;
                item.label = getBuiltinLabel(canonical);
                item.builtin = true;
                item.defaultBands = getDefaultBandsForId(canonical);
                if (!item.bands || !Array.isArray(item.bands) || item.bands.length !== 10) {
                    item.bands = item.defaultBands.slice();
                }
            } else {
                var cleanId = (item.id || item.label || "").trim();
                if (!cleanId) continue;
                var lowerId = cleanId.toLowerCase();
                if (seenCustomIds[lowerId]) {
                    continue;
                }
                seenCustomIds[lowerId] = true;
                item.id = cleanId;
                item.label = cleanId;
                item.builtin = false;
                if (!item.bands || !Array.isArray(item.bands) || item.bands.length !== 10) {
                    item.bands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                }
                if (!item.defaultBands || !Array.isArray(item.defaultBands) || item.defaultBands.length !== 10) {
                    item.defaultBands = item.bands.slice();
                }
            }
            if (item.visible === undefined) item.visible = true;
            normalized.push(item);
        }

        for (var d = 0; d < defaultPresets.length; d++) {
            var defItem = defaultPresets[d];
            var defCanonical = getCanonicalBuiltinId(defItem.id);
            if (defCanonical && !seenBuiltinCanonical[defCanonical]) {
                normalized.push(Object.assign({}, defItem));
                seenBuiltinCanonical[defCanonical] = true;
            }
        }

        currentPresetConfig = normalized;
        if (JSON.stringify(normalized) !== JSON.stringify(loaded)) {
            root.savePresetConfig(normalized);
        }
    }

    Component.onCompleted: {
        initPresetConfig();
        initSoftwarePresetConfig();
        initMicPresetConfig();
        initTraySectionsConfig();
        loadActivePreset();
        loadActiveMicPreset();
        loadActiveSpatialProfile();
        Qt.callLater(root.syncInitialStateFromDisk);
        Qt.callLater(root.refreshDeviceAndAudioLists);
    }

    function syncFromProfilesJson(jsonText) {
        if (!jsonText || !jsonText.trim()) return;
        try {
            var profiles = JSON.parse(jsonText);
            var changed = false;
            var copy = currentPresetConfig.slice();

            for (var name in profiles) {
                if (!profiles.hasOwnProperty(name)) continue;
                var trimmedName = (name || "").trim();
                if (!trimmedName) continue;

                var canonical = getCanonicalBuiltinId(trimmedName);
                if (canonical !== null) continue;

                var bands = profiles[name];
                if (!Array.isArray(bands) || bands.length !== 10) continue;

                var foundIdx = -1;
                for (var i = 0; i < copy.length; i++) {
                    if (copy[i].id.toLowerCase() === trimmedName.toLowerCase()) {
                        foundIdx = i;
                        break;
                    }
                }

                if (foundIdx === -1) {
                    copy.push({
                        "id": trimmedName,
                        "label": trimmedName,
                        "visible": true,
                        "builtin": false,
                        "bands": bands,
                        "defaultBands": bands.slice()
                    });
                    changed = true;
                } else {
                    if (JSON.stringify(copy[foundIdx].bands) !== JSON.stringify(bands)) {
                        var updated = Object.assign({}, copy[foundIdx]);
                        updated.bands = bands.slice();
                        copy[foundIdx] = updated;
                        changed = true;
                    }
                }
            }
            if (changed) {
                root.savePresetConfig(copy);
            }
        } catch (_) {}
    }

    function togglePresetVisibility(idx) {
        var copy = currentPresetConfig.slice();
        var item = Object.assign({}, copy[idx]);
        item.visible = !item.visible;
        copy[idx] = item;
        root.savePresetConfig(copy);
    }

    function movePresetUp(idx) {
        if (idx <= 0) return;
        var copy = currentPresetConfig.slice();
        var temp = copy[idx];
        copy[idx] = copy[idx - 1];
        copy[idx - 1] = temp;
        if (editingIndex === idx) editingIndex = idx - 1;
        else if (editingIndex === idx - 1) editingIndex = idx;
        root.savePresetConfig(copy);
    }

    function movePresetDown(idx) {
        if (idx >= currentPresetConfig.length - 1) return;
        var copy = currentPresetConfig.slice();
        var temp = copy[idx];
        copy[idx] = copy[idx + 1];
        copy[idx + 1] = temp;
        if (editingIndex === idx) editingIndex = idx + 1;
        else if (editingIndex === idx + 1) editingIndex = idx;
        root.savePresetConfig(copy);
    }

    function openPresetEditor(idx) {
        if (editingIndex === idx) {
            editingIndex = -1;
            editingBands = [];
            return;
        }
        editingIndex = idx;
        var item = currentPresetConfig[idx];
        if (item.bands && item.bands.length === 10) {
            editingBands = item.bands.slice();
        } else if (item.defaultBands && item.defaultBands.length === 10) {
            editingBands = item.defaultBands.slice();
        } else {
            editingBands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        }
    }

    function setBandValue(bandIdx, dbVal) {
        var copy = editingBands.slice();
        copy[bandIdx] = Math.max(-9, Math.min(6, Math.round(dbVal)));
        editingBands = copy;
    }

    function saveEditedPreset() {
        if (editingIndex < 0 || editingIndex >= currentPresetConfig.length) return;
        var copy = currentPresetConfig.slice();
        var item = Object.assign({}, copy[editingIndex]);
        item.bands = editingBands.slice();
        copy[editingIndex] = item;
        root.savePresetConfig(copy);

        var bandsArg = item.bands.join(" ");
        Quickshell.execDetached([root.ctlBin, "eq-save", item.id, bandsArg]);
        ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Пресет «{name}» сохранен в гарнитуру", { name: root.tr(item.label || item.id) }), "", "tune");
    }

    function resetEditedPreset() {
        if (editingIndex < 0 || editingIndex >= currentPresetConfig.length) return;
        var item = currentPresetConfig[editingIndex];
        var def = (item.defaultBands && item.defaultBands.length === 10) ? item.defaultBands.slice() : getDefaultBandsForId(item.id);
        editingBands = def.slice();

        var copy = currentPresetConfig.slice();
        var updated = Object.assign({}, copy[editingIndex]);
        updated.bands = def.slice();
        copy[editingIndex] = updated;
        root.savePresetConfig(copy);

        if (item.builtin) {
            Quickshell.execDetached([root.ctlBin, "eq-reset", item.id]);
            ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Пресет «{name}» сброшен к заводским", { name: root.tr(item.label || item.id) }), "", "restore");
        } else {
            var bandsArg = def.join(" ");
            Quickshell.execDetached([root.ctlBin, "eq-save", item.id, bandsArg]);
            ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Пресет «{name}» сброшен к 0 dB", { name: root.tr(item.label || item.id) }), "", "restore");
        }
    }

    function zeroAllBands() {
        editingBands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    }

    function deleteCustomPreset(idx) {
        if (idx < 0 || idx >= currentPresetConfig.length) return;
        var item = currentPresetConfig[idx];
        if (item.builtin || isBuiltinPresetId(item.id)) return;

        if (editingIndex === idx) {
            editingIndex = -1;
            editingBands = [];
        } else if (editingIndex > idx) {
            editingIndex--;
        }

        var copy = currentPresetConfig.slice();
        copy.splice(idx, 1);
        root.savePresetConfig(copy);

        Quickshell.execDetached([root.ctlBin, "eq-delete", item.id]);
        ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Пресет «{name}» удален", { name: (item.label || item.id) }), "", "delete");
    }

    function createNewPreset(name) {
        var trimmed = (name || "").trim();
        if (!trimmed) {
            ToastService.showError(root.tr("Ошибка"), root.tr("Введите название для пресета"));
            return;
        }
        if (isBuiltinPresetId(trimmed)) {
            ToastService.showError(root.tr("Ошибка"), root.tr("Имя «{name}» зарезервировано для заводских пресетов", { name: trimmed }));
            return;
        }
        for (var i = 0; i < currentPresetConfig.length; i++) {
            if (currentPresetConfig[i].id.toLowerCase() === trimmed.toLowerCase()) {
                ToastService.showError(root.tr("Ошибка"), root.tr("Пресет «{name}» уже существует", { name: trimmed }));
                return;
            }
        }

        var newPreset = {
            "id": trimmed,
            "label": trimmed,
            "visible": true,
            "builtin": false,
            "bands": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            "defaultBands": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        };

        var copy = currentPresetConfig.slice();
        copy.push(newPreset);
        root.savePresetConfig(copy);

        Quickshell.execDetached([root.ctlBin, "eq-save", trimmed, "0 0 0 0 0 0 0 0 0 0"]);
        isCreatingPreset = false;

        openPresetEditor(copy.length - 1);
        ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Создан пресет «{name}». Настройте частоты ниже.", { name: trimmed }), "", "add");
    }

    // --- ФУНКЦИИ И ОБРАБОТЧИКИ СТУДИЙНОГО ЭКВАЛАЙЗЕРА (EASYEFFECTS) ---
    function setEqMode(mode) {
        if (mode !== "hardware" && mode !== "software") return;
        if (mode === "hardware" && !root.hasHwEq) {
            mode = "software";
        }
        currentEqMode = mode;
        root.saveSetting("eqMode", mode);
        Quickshell.execDetached([root.ctlBin, "eq-mode", mode]);
        if (mode === "software") {
            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Чип гарнитуры переведён в Flat (0 дБ) • 64-bit EQ активен"), "", "tune");
        } else {
            ToastService.showInfo(root.tr("Аппаратный EQ"), root.tr("Активирован чип гарнитуры (0 мс) • EasyEffects EQ: Обход"), "", "headphones");
        }
    }

    function isBuiltinSoftwarePresetId(id) {
        if (!id) return false;
        var lower = id.toLowerCase().trim();
        for (var i = 0; i < defaultSoftwarePresets.length; i++) {
            if (defaultSoftwarePresets[i].id.toLowerCase().trim() === lower) return true;
        }
        return false;
    }

    function getDefaultBandsForSoftwareId(id) {
        var lower = (id || "").toLowerCase().trim();
        for (var i = 0; i < defaultSoftwarePresets.length; i++) {
            if (defaultSoftwarePresets[i].id.toLowerCase().trim() === lower) {
                return defaultSoftwarePresets[i].defaultBands.slice();
            }
        }
        return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
    }

    function getDefaultPreampForSoftwareId(id) {
        var lower = (id || "").toLowerCase().trim();
        for (var i = 0; i < defaultSoftwarePresets.length; i++) {
            if (defaultSoftwarePresets[i].id.toLowerCase().trim() === lower) {
                return defaultSoftwarePresets[i].preamp !== undefined ? Number(defaultSoftwarePresets[i].preamp) : 0.0;
            }
        }
        return 0.0;
    }

    function getDefaultParametricForSoftwareId(id) {
        var lower = (id || "").toLowerCase().trim();
        for (var i = 0; i < defaultSoftwarePresets.length; i++) {
            if (defaultSoftwarePresets[i].id.toLowerCase().trim() === lower) {
                if (Array.isArray(defaultSoftwarePresets[i].parametricBands)) {
                    return JSON.parse(JSON.stringify(defaultSoftwarePresets[i].parametricBands));
                }
            }
        }
        var stdFreqs = [31.25, 62.5, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];
        var bands = getDefaultBandsForSoftwareId(id);
        var synth = [];
        for (var b = 0; b < 10; b++) {
            synth.push({
                "frequency": stdFreqs[b],
                "gain": bands[b] || 0.0,
                "q": 1.41,
                "type": (b === 0) ? "Low-shelf" : (b === 9 ? "High-shelf" : "Bell"),
                "mode": "RLC (BT)",
                "slope": "x1",
                "mute": false,
                "solo": false
            });
        }
        return synth;
    }

    function formatFreq(hz) {
        var num = Number(hz);
        if (num >= 1000) {
            return (num / 1000).toFixed(num >= 10000 ? 0 : 1) + root.tr(" кГц");
        }
        return Math.round(num) + root.tr(" Гц");
    }

    function getFilterTypeIcon(type) {
        if (type === "Low-shelf") return "tune";
        if (type === "High-shelf") return "tune";
        if (type === "Low-pass") return "filter_list";
        if (type === "High-pass") return "filter_list";
        if (type === "Notch") return "vertical_align_center";
        return "graphic_eq";
    }

    function getFilterTypeLabel(type) {
        if (type === "Low-shelf") return "⎍ Low-shelf";
        if (type === "High-shelf") return "⎎ High-shelf";
        if (type === "Low-pass") return "⍀ Low-pass";
        if (type === "High-pass") return "⌿ High-pass";
        if (type === "Notch") return "⍚ Notch";
        return "Bell";
    }

    function getFilterTypeColor(type) {
        if (type === "Low-shelf") return Theme.warning;
        if (type === "High-shelf") return Theme.info;
        if (type === "Low-pass") return Theme.tertiary;
        if (type === "High-pass") return Theme.secondary;
        if (type === "Notch") return Theme.error;
        return Theme.primary;
    }

    function saveSoftwarePresetConfig(config) {
        currentSoftwarePresetConfig = config;
        root.saveSetting("softwarePresetConfig", config);
    }

    function initSoftwarePresetConfig() {
        var loaded = null;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && Array.isArray(SettingsData.pluginSettings[root.pluginId].softwarePresetConfig)) {
            loaded = SettingsData.pluginSettings[root.pluginId].softwarePresetConfig;
        } else {
            loaded = root.loadValue("softwarePresetConfig", null);
        }
        var baseList = [];
        if (loaded && Array.isArray(loaded) && loaded.length > 0) {
            baseList = loaded.slice();
        } else {
            baseList = defaultSoftwarePresets.slice();
        }

        var normalized = [];
        var seenBuiltinCanonical = {};
        var seenCustomIds = {};

        for (var i = 0; i < baseList.length; i++) {
            var rawItem = baseList[i];
            if (!rawItem || typeof rawItem !== "object") continue;
            var item = Object.assign({}, rawItem);
            var isBuiltin = isBuiltinSoftwarePresetId(item.id) || isBuiltinSoftwarePresetId(item.label);

            if (isBuiltin) {
                var defCanonical = item.id;
                for (var d = 0; d < defaultSoftwarePresets.length; d++) {
                    if (defaultSoftwarePresets[d].id.toLowerCase() === (item.id || "").toLowerCase() ||
                        defaultSoftwarePresets[d].id.toLowerCase() === (item.label || "").toLowerCase()) {
                        defCanonical = defaultSoftwarePresets[d].id;
                        break;
                    }
                }
                if (seenBuiltinCanonical[defCanonical]) continue;
                seenBuiltinCanonical[defCanonical] = true;
                item.id = defCanonical;
                item.builtin = true;
                if (!item.bands || item.bands.length !== 10) item.bands = getDefaultBandsForSoftwareId(defCanonical);
                if (!item.defaultBands || item.defaultBands.length !== 10) item.defaultBands = getDefaultBandsForSoftwareId(defCanonical);
                if (item.preamp === undefined) item.preamp = getDefaultPreampForSoftwareId(defCanonical);
                if (!item.parametricBands) item.parametricBands = getDefaultParametricForSoftwareId(defCanonical);
                normalized.push(item);
            } else {
                var lowerCustom = (item.id || "").toLowerCase().trim();
                if (!lowerCustom || seenCustomIds[lowerCustom]) continue;
                seenCustomIds[lowerCustom] = true;
                item.builtin = false;
                if (!item.bands || item.bands.length !== 10) item.bands = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
                if (!item.defaultBands || item.defaultBands.length !== 10) item.defaultBands = item.bands.slice();
                if (item.preamp === undefined) item.preamp = 0.0;
                if (!item.parametricBands) item.parametricBands = [];
                normalized.push(item);
            }
        }

        for (var k = 0; k < defaultSoftwarePresets.length; k++) {
            var defId = defaultSoftwarePresets[k].id;
            if (!seenBuiltinCanonical[defId]) {
                normalized.push(Object.assign({}, defaultSoftwarePresets[k]));
                seenBuiltinCanonical[defId] = true;
            }
        }

        currentSoftwarePresetConfig = normalized;
        if (JSON.stringify(normalized) !== JSON.stringify(loaded)) {
            root.saveSoftwarePresetConfig(normalized);
        }
    }

    function syncFromSoftwareProfilesJson(jsonText) {
        if (!jsonText || !jsonText.trim()) return;
        try {
            var profiles = JSON.parse(jsonText);
            var changed = false;
            var copy = currentSoftwarePresetConfig.slice();

            for (var name in profiles) {
                if (!profiles.hasOwnProperty(name)) continue;
                var trimmedName = (name || "").trim();
                if (!trimmedName) continue;

                if (isBuiltinSoftwarePresetId(trimmedName)) continue;

                var entry = profiles[name];
                var bands = [];
                var preamp = 0.0;
                var parametricBands = null;

                if (Array.isArray(entry) && entry.length === 10) {
                    bands = entry.slice();
                } else if (entry && typeof entry === "object") {
                    if (Array.isArray(entry.bands) && entry.bands.length === 10) {
                        bands = entry.bands.slice();
                    }
                    if (entry.preamp !== undefined) {
                        preamp = Number(entry.preamp);
                    }
                    if (Array.isArray(entry.parametric_bands)) {
                        parametricBands = entry.parametric_bands.slice();
                    }
                }
                if (bands.length !== 10) continue;

                var foundIdx = -1;
                for (var i = 0; i < copy.length; i++) {
                    if (copy[i].id.toLowerCase() === trimmedName.toLowerCase()) {
                        foundIdx = i;
                        break;
                    }
                }

                if (foundIdx === -1) {
                    var newPreset = {
                        "id": trimmedName,
                        "label": trimmedName,
                        "visible": true,
                        "builtin": false,
                        "bands": bands.slice(),
                        "defaultBands": bands.slice(),
                        "preamp": preamp
                    };
                    if (parametricBands) newPreset["parametricBands"] = parametricBands;
                    copy.push(newPreset);
                    changed = true;
                } else {
                    var existing = copy[foundIdx];
                    var bandsDiffer = JSON.stringify(existing.bands) !== JSON.stringify(bands);
                    var preampDiffer = existing.preamp !== preamp;
                    var paramDiffer = JSON.stringify(existing.parametricBands) !== JSON.stringify(parametricBands);
                    if (bandsDiffer || preampDiffer || paramDiffer) {
                        var updated = Object.assign({}, existing);
                        updated.bands = bands.slice();
                        updated.preamp = preamp;
                        if (parametricBands) updated.parametricBands = parametricBands;
                        copy[foundIdx] = updated;
                        changed = true;
                    }
                }
            }
            if (changed) {
                root.saveSoftwarePresetConfig(copy);
            }
        } catch (_) {}
    }

    function toggleSoftwarePresetVisibility(idx) {
        if (idx < 0 || idx >= currentSoftwarePresetConfig.length) return;
        var copy = currentSoftwarePresetConfig.slice();
        var item = Object.assign({}, copy[idx]);
        item.visible = !item.visible;
        copy[idx] = item;
        root.saveSoftwarePresetConfig(copy);
    }

    function moveSoftwarePresetUp(idx) {
        if (idx <= 0 || idx >= currentSoftwarePresetConfig.length) return;
        var copy = currentSoftwarePresetConfig.slice();
        var temp = copy[idx];
        copy[idx] = copy[idx - 1];
        copy[idx - 1] = temp;
        if (editingSoftwareIndex === idx) editingSoftwareIndex = idx - 1;
        else if (editingSoftwareIndex === idx - 1) editingSoftwareIndex = idx;
        root.saveSoftwarePresetConfig(copy);
    }

    function moveSoftwarePresetDown(idx) {
        if (idx < 0 || idx >= currentSoftwarePresetConfig.length - 1) return;
        var copy = currentSoftwarePresetConfig.slice();
        var temp = copy[idx];
        copy[idx] = copy[idx + 1];
        copy[idx + 1] = temp;
        if (editingSoftwareIndex === idx) editingSoftwareIndex = idx + 1;
        else if (editingSoftwareIndex === idx + 1) editingSoftwareIndex = idx;
        root.saveSoftwarePresetConfig(copy);
    }

    function setActiveSoftwarePreset(presetId) {
        if (!presetId) return;
        currentActiveSoftwarePreset = presetId;
        root.saveSetting("softwareEqPreset", presetId);
        Quickshell.execDetached([root.ctlBin, "software-eq", presetId]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Активирован пресет «{name}»", { name: root.tr(presetId) }), "", "tune");
        }
    }

    function isSoftwarePresetActive(presetId, presetLabel) {
        var act = (currentActiveSoftwarePreset || "").toLowerCase().trim();
        var idLower = (presetId || "").toLowerCase().trim();
        var labelLower = (presetLabel || "").toLowerCase().trim();
        if (act === idLower || act === labelLower) return true;
        var cleanAct = act.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        var cleanId = idLower.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        var cleanLabel = labelLower.replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
        if (cleanAct === cleanId || cleanAct === cleanLabel) return true;
        return false;
    }

    function recalc10BandsFromParametric() {
        var pBands = editingSoftwareParametricBands;
        if (!pBands || pBands.length === 0) return;
        var freqs = [31.25, 62.5, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];
        var newBands = [];
        for (var i = 0; i < 10; i++) {
            var f = freqs[i];
            var tot = 0.0;
            for (var k = 0; k < pBands.length; k++) {
                var pb = pBands[k];
                if (pb.mute) continue;
                var f0 = Math.max(1.0, Number(pb.frequency || 1000.0));
                var g = Number(pb.gain || 0.0);
                var q = Math.max(0.1, Number(pb.q || 1.41));
                var t = pb.type || "Bell";
                if (g === 0.0 && t !== "Low-pass" && t !== "High-pass" && t !== "Notch") continue;

                var r = f / f0;
                if (t === "Bell") {
                    var a = Math.pow(10.0, g / 40.0);
                    var w = r - (1.0 / r);
                    var num = w * w + Math.pow(a / q, 2);
                    var den = w * w + Math.pow(1.0 / (a * q), 2);
                    tot += 10.0 * Math.log(Math.max(1e-12, num / den)) / Math.LN10;
                } else if (t === "Low-shelf") {
                    var aLs = Math.pow(10.0, g / 40.0);
                    var midLs = Math.pow(r * Math.sqrt(aLs) / q, 2);
                    var numLs = Math.pow(aLs - r * r, 2) + midLs;
                    var denLs = Math.pow(1.0 - aLs * r * r, 2) + midLs;
                    tot += 10.0 * Math.log(Math.max(1e-12, (aLs * aLs) * numLs / denLs)) / Math.LN10;
                } else if (t === "High-shelf") {
                    var aHs = Math.pow(10.0, g / 40.0);
                    var invR = 1.0 / r;
                    var midHs = Math.pow(invR * Math.sqrt(aHs) / q, 2);
                    var numHs = Math.pow(aHs - invR * invR, 2) + midHs;
                    var denHs = Math.pow(1.0 - aHs * invR * invR, 2) + midHs;
                    tot += 10.0 * Math.log(Math.max(1e-12, (aHs * aHs) * numHs / denHs)) / Math.LN10;
                } else if (t === "Low-pass") {
                    tot += -10.0 * Math.log(1.0 + Math.pow(r, 4)) / Math.LN10;
                } else if (t === "High-pass") {
                    tot += -10.0 * Math.log(1.0 + Math.pow(1.0 / r, 4)) / Math.LN10;
                } else if (t === "Notch") {
                    var wNo = r - (1.0 / r);
                    var numNo = wNo * wNo;
                    var denNo = numNo + Math.pow(1.0 / q, 2);
                    tot += 10.0 * Math.log(Math.max(1e-4, numNo / denNo)) / Math.LN10;
                }
            }
            newBands.push(Math.round(Math.max(-15.0, Math.min(15.0, tot)) * 10) / 10.0);
        }
        editingSoftwareBands = newBands;
    }

    function setEditingSoftwarePreamp(val) {
        editingSoftwarePreamp = Math.round(Math.max(-24.0, Math.min(12.0, Number(val))) * 10) / 10.0;
    }

    function autoComputePreamp() {
        var maxG = 0.0;
        var pBands = editingSoftwareParametricBands;
        if (pBands && pBands.length > 0) {
            for (var i = 0; i < pBands.length; i++) {
                if (!pBands[i].mute && Number(pBands[i].gain) > maxG) {
                    maxG = Number(pBands[i].gain);
                }
            }
        }
        if (editingSoftwareBands && editingSoftwareBands.length > 0) {
            for (var j = 0; j < editingSoftwareBands.length; j++) {
                if (Number(editingSoftwareBands[j]) > maxG) {
                    maxG = Number(editingSoftwareBands[j]);
                }
            }
        }
        if (maxG > 0.0) {
            editingSoftwarePreamp = Math.round(-maxG * 10) / 10.0;
        } else {
            editingSoftwarePreamp = 0.0;
        }
        ToastService.showInfo("Pre-Amp", root.tr("Pre-Amp установлен: {val} dB", { val: (editingSoftwarePreamp > 0 ? "+" : "") + editingSoftwarePreamp.toFixed(1) }), "", "speed");
    }

    function setParametricBandGain(bandIdx, dbVal) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        copy[bandIdx].gain = Math.round(Math.max(-24.0, Math.min(24.0, Number(dbVal))) * 10) / 10.0;
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function adjustParametricBandGain(bandIdx, delta) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        var cur = Number(copy[bandIdx].gain || 0.0);
        copy[bandIdx].gain = Math.round(Math.max(-24.0, Math.min(24.0, cur + delta)) * 10) / 10.0;
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function adjustParametricBandFreq(bandIdx, factor) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        var cur = Number(copy[bandIdx].frequency || 1000.0);
        copy[bandIdx].frequency = Math.round(Math.max(20.0, Math.min(20000.0, cur * factor)) * 10) / 10.0;
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function setParametricBandFreq(bandIdx, hz) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        copy[bandIdx].frequency = Math.round(Math.max(20.0, Math.min(20000.0, Number(hz))) * 10) / 10.0;
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function adjustParametricBandQ(bandIdx, delta) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        var cur = Number(copy[bandIdx].q || 1.41);
        copy[bandIdx].q = Math.round(Math.max(0.1, Math.min(10.0, cur + delta)) * 100) / 100.0;
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function setParametricBandQ(bandIdx, qVal) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        copy[bandIdx].q = Math.round(Math.max(0.1, Math.min(10.0, Number(qVal))) * 100) / 100.0;
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function cycleParametricBandType(bandIdx) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var types = ["Bell", "Low-shelf", "High-shelf", "Low-pass", "High-pass", "Notch"];
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        var cur = copy[bandIdx].type || "Bell";
        var idx = types.indexOf(cur);
        var nextType = types[(idx + 1) % types.length];
        copy[bandIdx].type = nextType;
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function toggleParametricBandMute(bandIdx) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        copy[bandIdx].mute = !copy[bandIdx].mute;
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function addParametricBand() {
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands || []));
        copy.push({
            "frequency": 1000.0,
            "gain": 0.0,
            "q": 1.41,
            "type": "Bell",
            "mode": "RLC (BT)",
            "slope": "x1",
            "mute": false,
            "solo": false
        });
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function removeParametricBand(bandIdx) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        if (editingSoftwareParametricBands.length <= 1) {
            ToastService.showError(root.tr("Эквалайзер"), root.tr("Должен оставаться хотя бы 1 фильтр"));
            return;
        }
        var copy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        copy.splice(bandIdx, 1);
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function openSoftwarePresetEditor(idx) {
        if (editingSoftwareIndex === idx) {
            editingSoftwareIndex = -1;
            editingSoftwareBands = [];
            editingSoftwareParametricBands = [];
            editingSoftwarePreamp = 0.0;
            return;
        }
        editingSoftwareIndex = idx;
        var item = currentSoftwarePresetConfig[idx];
        if (item && item.bands && item.bands.length === 10) {
            editingSoftwareBands = item.bands.slice();
        } else {
            editingSoftwareBands = getDefaultBandsForSoftwareId(item.id);
        }

        if (item && item.preamp !== undefined) {
            editingSoftwarePreamp = Number(item.preamp);
        } else {
            editingSoftwarePreamp = getDefaultPreampForSoftwareId(item.id);
        }

        if (item && Array.isArray(item.parametricBands) && item.parametricBands.length > 0) {
            editingSoftwareParametricBands = JSON.parse(JSON.stringify(item.parametricBands));
            softwareEditorViewMode = 1;
        } else {
            var stdFreqs = [31.25, 62.5, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];
            var synth = [];
            for (var i = 0; i < 10; i++) {
                synth.push({
                    "frequency": stdFreqs[i],
                    "gain": editingSoftwareBands[i] || 0.0,
                    "q": 1.41,
                    "type": (i === 0) ? "Low-shelf" : (i === 9 ? "High-shelf" : "Bell"),
                    "mode": "RLC (BT)",
                    "slope": "x1",
                    "mute": false,
                    "solo": false
                });
            }
            editingSoftwareParametricBands = synth;
            softwareEditorViewMode = 0;
        }
    }

    function _synthGraphicParametric(bands) {
        var stdFreqs = [31.25, 62.5, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];
        var synth = [];
        for (var i = 0; i < 10; i++) {
            synth.push({
                "frequency": stdFreqs[i],
                "gain": (bands && bands[i] !== undefined) ? bands[i] : 0.0,
                "q": 1.41,
                "type": (i === 0) ? "Low-shelf" : (i === 9 ? "High-shelf" : "Bell"),
                "mode": "RLC (BT)",
                "slope": "x1",
                "mute": false,
                "solo": false
            });
        }
        return synth;
    }

    function _isStandard10BandParametric() {
        var stdFreqs = [31.25, 62.5, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];
        if (!editingSoftwareParametricBands || editingSoftwareParametricBands.length !== 10)
            return false;
        for (var i = 0; i < 10; i++) {
            if (Math.abs(Number(editingSoftwareParametricBands[i].frequency || 0) - stdFreqs[i]) > 2.0)
                return false;
        }
        return true;
    }

    function setSoftwareBandValue(bandIdx, dbVal) {
        var copy = editingSoftwareBands.slice();
        copy[bandIdx] = Math.round(Math.max(-15.0, Math.min(15.0, Number(dbVal))) * 2) / 2.0;
        editingSoftwareBands = copy;
        if (_isStandard10BandParametric()) {
            var pCopy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
            pCopy[bandIdx].gain = copy[bandIdx];
            editingSoftwareParametricBands = pCopy;
        } else {
            // Graphic slider edit switches filter set to aligned 10-band IIR so saved EasyEffects output matches sliders.
            editingSoftwareParametricBands = _synthGraphicParametric(copy);
        }
    }

    function saveEditedSoftwarePreset() {
        if (editingSoftwareIndex < 0 || editingSoftwareIndex >= currentSoftwarePresetConfig.length) return;
        var copy = currentSoftwarePresetConfig.slice();
        var item = Object.assign({}, copy[editingSoftwareIndex]);
        item.bands = editingSoftwareBands.slice();
        item.preamp = editingSoftwarePreamp;
        item.parametricBands = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        copy[editingSoftwareIndex] = item;
        root.saveSoftwarePresetConfig(copy);

        var payload = {
            "bands": item.bands,
            "preamp": item.preamp,
            "parametric_bands": item.parametricBands
        };
        Quickshell.execDetached([root.ctlBin, "software-eq-save", item.id, JSON.stringify(payload)]);
        ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Пресет «{name}» сохранен в EasyEffects", { name: root.tr(item.label || item.id) }), "", "tune");
    }

    function resetEditedSoftwarePreset() {
        if (editingSoftwareIndex < 0 || editingSoftwareIndex >= currentSoftwarePresetConfig.length) return;
        var item = currentSoftwarePresetConfig[editingSoftwareIndex];
        var defBands = (item.defaultBands && item.defaultBands.length === 10) ? item.defaultBands.slice() : getDefaultBandsForSoftwareId(item.id);
        var defPreamp = getDefaultPreampForSoftwareId(item.id);
        var defParam = getDefaultParametricForSoftwareId(item.id);

        editingSoftwareBands = defBands.slice();
        editingSoftwarePreamp = defPreamp;
        editingSoftwareParametricBands = JSON.parse(JSON.stringify(defParam));

        var copy = currentSoftwarePresetConfig.slice();
        var updated = Object.assign({}, copy[editingSoftwareIndex]);
        updated.bands = defBands.slice();
        updated.preamp = defPreamp;
        updated.parametricBands = JSON.parse(JSON.stringify(defParam));
        copy[editingSoftwareIndex] = updated;
        root.saveSoftwarePresetConfig(copy);

        if (item.builtin) {
            Quickshell.execDetached([root.ctlBin, "software-eq-reset", item.id]);
            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Пресет «{name}» сброшен к заводским", { name: root.tr(item.label || item.id) }), "", "restore");
        } else {
            var payload = {
                "bands": defBands,
                "preamp": defPreamp,
                "parametric_bands": defParam
            };
            Quickshell.execDetached([root.ctlBin, "software-eq-save", item.id, JSON.stringify(payload)]);
            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Пресет «{name}» сброшен в 0 dB", { name: root.tr(item.label || item.id) }), "", "restore");
        }
    }

    function zeroAllSoftwareBands() {
        editingSoftwareBands = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
        editingSoftwarePreamp = 0.0;
        var pCopy = JSON.parse(JSON.stringify(editingSoftwareParametricBands));
        for (var i = 0; i < pCopy.length; i++) {
            pCopy[i].gain = 0.0;
        }
        editingSoftwareParametricBands = pCopy;
    }

    function deleteCustomSoftwarePreset(idx) {
        if (idx < 0 || idx >= currentSoftwarePresetConfig.length) return;
        var item = currentSoftwarePresetConfig[idx];
        if (item.builtin || isBuiltinSoftwarePresetId(item.id)) return;

        if (editingSoftwareIndex === idx) {
            editingSoftwareIndex = -1;
            editingSoftwareBands = [];
            editingSoftwareParametricBands = [];
            editingSoftwarePreamp = 0.0;
        } else if (editingSoftwareIndex > idx) {
            editingSoftwareIndex--;
        }

        var copy = currentSoftwarePresetConfig.slice();
        copy.splice(idx, 1);
        root.saveSoftwarePresetConfig(copy);

        Quickshell.execDetached([root.ctlBin, "software-eq-delete", item.id]);
        ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Пресет «{name}» удален", { name: (item.label || item.id) }), "", "delete");
    }

    function createNewSoftwarePreset(name) {
        var trimmed = (name || "").trim();
        if (!trimmed) {
            ToastService.showError(root.tr("Ошибка"), root.tr("Введите название для пресета"));
            return;
        }
        if (isBuiltinSoftwarePresetId(trimmed)) {
            ToastService.showError(root.tr("Ошибка"), root.tr("Имя «{name}» зарезервировано для заводских пресетов", { name: trimmed }));
            return;
        }
        for (var i = 0; i < currentSoftwarePresetConfig.length; i++) {
            if (currentSoftwarePresetConfig[i].id.toLowerCase() === trimmed.toLowerCase()) {
                ToastService.showError(root.tr("Ошибка"), root.tr("Пресет «{name}» уже существует", { name: trimmed }));
                return;
            }
        }

        var stdFreqs = [31.25, 62.5, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0];
        var synth = [];
        for (var s = 0; s < 10; s++) {
            synth.push({
                "frequency": stdFreqs[s],
                "gain": 0.0,
                "q": 1.41,
                "type": (s === 0) ? "Low-shelf" : (s === 9 ? "High-shelf" : "Bell"),
                "mode": "RLC (BT)",
                "slope": "x1",
                "mute": false,
                "solo": false
            });
        }

        var newPreset = {
            "id": trimmed,
            "label": trimmed,
            "visible": true,
            "builtin": false,
            "bands": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            "defaultBands": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            "preamp": 0.0,
            "parametricBands": synth
        };

        var copy = currentSoftwarePresetConfig.slice();
        copy.push(newPreset);
        root.saveSoftwarePresetConfig(copy);

        var payload = {
            "bands": newPreset.bands,
            "preamp": 0.0,
            "parametric_bands": synth
        };
        Quickshell.execDetached([root.ctlBin, "software-eq-save", trimmed, JSON.stringify(payload)]);
        isCreatingSoftwarePreset = false;

        openSoftwarePresetEditor(copy.length - 1);
        ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Создан пресет «{name}». Настройте частоты ниже.", { name: trimmed }), "", "add");
    }

    // --- ФУНКЦИИ И ОБРАБОТЧИКИ ЭКВАЛАЙЗЕРА МИКРОФОНА ---
    function getCanonicalBuiltinMicId(id) {
        if (!id) return null;
        var lower = id.toLowerCase().trim();
        if (lower === "default" || lower === "по умолчанию" || lower === "чистый голос" || lower === "по умолчанию (чистый голос)") return "По умолчанию (Чистый голос)";
        if (lower === "boost" || lower === "mic boost" || lower === "усиление микрофона" || lower === "усиление микрофона (mic boost)") return "Усиление микрофона (Mic Boost)";
        if (lower === "broadcast" || lower === "вещание" || lower === "стрим" || lower === "вещание (broadcast / стрим)") return "Вещание (Broadcast / Стрим)";
        if (lower === "conference" || lower === "конференция" || lower === "конференция (conference)") return "Конференция (Conference)";
        return null;
    }

    function isBuiltinMicPresetId(id) {
        return getCanonicalBuiltinMicId(id) !== null;
    }

    function getDefaultBandsForMicId(canonical) {
        for (var i = 0; i < defaultMicPresets.length; i++) {
            if (defaultMicPresets[i].id === canonical) {
                return defaultMicPresets[i].defaultBands.slice();
            }
        }
        return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    }

    function initMicPresetConfig() {
        var loaded = null;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && Array.isArray(SettingsData.pluginSettings[root.pluginId].micPresetConfig)) {
            loaded = SettingsData.pluginSettings[root.pluginId].micPresetConfig;
        } else {
            loaded = root.loadValue("micPresetConfig", null);
        }
        var baseList = [];
        if (loaded && Array.isArray(loaded) && loaded.length > 0) {
            baseList = loaded.slice();
        } else {
            baseList = defaultMicPresets.slice();
        }

        var normalized = [];
        var seenBuiltin = {};
        var seenCustom = {};

        for (var i = 0; i < baseList.length; i++) {
            var rawItem = baseList[i];
            if (!rawItem || typeof rawItem !== "object") continue;
            var item = Object.assign({}, rawItem);
            var canonical = getCanonicalBuiltinMicId(item.id) || getCanonicalBuiltinMicId(item.label);

            if (canonical !== null) {
                if (seenBuiltin[canonical]) continue;
                seenBuiltin[canonical] = true;
                item.id = canonical;
                item.label = canonical;
                item.builtin = true;
                item.defaultBands = getDefaultBandsForMicId(canonical);
                if (!item.bands || !Array.isArray(item.bands) || item.bands.length !== 10) {
                    item.bands = item.defaultBands.slice();
                }
            } else {
                var cleanId = (item.id || item.label || "").trim();
                if (!cleanId) continue;
                var lowerId = cleanId.toLowerCase();
                if (seenCustom[lowerId]) continue;
                seenCustom[lowerId] = true;
                item.id = cleanId;
                item.label = cleanId;
                item.builtin = false;
                if (!item.bands || !Array.isArray(item.bands) || item.bands.length !== 10) {
                    item.bands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
                }
                if (!item.defaultBands || !Array.isArray(item.defaultBands) || item.defaultBands.length !== 10) {
                    item.defaultBands = item.bands.slice();
                }
            }
            if (item.visible === undefined) item.visible = true;
            normalized.push(item);
        }

        for (var d = 0; d < defaultMicPresets.length; d++) {
            var defItem = defaultMicPresets[d];
            if (!seenBuiltin[defItem.id]) {
                normalized.push(Object.assign({}, defItem));
                seenBuiltin[defItem.id] = true;
            }
        }

        currentMicPresetConfig = normalized;
        if (JSON.stringify(normalized) !== JSON.stringify(loaded)) {
            root.saveMicPresetConfig(normalized);
        }
    }

    function saveMicPresetConfig(copy) {
        currentMicPresetConfig = copy;
        root.saveValue("micPresetConfig", copy);
        SettingsData.setPluginSetting(root.pluginId, "micPresetConfig", copy);
        if (root.pluginService && root.pluginService.savePluginData) {
            root.pluginService.savePluginData(root.pluginId, "micPresetConfig", copy);
        } else if (typeof PluginService !== "undefined" && PluginService && PluginService.savePluginData) {
            PluginService.savePluginData(root.pluginId, "micPresetConfig", copy);
        }
    }

    function loadActiveMicPreset() {
        var p = (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && SettingsData.pluginSettings[root.pluginId].micEqPreset)
            ? SettingsData.pluginSettings[root.pluginId].micEqPreset
            : root.loadValue("micEqPreset", "По умолчанию (Чистый голос)");
        var can = getCanonicalBuiltinMicId(p) || p;
        if (can && currentActiveMicPreset !== can) {
            currentActiveMicPreset = can;
        }
        if (p && can && p !== can) {
            root.saveSetting("micEqPreset", can);
        }
    }

    function setActiveMicPreset(presetId) {
        if (!presetId) return;
        var can = getCanonicalBuiltinMicId(presetId) || presetId;
        currentActiveMicPreset = can;
        root.saveValue("micEqPreset", can);
        SettingsData.setPluginSetting(root.pluginId, "micEqPreset", can);
        if (root.pluginService && root.pluginService.savePluginData) {
            root.pluginService.savePluginData(root.pluginId, "micEqPreset", can);
        } else if (typeof PluginService !== "undefined" && PluginService && PluginService.savePluginData) {
            PluginService.savePluginData(root.pluginId, "micEqPreset", can);
        }
        Quickshell.execDetached([root.ctlBin, "mic-eq", can]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Активирован профиль «{name}»", { name: root.tr(can) }), "", "mic");
        }
    }

    function loadActiveSpatialProfile() {
        var p = (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId] && SettingsData.pluginSettings[root.pluginId].spatialProfile)
            ? SettingsData.pluginSettings[root.pluginId].spatialProfile
            : root.loadValue("spatialProfile", "razer_thx");
        if (p && activeSpatialProfile !== p) {
            activeSpatialProfile = p;
        }
    }

    function selectSpatialProfile(profId) {
        if (!profId) return;
        activeSpatialProfile = profId;
        root.saveValue("spatialProfile", profId);
        SettingsData.setPluginSetting(root.pluginId, "spatialProfile", profId);
        Quickshell.execDetached([root.ctlBin, "spatial-profile", profId]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo("7.1 Spatial Audio", root.tr("Активирован профиль: {name}", { name: profId }), "", "surround_sound");
        }
    }

    function isMicPresetActive(presetId, presetLabel) {
        var act = (currentActiveMicPreset || "").toLowerCase().trim();
        var idLower = (presetId || "").toLowerCase().trim();
        var labelLower = (presetLabel || "").toLowerCase().trim();
        if (act === idLower || act === labelLower) return true;
        var canAct = getCanonicalBuiltinMicId(act);
        var canId = getCanonicalBuiltinMicId(idLower);
        if (canAct && canId && canAct === canId) return true;
        return false;
    }

    function createNewMicPreset(name) {
        if (!name || !name.trim()) return;
        var cleanName = name.trim();
        for (var i = 0; i < currentMicPresetConfig.length; i++) {
            if (currentMicPresetConfig[i].id.toLowerCase() === cleanName.toLowerCase()) {
                if (typeof ToastService !== "undefined") {
                    ToastService.showWarn(root.tr("Эквалайзер микрофона"), root.tr("Профиль с таким именем уже существует"), "");
                }
                return;
            }
        }
        var newPreset = {
            "id": cleanName,
            "label": cleanName,
            "visible": true,
            "builtin": false,
            "bands": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            "defaultBands": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        };
        var copy = currentMicPresetConfig.slice();
        copy.push(newPreset);
        saveMicPresetConfig(copy);
        setActiveMicPreset(cleanName);
        editingMicIndex = copy.length - 1;
        editingMicBands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        isCreatingMicPreset = false;
        Quickshell.execDetached([root.ctlBin, "mic-eq-save", cleanName, "0", "0", "0", "0", "0", "0", "0", "0", "0", "0"]);
    }

    function resetMicPreset(idx) {
        if (idx < 0 || idx >= currentMicPresetConfig.length) return;
        var copy = currentMicPresetConfig.slice();
        var item = Object.assign({}, copy[idx]);
        item.bands = item.defaultBands ? item.defaultBands.slice() : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        copy[idx] = item;
        saveMicPresetConfig(copy);
        if (editingMicIndex === idx) {
            editingMicBands = item.bands.slice();
        }
        Quickshell.execDetached([root.ctlBin, "mic-eq-reset", item.id]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Профиль «{name}» сброшен", { name: root.tr(item.label || item.id) }), "", "restore");
        }
    }

    function deleteMicPreset(idx) {
        if (idx < 0 || idx >= currentMicPresetConfig.length) return;
        var item = currentMicPresetConfig[idx];
        if (item.builtin) return;
        var copy = currentMicPresetConfig.slice();
        copy.splice(idx, 1);
        saveMicPresetConfig(copy);
        if (editingMicIndex === idx) {
            editingMicIndex = -1;
            editingMicBands = [];
        } else if (editingMicIndex > idx) {
            editingMicIndex--;
        }
        Quickshell.execDetached([root.ctlBin, "mic-eq-delete", item.id]);
        if (isMicPresetActive(item.id, item.label)) {
            setActiveMicPreset("По умолчанию (Чистый голос)");
        }
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Профиль «{name}» удален", { name: (item.label || item.id) }), "", "delete");
        }
    }

    function setMicBandValue(bandIdx, dbVal) {
        if (editingMicIndex < 0 || editingMicIndex >= currentMicPresetConfig.length) return;
        var copy = editingMicBands.slice();
        copy[bandIdx] = Math.max(-12.0, Math.min(12.0, Math.round(dbVal * 2) / 2));
        editingMicBands = copy;
        liveMicEqDebounce.restart();
    }

    function applyLiveMicEq() {
        if (editingMicIndex < 0 || editingMicIndex >= currentMicPresetConfig.length) return;
        var copy = currentMicPresetConfig.slice();
        var item = Object.assign({}, copy[editingMicIndex]);
        item.bands = editingMicBands.slice();
        copy[editingMicIndex] = item;
        currentMicPresetConfig = copy;
        root.saveMicPresetConfig(copy);

        var cmd = [root.ctlBin, "mic-eq-save", item.id];
        for (var i = 0; i < 10; i++) {
            cmd.push(String(item.bands[i]));
        }
        Quickshell.execDetached(cmd);
    }

    function saveEditedMicPreset() {
        applyLiveMicEq();
        if (editingMicIndex >= 0 && editingMicIndex < currentMicPresetConfig.length) {
            var item = currentMicPresetConfig[editingMicIndex];
            if (typeof ToastService !== "undefined") {
                ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Профиль «{name}» сохранен", { name: root.tr(item.label || item.id) }), "", "tune");
            }
        }
    }

    function openMicPresetEditor(idx) {
        if (editingMicIndex === idx) {
            editingMicIndex = -1;
            editingMicBands = [];
            return;
        }
        editingMicIndex = idx;
        var item = currentMicPresetConfig[idx];
        if (item.bands && item.bands.length === 10) {
            editingMicBands = item.bands.slice();
        } else if (item.defaultBands && item.defaultBands.length === 10) {
            editingMicBands = item.defaultBands.slice();
        } else {
            editingMicBands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        }
    }

    function zeroAllMicBands() {
        if (editingMicIndex < 0 || editingMicIndex >= currentMicPresetConfig.length) return;
        var copy = currentMicPresetConfig.slice();
        var item = Object.assign({}, copy[editingMicIndex]);
        item.bands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        copy[editingMicIndex] = item;
        saveMicPresetConfig(copy);
        editingMicBands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        Quickshell.execDetached([root.ctlBin, "mic-eq-save", item.id, "0", "0", "0", "0", "0", "0", "0", "0", "0", "0"]);
    }

    function syncFromMicProfilesJson(jsonText) {
        if (!jsonText || !jsonText.trim()) return;
        try {
            var profiles = JSON.parse(jsonText);
            var changed = false;
            var copy = currentMicPresetConfig.slice();

            for (var name in profiles) {
                if (!profiles.hasOwnProperty(name)) continue;
                var trimmedName = (name || "").trim();
                if (!trimmedName) continue;

                var canonical = getCanonicalBuiltinMicId(trimmedName);
                if (canonical !== null) continue;

                var bands = profiles[name];
                if (!Array.isArray(bands) || bands.length !== 10) continue;

                var foundIdx = -1;
                for (var i = 0; i < copy.length; i++) {
                    if (copy[i].id.toLowerCase() === trimmedName.toLowerCase()) {
                        foundIdx = i;
                        break;
                    }
                }

                if (foundIdx === -1) {
                    copy.push({
                        "id": trimmedName,
                        "label": trimmedName,
                        "visible": true,
                        "builtin": false,
                        "bands": bands.slice(),
                        "defaultBands": bands.slice()
                    });
                    changed = true;
                } else {
                    if (JSON.stringify(copy[foundIdx].bands) !== JSON.stringify(bands)) {
                        copy[foundIdx] = Object.assign({}, copy[foundIdx], {
                            "bands": bands.slice(),
                            "defaultBands": bands.slice()
                        });
                        changed = true;
                    }
                }
            }

            if (changed) {
                saveMicPresetConfig(copy);
            }
        } catch (e) {
            console.error("syncFromMicProfilesJson error: " + e);
        }
    }

    // --- НАВИГАЦИОННАЯ ПАНЕЛЬ ВКЛАДОК (DTabBar) ---
    DTabBar {
        id: settingsTabBar
        width: parent ? parent.width : 0
        tabHeight: 48
        showIcons: true
        equalWidthTabs: true
        currentIndex: root.selectedTab
        model: [
            { "text": root.tr("Основные"), "icon": "settings" },
            { "text": root.tr("Звук"), "icon": "graphic_eq" },
            { "text": root.tr("Микрофон"), "icon": "mic" }
        ]
        onTabClicked: index => {
            currentIndex = index;
            root.selectedTab = index;
            if (index === 0) tabGeneral.loadValue();
            else if (index === 1) root.reloadTab(tabAudio);
            else if (index === 2) root.reloadTab(tabMic);
        }
        Component.onCompleted: Qt.callLater(updateIndicator)
    }

    GeneralTab {
        id: tabGeneral
        root: root
    }

    AudioTab {
        id: tabAudio
        root: root
    }

    MicTab {
        id: tabMic
        root: root
    }
}
