import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common

Item {
    id: helper
    visible: false
    width: 0
    height: 0

    property string pluginId: "blacksharkBattery"
    property var pluginData: null
    property string fallbackLanguage: "auto"
    property string savedLangFromFile: ""

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configDir: homeDir + "/.config/blackshark"
    readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
    readonly property string sysLocale: Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || Qt.locale().name || "en"

    property var _locales: ({})

    FileView {
        id: localesWatcher
        path: helper.pluginDir + "/locales.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var parsed = JSON.parse(localesWatcher.text() || "{}");
                if (parsed && typeof parsed === "object") helper._locales = parsed;
            } catch (_) {}
        }
    }

    FileView {
        id: languageFileWatcher
        path: helper.configDir + "/language.txt"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            var val = (languageFileWatcher.text() || "").trim();
            if (val) helper.savedLangFromFile = val;
        }
    }

    Component.onCompleted: {
        try {
            var parsed = JSON.parse(localesWatcher.text() || "{}");
            if (parsed && typeof parsed === "object" && Object.keys(parsed).length > 0) {
                _locales = parsed;
            }
        } catch (_) {}
    }

    function _getLocales() {
        if (_locales && Object.keys(_locales).length > 0) return _locales;
        try {
            var parsed = JSON.parse(localesWatcher.text() || "{}");
            if (parsed && typeof parsed === "object") return parsed;
        } catch (_) {}
        return _locales;
    }

    function resolveLang(mode) {
        if (mode && mode !== "auto") return mode;
        var loc = (sysLocale || "en").toString().toLowerCase().replace("-", "_").trim();
        var map = [
            ["ru", "ru"], ["uk", "uk"], ["zh", "zh_CN"], ["de", "de"],
            ["es", "es"], ["pt", "pt_BR"], ["pl", "pl"], ["fr", "fr"],
            ["ja", "ja"], ["ko", "ko"], ["tr", "tr"]
        ];
        for (var i = 0; i < map.length; i++) {
            if (loc.indexOf(map[i][0]) === 0) return map[i][1];
        }
        return "en";
    }

    function getLanguageDisplayName(langId) {
        var names = {
            "en": "English", "ru": "Русский", "zh_CN": "简体中文", "de": "Deutsch",
            "es": "Español", "pt_BR": "Português (Brasil)", "pl": "Polski", "fr": "Français",
            "uk": "Українська", "ja": "日本語", "ko": "한국어", "tr": "Türkçe"
        };
        return names[langId] || "English";
    }

    readonly property string languageMode: {
        if (helper.savedLangFromFile !== "") return helper.savedLangFromFile;
        if (helper.pluginData && helper.pluginData.language !== undefined) return helper.pluginData.language;
        if (SettingsData.pluginSettings && SettingsData.pluginSettings[helper.pluginId] && SettingsData.pluginSettings[helper.pluginId].language !== undefined) {
            return SettingsData.pluginSettings[helper.pluginId].language;
        }
        return helper.fallbackLanguage;
    }

    readonly property string activeLang: resolveLang(languageMode)

    function tr(key, params) {
        var txt = key;
        if (activeLang !== "ru") {
            var locs = _getLocales();
            var dict = (locs && locs[activeLang]) ? locs[activeLang] : null;
            var enDict = (locs && locs["en"]) ? locs["en"] : null;
            if (dict && dict[key] !== undefined) {
                txt = dict[key];
            } else if (enDict && enDict[key] !== undefined) {
                txt = enDict[key];
            }
        }
        if (params) {
            for (var k in params) {
                if (Object.prototype.hasOwnProperty.call(params, k)) {
                    txt = txt.split("{" + k + "}").join(String(params[k]));
                }
            }
        }
        return txt;
    }
}
