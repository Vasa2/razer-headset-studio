import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

Column {
    id: tabGeneral
    required property var root
    property alias dongleLedSetting: dongleLedSetting
    property bool languageExpanded: false
    property bool routingExpanded: false
    property bool trayBuilderExpanded: false
    property bool calibrationExpanded: false
    width: parent ? parent.width : 0
    visible: root.selectedTab === 0
    spacing: Theme.spacingM

    function loadValue() {
        // Suppress hardware HID writes while DMS loads saved values from disk
        sleepSetting._hwReady = false;
        customSleepSetting._hwReady = false;
        dongleLedSetting._hwReady = false;
        dndSetting._hwReady = false;
        root.reloadTab(tabGeneral);
        Qt.callLater(function() {
            if (root.pluginService) {
                sleepSetting._hwReady = true;
                customSleepSetting._hwReady = true;
                dongleLedSetting._hwReady = true;
                dndSetting._hwReady = true;
            }
        });
    }

    // Compact brand header
    Rectangle {
        id: brandHeaderCard
        width: parent.width
        implicitHeight: brandRow.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1

        Row {
            id: brandRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            DIcon {
                name: "graphic_eq"
                size: Theme.iconSize
                color: Theme.primary
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                width: parent.width - Theme.iconSize - repoOpenBtn.implicitWidth - Theme.spacingS * 2
                text: "RHS — Razer Headset Studio"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Bold
                color: Theme.surfaceText
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }

            DButton {
                id: repoOpenBtn
                text: "GitHub"
                iconName: "open_in_new"
                variant: "text"
                buttonHeight: Theme.buttonHeightXS
                anchors.verticalCenter: parent.verticalCenter
                onClicked: Quickshell.execDetached(["xdg-open", "https://github.com/Vasa2/razer-headset-studio"])
            }
        }
    }

    // Smart diagnostic banner (visible ONLY when packages or USB HID udev rules are missing on this distro)
    Rectangle {
        id: systemCheckCard
        visible: root.sysNeedsAttention
        width: parent.width
        implicitHeight: sysCheckCol.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.warning
        border.width: 1

        readonly property string missingSummaryText: {
            var names = {
                "pipewire": "PipeWire",
                "pactl": "pactl (PulseAudio CLI)",
                "wireplumber": "WirePlumber",
                "easyeffects": "EasyEffects"
            };
            var out = [];
            var arr = root.sysMissingKeys || [];
            for (var i = 0; i < arr.length; i++) {
                out.push(names[arr[i]] || arr[i]);
            }
            return out.join(", ");
        }

        Column {
            id: sysCheckCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            Row {
                width: parent.width
                spacing: Theme.spacingS

                DIcon {
                    name: "build"
                    size: Theme.iconSize
                    color: Theme.warning
                    anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                    width: parent.width - Theme.iconSize - sysRecheckBtn.implicitWidth - Theme.spacingS * 2
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        text: root.tr("Требуется донастройка системы")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        width: parent.width
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        text: root.sysDistroName
                              ? (root.tr("Определена система: ") + root.sysDistroName)
                              : root.tr("Проверка системных компонентов")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        width: parent.width
                        wrapMode: Text.WordWrap
                    }
                }

                DButton {
                    id: sysRecheckBtn
                    text: root.tr("Проверить")
                    iconName: "refresh"
                    variant: "tonal"
                    buttonHeight: Theme.buttonHeightXS
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.refreshDeviceAndAudioLists()
                }
            }

            Repeater {
                model: [
                    {
                        show: root.sysMissingKeys.length > 0 && root.sysInstallCommand !== "",
                        heading: root.tr("Не найдены компоненты: {items}", { items: systemCheckCard.missingSummaryText }),
                        sub: root.sysDistroFamily === "nixos" ? root.tr("Добавьте в NixOS configuration.nix:") : root.tr("Установите для вашей ОС:"),
                        cmd: root.sysInstallCommand
                    },
                    {
                        show: !root.sysUdevOk && root.sysUdevCommand !== "",
                        heading: root.tr("Нет прав записи USB HID (/dev/hidraw*) для аппаратного DSP. Выполните:"),
                        sub: "",
                        cmd: root.sysUdevCommand
                    }
                ]

                Column {
                    required property var modelData
                    width: parent.width
                    visible: modelData.show
                    spacing: Theme.spacingXS

                    StyledText {
                        width: parent.width
                        text: modelData.heading
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        wrapMode: Text.WordWrap
                    }

                    StyledText {
                        width: parent.width
                        visible: modelData.sub !== ""
                        text: modelData.sub
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        wrapMode: Text.WordWrap
                    }

                    Rectangle {
                        width: parent.width
                        implicitHeight: cmdBoxRow.implicitHeight + Theme.spacingS * 2
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainerHighest

                        Row {
                            id: cmdBoxRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Theme.spacingS
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width - copyBoxBtn.implicitWidth - Theme.spacingS
                                text: modelData.cmd
                                font.pixelSize: Theme.fontSizeSmall
                                font.family: "monospace"
                                color: Theme.surfaceText
                                wrapMode: Text.WrapAnywhere
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            DButton {
                                id: copyBoxBtn
                                text: root.tr("Копировать")
                                iconName: "content_copy"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightXS
                                anchors.verticalCenter: parent.verticalCenter
                                onClicked: root.copyCommand(modelData.cmd)
                            }
                        }
                    }
                }
            }
        }
    }

    // Collapsible language picker (1 row by default)
    Rectangle {
        id: languagePickerCard
        width: parent.width
        implicitHeight: langPickerCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1
        clip: true

        readonly property var allLanguages: [
            { id: "auto",  label: "Авто (язык системы)", keys: "auto system авто система" },
            { id: "en",    label: "English",                       keys: "english английский en" },
            { id: "ru",    label: "Русский",                       keys: "русский russian ru" },
            { id: "zh_CN", label: "简体中文",                      keys: "简体中文 中文 chinese китайский zh zh_cn" },
            { id: "de",    label: "Deutsch",                       keys: "deutsch german немецкий de" },
            { id: "es",    label: "Español",                       keys: "español espanol spanish испанский es" },
            { id: "pt_BR", label: "Português (Brasil)",            keys: "português portugues portuguese brazil португальский pt pt_br" },
            { id: "pl",    label: "Polski",                        keys: "polski polish польский pl" },
            { id: "fr",    label: "Français",                      keys: "français francais french французский fr" },
            { id: "uk",    label: "Українська",                    keys: "українська ukrainian украинский uk" },
            { id: "ja",    label: "日本語",                        keys: "日本語 japanese японский nihongo ja" },
            { id: "ko",    label: "한국어",                        keys: "한국어 korean корейский hangul ko" },
            { id: "tr",    label: "Türkçe",                        keys: "türkçe turkce turkish турецкий tr" }
        ]

        readonly property var filteredLanguages: {
            var q = (langSearchInput.text || "").toLowerCase().trim();
            if (!q) return allLanguages;
            var res = [];
            for (var i = 0; i < allLanguages.length; i++) {
                var item = allLanguages[i];
                if (item.label.toLowerCase().indexOf(q) !== -1 || item.keys.indexOf(q) !== -1 || item.id.toLowerCase().indexOf(q) !== -1) {
                    res.push(item);
                }
            }
            return res;
        }

        Column {
            id: langPickerCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: tabGeneral.languageExpanded ? Theme.spacingS : 0

            MouseArea {
                width: parent.width
                height: Math.max(langHeaderRow.implicitHeight, 28)
                cursorShape: Qt.PointingHandCursor
                onClicked: tabGeneral.languageExpanded = !tabGeneral.languageExpanded

                Item {
                    id: langHeaderRow
                    anchors.fill: parent

                    Row {
                        anchors.left: parent.left
                        anchors.right: langChevron.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingS

                        DIcon {
                            name: "translate"
                            size: Theme.iconSize
                            color: Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: root.tr("Язык интерфейса")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            text: root.languageMode === "auto"
                                ? (root.getLanguageDisplayName(root.activeLang) + " (auto)")
                                : root.getLanguageDisplayName(root.activeLang)
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    DIcon {
                        id: langChevron
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        name: tabGeneral.languageExpanded ? "expand_less" : "expand_more"
                        size: 20
                        color: Theme.surfaceVariantText
                    }
                }
            }

            Column {
                visible: tabGeneral.languageExpanded
                width: parent.width
                spacing: Theme.spacingS

                DTextField {
                    id: langSearchInput
                    width: parent.width
                    placeholderText: root.tr("Поиск языка (Русский, English, 中文, Deutsch, 日本語...)")
                }

                Flow {
                    width: parent.width
                    spacing: Theme.spacingXS

                    Repeater {
                        model: languagePickerCard.filteredLanguages

                        DButton {
                            required property var modelData
                            text: modelData.id === "auto" ? root.tr("Авто (язык системы)") : modelData.label
                            variant: root.languageMode === modelData.id ? "filled" : "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            onClicked: {
                                var langId = modelData.id;
                                root._savedLangFromFile = langId;
                                root.saveSetting("language", langId);
                                Quickshell.execDetached([root.ctlBin, "language", langId]);
                                tabGeneral.languageExpanded = false;
                            }
                        }
                    }
                }
            }
        }
    }

    // Device & optional manual routing
    Rectangle {
        id: deviceInfoCard
        width: parent.width
        implicitHeight: deviceInfoCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: root.devicePresent ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35) : Theme.outlineVariant
        border.width: 1

        readonly property bool hasManualTarget: root.targetAudioSink !== "auto" || root.targetAudioSource !== "auto"

        Column {
            id: deviceInfoCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            Row {
                width: parent.width
                spacing: Theme.spacingS

                DIcon {
                    name: "headset_mic"
                    size: Theme.iconSize
                    color: root.devicePresent ? Theme.primary : Theme.surfaceTextAlpha
                    anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                    width: parent.width - Theme.iconSize - refreshDevBtn.width - Theme.spacingS * 2
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        text: root.deviceName
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                        width: parent.width
                    }

                    StyledText {
                        text: (root.deviceTransport ? root.deviceTransport : root.tr("Устройство не обнаружено")) + " • " +
                              (root.hasHwEq ? root.tr("Аппаратный DSP + 64-bit EQ") : root.tr("Студийный 64-bit DSP (EasyEffects)"))
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        wrapMode: Text.WordWrap
                        width: parent.width
                    }

                    StyledText {
                        visible: root.hasHaptics || root.hasGameChatMix
                        text: {
                            var tags = [];
                            if (root.hasHaptics) tags.push(root.tr("HyperSense (аппаратный виброконтроллер)"));
                            if (root.hasGameChatMix) tags.push(root.tr("Game/Chat DAC (автоприоритет Game)"));
                            return tags.join(" • ");
                        }
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.primary
                        wrapMode: Text.WordWrap
                        width: parent.width
                    }
                }

                DActionButton {
                    id: refreshDevBtn
                    iconName: "refresh"
                    iconSize: 18
                    buttonSize: Theme.buttonHeightXS
                    iconColor: Theme.surfaceVariantText
                    tooltipText: root.tr("Обновить")
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.refreshDeviceAndAudioLists()
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.45 }

            MouseArea {
                width: parent.width
                height: 26
                cursorShape: Qt.PointingHandCursor
                onClicked: tabGeneral.routingExpanded = !tabGeneral.routingExpanded

                Item {
                    anchors.fill: parent

                    StyledText {
                        anchors.left: parent.left
                        anchors.right: routeChevron.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.tr("Выбор аудиоустройства") + (deviceInfoCard.hasManualTarget ? "" : (" • " + root.tr("Авто (Razer)")))
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        elide: Text.ElideRight
                    }

                    DIcon {
                        id: routeChevron
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        name: (tabGeneral.routingExpanded || deviceInfoCard.hasManualTarget) ? "expand_less" : "expand_more"
                        size: 18
                        color: Theme.surfaceVariantText
                    }
                }
            }

            Column {
                width: parent.width
                spacing: Theme.spacingS
                visible: tabGeneral.routingExpanded || deviceInfoCard.hasManualTarget

                StyledText {
                    width: parent.width
                    text: root.tr("Целевое аудиоустройство (для 3.5 мм аналога или ручного выбора):")
                    font.pixelSize: Theme.fontSizeXSmall
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

                Flow {
                    width: parent.width
                    spacing: Theme.spacingXS

                    DButton {
                        text: root.tr("Авто (Razer)")
                        variant: root.targetAudioSink === "auto" ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.setAudioTarget("auto", root.targetAudioSource)
                    }

                    Repeater {
                        model: root.audioSinksList

                        DButton {
                            required property var modelData
                            text: modelData.desc || modelData.name
                            variant: root.targetAudioSink === modelData.name ? "filled" : "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            onClicked: root.setAudioTarget(modelData.name, root.targetAudioSource)
                        }
                    }
                }

                StyledText {
                    width: parent.width
                    visible: root.audioSourcesList.length > 0
                    text: root.tr("Целевой микрофон (ручной выбор входа):")
                    font.pixelSize: Theme.fontSizeXSmall
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

                Flow {
                    width: parent.width
                    visible: root.audioSourcesList.length > 0
                    spacing: Theme.spacingXS

                    DButton {
                        text: root.tr("Авто (Razer)")
                        variant: root.targetAudioSource === "auto" ? "filled" : "tonal"
                        buttonHeight: Theme.buttonHeightXS
                        onClicked: root.setAudioTarget(root.targetAudioSink, "auto")
                    }

                    Repeater {
                        model: root.audioSourcesList

                        DButton {
                            required property var modelData
                            text: modelData.desc || modelData.name
                            variant: root.targetAudioSource === modelData.name ? "filled" : "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            onClicked: root.setAudioTarget(root.targetAudioSink, modelData.name)
                        }
                    }
                }
            }
        }
    }

    // Section: Hardware Settings (grouped card)
    StyledText {
        width: parent.width
        visible: root.hasSleepTimer || root.hasDongleLed || root.hasDnd
        text: root.tr("Аппаратные параметры")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    Rectangle {
        visible: root.hasSleepTimer || root.hasDongleLed || root.hasDnd
        width: parent.width
        implicitHeight: hwSettingsCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1

        Column {
            id: hwSettingsCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingM

            SelectionSetting {
                id: sleepSetting
                visible: root.hasSleepTimer
                settingKey: "sleepMinutes"
                label: root.tr("Автоотключение при простое")
                description: root.tr("Время бездействия наушников до автоматического выключения питания")
                options: [
                    { label: root.tr("Выключено"), value: "0" },
                    { label: root.tr("5 минут"), value: "5" },
                    { label: root.tr("10 минут"), value: "10" },
                    { label: root.tr("15 минут"), value: "15" },
                    { label: root.tr("20 минут"), value: "20" },
                    { label: root.tr("30 минут"), value: "30" },
                    { label: root.tr("45 минут"), value: "45" },
                    { label: root.tr("60 минут"), value: "60" },
                    { label: root.tr("90 минут"), value: "90" },
                    { label: root.tr("120 минут (2 часа)"), value: "120" },
                    { label: root.tr("Своё значение..."), value: "custom" }
                ]
                defaultValue: "15"
                property bool _hwReady: false
                onValueChanged: {
                    if (!_hwReady) return;
                    if (value !== "" && value !== "custom") {
                        Quickshell.execDetached([root.ctlBin, "sleep", value]);
                    } else if (value === "custom") {
                        var cVal = root.loadValue("customSleepMinutes", "25");
                        if (cVal && parseInt(cVal) > 0) {
                            Quickshell.execDetached([root.ctlBin, "sleep", String(parseInt(cVal))]);
                        }
                    }
                }
            }

            StringSetting {
                id: customSleepSetting
                settingKey: "customSleepMinutes"
                label: root.tr("Своё значение автоотключения (минут)")
                description: root.tr("Укажите количество минут (от 1 до 255) и нажмите Enter")
                placeholder: root.tr("например, 25")
                defaultValue: "25"
                visible: root.hasSleepTimer && sleepSetting.value === "custom"
                property bool _hwReady: false
                onValueChanged: {
                    if (!_hwReady) return;
                    if (sleepSetting.value === "custom" && value !== "") {
                        var m = parseInt(value);
                        if (!isNaN(m) && m > 0 && m <= 255) {
                            Quickshell.execDetached([root.ctlBin, "sleep", String(m)]);
                        }
                    }
                }
            }

            Rectangle { visible: root.hasSleepTimer && root.hasDongleLed; width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.45 }

            SelectionSetting {
                id: dongleLedSetting
                visible: root.hasDongleLed
                settingKey: "dongleLed"
                label: root.tr("Индикатор LED на донгле")
                description: root.tr("Управление индикацией на беспроводном USB-адаптере 2.4 GHz")
                options: [
                    { label: root.tr("Выключен (Off)"), value: "0" },
                    { label: root.tr("Статус подключения (Белый)"), value: "1" },
                    { label: root.tr("Статус батареи (Зел / Желт / Красн)"), value: "2" },
                    { label: root.tr("Предупреждение о разряде (Мигающий)"), value: "3" }
                ]
                defaultValue: "1"
                property bool _hwReady: false
                onValueChanged: {
                    if (!_hwReady) return;
                    if (value !== "") {
                        Quickshell.execDetached([root.ctlBin, "led", value]);
                    }
                }
            }

            Rectangle { visible: (root.hasSleepTimer || root.hasDongleLed) && root.hasDnd; width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.45 }

            ToggleSetting {
                id: dndSetting
                visible: root.hasDnd
                settingKey: "dndMode"
                label: root.tr("Режим «Не беспокоить» (DND)")
                description: root.tr("Блокировать звонки по Bluetooth во время игры на 2.4G")
                defaultValue: false
                property bool _hwReady: false
                onValueChanged: {
                    if (!_hwReady) return;
                    Quickshell.execDetached([root.ctlBin, "dnd", value ? "on" : "off"]);
                }
            }
        }
    }

    // Section: Panel & Notifications (grouped cards)
    StyledText {
        width: parent.width
        text: root.tr("Панель и уведомления")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    Rectangle {
        width: parent.width
        implicitHeight: panelSettingsCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1

        Column {
            id: panelSettingsCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingM

            ToggleSetting {
                visible: root.hasBattery
                settingKey: "showBatteryPercentInTray"
                label: root.tr("Отображать процент заряда батареи")
                description: root.tr("Показывать числовой процент (например, 79%) в панели задач")
                defaultValue: true
            }

            ToggleSetting {
                visible: root.hasBattery
                settingKey: "showEstimatedTimeInTray"
                label: root.tr("Отображать приблизительное время работы")
                description: root.tr("Показывать расчётное время (~40ч 00м) рядом с процентами в панели задач")
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "showMicStatusInTray"
                label: root.tr("Индикация заглушенного микрофона")
                description: root.tr("Отображать красную иконку mic_off в панели, когда микрофон заглушен")
                defaultValue: true
            }

            Rectangle { visible: root.hasBattery; width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.45 }

            SliderSetting {
                visible: root.hasBattery
                settingKey: "lowThreshold"
                label: root.tr("Порог предупреждения (жёлтый)")
                description: root.tr("Уровень заряда для желтой иконки в панели и отправки предупреждения")
                defaultValue: 20
                minimum: 10
                maximum: 35
                unit: "%"
                startIcon: "battery_1_bar"
            }

            SliderSetting {
                visible: root.hasBattery
                settingKey: "criticalThreshold"
                label: root.tr("Критический порог (красный)")
                description: root.tr("Уровень заряда для красного цвета тревоги и критического уведомления")
                defaultValue: 5
                minimum: 2
                maximum: 15
                unit: "%"
                startIcon: "battery_0_bar"
            }

            Rectangle { visible: root.hasBattery; width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.45 }

            ToggleSetting {
                visible: root.hasBattery
                settingKey: "notifyFullCharge"
                label: root.tr("Уведомление о 100% заряде")
                description: root.tr("Отправлять уведомление, когда гарнитура на проводе полностью зарядилась")
                defaultValue: true
            }

            ToggleSetting {
                visible: root.hasBattery
                settingKey: "playSoundAlert"
                label: root.tr("Звуковой сигнал при низком заряде")
                description: root.tr("Воспроизводить системный сигнал при достижении порога разрядки")
                defaultValue: false
            }
        }
    }

    // Collapsible: Tray Menu Builder
    Rectangle {
        id: trayBuilderCard
        width: parent.width
        implicitHeight: trayBuilderCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1
        clip: true

        readonly property int visibleTrayCount: {
            var arr = root.currentTraySectionsConfig || [];
            var cnt = 0;
            for (var i = 0; i < arr.length; i++) if (arr[i] && arr[i].visible !== false) cnt++;
            return cnt;
        }

        Column {
            id: trayBuilderCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: tabGeneral.trayBuilderExpanded ? Theme.spacingS : 0

            MouseArea {
                width: parent.width
                height: 28
                cursorShape: Qt.PointingHandCursor
                onClicked: tabGeneral.trayBuilderExpanded = !tabGeneral.trayBuilderExpanded

                Item {
                    anchors.fill: parent

                    Row {
                        anchors.left: parent.left
                        anchors.right: trayChevron.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingS

                        DIcon { name: "view_agenda"; size: 18; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                        StyledText {
                            text: root.tr("Меню трея")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        StyledText {
                            text: trayBuilderCard.visibleTrayCount + " / " + (root.currentTraySectionsConfig ? root.currentTraySectionsConfig.length : 0)
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    DIcon {
                        id: trayChevron
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        name: tabGeneral.trayBuilderExpanded ? "expand_less" : "expand_more"
                        size: 20
                        color: Theme.surfaceVariantText
                    }
                }
            }

            Column {
                visible: tabGeneral.trayBuilderExpanded
                width: parent.width
                spacing: Theme.spacingXS

                Repeater {
                    model: root.currentTraySectionsConfig

                    Rectangle {
                        id: traySecCard
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: 44
                        radius: Theme.cornerRadiusS
                        color: traySecCard.modelData.visible ? Theme.surfaceContainerHighest : "transparent"
                        border.color: Theme.outlineVariant
                        border.width: traySecCard.modelData.visible ? 1 : 0.5

                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spacingS
                            anchors.rightMargin: Theme.spacingXS

                            Row {
                                anchors.left: parent.left
                                anchors.right: actionButtonsRow.left
                                anchors.rightMargin: Theme.spacingS
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.spacingS
                                clip: true

                                DIcon {
                                    name: traySecCard.modelData.icon || "widgets"
                                    size: 18
                                    color: traySecCard.modelData.visible ? Theme.primary : Theme.surfaceTextAlpha
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                StyledText {
                                    text: root.tr(traySecCard.modelData.label)
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: traySecCard.modelData.visible ? Font.Medium : Font.Normal
                                    color: traySecCard.modelData.visible ? Theme.surfaceText : Theme.surfaceTextAlpha
                                    elide: Text.ElideRight
                                    width: Math.max(40, parent.width - 28)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Row {
                                id: actionButtonsRow
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                DActionButton {
                                    iconName: traySecCard.modelData.visible ? "visibility" : "visibility_off"
                                    iconSize: 18
                                    buttonSize: Theme.buttonHeightXS
                                    iconColor: traySecCard.modelData.visible ? Theme.primary : Theme.surfaceTextAlpha
                                    tooltipText: traySecCard.modelData.visible ? root.tr("В трее") : root.tr("Скрыт")
                                    onClicked: root.toggleTraySectionVisibility(traySecCard.index)
                                }

                                DActionButton {
                                    iconName: "keyboard_arrow_up"
                                    iconSize: 18
                                    buttonSize: Theme.buttonHeightXS
                                    iconColor: Theme.surfaceVariantText
                                    enabled: traySecCard.index > 0
                                    tooltipText: root.tr("Выше")
                                    onClicked: root.moveTraySectionUp(traySecCard.index)
                                }

                                DActionButton {
                                    iconName: "keyboard_arrow_down"
                                    iconSize: 18
                                    buttonSize: Theme.buttonHeightXS
                                    iconColor: Theme.surfaceVariantText
                                    enabled: traySecCard.index < root.currentTraySectionsConfig.length - 1
                                    tooltipText: root.tr("Ниже")
                                    onClicked: root.moveTraySectionDown(traySecCard.index)
                                }
                            }
                        }
                    }
                }

                DButton {
                    text: root.tr("Сбросить порядок меню")
                    iconName: "restore"
                    variant: "text"
                    buttonHeight: Theme.buttonHeightXS
                    onClicked: root.resetTraySections()
                }
            }
        }
    }

    // Collapsible: Battery Runtime Calibration
    Rectangle {
        visible: root.hasBattery
        width: parent.width
        implicitHeight: calibCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1
        clip: true

        Column {
            id: calibCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: tabGeneral.calibrationExpanded ? Theme.spacingM : 0

            MouseArea {
                width: parent.width
                height: 28
                cursorShape: Qt.PointingHandCursor
                onClicked: tabGeneral.calibrationExpanded = !tabGeneral.calibrationExpanded

                Item {
                    anchors.fill: parent

                    Row {
                        anchors.left: parent.left
                        anchors.right: calibChevron.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingS

                        DIcon { name: "battery_saver"; size: 18; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                        StyledText {
                            text: root.tr("Калибровка автономности")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    DIcon {
                        id: calibChevron
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        name: tabGeneral.calibrationExpanded ? "expand_less" : "expand_more"
                        size: 20
                        color: Theme.surfaceVariantText
                    }
                }
            }

            Column {
                visible: tabGeneral.calibrationExpanded
                width: parent.width
                spacing: Theme.spacingM

                SliderSetting {
                    settingKey: "heavyBaselineHours"
                    label: root.tr("Игровой режим (2.4 GHz Ultra + микрофон)")
                    description: root.tr("Расчетное время работы от 100% до 0% при максимальной нагрузке")
                    defaultValue: 50
                    minimum: 30
                    maximum: 70
                    unit: root.tr(" ч")
                    startIcon: "sports_esports"
                }

                SliderSetting {
                    settingKey: "lightBaselineHours"
                    label: root.tr("Легкий режим (музыка / Bluetooth)")
                    description: root.tr("Расчетное время при стандартном прослушивании звука")
                    defaultValue: 70
                    minimum: 50
                    maximum: 90
                    unit: root.tr(" ч")
                    startIcon: "music_note"
                }
            }
        }
    }
}
