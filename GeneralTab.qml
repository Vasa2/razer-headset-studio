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
    width: parent ? parent.width : 0
    visible: root.selectedTab === 0
    spacing: Theme.spacingL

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

    // Brand Header: Full expansion & project link inside Settings
    Rectangle {
        id: brandHeaderCard
        width: parent.width
        implicitHeight: brandRow.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.surfaceContainerHighest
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

            Column {
                width: parent.width - Theme.iconSize - repoOpenBtn.implicitWidth - Theme.spacingS * 2
                spacing: 2
                anchors.verticalCenter: parent.verticalCenter

                StyledText {
                    text: "RHS — Razer Headset Studio"
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Bold
                    color: Theme.surfaceText
                    width: parent.width
                    elide: Text.ElideRight
                }

                StyledText {
                    text: root.tr("Студия звука, 7.1 Spatial, DSP микрофона и питание для Razer BlackShark и Kraken")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    width: parent.width
                    wrapMode: Text.WordWrap
                }
            }

            DButton {
                id: repoOpenBtn
                text: "GitHub"
                iconName: "open_in_new"
                variant: "tonal"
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

            Column {
                width: parent.width
                visible: root.sysMissingKeys.length > 0 && root.sysInstallCommand !== ""
                spacing: Theme.spacingXS

                StyledText {
                    width: parent.width
                    text: root.tr("Не найдены компоненты: {items}", { items: systemCheckCard.missingSummaryText })
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    wrapMode: Text.WordWrap
                }

                StyledText {
                    width: parent.width
                    text: root.sysDistroFamily === "nixos"
                          ? root.tr("Добавьте в NixOS configuration.nix:")
                          : root.tr("Установите для вашей ОС:")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    wrapMode: Text.WordWrap
                }

                Rectangle {
                    width: parent.width
                    implicitHeight: pkgCmdRow.implicitHeight + Theme.spacingS * 2
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHighest

                    Row {
                        id: pkgCmdRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.spacingS
                        spacing: Theme.spacingS

                        StyledText {
                            width: parent.width - copyPkgCmdBtn.implicitWidth - Theme.spacingS
                            text: root.sysInstallCommand
                            font.pixelSize: Theme.fontSizeSmall
                            font.family: "monospace"
                            color: Theme.surfaceText
                            wrapMode: Text.WrapAnywhere
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        DButton {
                            id: copyPkgCmdBtn
                            text: root.tr("Копировать")
                            iconName: "content_copy"
                            variant: "filled"
                            buttonHeight: Theme.buttonHeightXS
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: root.copyCommand(root.sysInstallCommand)
                        }
                    }
                }
            }

            Column {
                width: parent.width
                visible: !root.sysUdevOk && root.sysUdevCommand !== ""
                spacing: Theme.spacingXS

                StyledText {
                    width: parent.width
                    text: root.tr("Нет прав записи USB HID (/dev/hidraw*) для аппаратного DSP. Выполните:")
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    wrapMode: Text.WordWrap
                }

                Rectangle {
                    width: parent.width
                    implicitHeight: udevCmdRow.implicitHeight + Theme.spacingS * 2
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHighest

                    Row {
                        id: udevCmdRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.spacingS
                        spacing: Theme.spacingS

                        StyledText {
                            width: parent.width - copyUdevCmdBtn.implicitWidth - Theme.spacingS
                            text: root.sysUdevCommand
                            font.pixelSize: Theme.fontSizeSmall
                            font.family: "monospace"
                            color: Theme.surfaceText
                            wrapMode: Text.WrapAnywhere
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        DButton {
                            id: copyUdevCmdBtn
                            text: root.tr("Копировать")
                            iconName: "content_copy"
                            variant: "filled"
                            buttonHeight: Theme.buttonHeightXS
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: root.copyCommand(root.sysUdevCommand)
                        }
                    }
                }
            }
        }
    }

    // Section: Язык интерфейса
    StyledText {
        width: parent.width
        text: root.tr("Язык интерфейса")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    Rectangle {
        id: languagePickerCard
        width: parent.width
        implicitHeight: langPickerCol.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.surfaceContainerHighest
        border.width: 1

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
            spacing: Theme.spacingS

            Row {
                width: parent.width
                spacing: Theme.spacingS

                DIcon {
                    name: "translate"
                    size: Theme.iconSize
                    color: Theme.primary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                    width: parent.width - Theme.iconSize - Theme.spacingS
                    spacing: 2

                    StyledText {
                        text: root.tr("Язык плагина") + ": " + (root.languageMode === "auto" ? root.tr("Авто (язык системы)") : root.getLanguageDisplayName(root.activeLang))
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }

                    StyledText {
                        width: parent.width
                        text: root.tr("Определён язык системы: ") + root.getLanguageDisplayName(root.resolveLang("auto")) + " (" + root.sysLocale + ")"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        wrapMode: Text.WordWrap
                    }
                }
            }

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
                        buttonHeight: Theme.buttonHeightS
                        onClicked: {
                            var langId = modelData.id;
                            root._savedLangFromFile = langId;
                            root.saveSetting("language", langId);
                            Quickshell.execDetached([root.ctlBin, "language", langId]);
                        }
                    }
                }
            }
        }
    }

    // Section: Подключённая модель и вывод звука
    StyledText {
        width: parent.width
        text: root.tr("Устройство и вывод звука")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    Rectangle {
        width: parent.width
        implicitHeight: deviceInfoCol.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: root.devicePresent ? Theme.primary : Theme.surfaceContainerHighest
        border.width: 1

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
                    width: parent.width - Theme.iconSize - refreshDevBtn.implicitWidth - Theme.spacingS * 2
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

                DButton {
                    id: refreshDevBtn
                    text: root.tr("Обновить")
                    iconName: "refresh"
                    variant: "tonal"
                    buttonHeight: Theme.buttonHeightS
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.refreshDeviceAndAudioLists()
                }
            }

            StyledText {
                width: parent.width
                text: root.tr("Целевое аудиоустройство (для 3.5 мм аналога или ручного выбора):")
                font.pixelSize: Theme.fontSizeSmall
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
                font.pixelSize: Theme.fontSizeSmall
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

    // Section: Аппаратные параметры гарнитуры
    StyledText {
        width: parent.width
        visible: root.hasSleepTimer || root.hasDongleLed || root.hasDnd
        text: root.tr("Аппаратные параметры гарнитуры (Onboard DSP)")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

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

    // Section: Конструктор меню трея (Порядок и видимость блоков)
    StyledText {
        width: parent.width
        text: root.tr("Конструктор меню трея (Порядок и видимость блоков)")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: root.tr("Настройте состав и расположение блоков в выпадающем окне меню трея. Используйте кнопки со стрелками для изменения порядка блоков сверху вниз, а кнопку «В трее / Скрыт» для включения или скрытия нужных блоков.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Row {
        width: parent.width
        spacing: Theme.spacingS

        DButton {
            text: root.tr("Сбросить порядок меню")
            iconName: "restore"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightS
            onClicked: root.resetTraySections()
        }
    }

    Column {
        width: parent.width
        spacing: Theme.spacingXS

        Repeater {
            model: root.currentTraySectionsConfig

            Rectangle {
                width: parent.width
                height: 52
                radius: Theme.cornerRadius
                color: Theme.surfaceContainer
                border.color: modelData.visible ? Theme.primary : Theme.surfaceContainerHighest
                border.width: 1

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingM
                    anchors.rightMargin: Theme.spacingM

                    Row {
                        anchors.left: parent.left
                        anchors.right: actionButtonsRow.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingM

                        Rectangle {
                            width: 28
                            height: 22
                            radius: 4
                            color: modelData.visible ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            anchors.verticalCenter: parent.verticalCenter

                            StyledText {
                                anchors.centerIn: parent
                                text: "#" + (index + 1)
                                font.pixelSize: Theme.fontSizeSmall - 1
                                font.weight: Font.Bold
                                color: modelData.visible ? Theme.primaryText : Theme.surfaceVariantText
                            }
                        }

                        DIcon {
                            name: modelData.icon || "widgets"
                            size: Theme.fontSizeMedium
                            color: modelData.visible ? Theme.primary : Theme.surfaceTextAlpha
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            width: parent.width - 70
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            StyledText {
                                text: root.tr(modelData.label)
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: modelData.visible ? Theme.surfaceText : Theme.surfaceTextAlpha
                                elide: Text.ElideRight
                                width: parent.width
                            }

                            StyledText {
                                text: modelData.desc ? root.tr(modelData.desc) : ""
                                font.pixelSize: Theme.fontSizeXSmall
                                color: Theme.surfaceVariantText
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }

                    Row {
                        id: actionButtonsRow
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS

                        DButton {
                            text: modelData.visible ? root.tr("В трее") : root.tr("Скрыт")
                            iconName: modelData.visible ? "visibility" : "visibility_off"
                            variant: modelData.visible ? "filled" : "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            onClicked: root.toggleTraySectionVisibility(index)
                        }

                        DButton {
                            iconName: "keyboard_arrow_up"
                            variant: "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            enabled: index > 0
                            onClicked: root.moveTraySectionUp(index)
                        }

                        DButton {
                            iconName: "keyboard_arrow_down"
                            variant: "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            enabled: index < root.currentTraySectionsConfig.length - 1
                            onClicked: root.moveTraySectionDown(index)
                        }
                    }
                }
            }
        }
    }

    // Section: Строка состояния в панели задач (DankBar Pill)
    StyledText {
        width: parent.width
        text: root.tr("Строка состояния в панели задач (DankBar Pill)")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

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

    // Section: Пороги уведомлений заряда
    StyledText {
        visible: root.hasBattery
        width: parent.width
        text: root.tr("Пороги уведомлений заряда")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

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

    // Section: Калибровка времени
    StyledText {
        visible: root.hasBattery
        width: parent.width
        text: root.tr("Калибровка автономности")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    SliderSetting {
        visible: root.hasBattery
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
        visible: root.hasBattery
        settingKey: "lightBaselineHours"
        label: root.tr("Легкий режим (музыка / Bluetooth)")
        description: root.tr("Расчетное время при стандартном прослушивании звука")
        defaultValue: 70
        minimum: 50
        maximum: 90
        unit: root.tr(" ч")
        startIcon: "music_note"
    }

    // Section: Оповещения
    StyledText {
        visible: root.hasBattery
        width: parent.width
        text: root.tr("Оповещения")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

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
