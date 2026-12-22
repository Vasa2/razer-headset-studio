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

    component WatchedFile : FileView {
        id: watcher
        property int debounceMs: 100
        watchChanges: true
        onFileChanged: _reloadTimer.restart()
        property Timer _reloadTimer: Timer {
            interval: watcher.debounceMs
            repeat: false
            onTriggered: watcher.reload()
        }
    }

    function _readSetting(pluginDataObj, key, fallback) {
        if (pluginDataObj && pluginDataObj[key] !== undefined) return pluginDataObj[key];
        var ps = SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"];
        if (ps && ps[key] !== undefined) return ps[key];
        return fallback;
    }

    function _extractProcJson(text) {
        var out = (text || "").trim();
        var s = out.indexOf("{");
        var e = out.lastIndexOf("}");
        if (s !== -1 && e > s) return JSON.parse(out.substring(s, e + 1));
        return null;
    }

    function _cleanEmoji(s) {
        return (s || "").toString().replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
    }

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
    readonly property bool showEstimatedTimeInTray: root._readSetting(root.pluginData, "showEstimatedTimeInTray", true)
    readonly property bool showBatteryPercentInTray: root._readSetting(root.pluginData, "showBatteryPercentInTray", true)
    readonly property bool showMicStatusInTray: root._readSetting(root.pluginData, "showMicStatusInTray", true)

    // Hardware status properties (bound reactively to persistent settings)
    property bool sidetoneEnabled: root._readSetting(null, "sidetoneEnabled", false)
    property int sidetoneLevel: root._readSetting(null, "sidetoneLevel", 10)
    property bool bassBoostActive: root._readSetting(null, "bassBoostEnabled", false)
    property bool voiceClarityActive: root._readSetting(null, "voiceClarityEnabled", false)
    property bool soundNormActive: root._readSetting(null, "soundNormalizationEnabled", false)
    property bool spatialActive: root._readSetting(null, "spatialAudioEnabled", false)
    property string spatialProfile: root._readSetting(null, "spatialProfile", "razer_thx")

    function _readWatcherJson(w) {
        try { return (w && w.text) ? JSON.parse(w.text() || "{}") : {}; } catch (_) { return {}; }
    }

    property string activePreset: {
        var fromFile = (activePresetWatcher && activePresetWatcher.text) ? (activePresetWatcher.text() || "").trim() : "";
        return fromFile || root._readSetting(root.pluginData, "hardwareEqPreset", "AutoEQ (Harman)");
    }

    property string eqMode: {
        var data = _readWatcherJson(eqModeWatcher);
        return data.mode || root._readSetting(null, "eqMode", "hardware");
    }

    property string activeSoftwarePreset: {
        var data = _readWatcherJson(eqModeWatcher);
        return data.software_preset || root._readSetting(null, "softwareEqPreset", "AutoEQ (Harman Studio)");
    }

    readonly property var defaultSoftwarePresetConfig: [
        { id: "AutoEQ (Harman Studio)", label: "AutoEQ (Harman Studio)", visible: true, builtin: true, bands: [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8], defaultBands: [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8], preamp: -8.4 },
        { id: "Flat (0 dB)", label: "Flat (0 dB)", visible: true, builtin: true, bands: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], defaultBands: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], preamp: 0.0 },
        { id: "Acoustic & Vocal", label: "Acoustic & Vocal", visible: true, builtin: true, bands: [-1.0, 0.0, 1.0, 2.0, 3.0, 3.5, 2.5, 1.5, 2.0, 1.0], defaultBands: [-1.0, 0.0, 1.0, 2.0, 3.0, 3.5, 2.5, 1.5, 2.0, 1.0], preamp: -5.2 },
        { id: "Bass Heavy (Electronic)", label: "Bass Heavy (Electronic)", visible: true, builtin: true, bands: [7.0, 6.0, 4.0, 1.5, 0.0, -1.0, 0.0, 1.5, 3.0, 4.0], defaultBands: [7.0, 6.0, 4.0, 1.5, 0.0, -1.0, 0.0, 1.5, 3.0, 4.0], preamp: -8.9 },
        { id: "Competitive FPS (Spatial)", label: "Competitive FPS (Spatial)", visible: true, builtin: true, bands: [-3.0, -2.0, -1.0, 1.0, 2.0, 3.5, 5.0, 4.5, 1.0, -2.0], defaultBands: [-3.0, -2.0, -1.0, 1.0, 2.0, 3.5, 5.0, 4.5, 1.0, -2.0], preamp: -7.1 },
        { id: "Cinema & Immersion", label: "Cinema & Immersion", visible: true, builtin: true, bands: [4.5, 3.5, 1.5, 0.0, 0.5, 1.5, 2.5, 3.5, 4.0, 3.5], defaultBands: [4.5, 3.5, 1.5, 0.0, 0.5, 1.5, 2.5, 3.5, 4.0, 3.5], preamp: -5.9 }
    ]
    readonly property var activeSoftwarePresetConfig: {
        var cfg = root._readSetting(root.pluginData, "softwarePresetConfig", null);
        return Array.isArray(cfg) && cfg.length > 0 ? cfg : defaultSoftwarePresetConfig;
    }
    readonly property var visibleSoftwarePresets: activeSoftwarePresetConfig.filter(function(p) { return p.visible !== false; })
    property var currentSoftwareBands: [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8]

    readonly property var defaultTraySections: [
        { id: "batteryBar", label: "Полоса заряда аккумулятора", desc: "Цветной прогресс-бар уровня батареи гарнитуры", icon: "battery_charging_full", visible: true },
        { id: "sinkWarning", label: "Предупреждение о выводе звука", desc: "Кнопка переключения, если звук направлен мимо гарнитуры", icon: "volume_off", visible: true },
        { id: "volumeControl", label: "Громкость и микрофон", desc: "Регулятор громкости звука и кнопка отключения микрофона", icon: "volume_up", visible: true },
        { id: "enhancements", label: "Улучшения звука (Synapse)", desc: "Быстрые кнопки Bass Boost, Voice Clarity и Normalization", icon: "auto_fix_high", visible: false },
        { id: "sidetone", label: "Самопрослушивание (Sidetone)", desc: "Быстрое переключение и громкость мониторинга микрофона", icon: "hearing", visible: false },
        { id: "eqSection", label: "Аппаратный эквалайзер (DSP)", desc: "Кнопки выбора пресетов и 10-полосный редактор частот", icon: "equalizer", visible: true },
        { id: "easyEffects", label: "Кнопка EasyEffects", desc: "Кнопка быстрого запуска аудиопроцессора EasyEffects", icon: "tune", visible: true }
    ]
    readonly property var activeTraySectionsConfig: normalizeTraySections(root._readSetting(root.pluginData, "traySectionsConfig", null))
    property var traySectionsConfig: activeTraySectionsConfig

    function normalizeTraySections(loaded) {
        var defaults = defaultTraySections;
        var baseList = (loaded && Array.isArray(loaded) && loaded.length > 0) ? loaded : defaults;
        var out = [];
        var seen = {};
        for (var i = 0; i < baseList.length; i++) {
            var item = baseList[i];
            if (!item || !item.id || seen[item.id]) continue;
            seen[item.id] = true;
            for (var d = 0; d < defaults.length; d++) {
                if (defaults[d].id === item.id) {
                    var def = defaults[d];
                    out.push({ id: def.id, label: def.label, desc: def.desc, icon: def.icon, visible: item.visible !== undefined ? item.visible : def.visible });
                    break;
                }
            }
        }
        for (var j = 0; j < defaults.length; j++) {
            if (!seen[defaults[j].id]) {
                out.push(Object.assign({}, defaults[j]));
                seen[defaults[j].id] = true;
            }
        }
        return out;
    }

    function loadTraySectionsConfig() {
        var saved = root._readSetting(root.pluginData, "traySectionsConfig", null);
        traySectionsConfig = normalizeTraySections(Array.isArray(saved) ? saved : null);
    }

    function _toggleDspFeature(propName, settingKey, cliCmd, toastTitle, onMsg, offMsg, icon, extraArgs) {
        var next = !root[propName];
        root[propName] = next;
        Quickshell.execDetached([root.ctlBin, cliCmd, next ? "on" : "off"].concat(extraArgs || []));
        root.saveSetting(settingKey, next);
        ToastService.showInfo(toastTitle, next ? onMsg : offMsg, "", icon);
    }

    function toggleBassBoost() { _toggleDspFeature("bassBoostActive", "bassBoostEnabled", "bass-boost", "Bass Boost", root.tr("Насыщение басов включено"), root.tr("Насыщение басов выключено"), "graphic_eq"); }
    function toggleVoiceClarity() { _toggleDspFeature("voiceClarityActive", "voiceClarityEnabled", "voice-clarity", "Voice Clarity", root.tr("Четкость речи включена"), root.tr("Четкость речи выключена"), "record_voice_over"); }
    function toggleSoundNormalization() { _toggleDspFeature("soundNormActive", "soundNormalizationEnabled", "sound-normalization", "Sound Normalization", root.tr("Нормализация звука включена"), root.tr("Нормализация звука выключена"), "compress"); }
    function toggleSpatialAudio() { _toggleDspFeature("spatialActive", "spatialAudioEnabled", "spatial", "7.1 Spatial Audio", root.tr("Пространственный 7.1 звук включен"), root.tr("Пространственный 7.1 звук выключен"), "surround_sound"); }
    function toggleSidetone() { _toggleDspFeature("sidetoneEnabled", "sidetoneEnabled", "sidetone", root.tr("Самопрослушивание"), root.tr("Sidetone включен (Post-DSP)"), root.tr("Sidetone выключен"), "hearing", [String(sidetoneLevel)]); }

    function setSidetoneLevel(lvl) {
        sidetoneLevel = lvl;
        Quickshell.execDetached([root.ctlBin, "sidetone-vol", String(lvl)]);
        root.saveSetting("sidetoneLevel", lvl);
    }

    Connections {
        target: SettingsData
        function onPluginSettingsChanged() {
            var s = SettingsData.pluginSettings && SettingsData.pluginSettings["blacksharkBattery"];
            if (s) {
                if (s.hardwareEqPreset && s.hardwareEqPreset !== root.activePreset) root.selectPreset(s.hardwareEqPreset, false);
                var propMap = [
                    ["bassBoostEnabled", "bassBoostActive"],
                    ["voiceClarityEnabled", "voiceClarityActive"],
                    ["soundNormalizationEnabled", "soundNormActive"],
                    ["spatialAudioEnabled", "spatialActive"],
                    ["spatialProfile", "spatialProfile"],
                    ["sidetoneEnabled", "sidetoneEnabled"],
                    ["sidetoneLevel", "sidetoneLevel"]
                ];
                for (var i = 0; i < propMap.length; i++) {
                    var k = propMap[i][0], p = propMap[i][1];
                    if (s[k] !== undefined && s[k] !== root[p]) root[p] = s[k];
                }
                if (s.language !== undefined && s.language !== root._savedLangFromFile) root._savedLangFromFile = s.language;
            }
            root.syncCurrentBandsFromPresetConfig();
            root.loadTraySectionsConfig();
        }
    }

    onPluginDataChanged: {
        if (root.pluginData && root.pluginData.hardwareEqPreset && root.pluginData.hardwareEqPreset !== root.activePreset) {
            root.selectPreset(root.pluginData.hardwareEqPreset, false);
        }
        root.syncCurrentBandsFromPresetConfig();
        root.loadTraySectionsConfig();
    }

    // EQ bands: 10 hardware bands [31, 62, 125, 250, 500, 1k, 2k, 4k, 8k, 16k]
    property var currentBands: [6, 6, -4, 2, 4, 0, -5, 2, -3, 6]
    readonly property var bandFreqs: ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    property bool livePreview: true
    property bool isEqExpanded: true

    readonly property var defaultPresetConfig: [
        { id: "AutoEQ (Harman)", label: "AutoEQ (Harman)", visible: true, builtin: true, bands: [6, 6, -4, 2, 4, 0, -5, 2, -3, 6], defaultBands: [6, 6, -4, 2, 4, 0, -5, 2, -3, 6] },
        { id: "flat", label: "Flat (0 dB)", visible: true, builtin: true, bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], defaultBands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
        { id: "music", label: "Music", visible: true, builtin: true, bands: [4, 2, 0, 0, 1, 2, 3, 4, 3, 2], defaultBands: [4, 2, 0, 0, 1, 2, 3, 4, 3, 2] },
        { id: "game", label: "Game", visible: true, builtin: true, bands: [-2, -1, 0, 1, 2, 3, 4, 3, 1, 0], defaultBands: [-2, -1, 0, 1, 2, 3, 4, 3, 1, 0] },
        { id: "movie", label: "Movie", visible: true, builtin: true, bands: [5, 4, 2, 0, 0, 1, 2, 3, 4, 4], defaultBands: [5, 4, 2, 0, 0, 1, 2, 3, 4, 4] },
        { id: "FPS (Footsteps)", label: "FPS (Шаги)", visible: true, builtin: true, bands: [-2, -2, -1, 0, 1, 2, 4, 5, 2, -1], defaultBands: [-2, -2, -1, 0, 1, 2, 4, 5, 2, -1] }
    ]
    readonly property var activePresetConfig: {
        var cfg = root._readSetting(root.pluginData, "presetConfig", null);
        return Array.isArray(cfg) && cfg.length > 0 ? cfg : defaultPresetConfig;
    }
    readonly property var visiblePresets: activePresetConfig.filter(function(p) { return p.visible !== false; })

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

    function _findMatchingBands(cfg, name) {
        var nameLower = (name || "").toLowerCase().trim();
        for (var i = 0; i < cfg.length; i++) {
            var item = cfg[i];
            if (item && (item.id === name || item.label === name || String(item.id).toLowerCase() === nameLower || String(item.label).toLowerCase() === nameLower)) {
                return item;
            }
        }
        return null;
    }

    function _isPresetActive(activeVal, id, label, isSw) {
        var act = _cleanEmoji((activeVal || "").toLowerCase());
        var idL = _cleanEmoji((id || "").toLowerCase());
        var lblL = _cleanEmoji((label || "").toLowerCase());
        if (act === idL || act === lblL) return true;
        if (!isSw) {
            if ((act === "flat" || act === "flat (0 db)") && (idL === "flat" || idL === "flat (0 db)")) return true;
            if ((act === "fps" || act === "fps (footsteps)" || act === "fps (шаги)") && (idL === "fps (footsteps)" || idL === "fps (шаги)" || idL === "fps")) return true;
        }
        return false;
    }
    function _presetIcon(presetId, presetLabel, isSw) {
        var s = ((presetId || "") + " " + (presetLabel || "")).toLowerCase();
        if (s.indexOf("autoeq") !== -1 || s.indexOf("harman") !== -1) return "adjust";
        if (s.indexOf("fps") !== -1 || s.indexOf("footstep") !== -1 || s.indexOf("шаги") !== -1 || (isSw && s.indexOf("spatial") !== -1)) return "directions_walk";
        if (s.indexOf("game") !== -1 || s.indexOf("игра") !== -1 || (!isSw && s.indexOf("cs") !== -1)) return "sports_esports";
        if (s.indexOf("movie") !== -1 || s.indexOf("cinema") !== -1 || s.indexOf("кино") !== -1 || s.indexOf("фильм") !== -1 || (isSw && s.indexOf("immersion") !== -1)) return "movie";
        if (s.indexOf("music") !== -1 || s.indexOf("музык") !== -1 || s.indexOf("vocal") !== -1 || (isSw && s.indexOf("acoustic") !== -1)) return "music_note";
        if (s.indexOf("bass") !== -1 || s.indexOf("бас") !== -1 || (isSw && s.indexOf("electronic") !== -1)) return "speaker";
        if (s.indexOf("flat") !== -1) return "linear_scale";
        return isSw ? "tune" : "equalizer";
    }
    function isSoftwarePresetActiveInTray(id, label) { return _isPresetActive(root.activeSoftwarePreset, id, label, true); }
    function isPresetActiveInTray(id, label) { return _isPresetActive(root.activePreset, id, label, false); }
    function getPresetIcon(presetId, presetLabel) { return _presetIcon(presetId, presetLabel, false); }
    function getSoftwarePresetIcon(presetId, presetLabel) { return _presetIcon(presetId, presetLabel, true); }

    function _mergeProfilesJson(cfgList, jsonText, isSw) {
        if (!jsonText || !jsonText.trim()) return null;
        var profiles = JSON.parse(jsonText);
        var changed = false;
        var copy = cfgList.slice();
        for (var name in profiles) {
            if (!Object.prototype.hasOwnProperty.call(profiles, name)) continue;
            var trimmed = (name || "").trim();
            if (!trimmed) continue;
            var entry = profiles[name];
            var bands = null, preamp = 0.0, param = null;
            if (Array.isArray(entry) && entry.length === 10) bands = entry.slice();
            else if (isSw && entry && typeof entry === "object") {
                if (Array.isArray(entry.bands) && entry.bands.length === 10) bands = entry.bands.slice();
                if (entry.preamp !== undefined) preamp = Number(entry.preamp);
                if (Array.isArray(entry.parametric_bands)) param = entry.parametric_bands.slice();
            }
            if (!bands) continue;
            var idx = -1;
            for (var i = 0; i < copy.length; i++) {
                if (String(copy[i].id || "").toLowerCase() === trimmed.toLowerCase()) { idx = i; break; }
            }
            if (idx === -1) {
                var np = { id: trimmed, label: trimmed, visible: true, builtin: false, bands: bands.slice(), defaultBands: bands.slice() };
                if (isSw) { np.preamp = preamp; if (param) np.parametricBands = param; }
                copy.push(np);
                changed = true;
            } else {
                var ex = copy[idx];
                var diff = JSON.stringify(ex.bands) !== JSON.stringify(bands) || (isSw && (ex.preamp !== preamp || JSON.stringify(ex.parametricBands) !== JSON.stringify(param)));
                if (diff) {
                    var upd = Object.assign({}, ex, { bands: bands.slice(), defaultBands: bands.slice() });
                    if (isSw) { upd.preamp = preamp; if (param) upd.parametricBands = param; }
                    copy[idx] = upd;
                    changed = true;
                }
            }
        }
        return changed ? copy : null;
    }

    function syncCurrentSoftwareBandsFromPresetConfig() {
        var item = _findMatchingBands(root.activeSoftwarePresetConfig, root.activeSoftwarePreset);
        if (item && item.bands && item.bands.length === 10 && JSON.stringify(root.currentSoftwareBands) !== JSON.stringify(item.bands)) {
            root.currentSoftwareBands = item.bands.slice();
            root.eqCanvasRepaintRequested();
        }
    }

    function setEqMode(mode) {
        if (mode !== "hardware" && mode !== "software") return;
        if (mode === "hardware" && !root.hasHwEq) mode = "software";
        root.eqMode = mode;
        root.saveSetting("eqMode", mode);
        Quickshell.execDetached([root.ctlBin, "eq-mode", mode]);
        ToastService.showInfo(
            root.tr(mode === "software" ? "Студийный EQ" : "Аппаратный EQ"),
            root.tr(mode === "software" ? "Чип переведён в Flat (0 дБ) • 64-bit EQ активен" : "Активирован DSP гарнитуры (0 мс) • EasyEffects EQ: Обход"),
            "", mode === "software" ? "tune" : "headphones"
        );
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
        var item = _findMatchingBands(root.activeSoftwarePresetConfig, name);
        if (item && item.bands && item.bands.length === 10) {
            root.currentSoftwareBands = item.bands.slice();
            root.eqCanvasRepaintRequested();
        }
    }

    function _applyCurrentBandsShared(isSw) {
        var targetName = (isSw ? root.activeSoftwarePreset : root.activePreset) || "Custom";
        var bandsCopy = (isSw ? root.currentSoftwareBands : root.currentBands).slice();
        Quickshell.execDetached([root.ctlBin, isSw ? "software-eq-save" : "eq-save", targetName, bandsCopy.join(" ")]);
        var cfg = (isSw ? root.activeSoftwarePresetConfig : root.activePresetConfig).slice();
        var item = _findMatchingBands(cfg, targetName);
        if (item) {
            var idx = cfg.indexOf(item);
            cfg[idx] = Object.assign({}, item, { bands: bandsCopy.slice() });
        } else {
            cfg.push({ id: targetName, label: targetName, visible: true, builtin: false, bands: bandsCopy.slice(), defaultBands: bandsCopy.slice() });
        }
        root.saveSetting(isSw ? "softwarePresetConfig" : "presetConfig", cfg);
        root.saveSetting(isSw ? "softwareEqPreset" : "hardwareEqPreset", targetName);
        ToastService.showInfo(
            root.tr(isSw ? "Студийный EQ сохранен" : "Эквалайзер сохранен"),
            root.tr(isSw ? "Пресет «{name}» сохранен в EasyEffects" : "Пресет «{name}» сохранен в памяти гарнитуры", { name: root.tr(targetName) }),
            "", "check"
        );
    }

    function applyCurrentSoftwareBands() { _applyCurrentBandsShared(true); }
    function applyCurrentBands() { _applyCurrentBandsShared(false); }

    function _resetBandsShared(isSw) {
        var item = _findMatchingBands(isSw ? root.activeSoftwarePresetConfig : root.activePresetConfig, isSw ? root.activeSoftwarePreset : root.activePreset);
        var def = (item && item.defaultBands && item.defaultBands.length === 10) ? item.defaultBands.slice() : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        if (isSw) root.currentSoftwareBands = def.slice();
        else root.currentBands = def.slice();
        if (root.livePreview && (!isSw || root.eqMode === "software")) {
            Quickshell.execDetached([root.ctlBin, isSw ? "software-eq-custom" : "eq-custom"].concat(def.map(String)));
        }
        root.eqCanvasRepaintRequested();
        ToastService.showInfo(root.tr(isSw ? "Студийный EQ" : "Эквалайзер"), root.tr("Сброшено к исходным значениям пресета"), "", "restore");
    }

    function resetSoftwareBandsToPresetDefault() { _resetBandsShared(true); }
    function resetBandsToPresetDefault() { _resetBandsShared(false); }
    function resetBandsToZero() { resetBandsToPresetDefault(); }

    function setSoftwareBand(index, db) {
        if (index < 0 || index >= 10) return;
        var newBands = root.currentSoftwareBands.slice();
        newBands[index] = Math.round(Math.max(-15.0, Math.min(15.0, Number(db))) * 2) / 2.0;
        root.currentSoftwareBands = newBands;
        if (root.livePreview && root.eqMode === "software") softwareLivePreviewDebounceTimer.restart();
        root.eqCanvasRepaintRequested();
    }

    function syncCurrentBandsFromPresetConfig() {
        var item = _findMatchingBands(root.activePresetConfig, root.activePreset);
        if (item && item.bands && item.bands.length === 10 && JSON.stringify(root.currentBands) !== JSON.stringify(item.bands)) {
            root.currentBands = item.bands.slice();
            root.eqCanvasRepaintRequested();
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
        var item = _findMatchingBands(root.activePresetConfig, name);
        var nameLower = (name || "").toLowerCase().trim();
        if (item && item.bands && item.bands.length === 10) {
            root.currentBands = item.bands.slice();
            root.eqCanvasRepaintRequested();
        } else if (nameLower === "flat" || nameLower === "flat (0 db)") {
            root.currentBands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
            root.eqCanvasRepaintRequested();
        } else {
            fetchProfilesProc.running = true;
        }
    }

    function openImportFileDialog() { importDialogProc.running = true; }

    Timer {
        id: livePreviewDebounceTimer
        interval: 120
        repeat: false
        onTriggered: Quickshell.execDetached([root.ctlBin, "eq-custom"].concat(root.currentBands.map(String)))
    }

    Timer {
        id: softwareLivePreviewDebounceTimer
        interval: 120
        repeat: false
        onTriggered: Quickshell.execDetached([root.ctlBin, "software-eq-custom"].concat(root.currentSoftwareBands.map(String)))
    }

    Process {
        id: importDialogProc
        command: [root.ctlBin, "eq-import-dialog"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = root._extractProcJson(text);
                    if (res && res.success && res.imported && res.imported.length > 0) {
                        ToastService.showInfo(root.tr("Аппаратный EQ"), root.tr("Успешно добавлено профилей: {count}", { count: res.imported.length }), "", "file_download_done");
                        refreshStatusProc.running = true;
                    } else if (res && res.error_code === "no_file_dialog_tool") {
                        ToastService.showWarning(root.tr("Выбор файла недоступен"), root.tr("Установите zenity, kdialog или PySide6 для диалога импорта"), "", "warning");
                    }
                } catch (_) {}
            }
        }
    }

    Process {
        id: softwareImportDialogProc
        command: [root.ctlBin, "software-eq-import-dialog"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = root._extractProcJson(text);
                    if (res && res.success && res.imported && res.imported.length > 0) {
                        var copy = root.activeSoftwarePresetConfig.slice();
                        for (var i = 0; i < res.imported.length; i++) {
                            var imp = res.imported[i];
                            var found = false;
                            for (var j = 0; j < copy.length; j++) {
                                if (String(copy[j].id || "").toLowerCase() === imp.name.toLowerCase()) {
                                    found = true;
                                    var upd = Object.assign({}, copy[j], { bands: imp.bands.slice(), defaultBands: imp.bands.slice(), preamp: imp.preamp !== undefined ? imp.preamp : (copy[j].preamp || 0.0) });
                                    if (imp.parametric_bands) upd.parametricBands = imp.parametric_bands.slice();
                                    copy[j] = upd;
                                    break;
                                }
                            }
                            if (!found) {
                                var entry = { id: imp.name, label: imp.name, visible: true, builtin: false, bands: imp.bands.slice(), defaultBands: imp.bands.slice(), preamp: imp.preamp !== undefined ? imp.preamp : 0.0 };
                                if (imp.parametric_bands) entry.parametricBands = imp.parametric_bands.slice();
                                copy.push(entry);
                            }
                        }
                        root.saveSetting("softwarePresetConfig", copy);
                        root.selectSoftwarePreset(res.imported[res.imported.length - 1].name);
                        ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Успешно добавлено профилей: {count}", { count: res.imported.length }), "", "file_download_done");
                        refreshStatusProc.running = true;
                    } else if (res && res.error_code === "no_file_dialog_tool") {
                        ToastService.showWarning(root.tr("Выбор файла недоступен"), root.tr("Установите zenity, kdialog или PySide6 для диалога импорта"), "", "warning");
                    }
                } catch (_) {}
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
                } catch (_) {}
            }
        }
    }

    function saveSetting(key, val) {
        if (!key) return;
        SettingsData.setPluginSetting("blacksharkBattery", key, val);
        var svc = root.pluginService || (typeof PluginService !== "undefined" ? PluginService : null);
        if (svc && svc.savePluginData) svc.savePluginData("blacksharkBattery", key, val);
    }

    WatchedFile {
        id: eqModeWatcher
        path: root.configDir + "/eq_mode.json"
        onLoaded: {
            var em = root._readWatcherJson(eqModeWatcher);
            if (em.mode && em.mode !== root.eqMode) { root.eqMode = em.mode; root.saveSetting("eqMode", em.mode); }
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
        }
    }

    WatchedFile {
        id: eqProfilesWatcher
        path: root.configDir + "/eq_profiles.json"
        onLoaded: {
            try {
                var next = root._mergeProfilesJson(root.activePresetConfig, eqProfilesWatcher.text(), false);
                if (next) root.saveSetting("presetConfig", next);
                root.syncCurrentBandsFromPresetConfig();
            } catch (_) {}
        }
    }

    WatchedFile {
        id: softwareProfilesWatcher
        path: root.configDir + "/software_eq_profiles.json"
        onLoaded: {
            try {
                var next = root._mergeProfilesJson(root.activeSoftwarePresetConfig, softwareProfilesWatcher.text(), true);
                if (next) root.saveSetting("softwarePresetConfig", next);
            } catch (_) {}
        }
    }

    WatchedFile {
        id: activePresetWatcher
        path: root.configDir + "/active_preset.txt"
        onLoaded: {
            var txt = (activePresetWatcher.text() || "").trim();
            if (txt && root.activePreset !== txt) {
                root.activePreset = txt;
                root.syncCurrentBandsFromPresetConfig();
                root.saveSetting("hardwareEqPreset", txt);
            }
        }
    }

    WatchedFile {
        id: spatialWatcher
        path: root.configDir + "/spatial.json"
        onLoaded: {
            var sp = root._readWatcherJson(spatialWatcher);
            if (sp.enabled !== undefined && root.spatialActive !== sp.enabled) { root.spatialActive = sp.enabled; root.saveSetting("spatialAudioEnabled", sp.enabled); }
            if (sp.profile && root.spatialProfile !== sp.profile) { root.spatialProfile = sp.profile; root.saveSetting("spatialProfile", sp.profile); }
        }
    }

    WatchedFile {
        id: bassBoostWatcher
        path: root.configDir + "/bass_boost.json"
        onLoaded: {
            var bb = root._readWatcherJson(bassBoostWatcher);
            if (bb.enabled !== undefined && root.bassBoostActive !== bb.enabled) { root.bassBoostActive = bb.enabled; root.saveSetting("bassBoostEnabled", bb.enabled); }
        }
    }

    WatchedFile {
        id: voiceClarityWatcher
        path: root.configDir + "/voice_clarity.json"
        onLoaded: {
            var vc = root._readWatcherJson(voiceClarityWatcher);
            if (vc.enabled !== undefined && root.voiceClarityActive !== vc.enabled) { root.voiceClarityActive = vc.enabled; root.saveSetting("voiceClarityEnabled", vc.enabled); }
        }
    }

    WatchedFile {
        id: soundNormWatcher
        path: root.configDir + "/sound_normalization.json"
        onLoaded: {
            var sn = root._readWatcherJson(soundNormWatcher);
            if (sn.enabled !== undefined && root.soundNormActive !== sn.enabled) { root.soundNormActive = sn.enabled; root.saveSetting("soundNormalizationEnabled", sn.enabled); }
        }
    }

    WatchedFile {
        id: sidetoneWatcher
        path: root.configDir + "/sidetone.json"
        onLoaded: {
            var st = root._readWatcherJson(sidetoneWatcher);
            if (st.enabled !== undefined && root.sidetoneEnabled !== st.enabled) { root.sidetoneEnabled = st.enabled; root.saveSetting("sidetoneEnabled", st.enabled); }
            if (st.level !== undefined && root.sidetoneLevel !== st.level) { root.sidetoneLevel = st.level; root.saveSetting("sidetoneLevel", st.level); }
        }
    }

    WatchedFile {
        id: audioTargetWatcher
        path: root.configDir + "/audio_target.json"
        debounceMs: 150
        onFileChanged: { audioTargetWatcher.reload(); refreshStatusProc.running = true; }
        onLoaded: {
            var at = root._readWatcherJson(audioTargetWatcher);
            if (at.sink !== undefined && at.sink !== root.targetAudioSink) { root.targetAudioSink = at.sink; refreshStatusProc.running = true; }
        }
    }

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
                cursorShape: Qt.PointingHandCursor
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

    // --- DankBar Vertical Pill Component ---
    verticalBarPill: Component {
        Item {
            implicitWidth: root.widgetThickness
            implicitHeight: vPillCol.implicitHeight

            Column {
                id: vPillCol
                anchors.centerIn: parent
                spacing: 2

                DIcon {
                    name: (root.showMicStatusInTray && root.isMicMuted) ? "mic_off" : root.barIcon
                    size: root.iconSize
                    color: (root.showMicStatusInTray && root.isMicMuted) ? Theme.error : root.barColor
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                StyledText {
                    visible: root.showBatteryPercentInTray
                    text: (!root.isConnected || !root.hasBattery || root.batteryLevel < 0) ? "RHS" : (root.batteryLevel + "%")
                    font.pixelSize: Math.max(9, root.textSize - 2)
                    font.weight: Font.Medium
                    color: root.barColor
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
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
                    var statusPart = root.isCharging ? root.tr("Зарядка") : root.heavyTimeText;
                    return trLabel + " • " + root.batteryLevel + "%" + (statusPart !== "" ? (" • " + statusPart) : "");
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

        // 1. Battery progress bar
        Item {
            id: sec_batteryBar
            width: parent.width
            implicitHeight: 6
            height: implicitHeight
            readonly property bool shouldShow: root.hasBattery && root.isConnected && root.batteryLevel >= 0
            onHeightChanged: bodyContainer.relayout()
            Rectangle {
                anchors.fill: parent
                radius: 3
                color: Theme.surfaceContainerHighest
                clip: true

                Rectangle {
                    id: batteryFill
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(0, Math.min(parent.width, Math.round(parent.width * (root.batteryLevel / 100.0))))
                    radius: 3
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

        // 2. Audio routing warning
        Rectangle {
            id: sec_sinkWarning
            width: parent.width
            implicitHeight: 38
            height: implicitHeight
            radius: Theme.cornerRadius
            color: Theme.errorContainer
            border.width: 0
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

        // 3. Compact 1-row volume slider + mic mute toggle
        Rectangle {
            id: sec_volumeControl
            width: parent.width
            implicitHeight: volRow.implicitHeight + Theme.spacingXS * 2
            height: implicitHeight
            radius: Theme.cornerRadius
            color: Theme.surfaceContainer
            readonly property bool shouldShow: true
            onHeightChanged: bodyContainer.relayout()
            Row {
                id: volRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Theme.spacingXS
                anchors.rightMargin: Theme.spacingXS
                anchors.topMargin: Theme.spacingXS
                spacing: Theme.spacingXS

                DActionButton {
                    id: volMuteBtn
                    iconName: AudioService.volumeIcon(root.currentVolume, root.isSinkMuted)
                    iconSize: 18
                    buttonSize: Theme.buttonHeightXS
                    iconColor: root.isSinkMuted ? Theme.error : Theme.surfaceVariantText
                    tooltipText: root.isSinkMuted ? root.tr("Вкл") : root.tr("Выкл")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: AudioService.toggleMute()
                }

                DSlider {
                    width: Math.max(80, parent.width - volMuteBtn.width - volPctText.width - micMuteBtn.width - Theme.spacingXS * 3)
                    size: "s"
                    minimum: 0
                    maximum: 100
                    value: Math.round(root.currentVolume * 100)
                    onSliderValueChanged: val => AudioService.setVolume(val)
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    id: volPctText
                    text: Math.round(root.currentVolume * 100) + "%"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    horizontalAlignment: Text.AlignRight
                }

                DActionButton {
                    id: micMuteBtn
                    iconName: root.isMicMuted ? "mic_off" : "mic"
                    iconSize: 18
                    buttonSize: Theme.buttonHeightXS
                    backgroundColor: root.isMicMuted ? Theme.errorContainer : "transparent"
                    iconColor: root.isMicMuted ? Theme.error : Theme.primary
                    tooltipText: root.isMicMuted ? root.tr("Микрофон заглушен (Muted)") : root.tr("Микрофон активен (Говорите)")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: AudioService.toggleMicMute()
                }
            }
        }

        // 4. Audio enhancements (compact quick toggles)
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

                StyledText {
                    text: root.tr("Улучшения")
                    font.pixelSize: Theme.fontSizeXSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceVariantText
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
                        tooltipText: "Bass Boost"
                        onClicked: root.toggleBassBoost()
                    }

                    DButton {
                        width: (parent.width - Theme.spacingXS * 3) / 4
                        text: "Clarity"
                        iconName: "record_voice_over"
                        variant: root.voiceClarityActive ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        tooltipText: "Voice Clarity"
                        onClicked: root.toggleVoiceClarity()
                    }

                    DButton {
                        width: (parent.width - Theme.spacingXS * 3) / 4
                        text: "Normal"
                        iconName: "compress"
                        variant: root.soundNormActive ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        tooltipText: "Sound Normalization"
                        onClicked: root.toggleSoundNormalization()
                    }

                    DButton {
                        width: (parent.width - Theme.spacingXS * 3) / 4
                        text: "Spatial"
                        iconName: "surround_sound"
                        variant: root.spatialActive ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        tooltipText: "7.1 Spatial Audio"
                        onClicked: root.toggleSpatialAudio()
                    }
                }
            }
        }

        // 5. Sidetone (native DToggle + progressive slider)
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
                spacing: root.sidetoneEnabled ? Theme.spacingS : 0

                Item {
                    width: parent.width
                    implicitHeight: Math.max(24, sideToggle.implicitHeight)
                    height: implicitHeight

                    Row {
                        anchors.left: parent.left
                        anchors.right: sideToggle.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS

                        DIcon {
                            name: "hearing"
                            size: 18
                            color: root.sidetoneEnabled ? Theme.primary : Theme.surfaceVariantText
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: root.tr("Самопрослушивание")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    DToggle {
                        id: sideToggle
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: root.sidetoneEnabled
                        onToggled: isChecked => {
                            if (isChecked !== root.sidetoneEnabled) root.toggleSidetone();
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: Theme.spacingS
                    visible: root.sidetoneEnabled

                    StyledText {
                        id: sideVolLabel
                        text: root.tr("Громкость:")
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: Theme.surfaceVariantText
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    DSlider {
                        width: Math.max(80, parent.width - sideVolLabel.implicitWidth - sideVolVal.width - Theme.spacingS * 2)
                        size: "s"
                        minimum: 0
                        maximum: 15
                        value: root.sidetoneLevel
                        onSliderValueChanged: val => root.setSidetoneLevel(Math.round(val))
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    StyledText {
                        id: sideVolVal
                        text: root.sidetoneLevel + "/15"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: Theme.surfaceText
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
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

                // EQ Header Bar (elide long preset names so they never hit chevron)
                Item {
                    width: parent.width
                    implicitHeight: Theme.buttonHeightXS
                    height: implicitHeight

                    Row {
                        anchors.left: parent.left
                        anchors.right: eqExpandBtn.left
                        anchors.rightMargin: Theme.spacingXS
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS
                        clip: true

                        DIcon {
                            name: "tune"
                            size: 18
                            color: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            id: eqHeaderTitle
                            text: root.tr("Эквалайзер")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: (root.eqMode === "hardware") ? root.tr(root.activePreset) : root.tr(root.activeSoftwarePreset)
                            font.pixelSize: Theme.fontSizeSmall - 1
                            color: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            width: Math.max(40, parent.width - eqHeaderTitle.implicitWidth - 30)
                        }
                    }

                    DActionButton {
                        id: eqExpandBtn
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: root.isEqExpanded ? "expand_less" : "expand_more"
                        iconSize: 18
                        buttonSize: Theme.buttonHeightXS
                        iconColor: Theme.surfaceVariantText
                        tooltipText: root.isEqExpanded ? root.tr("Свернуть") : root.tr("Настроить")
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
                        anchors.right: parent.right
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
                            width: Math.max(40, parent.width - 12)
                            text: (root.hasHwEq && root.eqMode === "hardware")
                                ? root.tr("Чип: 10 полос (0 мс) • EasyEffects EQ: Обход")
                                : (root.hasHwEq ? root.tr("Чип: Flat (0 дБ) • EasyEffects EQ активен") : root.tr("Режим: Студийный 64-bit EQ (EasyEffects)"))
                            font.pixelSize: Theme.fontSizeXSmall
                            color: Theme.surfaceVariantText
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                // Preset Pills Row (horizontal scroll with mouse wheel)
                Flickable {
                    id: presetFlick
                    width: parent.width
                    height: 32
                    implicitHeight: 32
                    contentWidth: presetsRow.implicitWidth
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    WheelHandler {
                        onWheel: event => {
                            var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                            var maxX = Math.max(0, presetFlick.contentWidth - presetFlick.width);
                            presetFlick.contentX = Math.max(0, Math.min(maxX, presetFlick.contentX - delta * 0.5));
                            event.accepted = true;
                        }
                    }

                    Row {
                        id: presetsRow
                        spacing: Theme.spacingXS

                        Repeater {
                            model: (root.hasHwEq && root.eqMode === "hardware") ? root.visiblePresets : root.visibleSoftwarePresets

                            delegate: DButton {
                                id: trayPresetBtn
                                required property var modelData
                                text: {
                                    var lbl = trayPresetBtn.modelData.label ? trayPresetBtn.modelData.label : trayPresetBtn.modelData.id;
                                    var cleanLbl = (lbl || "").replace(/[🎯🎮🎬🎵🎧]/g, "").trim();
                                    return root.tr(cleanLbl);
                                }
                                iconName: (root.hasHwEq && root.eqMode === "hardware")
                                    ? root.getPresetIcon(trayPresetBtn.modelData.id, trayPresetBtn.modelData.label)
                                    : root.getSoftwarePresetIcon(trayPresetBtn.modelData.id, trayPresetBtn.modelData.label)
                                variant: (root.hasHwEq && root.eqMode === "hardware")
                                    ? (root.isPresetActiveInTray(trayPresetBtn.modelData.id, trayPresetBtn.modelData.label) ? "filled" : "tonal")
                                    : (root.isSoftwarePresetActiveInTray(trayPresetBtn.modelData.id, trayPresetBtn.modelData.label) ? "filled" : "tonal")
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: {
                                    if (root.hasHwEq && root.eqMode === "hardware") {
                                        root.selectPreset(trayPresetBtn.modelData.id);
                                    } else {
                                        root.selectSoftwarePreset(trayPresetBtn.modelData.id);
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
                                text: "Live"
                                iconName: root.livePreview ? "bolt" : "pause"
                                variant: root.livePreview ? "filled" : "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: root.livePreview ? root.tr("Предпросмотр: Вкл") : root.tr("Предпросмотр: Выкл")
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
                        readonly property bool isHw: (root.hasHwEq && root.eqMode === "hardware")
                        width: parent.width
                        height: 120
                        active: root.isEqExpanded
                        source: Qt.resolvedUrl("EqCurveEditor.qml")
                        Binding { target: eqCurveLoader.item; property: "showBackground"; value: false; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "topY"; value: 18; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "trackHeight"; value: 74; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "minDb"; value: eqCurveLoader.isHw ? root.hwEqMin : -15.0; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "maxDb"; value: eqCurveLoader.isHw ? root.hwEqMax : 15.0; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "integerMode"; value: eqCurveLoader.isHw; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "repaintEnabled"; value: root.isEqExpanded; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "bands"; value: eqCurveLoader.isHw ? root.currentBands : root.currentSoftwareBands; when: eqCurveLoader.status === Loader.Ready }
                        Binding { target: eqCurveLoader.item; property: "freqLabels"; value: root.bandFreqs; when: eqCurveLoader.status === Loader.Ready }
                        Connections {
                            target: eqCurveLoader.item
                            ignoreUnknownSignals: true
                            function onBandEdited(bandIndex, dbVal) { root.setBand(bandIndex, dbVal); }
                        }
                        Connections {
                            target: root
                            function onEqCanvasRepaintRequested() { if (eqCurveLoader.item) eqCurveLoader.item.requestCurvePaint(); }
                        }
                    }
                }
            }

        }

        // 7. EasyEffects shortcut
        DButton {
            id: sec_easyEffects
            width: parent.width
            text: "EasyEffects"
            iconName: "tune"
            variant: "outlined"
            buttonHeight: Theme.buttonHeightXS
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
