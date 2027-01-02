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

    readonly property var _stdParamFreqs: [31.25, 62.5, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0]
    readonly property var _harmanParametric: [
        { frequency: 105.0, gain: 7.9, q: 0.70, type: "Low-shelf", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 67.7, gain: 3.9, q: 3.08, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 103.3, gain: -3.8, q: 0.90, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 397.0, gain: 6.0, q: 1.22, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 1768.1, gain: -1.0, q: 3.05, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 2380.3, gain: -2.7, q: 1.94, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 4470.2, gain: 5.3, q: 2.77, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 5905.9, gain: -8.4, q: 1.76, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 9143.3, gain: -3.3, q: 2.79, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false },
        { frequency: 10000.0, gain: 1.8, q: 0.70, type: "High-shelf", mode: "RLC (BT)", slope: "x1", mute: false, solo: false }
    ]
    readonly property var _defaultTrayList: [
        { id: "batteryBar", label: "Полоса заряда аккумулятора", desc: "Цветной прогресс-бар уровня батареи гарнитуры", icon: "battery_charging_full", visible: true },
        { id: "sinkWarning", label: "Предупреждение о выводе звука", desc: "Кнопка переключения, если звук направлен мимо гарнитуры", icon: "volume_off", visible: true },
        { id: "volumeControl", label: "Громкость и микрофон", desc: "Регулятор громкости звука и кнопка отключения микрофона", icon: "volume_up", visible: true },
        { id: "enhancements", label: "Улучшения звука (Synapse)", desc: "Быстрые кнопки Bass Boost, Voice Clarity и Normalization", icon: "auto_fix_high", visible: false },
        { id: "sidetone", label: "Самопрослушивание (Sidetone)", desc: "Быстрое переключение и громкость мониторинга микрофона", icon: "hearing", visible: false },
        { id: "eqSection", label: "Аппаратный эквалайзер (DSP)", desc: "Кнопки выбора пресетов и 10-полосный редактор частот", icon: "equalizer", visible: true },
        { id: "easyEffects", label: "Кнопка EasyEffects", desc: "Кнопка быстрого запуска аудиопроцессора EasyEffects", icon: "tune", visible: true }
    ]
    readonly property var _defaultHwMeta: [
        { id: "AutoEQ (Harman)", label: "AutoEQ (Harman)", visible: true, builtin: true, bands: [6, 6, -4, 2, 4, 0, -5, 2, -3, 6] },
        { id: "flat", label: "Flat (0 dB)", visible: true, builtin: true, bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
        { id: "music", label: "Music", visible: true, builtin: true, bands: [4, 2, 0, 0, 1, 2, 3, 4, 3, 2] },
        { id: "game", label: "Game", visible: true, builtin: true, bands: [-2, -1, 0, 1, 2, 3, 4, 3, 1, 0] },
        { id: "movie", label: "Movie", visible: true, builtin: true, bands: [5, 4, 2, 0, 0, 1, 2, 3, 4, 4] },
        { id: "FPS (Footsteps)", label: "FPS (Шаги)", visible: true, builtin: true, bands: [-2, -2, -1, 0, 1, 2, 4, 5, 2, -1] }
    ]
    readonly property var _defaultSwMeta: [
        { id: "AutoEQ (Harman Studio)", label: "AutoEQ (Harman Studio)", visible: true, builtin: true, preamp: -8.4, bands: [7.9, 9.6, -0.1, 2.5, 4.7, 0.1, -2.1, 2.6, -3.7, 1.8], parametricBands: _harmanParametric },
        { id: "Flat (0 dB)", label: "Flat (0 dB)", visible: true, builtin: true, preamp: 0.0, bands: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] },
        { id: "Acoustic & Vocal", label: "Acoustic & Vocal", visible: true, builtin: true, preamp: -5.2, bands: [-1.0, 0.0, 1.0, 2.0, 3.0, 3.5, 2.5, 1.5, 2.0, 1.0] },
        { id: "Bass Heavy (Electronic)", label: "Bass Heavy (Electronic)", visible: true, builtin: true, preamp: -8.9, bands: [7.0, 6.0, 4.0, 1.5, 0.0, -1.0, 0.0, 1.5, 3.0, 4.0] },
        { id: "Competitive FPS (Spatial)", label: "Competitive FPS (Spatial)", visible: true, builtin: true, preamp: -7.1, bands: [-3.0, -2.0, -1.0, 1.0, 2.0, 3.5, 5.0, 4.5, 1.0, -2.0] },
        { id: "Cinema & Immersion", label: "Cinema & Immersion", visible: true, builtin: true, preamp: -5.9, bands: [4.5, 3.5, 1.5, 0.0, 0.5, 1.5, 2.5, 3.5, 4.0, 3.5] }
    ]
    readonly property var _defaultMicMeta: [
        { id: "По умолчанию (Чистый голос)", label: "По умолчанию (Чистый голос)", visible: true, builtin: true, bands: [-6.0, -3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] },
        { id: "Усиление микрофона (Mic Boost)", label: "Усиление микрофона (Mic Boost)", visible: true, builtin: true, bands: [-6.0, -2.0, 2.0, 3.0, 2.0, 3.0, 4.0, 4.0, 3.0, 0.0] },
        { id: "Вещание (Broadcast / Стрим)", label: "Вещание (Broadcast / Стрим)", visible: true, builtin: true, bands: [-8.0, -4.0, 3.5, 2.5, -2.0, 1.0, 3.5, 4.0, 3.0, 1.0] },
        { id: "Конференция (Conference)", label: "Конференция (Conference)", visible: true, builtin: true, bands: [-10.0, -6.0, -3.0, -1.0, 0.0, 3.0, 4.0, 4.5, 2.0, 0.0] }
    ]

    function _clone(obj) { return JSON.parse(JSON.stringify(obj)); }
    function _readSetting(key, fallback) {
        var ps = SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId];
        return (ps && ps[key] !== undefined) ? ps[key] : fallback;
    }
    function _defaultPresets(kind) {
        var src = kind === "sw" ? _defaultSwMeta : (kind === "mic" ? _defaultMicMeta : _defaultHwMeta);
        return src.map(function(p) { var c = _clone(p); c.defaultBands = p.bands.slice(); return c; });
    }
    function _cleanEmoji(s) { return (s || "").toString().replace(/[🎯🎮🎬🎵🎧]/g, "").trim(); }
    function _canonicalBuiltinId(kind, id) {
        var lower = (id || "").toLowerCase().trim();
        if (!lower) return null;
        if (kind === "sw") {
            for (var i = 0; i < _defaultSwMeta.length; i++) if (_defaultSwMeta[i].id.toLowerCase() === lower) return _defaultSwMeta[i].id;
            return null;
        }
        if (kind === "mic") {
            if (lower === "default" || lower === "по умолчанию" || lower === "чистый голос" || lower === "по умолчанию (чистый голос)") return "По умолчанию (Чистый голос)";
            if (lower === "boost" || lower === "mic boost" || lower === "усиление микрофона" || lower === "усиление микрофона (mic boost)") return "Усиление микрофона (Mic Boost)";
            if (lower === "broadcast" || lower === "вещание" || lower === "стрим" || lower === "вещание (broadcast / стрим)") return "Вещание (Broadcast / Стрим)";
            if (lower === "conference" || lower === "конференция" || lower === "конференция (conference)") return "Конференция (Conference)";
            return null;
        }
        if (lower === "autoeq (harman)" || lower === "autoeq" || lower === "autoeq (harman) 🎯") return "AutoEQ (Harman)";
        if (lower === "flat" || lower === "flat (0 db)" || lower === "flat (0db)") return "flat";
        if (lower === "music" || lower === "game" || lower === "movie" || lower === "voice clarity") return lower;
        if (lower === "fps (footsteps)" || lower === "fps (шаги)" || lower === "fps") return "FPS (Footsteps)";
        return null;
    }
    function _findBuiltinMeta(kind, canonical) {
        var src = kind === "sw" ? _defaultSwMeta : (kind === "mic" ? _defaultMicMeta : _defaultHwMeta);
        for (var i = 0; i < src.length; i++) if (src[i].id === canonical) return src[i];
        return null;
    }
    function _extractProcJson(text) {
        var out = (text || "").trim(), s = out.indexOf("{"), e = out.lastIndexOf("}");
        return (s !== -1 && e > s) ? JSON.parse(out.substring(s, e + 1)) : null;
    }
    function _synthGraphicParametric(bands) {
        var synth = [];
        for (var i = 0; i < 10; i++) synth.push({ frequency: _stdParamFreqs[i], gain: (bands && bands[i] !== undefined) ? bands[i] : 0.0, q: 1.41, type: i === 0 ? "Low-shelf" : (i === 9 ? "High-shelf" : "Bell"), mode: "RLC (BT)", slope: "x1", mute: false, solo: false });
        return synth;
    }
    function _isStandard10BandParametric(pBands) {
        if (!pBands || pBands.length !== 10) return false;
        for (var i = 0; i < 10; i++) if (Math.abs(Number(pBands[i].frequency || 0) - _stdParamFreqs[i]) > 2.0) return false;
        return true;
    }
    function _normalizePresetList(loaded, kind) {
        var defaults = _defaultPresets(kind), baseList = (loaded && Array.isArray(loaded) && loaded.length > 0) ? loaded : defaults;
        var out = [], seenB = {}, seenC = {}, zero = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        for (var i = 0; i < baseList.length; i++) {
            var raw = baseList[i];
            if (!raw || typeof raw !== "object") continue;
            var item = Object.assign({}, raw);
            var can = _canonicalBuiltinId(kind, item.id) || _canonicalBuiltinId(kind, item.label);
            if (can !== null) {
                if ((kind === "hw" && can === "voice clarity") || seenB[can]) continue;
                seenB[can] = true;
                var meta = _findBuiltinMeta(kind, can);
                item.id = can; item.label = meta ? meta.label : can; item.builtin = true;
                item.defaultBands = meta ? meta.bands.slice() : zero.slice();
                if (!Array.isArray(item.bands) || item.bands.length !== 10) item.bands = item.defaultBands.slice();
                if (kind === "sw") {
                    if (item.preamp === undefined) item.preamp = meta && meta.preamp !== undefined ? meta.preamp : 0.0;
                    if (!item.parametricBands) item.parametricBands = (meta && meta.parametricBands) ? _clone(meta.parametricBands) : _synthGraphicParametric(item.defaultBands);
                }
            } else {
                var cleanId = (item.id || item.label || "").trim(), lowerId = cleanId.toLowerCase();
                if (!cleanId || seenC[lowerId]) continue;
                seenC[lowerId] = true;
                item.id = cleanId; if (kind !== "sw") item.label = cleanId; item.builtin = false;
                if (!Array.isArray(item.bands) || item.bands.length !== 10) item.bands = zero.slice();
                if (!Array.isArray(item.defaultBands) || item.defaultBands.length !== 10) item.defaultBands = item.bands.slice();
                if (kind === "sw") { if (item.preamp === undefined) item.preamp = 0.0; if (!item.parametricBands) item.parametricBands = []; }
            }
            if (item.visible === undefined) item.visible = true;
            out.push(item);
        }
        for (var d = 0; d < defaults.length; d++) if (!seenB[defaults[d].id]) { out.push(defaults[d]); seenB[defaults[d].id] = true; }
        return out;
    }
    function _mergeProfilesFromJson(cfgList, jsonText, kind, updateDefaultBands) {
        if (!jsonText || !jsonText.trim()) return null;
        var profiles = JSON.parse(jsonText), changed = false, copy = cfgList.slice();
        for (var name in profiles) {
            if (!Object.prototype.hasOwnProperty.call(profiles, name)) continue;
            var trimmed = (name || "").trim();
            if (!trimmed || _canonicalBuiltinId(kind, trimmed) !== null) continue;
            var entry = profiles[name], bands = null, preamp = 0.0, param = null;
            if (Array.isArray(entry) && entry.length === 10) bands = entry.slice();
            else if (kind === "sw" && entry && typeof entry === "object") {
                if (Array.isArray(entry.bands) && entry.bands.length === 10) bands = entry.bands.slice();
                if (entry.preamp !== undefined) preamp = Number(entry.preamp);
                if (Array.isArray(entry.parametric_bands)) param = entry.parametric_bands.slice();
            }
            if (!bands) continue;
            var idx = -1;
            for (var i = 0; i < copy.length; i++) if (String(copy[i].id || "").toLowerCase() === trimmed.toLowerCase()) { idx = i; break; }
            if (idx === -1) {
                var np = { id: trimmed, label: trimmed, visible: true, builtin: false, bands: bands.slice(), defaultBands: bands.slice() };
                if (kind === "sw") { np.preamp = preamp; if (param) np.parametricBands = param; }
                copy.push(np); changed = true;
            } else {
                var ex = copy[idx];
                if (JSON.stringify(ex.bands) !== JSON.stringify(bands) || (kind === "sw" && (ex.preamp !== preamp || JSON.stringify(ex.parametricBands) !== JSON.stringify(param)))) {
                    var upd = Object.assign({}, ex, { bands: bands.slice() });
                    if (updateDefaultBands) upd.defaultBands = bands.slice();
                    if (kind === "sw") { upd.preamp = preamp; if (param) upd.parametricBands = param; }
                    copy[idx] = upd; changed = true;
                }
            }
        }
        return changed ? copy : null;
    }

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
    property int sysEasyEffectsMajorVersion: 8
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
                        root.sysEasyEffectsMajorVersion = sc.ee_major_version ? parseInt(sc.ee_major_version) : 8;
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
    property var defaultPresets: _defaultPresets("hw")
    property var currentPresetConfig: root._readSetting("presetConfig", null) || defaultPresets
    property int editingIndex: -1
    property var editingBands: []
    property bool isCreatingPreset: false
    property string currentActivePreset: {
        var fromFile = (activePresetWatcher && activePresetWatcher.text) ? (activePresetWatcher.text() || "").trim() : "";
        return fromFile || root._readSetting("hardwareEqPreset", "AutoEQ (Harman)");
    }

    readonly property var defaultSoftwarePresets: _defaultPresets("sw")
    property var currentSoftwarePresetConfig: root._readSetting("softwarePresetConfig", null) || defaultSoftwarePresets
    property int editingSoftwareIndex: -1
    property var editingSoftwareBands: []
    property int softwareEditorViewMode: 0
    property real editingSoftwarePreamp: 0.0
    property var editingSoftwareParametricBands: []
    property bool isCreatingSoftwarePreset: false
    property int selectedEqTab: 0
    property string currentEqMode: {
        var em = _readWatcherJson(eqModeWatcher);
        return em.mode || root._readSetting("eqMode", "hardware");
    }
    property string currentActiveSoftwarePreset: {
        var em = _readWatcherJson(eqModeWatcher);
        return em.software_preset || root._readSetting("softwareEqPreset", "AutoEQ (Harman Studio)");
    }
    property string activeSpatialProfile: {
        var sp = _readWatcherJson(spatialWatcher);
        return sp.profile || root._readSetting("spatialProfile", "razer_thx");
    }

    property var defaultTraySections: _clone(_defaultTrayList)
    readonly property var defaultMicPresets: _defaultPresets("mic")
    property var currentMicPresetConfig: root._readSetting("micPresetConfig", null) || defaultMicPresets
    property int editingMicIndex: -1
    property var editingMicBands: []
    property bool isCreatingMicPreset: false
    property string currentActiveMicPreset: {
        var ms = _readWatcherJson(micSettingsWatcher);
        return ms.eq_preset || root._readSetting("micEqPreset", "По умолчанию (Чистый голос)");
    }
    readonly property var micFreqLabels: ["32 Hz", "64 Hz", "125 Hz", "250 Hz", "500 Hz", "1 kHz", "2 kHz", "4 kHz", "8 kHz", "16 kHz"]
    property var currentTraySectionsConfig: []

    function _readWatcherJson(w) {
        try { return (w && w.text) ? JSON.parse(w.text() || "{}") : {}; } catch (_) { return {}; }
    }

    function normalizeTraySections(loaded) {
        var defaults = _defaultTrayList, baseList = (loaded && Array.isArray(loaded) && loaded.length > 0) ? loaded : defaults;
        var out = [], seen = {};
        for (var i = 0; i < baseList.length; i++) {
            var item = baseList[i];
            if (!item || !item.id || seen[item.id]) continue;
            seen[item.id] = true;
            for (var d = 0; d < defaults.length; d++) {
                if (defaults[d].id === item.id) {
                    out.push({ id: defaults[d].id, label: defaults[d].label, desc: defaults[d].desc, icon: defaults[d].icon, visible: item.visible !== undefined ? item.visible : defaults[d].visible });
                    break;
                }
            }
        }
        for (var j = 0; j < defaults.length; j++) if (!seen[defaults[j].id]) { out.push(_clone(defaults[j])); seen[defaults[j].id] = true; }
        return out;
    }

    function initTraySectionsConfig() {
        var loaded = root._readSetting("traySectionsConfig", null);
        if (!Array.isArray(loaded)) loaded = root.loadValue("traySectionsConfig", null);
        var norm = normalizeTraySections(loaded);
        currentTraySectionsConfig = norm;
        if (JSON.stringify(norm) !== JSON.stringify(loaded)) saveTraySectionsConfig(norm);
    }

    function saveTraySectionsConfig(copy) {
        currentTraySectionsConfig = copy;
        root.saveSetting("traySectionsConfig", copy);
    }

    function _toggleItemVisibility(list, idx, saveFn) {
        if (idx < 0 || idx >= list.length) return;
        var copy = list.slice();
        copy[idx] = Object.assign({}, copy[idx], { visible: !copy[idx].visible });
        saveFn(copy);
    }

    function _moveListItem(list, idx, delta, editPropName, saveFn) {
        var target = idx + delta;
        if (idx < 0 || idx >= list.length || target < 0 || target >= list.length) return;
        var copy = list.slice();
        var tmp = copy[idx]; copy[idx] = copy[target]; copy[target] = tmp;
        if (editPropName) {
            if (root[editPropName] === idx) root[editPropName] = target;
            else if (root[editPropName] === target) root[editPropName] = idx;
        }
        saveFn(copy);
    }

    function toggleTraySectionVisibility(idx) { _toggleItemVisibility(currentTraySectionsConfig, idx, saveTraySectionsConfig); }
    function moveTraySectionUp(idx) { _moveListItem(currentTraySectionsConfig, idx, -1, "", saveTraySectionsConfig); }
    function moveTraySectionDown(idx) { _moveListItem(currentTraySectionsConfig, idx, 1, "", saveTraySectionsConfig); }

    function resetTraySections() {
        saveTraySectionsConfig(_clone(_defaultTrayList));
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Интерфейс трея"), root.tr("Порядок блоков меню сброшен к исходному"), "", "restore");
        }
    }

    function loadActivePreset() {
        var fromFile = (activePresetWatcher.text() || "").trim();
        var p = fromFile || root._readSetting("hardwareEqPreset", root.loadValue("hardwareEqPreset", "AutoEQ (Harman)"));
        if (p && currentActivePreset !== p) currentActivePreset = p;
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

    function _isPresetActiveKind(activeName, presetId, presetLabel, kind) {
        var act = _cleanEmoji((activeName || "").toLowerCase());
        var idL = _cleanEmoji((presetId || "").toLowerCase());
        var lblL = _cleanEmoji((presetLabel || "").toLowerCase());
        if (act === idL || act === lblL) return true;
        if (kind === "hw") {
            if ((act === "flat" || act === "flat (0 db)") && (idL === "flat" || idL === "flat (0 db)")) return true;
            if ((act === "fps" || act === "fps (footsteps)" || act === "fps (шаги)") && (idL === "fps (footsteps)" || idL === "fps (шаги)" || idL === "fps")) return true;
        } else if (kind === "mic") {
            var ca = _canonicalBuiltinId("mic", act), ci = _canonicalBuiltinId("mic", idL);
            if (ca && ci && ca === ci) return true;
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
    function isPresetActive(presetId, presetLabel) { return _isPresetActiveKind(currentActivePreset, presetId, presetLabel, "hw"); }
    function getPresetIcon(presetId, presetLabel) { return _presetIcon(presetId, presetLabel, false); }
    function getSoftwarePresetIcon(presetId, presetLabel) { return _presetIcon(presetId, presetLabel, true); }

    function savePresetConfig(copy) {
        currentPresetConfig = copy;
        root.saveSetting("presetConfig", copy);
    }

    function _syncToggleSlider(tab, toggleName, enabledVal, sliderName, levelVal) {
        if (!tab) return;
        if (enabledVal !== undefined && toggleName && tab[toggleName]) {
            tab[toggleName].checked = enabledVal;
            tab[toggleName].value = enabledVal;
        }
        if (levelVal !== undefined && sliderName && tab[sliderName] && tab[sliderName].value !== levelVal) {
            tab[sliderName].value = levelVal;
        }
    }

    function _applySettingAndSyncUi(tab, toggleName, enabledKey, enabledVal, sliderName, levelKey, levelVal) {
        root.isSyncingFromDisk = true;
        _syncToggleSlider(tab, toggleName, enabledVal, sliderName, levelVal);
        root.isSyncingFromDisk = false;
        if (enabledVal !== undefined && enabledKey) root.saveSetting(enabledKey, enabledVal);
        if (levelVal !== undefined && levelKey) root.saveSetting(levelKey, levelVal);
    }

    Connections {
        target: SettingsData
        function onPluginSettingsChanged() {
            root.loadActivePreset();
            var ps = (SettingsData.pluginSettings && SettingsData.pluginSettings[root.pluginId]) || null;
            if (ps && ps.presetConfig && JSON.stringify(ps.presetConfig) !== JSON.stringify(root.currentPresetConfig)) root.initPresetConfig();
            if (ps && ps.traySectionsConfig && JSON.stringify(ps.traySectionsConfig) !== JSON.stringify(root.currentTraySectionsConfig)) root.initTraySectionsConfig();
            if (ps && ps.micPresetConfig && JSON.stringify(ps.micPresetConfig) !== JSON.stringify(root.currentMicPresetConfig)) root.initMicPresetConfig();
            root.loadActiveMicPreset();
            if (!ps) return;
            if (ps.hardwareEqPreset) root.currentActivePreset = ps.hardwareEqPreset;
            if (ps.spatialProfile && ps.spatialProfile !== root.activeSpatialProfile) root.activeSpatialProfile = ps.spatialProfile;
            var ta = typeof tabAudio !== "undefined" ? tabAudio : null;
            var tm = typeof tabMic !== "undefined" ? tabMic : null;
            root._syncToggleSlider(ta, "bassBoostToggle", ps.bassBoostEnabled, "bassBoostSlider", ps.bassBoostLevel);
            root._syncToggleSlider(ta, "voiceClarityToggle", ps.voiceClarityEnabled, "voiceClaritySlider", ps.voiceClarityLevel);
            root._syncToggleSlider(ta, "soundNormToggle", ps.soundNormalizationEnabled, "soundNormSlider", ps.soundNormalizationLevel !== undefined ? root.normalizeSoundNormLevel(ps.soundNormalizationLevel) : undefined);
            root._syncToggleSlider(ta, "spatialAudioToggle", ps.spatialAudioEnabled, null, undefined);
            root._syncToggleSlider(tm, "sidetoneToggle", ps.sidetoneEnabled, "sidetoneSlider", ps.sidetoneLevel);
            root._syncToggleSlider(tm, "micNoiseGateToggle", ps.micNoiseGateEnabled, "micNoiseGateSlider", ps.micNoiseGateThreshold);
            root._syncToggleSlider(tm, "micClearVoiceToggle", ps.micClearVoiceEnabled, null, undefined);
            root._syncToggleSlider(tm, "micNormToggle", ps.micNormalizationEnabled, null, undefined);
        }
    }

    Connections {
        target: root.pluginService
        enabled: root.pluginService !== null
        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId !== root.pluginId) return;
            root.loadActivePreset();
            root.loadActiveMicPreset();
            root.initPresetConfig();
            root.initMicPresetConfig();
            root.initTraySectionsConfig();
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
        var svc = root.pluginService || (typeof PluginService !== "undefined" ? PluginService : null);
        if (svc && svc.savePluginData) svc.savePluginData(root.pluginId, key, val);
    }

    WatchedFile {
        id: eqModeWatcher
        path: root.configDir + "/eq_mode.json"
        onLoaded: {
            var em = root._readWatcherJson(eqModeWatcher);
            if (em.mode && em.mode !== root.currentEqMode) { root.currentEqMode = em.mode; root.saveSetting("eqMode", em.mode); }
            if (em.software_preset && em.software_preset !== root.currentActiveSoftwarePreset) { root.currentActiveSoftwarePreset = em.software_preset; root.saveSetting("softwareEqPreset", em.software_preset); }
            if (em.hardware_preset && em.hardware_preset !== root.currentActivePreset) { root.currentActivePreset = em.hardware_preset; root.saveSetting("hardwareEqPreset", em.hardware_preset); }
        }
    }

    WatchedFile {
        id: activePresetWatcher
        path: root.configDir + "/active_preset.txt"
        onLoaded: {
            var txt = (activePresetWatcher.text() || "").trim();
            if (txt) { root.currentActivePreset = txt; root.saveSetting("hardwareEqPreset", txt); }
        }
    }

    WatchedFile {
        id: spatialWatcher
        path: root.configDir + "/spatial.json"
        onLoaded: {
            var s = root._readWatcherJson(spatialWatcher);
            if (s.profile && root.activeSpatialProfile !== s.profile) { root.activeSpatialProfile = s.profile; root.saveSetting("spatialProfile", s.profile); }
            if (s.enabled !== undefined) root._applySettingAndSyncUi(typeof tabAudio !== "undefined" ? tabAudio : null, "spatialAudioToggle", "spatialAudioEnabled", s.enabled, null, "", undefined);
        }
    }

    WatchedFile {
        id: bassBoostWatcher
        path: root.configDir + "/bass_boost.json"
        onLoaded: {
            var bb = root._readWatcherJson(bassBoostWatcher);
            root._applySettingAndSyncUi(typeof tabAudio !== "undefined" ? tabAudio : null, "bassBoostToggle", "bassBoostEnabled", bb.enabled, "bassBoostSlider", "bassBoostLevel", bb.level);
        }
    }

    WatchedFile {
        id: voiceClarityWatcher
        path: root.configDir + "/voice_clarity.json"
        onLoaded: {
            var vc = root._readWatcherJson(voiceClarityWatcher);
            root._applySettingAndSyncUi(typeof tabAudio !== "undefined" ? tabAudio : null, "voiceClarityToggle", "voiceClarityEnabled", vc.enabled, "voiceClaritySlider", "voiceClarityLevel", vc.level);
        }
    }

    WatchedFile {
        id: soundNormWatcher
        path: root.configDir + "/sound_normalization.json"
        onLoaded: {
            var sn = root._readWatcherJson(soundNormWatcher);
            var lvl = sn.level !== undefined ? root.normalizeSoundNormLevel(sn.level) : undefined;
            root._applySettingAndSyncUi(typeof tabAudio !== "undefined" ? tabAudio : null, "soundNormToggle", "soundNormalizationEnabled", sn.enabled, "soundNormSlider", "soundNormalizationLevel", lvl);
        }
    }

    WatchedFile {
        id: airClarityWatcher
        path: root.configDir + "/air_clarity.json"
        onLoaded: {
            var ac = root._readWatcherJson(airClarityWatcher);
            root._applySettingAndSyncUi(typeof tabAudio !== "undefined" ? tabAudio : null, "airClarityToggle", "airClarityEnabled", ac.enabled, "airClaritySlider", "airClarityLevel", ac.level);
        }
    }

    WatchedFile {
        id: crossfeedWatcher
        path: root.configDir + "/crossfeed.json"
        onLoaded: {
            var cf = root._readWatcherJson(crossfeedWatcher);
            root._applySettingAndSyncUi(typeof tabAudio !== "undefined" ? tabAudio : null, "crossfeedToggle", "crossfeedEnabled", cf.enabled, null, "", undefined);
        }
    }

    WatchedFile {
        id: dspQualityWatcher
        path: root.configDir + "/dsp_quality.json"
        onLoaded: {
            var q = (dspQualityWatcher.text() || "").trim().toLowerCase();
            var norm = q === "hifi" ? "hifi" : "low-latency";
            root.saveSetting("dspQuality", norm);
            if (typeof tabAudio !== "undefined" && tabAudio && tabAudio.loadValue) tabAudio.loadValue();
        }
    }

    WatchedFile {
        id: preLimiterBoostWatcher
        path: root.configDir + "/pre_limiter_boost.json"
        onLoaded: {
            var pb = root._readWatcherJson(preLimiterBoostWatcher);
            if (pb.level !== undefined) {
                root.saveSetting("preLimiterBoostLevel", Math.max(0, Math.min(12, Math.round(Number(pb.level)))));
                if (typeof tabAudio !== "undefined" && tabAudio && tabAudio.loadValue) tabAudio.loadValue();
            }
        }
    }

    WatchedFile {
        id: sidetoneWatcher
        path: root.configDir + "/sidetone.json"
        onLoaded: {
            var st = root._readWatcherJson(sidetoneWatcher);
            root._applySettingAndSyncUi(typeof tabMic !== "undefined" ? tabMic : null, "sidetoneToggle", "sidetoneEnabled", st.enabled, "sidetoneSlider", "sidetoneLevel", st.level);
        }
    }

    WatchedFile {
        id: micSettingsWatcher
        path: root.configDir + "/mic_settings.json"
        onLoaded: {
            var ms = root._readWatcherJson(micSettingsWatcher);
            var tm = typeof tabMic !== "undefined" ? tabMic : null;
            root._applySettingAndSyncUi(tm, "micNoiseGateToggle", "micNoiseGateEnabled", ms.gate_enabled, "micNoiseGateSlider", "micNoiseGateThreshold", ms.gate_threshold);
            root._applySettingAndSyncUi(tm, "micClearVoiceToggle", "micClearVoiceEnabled", ms.clarity_enabled, null, "", undefined);
            root._applySettingAndSyncUi(tm, "micNormToggle", "micNormalizationEnabled", ms.norm_enabled, null, "", undefined);
            if (ms.eq_preset && root.currentActiveMicPreset !== ms.eq_preset) {
                root.currentActiveMicPreset = ms.eq_preset;
                root.saveSetting("micEqPreset", ms.eq_preset);
            }
        }
    }

    function syncInitialStateFromDisk() {
        root.isSyncingFromDisk = true;
        var txt = (activePresetWatcher.text() || "").trim();
        if (txt) { root.currentActivePreset = txt; root.saveSetting("hardwareEqPreset", txt); }
        var ta = typeof tabAudio !== "undefined" ? tabAudio : null;
        var tm = typeof tabMic !== "undefined" ? tabMic : null;
        var bb = _readWatcherJson(bassBoostWatcher);
        var vc = _readWatcherJson(voiceClarityWatcher);
        var sn = _readWatcherJson(soundNormWatcher);
        var sp = _readWatcherJson(spatialWatcher);
        var st = _readWatcherJson(sidetoneWatcher);
        var ms = _readWatcherJson(micSettingsWatcher);
        _syncToggleSlider(ta, "bassBoostToggle", bb.enabled, "bassBoostSlider", bb.level);
        _syncToggleSlider(ta, "voiceClarityToggle", vc.enabled, "voiceClaritySlider", vc.level);
        _syncToggleSlider(ta, "soundNormToggle", sn.enabled, "soundNormSlider", sn.level !== undefined ? root.normalizeSoundNormLevel(sn.level) : undefined);
        _syncToggleSlider(ta, "spatialAudioToggle", sp.enabled, null, undefined);
        if (sp.profile) root.activeSpatialProfile = sp.profile;
        _syncToggleSlider(tm, "sidetoneToggle", st.enabled, "sidetoneSlider", st.level);
        _syncToggleSlider(tm, "micNoiseGateToggle", ms.gate_enabled, "micNoiseGateSlider", ms.gate_threshold);
        _syncToggleSlider(tm, "micClearVoiceToggle", ms.clarity_enabled, null, undefined);
        _syncToggleSlider(tm, "micNormToggle", ms.norm_enabled, null, undefined);
        if (root.pluginService && typeof tabGeneral !== "undefined" && tabGeneral && !tabGeneral.dongleLedSetting._hwReady) {
            tabGeneral.loadValue();
        }
        root.isSyncingFromDisk = false;
    }

    WatchedFile {
        id: profilesWatcher
        path: root.configDir + "/eq_profiles.json"
        debounceMs: 120
        onLoaded: root.syncFromProfilesJson(profilesWatcher.text())
    }

    function _handleImportResult(text, kind, currentCfg, saveFn, toastTitle, activateLastMic) {
        try {
            var res = _extractProcJson(text);
            if (!res) return;
            if (res.success && res.imported && res.imported.length > 0) {
                var copy = currentCfg.slice();
                for (var i = 0; i < res.imported.length; i++) {
                    var imp = res.imported[i];
                    if (_canonicalBuiltinId(kind, imp.name) !== null) continue;
                    var found = false;
                    for (var j = 0; j < copy.length; j++) {
                        if (String(copy[j].id || "").toLowerCase() === imp.name.toLowerCase()) {
                            found = true;
                            var upd = Object.assign({}, copy[j], { bands: imp.bands.slice(), defaultBands: imp.bands.slice() });
                            if (kind === "sw") {
                                upd.preamp = imp.preamp !== undefined ? imp.preamp : (copy[j].preamp || 0.0);
                                if (imp.parametric_bands) upd.parametricBands = imp.parametric_bands.slice();
                            }
                            copy[j] = upd;
                            break;
                        }
                    }
                    if (!found) {
                        var entry = { id: imp.name, label: imp.name, visible: true, builtin: false, bands: imp.bands.slice(), defaultBands: imp.bands.slice() };
                        if (kind === "sw") {
                            entry.preamp = imp.preamp !== undefined ? imp.preamp : 0.0;
                            if (imp.parametric_bands) entry.parametricBands = imp.parametric_bands.slice();
                        }
                        copy.push(entry);
                    }
                }
                saveFn(copy);
                if (activateLastMic) root.setActiveMicPreset(res.imported[res.imported.length - 1].name);
                var names = res.imported.map(function(x) { return x.name; }).join(", ");
                if (typeof ToastService !== "undefined") {
                    var msg = kind === "mic" ? root.tr("Импортирован профиль: {name}", { name: names }) : root.tr("Импортирован пресет: {name}", { name: names });
                    ToastService.showInfo(toastTitle, msg, "", "file_download_done");
                }
            } else if (res.error_code === "no_file_dialog_tool" && typeof ToastService !== "undefined") {
                ToastService.showWarning(root.tr("Выбор файла недоступен"), root.tr("Установите zenity, kdialog или PySide6 для диалога импорта"), "", "warning");
            }
        } catch (e) { console.error("Import parse error: " + e); }
    }

    Process {
        id: importDialogProc
        command: [root.ctlBin, "eq-import-dialog"]
        stdout: StdioCollector {
            onStreamFinished: {
                root._handleImportResult(text, "hw", root.currentPresetConfig, root.savePresetConfig, root.tr("Эквалайзер"), false);
                profilesWatcher.reload();
            }
        }
    }

    Process {
        id: softwareImportDialogProc
        command: [root.ctlBin, "software-eq-import-dialog"]
        stdout: StdioCollector {
            onStreamFinished: {
                root._handleImportResult(text, "sw", root.currentSoftwarePresetConfig, root.saveSoftwarePresetConfig, root.tr("Студийный EQ"), false);
                softwareProfilesWatcher.reload();
            }
        }
    }

    WatchedFile {
        id: softwareProfilesWatcher
        path: root.configDir + "/software_eq_profiles.json"
        debounceMs: 120
        onLoaded: root.syncFromSoftwareProfilesJson(softwareProfilesWatcher.text())
    }

    function _findPresetIdx(copy, targetId, editIdx) {
        var cleanT = _cleanEmoji(targetId);
        for (var i = 0; i < copy.length; i++) {
            if (copy[i].id === targetId || copy[i].label === targetId || _cleanEmoji(copy[i].label) === cleanT) return i;
        }
        return (editIdx >= 0 && editIdx < copy.length) ? editIdx : -1;
    }

    Process {
        id: syncFromEEProc
        command: [root.ctlBin, "software-eq-sync-ee"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = root._extractProcJson(text);
                    if (!res) return;
                    if (res.success && res.bands) {
                        var copy = root.currentSoftwarePresetConfig.slice();
                        var foundIdx = root._findPresetIdx(copy, res.preset, root.editingSoftwareIndex);
                        if (foundIdx >= 0) {
                            var upd = Object.assign({}, copy[foundIdx], { bands: res.bands.slice(), preamp: res.preamp });
                            if (res.parametric_bands) upd.parametricBands = res.parametric_bands.slice();
                            copy[foundIdx] = upd;
                            root.saveSoftwarePresetConfig(copy);
                        }
                        root.editingSoftwareBands = res.bands.slice();
                        root.editingSoftwarePreamp = res.preamp;
                        if (res.parametric_bands) root.editingSoftwareParametricBands = res.parametric_bands.slice();
                        root.currentActiveSoftwarePreset = res.preset;
                        root.saveSetting("softwareEqPreset", res.preset);
                        if (root.currentEqMode !== "software") { root.currentEqMode = "software"; root.saveSetting("eqMode", "software"); }
                        root.softwareCanvasRepaintRequested();
                        if (typeof ToastService !== "undefined") {
                            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Считано, сохранено и применено: «{name}» ({filters} фильтров, Pre-Amp: {preamp} dB)", { name: root.tr(res.preset), filters: (res.num_filters || 10), preamp: res.preamp }), "", "check_circle");
                        }
                    } else if ((res.error_code || res.error) && typeof ToastService !== "undefined") {
                        var errText = res.error_code === "ee_output_eq_not_found" ? root.tr("В EasyEffects не найден эквалайзер вывода") : (res.error || "");
                        ToastService.showError(root.tr("Ошибка"), errText);
                    }
                } catch (err) { console.error("Sync EE error: " + err); }
            }
        }
    }

    WatchedFile {
        id: eeOutputPresetWatcher
        path: root.sysEasyEffectsBackend === "flatpak"
              ? (root.homeDir + "/.var/app/com.github.wwmm.easyeffects/data/easyeffects/output/BlackSharkOutput.json")
              : (root.sysEasyEffectsMajorVersion === 7
                 ? (root.homeDir + "/.config/easyeffects/output/BlackSharkOutput.json")
                 : (root.homeDir + "/.local/share/easyeffects/output/BlackSharkOutput.json"))
        debounceMs: 500
        onFileChanged: {
            if (root.currentEqMode === "software") softwareProfilesWatcher.reload();
        }
    }

    Process {
        id: syncFromEEMicProc
        command: [root.ctlBin, "mic-eq-sync-ee"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = root._extractProcJson(text);
                    if (!res) return;
                    if (res.success && res.bands) {
                        var copy = root.currentMicPresetConfig.slice();
                        var foundIdx = root._findPresetIdx(copy, res.preset, root.editingMicIndex);
                        if (foundIdx >= 0) {
                            copy[foundIdx] = Object.assign({}, copy[foundIdx], { bands: res.bands.slice() });
                            root.saveMicPresetConfig(copy);
                        }
                        root.editingMicBands = res.bands.slice();
                        root.currentActiveMicPreset = res.preset;
                        root.saveSetting("micEqPreset", res.preset);
                        root.micCanvasRepaintRequested();
                        if (typeof ToastService !== "undefined") {
                            ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Считано, сохранено и применено: «{name}» ({filters} полос)", { name: root.tr(res.preset), filters: (res.num_filters || 10) }), "", "check_circle");
                        }
                    } else if ((res.error_code || res.error) && typeof ToastService !== "undefined") {
                        var micErr = res.error_code === "ee_mic_eq_not_found" ? root.tr("В EasyEffects не найден эквалайзер микрофона") : (res.error || "");
                        ToastService.showError(root.tr("Ошибка"), micErr);
                    }
                } catch (err) { console.error("Sync EE Mic error: " + err); }
            }
        }
    }

    WatchedFile {
        id: micProfilesWatcher
        path: root.configDir + "/mic_eq_profiles.json"
        debounceMs: 120
        onLoaded: root.syncFromMicProfilesJson(micProfilesWatcher.text())
    }

    Timer {
        id: liveMicEqDebounce
        interval: 90
        repeat: false
        onTriggered: root.applyLiveMicEq()
    }

    Process {
        id: micImportDialogProc
        command: [root.ctlBin, "mic-eq-import-dialog"]
        stdout: StdioCollector {
            onStreamFinished: {
                root._handleImportResult(text, "mic", root.currentMicPresetConfig, root.saveMicPresetConfig, root.tr("Эквалайзер микрофона"), true);
                micProfilesWatcher.reload();
            }
        }
    }

    function isBuiltinPresetId(id) { return _canonicalBuiltinId("hw", id) !== null; }

    function initPresetConfig() {
        var loaded = root._readSetting("presetConfig", null);
        if (!Array.isArray(loaded)) loaded = root.loadValue("presetConfig", null);
        var normalized = _normalizePresetList(loaded, "hw");
        currentPresetConfig = normalized;
        if (JSON.stringify(normalized) !== JSON.stringify(loaded)) root.savePresetConfig(normalized);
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
        try {
            var next = _mergeProfilesFromJson(currentPresetConfig, jsonText, "hw", false);
            if (next) root.savePresetConfig(next);
        } catch (_) {}
    }

    function togglePresetVisibility(idx) { _toggleItemVisibility(currentPresetConfig, idx, savePresetConfig); }
    function movePresetUp(idx) { _moveListItem(currentPresetConfig, idx, -1, "editingIndex", savePresetConfig); }
    function movePresetDown(idx) { _moveListItem(currentPresetConfig, idx, 1, "editingIndex", savePresetConfig); }

    function openPresetEditor(idx) {
        if (editingIndex === idx) { editingIndex = -1; editingBands = []; return; }
        editingIndex = idx;
        var item = currentPresetConfig[idx];
        var src = (item.bands && item.bands.length === 10) ? item.bands : ((item.defaultBands && item.defaultBands.length === 10) ? item.defaultBands : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        editingBands = src.slice();
    }

    function setBandValue(bandIdx, dbVal) {
        if (bandIdx < 0 || bandIdx >= editingBands.length) return;
        var copy = editingBands.slice();
        copy[bandIdx] = Math.max(-9, Math.min(6, Math.round(dbVal)));
        editingBands = copy;
    }

    function saveEditedPreset() {
        if (editingIndex < 0 || editingIndex >= currentPresetConfig.length) return;
        var copy = currentPresetConfig.slice();
        var item = Object.assign({}, copy[editingIndex], { bands: editingBands.slice() });
        copy[editingIndex] = item;
        root.savePresetConfig(copy);
        Quickshell.execDetached([root.ctlBin, "eq-save", item.id, item.bands.join(" ")]);
        ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Пресет «{name}» сохранен в гарнитуру", { name: root.tr(item.label || item.id) }), "", "tune");
    }

    function resetEditedPreset() {
        if (editingIndex < 0 || editingIndex >= currentPresetConfig.length) return;
        var item = currentPresetConfig[editingIndex];
        var meta = _findBuiltinMeta("hw", _canonicalBuiltinId("hw", item.id));
        var def = (item.defaultBands && item.defaultBands.length === 10) ? item.defaultBands.slice() : (meta ? meta.bands.slice() : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        editingBands = def.slice();
        var copy = currentPresetConfig.slice();
        copy[editingIndex] = Object.assign({}, copy[editingIndex], { bands: def.slice() });
        root.savePresetConfig(copy);
        Quickshell.execDetached(item.builtin ? [root.ctlBin, "eq-reset", item.id] : [root.ctlBin, "eq-save", item.id, def.join(" ")]);
        ToastService.showInfo(root.tr("Эквалайзер"), root.tr(item.builtin ? "Пресет «{name}» сброшен к заводским" : "Пресет «{name}» сброшен к 0 dB", { name: root.tr(item.label || item.id) }), "", "restore");
    }

    function zeroAllBands() { editingBands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]; }

    function deleteCustomPreset(idx) {
        if (idx < 0 || idx >= currentPresetConfig.length) return;
        var item = currentPresetConfig[idx];
        if (item.builtin || isBuiltinPresetId(item.id)) return;
        if (editingIndex === idx) { editingIndex = -1; editingBands = []; }
        else if (editingIndex > idx) editingIndex--;
        var copy = currentPresetConfig.slice();
        copy.splice(idx, 1);
        root.savePresetConfig(copy);
        Quickshell.execDetached([root.ctlBin, "eq-delete", item.id]);
        ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Пресет «{name}» удален", { name: (item.label || item.id) }), "", "delete");
    }

    function _validateNewPresetName(name, list, builtinCheckFn) {
        var trimmed = (name || "").trim();
        if (!trimmed) { ToastService.showError(root.tr("Ошибка"), root.tr("Введите название для пресета")); return null; }
        if (builtinCheckFn(trimmed)) { ToastService.showError(root.tr("Ошибка"), root.tr("Имя «{name}» зарезервировано для заводских пресетов", { name: trimmed })); return null; }
        for (var i = 0; i < list.length; i++) {
            if (list[i].id.toLowerCase() === trimmed.toLowerCase()) { ToastService.showError(root.tr("Ошибка"), root.tr("Пресет «{name}» уже существует", { name: trimmed })); return null; }
        }
        return trimmed;
    }

    function createNewPreset(name) {
        var trimmed = _validateNewPresetName(name, currentPresetConfig, isBuiltinPresetId);
        if (!trimmed) return;
        var copy = currentPresetConfig.slice();
        copy.push({ id: trimmed, label: trimmed, visible: true, builtin: false, bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], defaultBands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] });
        root.savePresetConfig(copy);
        Quickshell.execDetached([root.ctlBin, "eq-save", trimmed, "0 0 0 0 0 0 0 0 0 0"]);
        isCreatingPreset = false;
        openPresetEditor(copy.length - 1);
        ToastService.showInfo(root.tr("Эквалайзер"), root.tr("Создан пресет «{name}». Настройте частоты ниже.", { name: trimmed }), "", "add");
    }

    // Studio EQ (EasyEffects) helpers and state handlers
    function setEqMode(mode) {
        if (mode !== "hardware" && mode !== "software") return;
        if (mode === "hardware" && !root.hasHwEq) mode = "software";
        currentEqMode = mode;
        root.saveSetting("eqMode", mode);
        Quickshell.execDetached([root.ctlBin, "eq-mode", mode]);
        if (mode === "software") ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Чип гарнитуры переведён в Flat (0 дБ) • 64-bit EQ активен"), "", "tune");
        else ToastService.showInfo(root.tr("Аппаратный EQ"), root.tr("Активирован чип гарнитуры (0 мс) • EasyEffects EQ: Обход"), "", "headphones");
    }

    function isBuiltinSoftwarePresetId(id) { return _canonicalBuiltinId("sw", id) !== null; }

    function formatFreq(hz) {
        var num = Number(hz);
        return num >= 1000 ? ((num / 1000).toFixed(num >= 10000 ? 0 : 1) + root.tr(" кГц")) : (Math.round(num) + root.tr(" Гц"));
    }

    function _filterTypeMeta(type) {
        if (type === "Low-shelf") return { icon: "tune", label: "Low-shelf", color: Theme.warning };
        if (type === "High-shelf") return { icon: "tune", label: "High-shelf", color: Theme.info };
        if (type === "Low-pass") return { icon: "filter_list", label: "Low-pass", color: Theme.tertiary };
        if (type === "High-pass") return { icon: "filter_list", label: "High-pass", color: Theme.secondary };
        if (type === "Notch") return { icon: "vertical_align_center", label: "Notch", color: Theme.error };
        return { icon: "graphic_eq", label: "Bell", color: Theme.primary };
    }
    function getFilterTypeIcon(type) { return _filterTypeMeta(type).icon; }
    function getFilterTypeLabel(type) { return _filterTypeMeta(type).label; }
    function getFilterTypeColor(type) { return _filterTypeMeta(type).color; }

    function saveSoftwarePresetConfig(config) {
        currentSoftwarePresetConfig = config;
        root.saveSetting("softwarePresetConfig", config);
    }

    function initSoftwarePresetConfig() {
        var loaded = root._readSetting("softwarePresetConfig", null);
        if (!Array.isArray(loaded)) loaded = root.loadValue("softwarePresetConfig", null);
        var normalized = _normalizePresetList(loaded, "sw");
        currentSoftwarePresetConfig = normalized;
        if (JSON.stringify(normalized) !== JSON.stringify(loaded)) root.saveSoftwarePresetConfig(normalized);
    }

    function syncFromSoftwareProfilesJson(jsonText) {
        try {
            var next = _mergeProfilesFromJson(currentSoftwarePresetConfig, jsonText, "sw", false);
            if (next) root.saveSoftwarePresetConfig(next);
        } catch (_) {}
    }

    function toggleSoftwarePresetVisibility(idx) { _toggleItemVisibility(currentSoftwarePresetConfig, idx, saveSoftwarePresetConfig); }
    function moveSoftwarePresetUp(idx) { _moveListItem(currentSoftwarePresetConfig, idx, -1, "editingSoftwareIndex", saveSoftwarePresetConfig); }
    function moveSoftwarePresetDown(idx) { _moveListItem(currentSoftwarePresetConfig, idx, 1, "editingSoftwareIndex", saveSoftwarePresetConfig); }

    function setActiveSoftwarePreset(presetId) {
        if (!presetId) return;
        currentActiveSoftwarePreset = presetId;
        root.saveSetting("softwareEqPreset", presetId);
        Quickshell.execDetached([root.ctlBin, "software-eq", presetId]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Активирован пресет «{name}»", { name: root.tr(presetId) }), "", "tune");
        }
    }

    function isSoftwarePresetActive(presetId, presetLabel) { return _isPresetActiveKind(currentActiveSoftwarePreset, presetId, presetLabel, "sw"); }

    function _evalParametricDbAtFreq(pBands, f) {
        var tot = 0.0;
        for (var k = 0; k < pBands.length; k++) {
            var pb = pBands[k];
            if (pb.mute) continue;
            var f0 = Math.max(1.0, Number(pb.frequency || 1000.0)), g = Number(pb.gain || 0.0), q = Math.max(0.1, Number(pb.q || 1.41)), t = pb.type || "Bell";
            if (g === 0.0 && t !== "Low-pass" && t !== "High-pass" && t !== "Notch") continue;
            var r = f / f0;
            if (t === "Bell") {
                var a = Math.pow(10.0, g / 40.0), w = r - (1.0 / r);
                tot += 10.0 * Math.log(Math.max(1e-12, (w * w + Math.pow(a / q, 2)) / (w * w + Math.pow(1.0 / (a * q), 2)))) / Math.LN10;
            } else if (t === "Low-shelf") {
                var aL = Math.pow(10.0, g / 40.0), mL = Math.pow(r * Math.sqrt(aL) / q, 2);
                tot += 10.0 * Math.log(Math.max(1e-12, (aL * aL) * (Math.pow(aL - r * r, 2) + mL) / (Math.pow(1.0 - aL * r * r, 2) + mL))) / Math.LN10;
            } else if (t === "High-shelf") {
                var aH = Math.pow(10.0, g / 40.0), iR = 1.0 / r, mH = Math.pow(iR * Math.sqrt(aH) / q, 2);
                tot += 10.0 * Math.log(Math.max(1e-12, (aH * aH) * (Math.pow(aH - iR * iR, 2) + mH) / (Math.pow(1.0 - aH * iR * iR, 2) + mH))) / Math.LN10;
            } else if (t === "Low-pass") tot += -10.0 * Math.log(1.0 + Math.pow(r, 4)) / Math.LN10;
            else if (t === "High-pass") tot += -10.0 * Math.log(1.0 + Math.pow(1.0 / r, 4)) / Math.LN10;
            else if (t === "Notch") {
                var wN = r - (1.0 / r), n2 = wN * wN;
                tot += 10.0 * Math.log(Math.max(1e-4, n2 / (n2 + Math.pow(1.0 / q, 2)))) / Math.LN10;
            }
        }
        return tot;
    }

    function recalc10BandsFromParametric() {
        var pBands = editingSoftwareParametricBands;
        if (!pBands || pBands.length === 0) return;
        var out = [];
        for (var i = 0; i < 10; i++) {
            out.push(Math.round(Math.max(-15.0, Math.min(15.0, _evalParametricDbAtFreq(pBands, _stdParamFreqs[i]))) * 10) / 10.0);
        }
        editingSoftwareBands = out;
    }

    function setEditingSoftwarePreamp(val) {
        editingSoftwarePreamp = Math.round(Math.max(-24.0, Math.min(12.0, Number(val))) * 10) / 10.0;
    }

    function autoComputePreamp() {
        var maxG = 0.0;
        var pBands = editingSoftwareParametricBands || [];
        var evalBands = pBands;
        if (evalBands.length === 0) {
            var gBands = editingSoftwareBands || [];
            evalBands = [];
            for (var j = 0; j < Math.min(gBands.length, _stdParamFreqs.length); j++) {
                evalBands.push({ frequency: _stdParamFreqs[j], gain: Number(gBands[j] || 0.0), q: 1.4, type: "Bell", mute: false });
            }
        }
        for (var s = 0; s <= 160; s++) {
            var freq = 20.0 * Math.pow(1000.0, s / 160.0);
            var db = _evalParametricDbAtFreq(evalBands, freq);
            if (db > maxG) maxG = db;
        }
        // Leave 0.5 dB safety headroom above summed biquad peak
        editingSoftwarePreamp = maxG > 0.0 ? Math.max(-24.0, -Math.ceil((maxG + 0.5) * 10.0) / 10.0) : 0.0;
        ToastService.showInfo("Pre-Amp", root.tr("Pre-Amp установлен: {val} dB", { val: (editingSoftwarePreamp > 0 ? "+" : "") + editingSoftwarePreamp.toFixed(1) }), "", "speed");
    }

    function _updateParamBand(bandIdx, mutatorFn) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        var copy = _clone(editingSoftwareParametricBands);
        mutatorFn(copy[bandIdx]);
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function setParametricBandGain(bandIdx, dbVal) { _updateParamBand(bandIdx, function(b) { b.gain = Math.round(Math.max(-24.0, Math.min(24.0, Number(dbVal))) * 10) / 10.0; }); }
    function adjustParametricBandGain(bandIdx, delta) { _updateParamBand(bandIdx, function(b) { b.gain = Math.round(Math.max(-24.0, Math.min(24.0, Number(b.gain || 0.0) + delta)) * 10) / 10.0; }); }
    function adjustParametricBandFreq(bandIdx, factor) { _updateParamBand(bandIdx, function(b) { b.frequency = Math.round(Math.max(20.0, Math.min(20000.0, Number(b.frequency || 1000.0) * factor)) * 10) / 10.0; }); }
    function setParametricBandFreq(bandIdx, hz) { _updateParamBand(bandIdx, function(b) { b.frequency = Math.round(Math.max(20.0, Math.min(20000.0, Number(hz))) * 10) / 10.0; }); }
    function adjustParametricBandQ(bandIdx, delta) { _updateParamBand(bandIdx, function(b) { b.q = Math.round(Math.max(0.1, Math.min(10.0, Number(b.q || 1.41) + delta)) * 100) / 100.0; }); }
    function setParametricBandQ(bandIdx, qVal) { _updateParamBand(bandIdx, function(b) { b.q = Math.round(Math.max(0.1, Math.min(10.0, Number(qVal))) * 100) / 100.0; }); }
    function cycleParametricBandType(bandIdx) {
        var types = ["Bell", "Low-shelf", "High-shelf", "Low-pass", "High-pass", "Notch"];
        _updateParamBand(bandIdx, function(b) { b.type = types[(types.indexOf(b.type || "Bell") + 1) % types.length]; });
    }
    function toggleParametricBandMute(bandIdx) { _updateParamBand(bandIdx, function(b) { b.mute = !b.mute; }); }

    function addParametricBand() {
        var copy = _clone(editingSoftwareParametricBands || []);
        copy.push({ frequency: 1000.0, gain: 0.0, q: 1.41, type: "Bell", mode: "RLC (BT)", slope: "x1", mute: false, solo: false });
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function removeParametricBand(bandIdx) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareParametricBands.length) return;
        if (editingSoftwareParametricBands.length <= 1) { ToastService.showError(root.tr("Эквалайзер"), root.tr("Должен оставаться хотя бы 1 фильтр")); return; }
        var copy = _clone(editingSoftwareParametricBands);
        copy.splice(bandIdx, 1);
        editingSoftwareParametricBands = copy;
        recalc10BandsFromParametric();
    }

    function openSoftwarePresetEditor(idx) {
        if (editingSoftwareIndex === idx) {
            editingSoftwareIndex = -1; editingSoftwareBands = []; editingSoftwareParametricBands = []; editingSoftwarePreamp = 0.0; return;
        }
        editingSoftwareIndex = idx;
        var item = currentSoftwarePresetConfig[idx];
        var meta = _findBuiltinMeta("sw", item.id);
        editingSoftwareBands = (item && item.bands && item.bands.length === 10) ? item.bands.slice() : (meta ? meta.bands.slice() : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        editingSoftwarePreamp = (item && item.preamp !== undefined) ? Number(item.preamp) : (meta && meta.preamp !== undefined ? meta.preamp : 0.0);
        if (item && Array.isArray(item.parametricBands) && item.parametricBands.length > 0) {
            editingSoftwareParametricBands = _clone(item.parametricBands);
            softwareEditorViewMode = 1;
        } else {
            editingSoftwareParametricBands = _synthGraphicParametric(editingSoftwareBands);
            softwareEditorViewMode = 0;
        }
    }

    function setSoftwareBandValue(bandIdx, dbVal) {
        if (bandIdx < 0 || bandIdx >= editingSoftwareBands.length) return;
        var copy = editingSoftwareBands.slice();
        copy[bandIdx] = Math.round(Math.max(-15.0, Math.min(15.0, Number(dbVal))) * 2) / 2.0;
        editingSoftwareBands = copy;
        if (_isStandard10BandParametric(editingSoftwareParametricBands)) {
            var pCopy = _clone(editingSoftwareParametricBands);
            pCopy[bandIdx].gain = copy[bandIdx];
            editingSoftwareParametricBands = pCopy;
        } else {
            editingSoftwareParametricBands = _synthGraphicParametric(copy);
        }
    }

    function saveEditedSoftwarePreset() {
        if (editingSoftwareIndex < 0 || editingSoftwareIndex >= currentSoftwarePresetConfig.length) return;
        var copy = currentSoftwarePresetConfig.slice();
        var item = Object.assign({}, copy[editingSoftwareIndex], {
            bands: editingSoftwareBands.slice(),
            preamp: editingSoftwarePreamp,
            parametricBands: _clone(editingSoftwareParametricBands)
        });
        copy[editingSoftwareIndex] = item;
        root.saveSoftwarePresetConfig(copy);
        Quickshell.execDetached([root.ctlBin, "software-eq-save", item.id, JSON.stringify({ bands: item.bands, preamp: item.preamp, parametric_bands: item.parametricBands })]);
        ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Пресет «{name}» сохранен в EasyEffects", { name: root.tr(item.label || item.id) }), "", "tune");
    }

    function resetEditedSoftwarePreset() {
        if (editingSoftwareIndex < 0 || editingSoftwareIndex >= currentSoftwarePresetConfig.length) return;
        var item = currentSoftwarePresetConfig[editingSoftwareIndex];
        var meta = _findBuiltinMeta("sw", item.id);
        var defBands = (item.defaultBands && item.defaultBands.length === 10) ? item.defaultBands.slice() : (meta ? meta.bands.slice() : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        var defPreamp = meta && meta.preamp !== undefined ? meta.preamp : 0.0;
        var defParam = (meta && meta.parametricBands) ? _clone(meta.parametricBands) : _synthGraphicParametric(defBands);
        editingSoftwareBands = defBands.slice();
        editingSoftwarePreamp = defPreamp;
        editingSoftwareParametricBands = _clone(defParam);
        var copy = currentSoftwarePresetConfig.slice();
        copy[editingSoftwareIndex] = Object.assign({}, copy[editingSoftwareIndex], { bands: defBands.slice(), preamp: defPreamp, parametricBands: _clone(defParam) });
        root.saveSoftwarePresetConfig(copy);
        Quickshell.execDetached(item.builtin ? [root.ctlBin, "software-eq-reset", item.id] : [root.ctlBin, "software-eq-save", item.id, JSON.stringify({ bands: defBands, preamp: defPreamp, parametric_bands: defParam })]);
        ToastService.showInfo(root.tr("Студийный EQ"), root.tr(item.builtin ? "Пресет «{name}» сброшен к заводским" : "Пресет «{name}» сброшен в 0 dB", { name: root.tr(item.label || item.id) }), "", "restore");
    }

    function zeroAllSoftwareBands() {
        editingSoftwareBands = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
        editingSoftwarePreamp = 0.0;
        var pCopy = _clone(editingSoftwareParametricBands);
        for (var i = 0; i < pCopy.length; i++) pCopy[i].gain = 0.0;
        editingSoftwareParametricBands = pCopy;
    }

    function deleteCustomSoftwarePreset(idx) {
        if (idx < 0 || idx >= currentSoftwarePresetConfig.length) return;
        var item = currentSoftwarePresetConfig[idx];
        if (item.builtin || isBuiltinSoftwarePresetId(item.id)) return;
        if (editingSoftwareIndex === idx) { editingSoftwareIndex = -1; editingSoftwareBands = []; editingSoftwareParametricBands = []; editingSoftwarePreamp = 0.0; }
        else if (editingSoftwareIndex > idx) editingSoftwareIndex--;
        var copy = currentSoftwarePresetConfig.slice();
        copy.splice(idx, 1);
        root.saveSoftwarePresetConfig(copy);
        Quickshell.execDetached([root.ctlBin, "software-eq-delete", item.id]);
        ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Пресет «{name}» удален", { name: (item.label || item.id) }), "", "delete");
    }

    function createNewSoftwarePreset(name) {
        var trimmed = _validateNewPresetName(name, currentSoftwarePresetConfig, isBuiltinSoftwarePresetId);
        if (!trimmed) return;
        var zero = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
        var synth = _synthGraphicParametric(zero);
        var newPreset = { id: trimmed, label: trimmed, visible: true, builtin: false, bands: zero.slice(), defaultBands: zero.slice(), preamp: 0.0, parametricBands: synth };
        var copy = currentSoftwarePresetConfig.slice();
        copy.push(newPreset);
        root.saveSoftwarePresetConfig(copy);
        Quickshell.execDetached([root.ctlBin, "software-eq-save", trimmed, JSON.stringify({ bands: zero, preamp: 0.0, parametric_bands: synth })]);
        isCreatingSoftwarePreset = false;
        openSoftwarePresetEditor(copy.length - 1);
        ToastService.showInfo(root.tr("Студийный EQ"), root.tr("Создан пресет «{name}». Настройте частоты ниже.", { name: trimmed }), "", "add");
    }

    // Microphone EQ helpers and state handlers
    function getCanonicalBuiltinMicId(id) { return _canonicalBuiltinId("mic", id); }

    function initMicPresetConfig() {
        var loaded = root._readSetting("micPresetConfig", null);
        if (!Array.isArray(loaded)) loaded = root.loadValue("micPresetConfig", null);
        var normalized = _normalizePresetList(loaded, "mic");
        currentMicPresetConfig = normalized;
        if (JSON.stringify(normalized) !== JSON.stringify(loaded)) root.saveMicPresetConfig(normalized);
    }

    function saveMicPresetConfig(copy) {
        currentMicPresetConfig = copy;
        root.saveSetting("micPresetConfig", copy);
    }

    function loadActiveMicPreset() {
        var p = root._readSetting("micEqPreset", root.loadValue("micEqPreset", "По умолчанию (Чистый голос)"));
        var can = getCanonicalBuiltinMicId(p) || p;
        if (can && currentActiveMicPreset !== can) currentActiveMicPreset = can;
        if (p && can && p !== can) root.saveSetting("micEqPreset", can);
    }

    function setActiveMicPreset(presetId) {
        if (!presetId) return;
        var can = getCanonicalBuiltinMicId(presetId) || presetId;
        currentActiveMicPreset = can;
        root.saveSetting("micEqPreset", can);
        Quickshell.execDetached([root.ctlBin, "mic-eq", can]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Активирован профиль «{name}»", { name: root.tr(can) }), "", "mic");
        }
    }

    function loadActiveSpatialProfile() {
        var p = root._readSetting("spatialProfile", root.loadValue("spatialProfile", "razer_thx"));
        if (p && activeSpatialProfile !== p) activeSpatialProfile = p;
    }

    function selectSpatialProfile(profId) {
        if (!profId) return;
        activeSpatialProfile = profId;
        root.saveSetting("spatialProfile", profId);
        Quickshell.execDetached([root.ctlBin, "spatial-profile", profId]);
        if (typeof ToastService !== "undefined") {
            ToastService.showInfo("7.1 Spatial Audio", root.tr("Активирован профиль: {name}", { name: profId }), "", "surround_sound");
        }
    }

    function isMicPresetActive(presetId, presetLabel) { return _isPresetActiveKind(currentActiveMicPreset, presetId, presetLabel, "mic"); }

    function createNewMicPreset(name) {
        if (!name || !name.trim()) return;
        var cleanName = name.trim();
        for (var i = 0; i < currentMicPresetConfig.length; i++) {
            if (currentMicPresetConfig[i].id.toLowerCase() === cleanName.toLowerCase()) {
                if (typeof ToastService !== "undefined") ToastService.showWarn(root.tr("Эквалайзер микрофона"), root.tr("Профиль с таким именем уже существует"), "");
                return;
            }
        }
        var zero = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        var copy = currentMicPresetConfig.slice();
        copy.push({ id: cleanName, label: cleanName, visible: true, builtin: false, bands: zero.slice(), defaultBands: zero.slice() });
        saveMicPresetConfig(copy);
        setActiveMicPreset(cleanName);
        editingMicIndex = copy.length - 1;
        editingMicBands = zero.slice();
        isCreatingMicPreset = false;
        Quickshell.execDetached([root.ctlBin, "mic-eq-save", cleanName].concat(zero.map(String)));
    }

    function resetMicPreset(idx) {
        if (idx < 0 || idx >= currentMicPresetConfig.length) return;
        var copy = currentMicPresetConfig.slice();
        var item = Object.assign({}, copy[idx]);
        item.bands = item.defaultBands ? item.defaultBands.slice() : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        copy[idx] = item;
        saveMicPresetConfig(copy);
        if (editingMicIndex === idx) editingMicBands = item.bands.slice();
        Quickshell.execDetached([root.ctlBin, "mic-eq-reset", item.id]);
        if (typeof ToastService !== "undefined") ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Профиль «{name}» сброшен", { name: root.tr(item.label || item.id) }), "", "restore");
    }

    function deleteMicPreset(idx) {
        if (idx < 0 || idx >= currentMicPresetConfig.length) return;
        var item = currentMicPresetConfig[idx];
        if (item.builtin) return;
        var copy = currentMicPresetConfig.slice();
        copy.splice(idx, 1);
        saveMicPresetConfig(copy);
        if (editingMicIndex === idx) { editingMicIndex = -1; editingMicBands = []; }
        else if (editingMicIndex > idx) editingMicIndex--;
        Quickshell.execDetached([root.ctlBin, "mic-eq-delete", item.id]);
        if (isMicPresetActive(item.id, item.label)) setActiveMicPreset("По умолчанию (Чистый голос)");
        if (typeof ToastService !== "undefined") ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Профиль «{name}» удален", { name: (item.label || item.id) }), "", "delete");
    }

    function setMicBandValue(bandIdx, dbVal) {
        if (editingMicIndex < 0 || editingMicIndex >= currentMicPresetConfig.length || bandIdx < 0 || bandIdx >= editingMicBands.length) return;
        var copy = editingMicBands.slice();
        copy[bandIdx] = Math.max(-12.0, Math.min(12.0, Math.round(dbVal * 2) / 2));
        editingMicBands = copy;
        liveMicEqDebounce.restart();
    }

    function applyLiveMicEq() {
        if (editingMicIndex < 0 || editingMicIndex >= currentMicPresetConfig.length) return;
        var copy = currentMicPresetConfig.slice();
        var item = Object.assign({}, copy[editingMicIndex], { bands: editingMicBands.slice() });
        copy[editingMicIndex] = item;
        currentMicPresetConfig = copy;
        root.saveMicPresetConfig(copy);
        Quickshell.execDetached([root.ctlBin, "mic-eq-save", item.id].concat(item.bands.map(String)));
    }

    function saveEditedMicPreset() {
        applyLiveMicEq();
        if (editingMicIndex >= 0 && editingMicIndex < currentMicPresetConfig.length && typeof ToastService !== "undefined") {
            var item = currentMicPresetConfig[editingMicIndex];
            ToastService.showInfo(root.tr("Эквалайзер микрофона"), root.tr("Профиль «{name}» сохранен", { name: root.tr(item.label || item.id) }), "", "tune");
        }
    }

    function openMicPresetEditor(idx) {
        if (editingMicIndex === idx) { editingMicIndex = -1; editingMicBands = []; return; }
        editingMicIndex = idx;
        var item = currentMicPresetConfig[idx];
        var src = (item.bands && item.bands.length === 10) ? item.bands : ((item.defaultBands && item.defaultBands.length === 10) ? item.defaultBands : [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        editingMicBands = src.slice();
    }

    function zeroAllMicBands() {
        if (editingMicIndex < 0 || editingMicIndex >= currentMicPresetConfig.length) return;
        var zero = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        var copy = currentMicPresetConfig.slice();
        var item = Object.assign({}, copy[editingMicIndex], { bands: zero.slice() });
        copy[editingMicIndex] = item;
        saveMicPresetConfig(copy);
        editingMicBands = zero.slice();
        Quickshell.execDetached([root.ctlBin, "mic-eq-save", item.id].concat(zero.map(String)));
    }

    function syncFromMicProfilesJson(jsonText) {
        try {
            var next = _mergeProfilesFromJson(currentMicPresetConfig, jsonText, "mic", true);
            if (next) saveMicPresetConfig(next);
        } catch (e) { console.error("syncFromMicProfilesJson error: " + e); }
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
