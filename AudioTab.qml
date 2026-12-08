import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

Column {
    id: tabAudio
    required property var root

    component DspFeatureCard : Rectangle {
        id: card
        required property var root
        required property string settingKey
        required property bool defaultEnabled
        required property string title
        required property string description
        required property string toggleCmd

        property bool hasSlider: false
        property string sliderSettingKey: ""
        property real defaultLevel: 4
        property real sliderMin: 1
        property real sliderMax: 15
        property string sliderUnit: ""
        property string sliderIcon: "tune"
        property string sliderCmd: ""
        property string sliderCmdSub: "set"
        property var levelNormalizer: null

        property alias toggleItem: featureToggle
        property alias sliderItem: featureSlider

        width: parent.width
        implicitHeight: cardCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outlineVariant

        function _normLevel(v) { return card.levelNormalizer ? card.levelNormalizer(v) : v; }
        function loadValue() {
            featureToggle.value = card.root.loadValue(card.settingKey, card.defaultEnabled);
            if (card.hasSlider) featureSlider.value = card._normLevel(card.root.loadValue(card.sliderSettingKey, card.defaultLevel));
        }

        Column {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            Row {
                width: parent.width
                spacing: Theme.spacingM

                Column {
                    width: parent.width - featureToggle.width - Theme.spacingM
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        text: card.title
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        width: parent.width
                    }

                    StyledText {
                        text: card.description
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        width: parent.width
                        wrapMode: Text.WordWrap
                    }
                }

                DToggle {
                    id: featureToggle
                    anchors.verticalCenter: parent.verticalCenter
                    property bool value: card.root.loadValue(card.settingKey, card.defaultEnabled)
                    checked: value
                    onValueChanged: checked = value
                    function loadValue() { value = card.root.loadValue(card.settingKey, card.defaultEnabled); }
                    onToggled: isChecked => {
                        value = isChecked;
                        checked = isChecked;
                        if (card.root.isSyncingFromDisk) return;
                        Quickshell.execDetached([card.root.ctlBin, card.toggleCmd, isChecked ? "on" : "off"]);
                        card.root.saveSetting(card.settingKey, isChecked);
                    }
                }
            }

            Item {
                visible: card.hasSlider
                width: parent.width
                implicitHeight: card.hasSlider ? Math.max(featureSlider.implicitHeight, featureSlider.height) : 0
                height: implicitHeight
                opacity: featureToggle.checked ? 1.0 : 0.35
                enabled: featureToggle.checked
                Behavior on opacity { NumberAnimation { duration: 150 } }

                DSlider {
                    id: featureSlider
                    width: parent.width
                    minimum: card.sliderMin
                    maximum: card.sliderMax
                    unit: card.sliderUnit
                    startIcon: card.sliderIcon
                    wheelEnabled: false
                    upDownKeysStep: false
                    value: card.hasSlider ? card._normLevel(card.root.loadValue(card.sliderSettingKey, card.defaultLevel)) : 0
                    function loadValue() {
                        if (card.hasSlider) value = card._normLevel(card.root.loadValue(card.sliderSettingKey, card.defaultLevel));
                    }
                    onSliderValueChanged: newValue => {
                        if (!card.hasSlider) return;
                        value = newValue;
                        if (card.root.isSyncingFromDisk) return;
                        var rounded = Math.round(newValue);
                        var cmd = [card.root.ctlBin, card.sliderCmd];
                        if (card.sliderCmdSub !== "") cmd.push(card.sliderCmdSub);
                        cmd.push(String(rounded));
                        Quickshell.execDetached(cmd);
                        card.root.saveSetting(card.sliderSettingKey, rounded);
                    }
                }
            }
        }
    }

    component EqCurveLoader : Loader {
        id: eqLoader
        required property var bands
        required property var freqLabels
        required property real minDb
        required property real maxDb
        property bool showBackground: true
        property real topY: 16
        property real trackHeight: 74
        property bool integerMode: true
        property bool repaintEnabled: true
        signal bandEdited(int bandIndex, real dbVal)

        width: parent.width
        height: showBackground ? 140 : 120
        source: Qt.resolvedUrl("EqCurveEditor.qml")
        function requestCurvePaint() { if (item) item.requestCurvePaint(); }

        Binding { target: eqLoader.item; property: "showBackground"; value: eqLoader.showBackground; when: eqLoader.status === Loader.Ready }
        Binding { target: eqLoader.item; property: "topY"; value: eqLoader.topY; when: eqLoader.status === Loader.Ready }
        Binding { target: eqLoader.item; property: "trackHeight"; value: eqLoader.trackHeight; when: eqLoader.status === Loader.Ready }
        Binding { target: eqLoader.item; property: "minDb"; value: eqLoader.minDb; when: eqLoader.status === Loader.Ready }
        Binding { target: eqLoader.item; property: "maxDb"; value: eqLoader.maxDb; when: eqLoader.status === Loader.Ready }
        Binding { target: eqLoader.item; property: "integerMode"; value: eqLoader.integerMode; when: eqLoader.status === Loader.Ready }
        Binding { target: eqLoader.item; property: "repaintEnabled"; value: eqLoader.repaintEnabled; when: eqLoader.status === Loader.Ready }
        Binding { target: eqLoader.item; property: "bands"; value: eqLoader.bands; when: eqLoader.status === Loader.Ready }
        Binding { target: eqLoader.item; property: "freqLabels"; value: eqLoader.freqLabels; when: eqLoader.status === Loader.Ready }
        Connections {
            target: eqLoader.item
            ignoreUnknownSignals: true
            function onBandEdited(bandIndex, dbVal) { eqLoader.bandEdited(bandIndex, dbVal); }
        }
    }

    component PresetCreateForm : Rectangle {
        id: formCard
        required property string title
        required property string placeholder
        required property string createLabel
        required property string cancelLabel
        signal submitted(string name)
        signal cancelled()

        width: parent.width
        implicitHeight: formCol.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.primary
        border.width: 1

        function _submit() {
            formCard.submitted(nameInput.text);
            nameInput.text = "";
        }

        Column {
            id: formCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            StyledText { text: formCard.title; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.surfaceText }
            DTextField { id: nameInput; width: parent.width; placeholderText: formCard.placeholder; onAccepted: formCard._submit() }
            Row {
                spacing: Theme.spacingS
                DButton { text: formCard.createLabel; iconName: "check"; variant: "filled"; buttonHeight: Theme.buttonHeightS; onClicked: formCard._submit() }
                DButton {
                    text: formCard.cancelLabel
                    iconName: "close"
                    variant: "tonal"
                    buttonHeight: Theme.buttonHeightS
                    onClicked: { nameInput.text = ""; formCard.cancelled(); }
                }
            }
        }
    }

    component PresetCardHeader : Item {
        id: hdr
        required property var presetData
        required property int rowIndex
        required property int totalCount
        required property string iconName
        required property bool isActive
        required property string activeBadgeText
        required property bool isEditing
        signal selected()
        signal editToggled()
        signal visibilityToggled()
        signal moveUp()
        signal moveDown()
        signal deleted()

        width: parent.width
        height: 32

        Row {
            anchors.left: parent.left
            anchors.right: presetActionsRow.left
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingS
            clip: true

            DIcon {
                name: hdr.presetData.visible ? hdr.iconName : "visibility_off"
                size: Theme.fontSizeSmall
                color: hdr.presetData.visible ? Theme.primary : Theme.surfaceTextAlpha
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                text: root.tr(((hdr.presetData.label ? hdr.presetData.label : hdr.presetData.id) || "").replace(/[🎯🎮🎬🎵🎧]/g, "").trim())
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: hdr.presetData.visible ? Theme.surfaceText : Theme.surfaceTextAlpha
                elide: Text.ElideRight
                width: Math.min(implicitWidth, Math.max(80, parent.width - hwSwTypeRect.width - (hdr.isActive ? hwSwActRect.width + 8 : 0) - 42))
                anchors.verticalCenter: parent.verticalCenter
            }
            Rectangle {
                id: hwSwTypeRect
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                width: typeLbl.implicitWidth + 8
                radius: 4
                color: hdr.presetData.builtin ? Theme.surfaceContainerHighest : Theme.primaryContainer
                StyledText {
                    id: typeLbl
                    anchors.centerIn: parent
                    text: hdr.presetData.builtin ? root.tr("Заводской") : root.tr("Пользовательский")
                    font.pixelSize: Theme.fontSizeXSmall - 1
                    font.weight: Font.Medium
                    color: hdr.presetData.builtin ? Theme.surfaceVariantText : Theme.primaryText
                }
            }
            Rectangle {
                id: hwSwActRect
                visible: hdr.isActive
                anchors.verticalCenter: parent.verticalCenter
                height: 18
                width: actLbl.implicitWidth + 8
                radius: 4
                color: Theme.primaryContainer
                StyledText {
                    id: actLbl
                    anchors.centerIn: parent
                    text: hdr.activeBadgeText
                    font.pixelSize: Theme.fontSizeXSmall - 1
                    font.weight: Font.Bold
                    color: Theme.onPrimaryContainer
                }
            }
        }

        Row {
            id: presetActionsRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS

            DButton {
                text: hdr.isActive ? root.tr("Активен") : root.tr("Выбрать")
                iconName: hdr.isActive ? "check_circle" : "play_arrow"
                variant: hdr.isActive ? "filled" : "tonal"
                buttonHeight: Theme.buttonHeightXS
                onClicked: hdr.selected()
            }
            DButton {
                text: hdr.isEditing ? root.tr("Свернуть") : root.tr("Настроить")
                iconName: hdr.isEditing ? "expand_less" : "tune"
                variant: hdr.isEditing ? "filled" : "tonal"
                buttonHeight: Theme.buttonHeightXS
                onClicked: hdr.editToggled()
            }
            DButton {
                text: hdr.presetData.visible ? root.tr("В трее") : root.tr("Скрыт")
                iconName: hdr.presetData.visible ? "visibility" : "visibility_off"
                variant: hdr.presetData.visible ? "filled" : "tonal"
                buttonHeight: Theme.buttonHeightXS
                onClicked: hdr.visibilityToggled()
            }
            DButton { iconName: "keyboard_arrow_up"; variant: "tonal"; buttonHeight: Theme.buttonHeightXS; enabled: hdr.rowIndex > 0; onClicked: hdr.moveUp() }
            DButton { iconName: "keyboard_arrow_down"; variant: "tonal"; buttonHeight: Theme.buttonHeightXS; enabled: hdr.rowIndex < hdr.totalCount - 1; onClicked: hdr.moveDown() }
            DButton { visible: !hdr.presetData.builtin; iconName: "delete"; variant: "tonal"; buttonHeight: Theme.buttonHeightXS; onClicked: hdr.deleted() }
        }
    }

    property alias bassBoostToggle: bassBoostCard.toggleItem
    property alias bassBoostSlider: bassBoostCard.sliderItem
    property alias voiceClarityToggle: voiceClarityCard.toggleItem
    property alias voiceClaritySlider: voiceClarityCard.sliderItem
    property alias soundNormToggle: soundNormCard.toggleItem
    property alias soundNormSlider: soundNormCard.sliderItem
    property alias spatialAudioToggle: spatialAudioToggle
    width: parent ? parent.width : 0
    visible: root.selectedTab === 1
    spacing: Theme.spacingL

    function loadValue() {
        root.reloadTab(tabAudio);
    }

    // Section: Улучшения звука гарнитуры (Razer Synapse Enhancements)
    StyledText {
        width: parent.width
        text: root.tr("Улучшения звука гарнитуры (Стиль Razer Synapse)")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    DspFeatureCard {
        id: bassBoostCard
        root: tabAudio.root
        settingKey: "bassBoostEnabled"
        defaultEnabled: false
        title: root.tr("Bass Boost (Насыщение басов)")
        description: root.tr("Студийное насыщение суб-баса гармониками до 100 Гц без искажения средних и высоких частот")
        toggleCmd: "bass-boost"
        hasSlider: true
        sliderSettingKey: "bassBoostLevel"
        defaultLevel: 5
        sliderMin: 1
        sliderMax: 15
        sliderUnit: root.tr(" дБ")
        sliderIcon: "graphic_eq"
        sliderCmd: "bass-boost"
    }

    DspFeatureCard {
        id: voiceClarityCard
        root: tabAudio.root
        settingKey: "voiceClarityEnabled"
        defaultEnabled: false
        title: root.tr("Voice Clarity (Четкость речи тиммейтов)")
        description: root.tr("Студийное выделение диапазона человеческой речи (1–4 кГц) в играх и Discord")
        toggleCmd: "voice-clarity"
        hasSlider: true
        sliderSettingKey: "voiceClarityLevel"
        defaultLevel: 4
        sliderMin: 1
        sliderMax: 15
        sliderUnit: root.tr(" дБ")
        sliderIcon: "record_voice_over"
        sliderCmd: "voice-clarity"
    }

    DspFeatureCard {
        id: soundNormCard
        root: tabAudio.root
        settingKey: "soundNormalizationEnabled"
        defaultEnabled: false
        title: root.tr("Sound Normalization (Нормализация звука)")
        description: root.tr("Сглаживает динамический диапазон: тихие шаги отчетливее, громкие взрывы мягче")
        toggleCmd: "sound-normalization"
        hasSlider: true
        sliderSettingKey: "soundNormalizationLevel"
        defaultLevel: 8
        sliderMin: 1
        sliderMax: 15
        sliderUnit: root.tr(" дБ")
        sliderIcon: "compress"
        sliderCmd: "sound-normalization"
        levelNormalizer: root.normalizeSoundNormLevel
    }

    // --- 4. 7.1 Virtual Surround / Spatial Audio ---
    Rectangle {
        id: spatialAudioCard
        width: parent.width
        implicitHeight: spatialCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outlineVariant

        function loadValue() {
            spatialAudioToggle.value = root.loadValue("spatialAudioEnabled", false);
        }

        Column {
            id: spatialCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingM

            Row {
                width: parent.width
                spacing: Theme.spacingM

                Column {
                    width: parent.width - spatialAudioToggle.width - Theme.spacingM
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        text: root.tr("7.1 Spatial Audio (Виртуальный объёмный звук)")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        width: parent.width
                    }

                    StyledText {
                        text: root.tr("Аппаратная 8-канальная бинауральная виртуализация (HeSuVi Convolver) для позиционирования шагов в играх")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        width: parent.width
                        wrapMode: Text.WordWrap
                    }
                }

                DToggle {
                    id: spatialAudioToggle
                    anchors.verticalCenter: parent.verticalCenter
                    property bool value: root.loadValue("spatialAudioEnabled", false)
                    checked: value
                    onValueChanged: checked = value
                    function loadValue() {
                        value = root.loadValue("spatialAudioEnabled", false);
                    }
                    onToggled: isChecked => {
                        value = isChecked;
                        checked = isChecked;
                        if (root.isSyncingFromDisk) return;
                        Quickshell.execDetached([root.ctlBin, "spatial", isChecked ? "on" : "off"]);
                        root.saveSetting("spatialAudioEnabled", isChecked);
                    }
                }
            }

            Item {
                width: parent.width
                implicitHeight: spatialBodyCol.implicitHeight
                opacity: spatialAudioToggle.checked ? 1.0 : 0.35
                enabled: spatialAudioToggle.checked
                Behavior on opacity { NumberAnimation { duration: 150 } }

                Column {
                    id: spatialBodyCol
                    width: parent.width
                    spacing: Theme.spacingS

                    Row {
                        width: parent.width
                        spacing: Theme.spacingS

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.tr("Профиль пространственного звука (HRIR):")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                        }

                        Item {
                            width: Math.max(1, parent.width - 430)
                            height: 1
                        }

                        DButton {
                            text: root.tr("Тест каналов 7.1")
                            iconName: "surround_sound"
                            variant: "tonal"
                            buttonHeight: Theme.buttonHeightS
                            onClicked: {
                                Quickshell.execDetached([root.ctlBin, "spatial-test"]);
                            }
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: Theme.spacingXS

                        Repeater {
                            model: [
                                { id: "razer_thx", label: root.tr("Razer THX Spatial (Игровой)") },
                                { id: "gsx",       label: root.tr("Sennheiser GSX (CS2/Киберспорт)") },
                                { id: "atmos",     label: root.tr("Dolby Atmos (Кино/Музыка)") },
                                { id: "dtshx",     label: "DTS Headphone:X" },
                                { id: "sbx100",    label: root.tr("Sound BlasterX (Сцена)") },
                                { id: "cmss",      label: "Creative CMSS-3D" },
                                { id: "waves",     label: root.tr("Waves Nx (Студийное 3D)") },
                                { id: "sonic",     label: "Windows Sonic" }
                            ]

                            DButton {
                                required property var modelData
                                text: modelData.label
                                variant: root.activeSpatialProfile === modelData.id ? "filled" : "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: {
                                    root.selectSpatialProfile(modelData.id);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Section: Управление эквалайзером (DSP & Studio EQ)
    StyledText {
        width: parent.width
        text: root.tr("Управление эквалайзером (DSP & Studio EQ)")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: root.tr("Выберите режим эквалайзера: аппаратный DSP чипа гарнитуры (0 мс задержки, 10 полос) или программный студийный 64-bit EQ в EasyEffects (Hi-Res IIR фильтры, шаг 0.5 dB). Режимы взаимно исключают друг друга во избежание фазовых искажений и клиппинга.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    // Карточки выбора глобального режима EQ
    Row {
        width: parent.width
        spacing: Theme.spacingM

        Repeater {
            model: [
                { mode: "hardware", show: root.hasHwEq, icon: "memory", title: root.tr("Аппаратный DSP (Чип)"), desc: root.tr("Обработка напрямую в чипе гарнитуры. Нулевая задержка (0 мс), диапазон -9..+6 dB с шагом 1 dB. Идеально для соревновательных игр (CS2, Apex) и экономии ресурсов.") },
                { mode: "software", show: true, icon: "equalizer", title: root.tr("Студийный 64-bit EQ"), desc: root.tr("64-bit IIR фильтрация в PipeWire через EasyEffects. Точная коррекция AutoEQ, диапазон -15..+15 dB с шагом 0.5 dB. Максимальное Hi-Fi качество музыки и фильмов.") }
            ]

            Rectangle {
                required property var modelData
                readonly property bool isModeActive: root.currentEqMode === modelData.mode
                visible: modelData.show
                width: root.hasHwEq ? (parent.width - Theme.spacingM) / 2 : parent.width
                implicitHeight: modeCardCol.implicitHeight + Theme.spacingM * 2
                radius: Theme.cornerRadius
                color: isModeActive ? Theme.primaryContainer : Theme.surfaceContainer
                border.color: isModeActive ? Theme.primary : Theme.surfaceContainerHighest
                border.width: isModeActive ? 2 : 1

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setEqMode(modelData.mode)
                }

                Column {
                    id: modeCardCol
                    anchors.fill: parent
                    anchors.margins: Theme.spacingM
                    spacing: Theme.spacingS

                    Item {
                        width: parent.width
                        height: 24

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingS

                            DIcon {
                                name: modelData.icon
                                size: 18
                                color: isModeActive ? Theme.primary : Theme.surfaceVariantText
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                text: modelData.title
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 20
                            width: modeActiveBadge.implicitWidth + 10
                            radius: 10
                            color: isModeActive ? Theme.primaryContainer : Theme.surfaceContainerHighest

                            StyledText {
                                id: modeActiveBadge
                                anchors.centerIn: parent
                                text: isModeActive ? root.tr("АКТИВЕН") : root.tr("ВЫКЛ")
                                font.pixelSize: Theme.fontSizeXSmall - 1
                                font.weight: Font.Bold
                                color: isModeActive ? Theme.onPrimaryContainer : Theme.surfaceTextAlpha
                            }
                        }
                    }

                    StyledText {
                        width: parent.width
                        text: modelData.desc
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }

    // Информационный баннер взаимного исключения
    Rectangle {
        width: parent.width
        implicitHeight: bannerCol.implicitHeight + Theme.spacingS * 2
        radius: Theme.cornerRadius
        color: root.currentEqMode === "software" ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.12) : Theme.surfaceContainer
        border.color: root.currentEqMode === "software" ? Theme.primary : Theme.surfaceContainerHighest
        border.width: 1

        Row {
            id: bannerCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            DIcon {
                name: root.currentEqMode === "software" ? "tune" : "speed"
                size: Theme.fontSizeMedium
                color: Theme.primary
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                width: parent.width - 32
                text: root.currentEqMode === "software"
                    ? root.tr("Студийный режим активен: чип гарнитуры зафиксирован в Flat (0 dB) для чистейшего исходного сигнала. Вся эквализация выполняется в 64-bit float EasyEffects.")
                    : root.tr("Аппаратный режим активен: эквалайзер в EasyEffects полностью отключён. Звук обрабатывается встроенным DSP гарнитуры с нулевой задержкой.")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
                wrapMode: Text.WordWrap
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // Вкладки переключения пресетов (Аппаратный чип / Студийный EQ)
    Flow {
        width: parent.width
        spacing: Theme.spacingS
        visible: root.hasHwEq

        DButton {
            text: root.tr("Пресеты аппаратного DSP ({count})", { count: root.currentPresetConfig.length })
            iconName: "memory"
            variant: root.selectedEqTab === 0 ? "filled" : "tonal"
            buttonHeight: Theme.buttonHeightS
            onClicked: root.selectedEqTab = 0
        }

        DButton {
            text: root.tr("Пресеты студийного EQ ({count})", { count: root.currentSoftwarePresetConfig.length })
            iconName: "equalizer"
            variant: root.selectedEqTab === 1 ? "filled" : "tonal"
            buttonHeight: Theme.buttonHeightS
            onClicked: root.selectedEqTab = 1
        }
    }

    // =====================================================================
    // ВКЛАДКА АППАРАТНЫХ ПРЕСЕТОВ (selectedEqTab === 0)
    // =====================================================================
    Column {
        width: parent.width
        spacing: Theme.spacingS
        visible: root.hasHwEq && root.selectedEqTab === 0

        Flow {
            width: parent.width
            spacing: Theme.spacingS

            DButton {
                text: root.tr("Создать аппаратный пресет")
                iconName: "add"
                variant: "filled"
                buttonHeight: Theme.buttonHeightS
                onClicked: {
                    root.isCreatingPreset = !root.isCreatingPreset;
                }
            }

            DButton {
                text: root.tr("Импорт в Аппаратный EQ (Чип)...")
                iconName: "file_open"
                variant: "tonal"
                buttonHeight: Theme.buttonHeightS
                onClicked: {
                    root.importDialogProc.running = true;
                }
            }
        }

        PresetCreateForm {
            visible: root.isCreatingPreset
            title: root.tr("Создание нового профиля аппаратного эквалайзера")
            placeholder: root.tr("Введите название (например: Рок, Вокал, CS2 Bass...)")
            createLabel: root.tr("Создать и настроить")
            cancelLabel: root.tr("Отмена")
            onSubmitted: name => root.createNewPreset(name)
            onCancelled: root.isCreatingPreset = false
        }

        // Список аппаратных пресетов
        Repeater {
            model: root.currentPresetConfig

            Rectangle {
                id: presetCard
                required property var modelData
                required property int index
                width: parent.width
                implicitHeight: (root.editingIndex === presetCard.index) ? (cardCol.implicitHeight + Theme.spacingM * 2) : 48
                radius: Theme.cornerRadius
                color: Theme.surfaceContainer
                border.color: (root.editingIndex === presetCard.index) ? Theme.primary : (presetCard.modelData.visible ? Theme.primary : Theme.surfaceContainerHighest)
                border.width: (root.editingIndex === presetCard.index) ? 2 : 1
                clip: true

                Behavior on implicitHeight {
                    NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
                }

                Column {
                    id: cardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: (root.editingIndex === presetCard.index) ? Theme.spacingM : Theme.spacingS
                    spacing: Theme.spacingM

                    PresetCardHeader {
                        presetData: presetCard.modelData
                        rowIndex: presetCard.index
                        totalCount: root.currentPresetConfig.length
                        iconName: root.getPresetIcon(presetCard.modelData.id, presetCard.modelData.label)
                        isActive: root.isPresetActive(presetCard.modelData.id, presetCard.modelData.label)
                        activeBadgeText: root.tr("Активен в чипе")
                        isEditing: root.editingIndex === presetCard.index
                        onSelected: root.setActivePreset(presetCard.modelData.id)
                        onEditToggled: root.openPresetEditor(presetCard.index)
                        onVisibilityToggled: root.togglePresetVisibility(presetCard.index)
                        onMoveUp: root.movePresetUp(presetCard.index)
                        onMoveDown: root.movePresetDown(presetCard.index)
                        onDeleted: root.deleteCustomPreset(presetCard.index)
                    }

                    // Expandable 10-band hardware EQ editor
                    Column {
                        width: parent.width
                        spacing: Theme.spacingS
                        visible: root.editingIndex === presetCard.index

                        EqCurveLoader {
                            active: root.editingIndex === presetCard.index
                            minDb: root.hwEqMin
                            maxDb: root.hwEqMax
                            integerMode: true
                            repaintEnabled: root.editingIndex === presetCard.index
                            bands: root.editingBands
                            freqLabels: root.bandFreqLabels
                            onBandEdited: (bandIndex, dbVal) => root.setBandValue(bandIndex, dbVal)
                        }

                        Flow {
                            width: parent.width
                            spacing: Theme.spacingS

                            DButton {
                                text: root.tr("Сохранить и применить")
                                iconName: "save"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.saveEditedPreset()
                            }

                            DButton {
                                text: presetCard.modelData.builtin ? root.tr("Сбросить к заводским") : root.tr("Сбросить в 0 dB")
                                iconName: "restore"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.resetEditedPreset()
                            }

                            DButton {
                                text: root.tr("Все в 0 dB")
                                iconName: "restart_alt"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.zeroAllBands()
                            }

                            DButton {
                                text: root.tr("Свернуть")
                                iconName: "expand_less"
                                variant: "text"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.openPresetEditor(presetCard.index)
                            }
                        }
                    }
                }
            }
        }
    }

    // =====================================================================
    // ВКЛАДКА СТУДИЙНЫХ ПРЕСЕТОВ (selectedEqTab === 1)
    // =====================================================================
    Column {
        width: parent.width
        spacing: Theme.spacingS
        visible: !root.hasHwEq || root.selectedEqTab === 1

        Flow {
            width: parent.width
            spacing: Theme.spacingS

            DButton {
                text: root.tr("Создать студийный пресет")
                iconName: "add"
                variant: "filled"
                buttonHeight: Theme.buttonHeightS
                onClicked: {
                    root.isCreatingSoftwarePreset = !root.isCreatingSoftwarePreset;
                }
            }

            DButton {
                text: root.tr("Импорт в Студийный EQ...")
                iconName: "file_open"
                variant: "tonal"
                buttonHeight: Theme.buttonHeightS
                onClicked: {
                    root.softwareImportDialogProc.running = true;
                }
            }

            DButton {
                text: root.tr("Открыть EasyEffects")
                iconName: "tune"
                variant: "tonal"
                buttonHeight: Theme.buttonHeightS
                onClicked: {
                    Quickshell.execDetached([root.ctlBin, "open-easyeffects"]);
                    if (typeof ToastService !== "undefined") {
                        ToastService.showInfo("EasyEffects", root.tr("Открыто окно EasyEffects"), "", "tune");
                    }
                }
            }

            DButton {
                text: root.tr("Считать из EasyEffects")
                iconName: "sync"
                variant: "tonal"
                buttonHeight: Theme.buttonHeightS
                onClicked: {
                    root.syncFromEEProc.command = [root.ctlBin, "software-eq-sync-ee", root.currentActiveSoftwarePreset || ""];
                    root.syncFromEEProc.running = true;
                }
            }
        }

        PresetCreateForm {
            visible: root.isCreatingSoftwarePreset
            title: root.tr("Создание нового профиля студийного эквалайзера (EasyEffects 64-bit)")
            placeholder: root.tr("Введите название (например: AutoEQ Harman, Jazz Master, Hi-Fi Bass...)")
            createLabel: root.tr("Создать и настроить")
            cancelLabel: root.tr("Отмена")
            onSubmitted: name => root.createNewSoftwarePreset(name)
            onCancelled: root.isCreatingSoftwarePreset = false
        }

        // Список студийных пресетов
        Repeater {
            model: root.currentSoftwarePresetConfig

            Rectangle {
                id: swPresetCard
                required property var modelData
                required property int index
                width: parent.width
                implicitHeight: (root.editingSoftwareIndex === swPresetCard.index) ? (swCardColItem.implicitHeight + Theme.spacingM * 2) : 48
                radius: Theme.cornerRadius
                color: Theme.surfaceContainer
                border.color: (root.editingSoftwareIndex === swPresetCard.index) ? Theme.primary : (swPresetCard.modelData.visible ? Theme.primary : Theme.surfaceContainerHighest)
                border.width: (root.editingSoftwareIndex === swPresetCard.index) ? 2 : 1
                clip: true

                Behavior on implicitHeight {
                    NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
                }

                Column {
                    id: swCardColItem
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: (root.editingSoftwareIndex === swPresetCard.index) ? Theme.spacingM : Theme.spacingS
                    spacing: Theme.spacingM

                    PresetCardHeader {
                        presetData: swPresetCard.modelData
                        rowIndex: swPresetCard.index
                        totalCount: root.currentSoftwarePresetConfig.length
                        iconName: root.getSoftwarePresetIcon(swPresetCard.modelData.id, swPresetCard.modelData.label)
                        isActive: root.isSoftwarePresetActive(swPresetCard.modelData.id, swPresetCard.modelData.label)
                        activeBadgeText: root.tr("Активен в EasyEffects")
                        isEditing: root.editingSoftwareIndex === swPresetCard.index
                        onSelected: root.setActiveSoftwarePreset(swPresetCard.modelData.id)
                        onEditToggled: root.openSoftwarePresetEditor(swPresetCard.index)
                        onVisibilityToggled: root.toggleSoftwarePresetVisibility(swPresetCard.index)
                        onMoveUp: root.moveSoftwarePresetUp(swPresetCard.index)
                        onMoveDown: root.moveSoftwarePresetDown(swPresetCard.index)
                        onDeleted: root.deleteCustomSoftwarePreset(swPresetCard.index)
                    }

                    // Expandable 10-band studio EQ editor (-15..+15 dB) + EasyEffects integration
                    Column {
                        width: parent.width
                        spacing: Theme.spacingM
                        visible: root.editingSoftwareIndex === swPresetCard.index

                        // 1. Панель регулировки Pre-Amp (Headroom для компенсации клиппинга)
                        Rectangle {
                            width: parent.width
                            implicitHeight: swPreampRow.implicitHeight + Theme.spacingS * 2
                            radius: Theme.cornerRadius
                            color: Theme.surfaceContainerHighest
                            border.color: (root.editingSoftwarePreamp > 0) ? Theme.error : ((root.editingSoftwarePreamp < 0) ? Theme.primary : Theme.surfaceContainerHigh)
                            border.width: 1

                            Flow {
                                id: swPreampRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Theme.spacingS
                                spacing: Theme.spacingS

                                DIcon {
                                    name: "speed"
                                    size: Theme.fontSizeMedium
                                    height: 24
                                    color: (root.editingSoftwarePreamp > 0) ? Theme.error : ((root.editingSoftwarePreamp < 0) ? Theme.primary : Theme.surfaceText)
                                }

                                StyledText {
                                    text: "Pre-Amp (Headroom):"
                                    height: 24
                                    verticalAlignment: Text.AlignVCenter
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.surfaceText
                                }

                                Rectangle {
                                    height: 24
                                    width: swPreampValText.implicitWidth + 14
                                    radius: 4
                                    color: (root.editingSoftwarePreamp > 0) ? Theme.errorContainer : ((root.editingSoftwarePreamp < 0) ? Theme.primaryContainer : Theme.surfaceContainer)

                                    StyledText {
                                        id: swPreampValText
                                        anchors.centerIn: parent
                                        text: (root.editingSoftwarePreamp > 0 ? "+" : "") + Number(root.editingSoftwarePreamp).toFixed(1) + " dB"
                                        font.pixelSize: Theme.fontSizeSmall - 1
                                        font.weight: Font.Bold
                                        color: (root.editingSoftwarePreamp > 0) ? Theme.errorContainerText : ((root.editingSoftwarePreamp < 0) ? Theme.onPrimaryContainer : Theme.surfaceText)
                                    }
                                }

                                Repeater {
                                    model: [
                                        { label: "-3 dB", fn: function() { root.setEditingSoftwarePreamp(root.editingSoftwarePreamp - 3.0); } },
                                        { label: "-1 dB", fn: function() { root.setEditingSoftwarePreamp(root.editingSoftwarePreamp - 1.0); } },
                                        { label: "+1 dB", fn: function() { root.setEditingSoftwarePreamp(root.editingSoftwarePreamp + 1.0); } },
                                        { label: "0 dB",  fn: function() { root.setEditingSoftwarePreamp(0.0); } }
                                    ]
                                    DButton {
                                        required property var modelData
                                        text: modelData.label
                                        variant: "tonal"
                                        buttonHeight: Theme.buttonHeightXS
                                        onClicked: modelData.fn()
                                    }
                                }

                                DButton {
                                    text: root.tr("Авто-Preamp")
                                    iconName: "bolt"
                                    variant: "filled"
                                    buttonHeight: Theme.buttonHeightXS
                                    onClicked: root.autoComputePreamp()
                                }

                                StyledText {
                                    text: root.tr("Компенсация цифрового клиппинга при усилении частот")
                                    font.pixelSize: Theme.fontSizeXSmall - 1
                                    color: Theme.surfaceTextAlpha
                                    width: Math.min(implicitWidth, swPreampRow.width)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        // 2. Переключатель режима редактора: 10-полосный или Параметрический (IIR)
                        Row {
                            width: parent.width
                            spacing: Theme.spacingXS

                            DButton {
                                text: root.tr("Графический (10 полос)")
                                iconName: "equalizer"
                                variant: root.softwareEditorViewMode === 0 ? "filled" : "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.softwareEditorViewMode = 0
                            }

                            DButton {
                                text: root.tr("Параметрический (IIR)") + " (" + (root.editingSoftwareParametricBands ? root.editingSoftwareParametricBands.length : 0) + ")"
                                iconName: "tune"
                                variant: root.softwareEditorViewMode === 1 ? "filled" : "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: {
                                    root.softwareEditorViewMode = 1;
                                    root.recalc10BandsFromParametric();
                                }
                            }
                        }

                        // 2a. Интерактивный 10-полосный эквалайзер с кривой Canvas (или предпросмотр кривой в режиме IIR)
                        EqCurveLoader {
                            id: swCurveLoader
                            active: root.editingSoftwareIndex === index
                            minDb: -15.0
                            maxDb: 15.0
                            integerMode: false
                            repaintEnabled: root.editingSoftwareIndex === index
                            bands: root.editingSoftwareBands
                            freqLabels: root.bandFreqLabels
                            onBandEdited: (bandIndex, dbVal) => {
                                root.softwareEditorViewMode = 0;
                                root.setSoftwareBandValue(bandIndex, dbVal);
                            }
                            Connections {
                                target: root
                                function onSoftwareCanvasRepaintRequested() { swCurveLoader.requestCurvePaint(); }
                            }
                        }

                        // 2b. Параметрический редактор фильтров EasyEffects IIR
                        Column {
                            width: parent.width
                            spacing: Theme.spacingXS
                            visible: root.softwareEditorViewMode === 1

                            Repeater {
                                model: root.editingSoftwareParametricBands

                                Rectangle {
                                    id: paramRowCard
                                    required property int index
                                    required property var modelData
                                    width: parent.width
                                    implicitHeight: paramFlow.implicitHeight + Theme.spacingXS * 2
                                    radius: Theme.cornerRadius
                                    color: modelData.mute ? Theme.surfaceContainerHigh : Theme.surfaceContainerHighest
                                    opacity: modelData.mute ? 0.65 : 1.0

                                    Flow {
                                        id: paramFlow
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: Theme.spacingXS
                                        spacing: Theme.spacingXS

                                        DButton {
                                            text: "#" + (paramRowCard.index + 1) + " " + root.getFilterTypeLabel(paramRowCard.modelData.type)
                                            iconName: root.getFilterTypeIcon(paramRowCard.modelData.type)
                                            variant: "tonal"
                                            buttonHeight: Theme.buttonHeightXS
                                            onClicked: root.cycleParametricBandType(paramRowCard.index)
                                        }

                                        Row {
                                            spacing: 4
                                            DButton {
                                                text: "-"
                                                variant: "tonal"
                                                buttonHeight: Theme.buttonHeightXS
                                                onClicked: root.adjustParametricBandFreq(paramRowCard.index, 0.9)
                                            }
                                            StyledText {
                                                text: root.formatFreq(paramRowCard.modelData.frequency)
                                                font.pixelSize: Theme.fontSizeSmall - 1
                                                font.weight: Font.Medium
                                                color: Theme.surfaceText
                                                width: 68
                                                horizontalAlignment: Text.AlignHCenter
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            DButton {
                                                text: "+"
                                                variant: "tonal"
                                                buttonHeight: Theme.buttonHeightXS
                                                onClicked: root.adjustParametricBandFreq(paramRowCard.index, 1.1)
                                            }
                                        }

                                        Row {
                                            spacing: 4
                                            DButton {
                                                text: "-0.5"
                                                variant: "tonal"
                                                buttonHeight: Theme.buttonHeightXS
                                                onClicked: root.adjustParametricBandGain(paramRowCard.index, -0.5)
                                            }
                                            StyledText {
                                                text: (Number(paramRowCard.modelData.gain) > 0 ? "+" : "") + Number(paramRowCard.modelData.gain).toFixed(1) + " dB"
                                                font.pixelSize: Theme.fontSizeSmall - 1
                                                font.bold: Number(paramRowCard.modelData.gain) !== 0
                                                color: root.getFilterTypeColor(paramRowCard.modelData.type)
                                                width: 64
                                                horizontalAlignment: Text.AlignHCenter
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            DButton {
                                                text: "+0.5"
                                                variant: "tonal"
                                                buttonHeight: Theme.buttonHeightXS
                                                onClicked: root.adjustParametricBandGain(paramRowCard.index, 0.5)
                                            }
                                        }

                                        Row {
                                            spacing: 4
                                            DButton {
                                                text: "Q-"
                                                variant: "tonal"
                                                buttonHeight: Theme.buttonHeightXS
                                                onClicked: root.adjustParametricBandQ(paramRowCard.index, -0.1)
                                            }
                                            StyledText {
                                                text: "Q " + Number(paramRowCard.modelData.q || 1.41).toFixed(2)
                                                font.pixelSize: Theme.fontSizeSmall - 1
                                                color: Theme.surfaceVariantText
                                                width: 54
                                                horizontalAlignment: Text.AlignHCenter
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                            DButton {
                                                text: "Q+"
                                                variant: "tonal"
                                                buttonHeight: Theme.buttonHeightXS
                                                onClicked: root.adjustParametricBandQ(paramRowCard.index, 0.1)
                                            }
                                        }

                                        DButton {
                                            iconName: paramRowCard.modelData.mute ? "volume_off" : "volume_up"
                                            variant: paramRowCard.modelData.mute ? "filled" : "tonal"
                                            buttonHeight: Theme.buttonHeightXS
                                            onClicked: root.toggleParametricBandMute(paramRowCard.index)
                                        }

                                        DButton {
                                            iconName: "delete"
                                            variant: "tonal"
                                            buttonHeight: Theme.buttonHeightXS
                                            onClicked: root.removeParametricBand(paramRowCard.index)
                                        }
                                    }
                                }
                            }

                            DButton {
                                text: root.tr("Добавить фильтр")
                                iconName: "add"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.addParametricBand()
                            }
                        }

                        // 3. Нижняя панель действий (Сохранить, Настроить в EasyEffects, Считать из EasyEffects, Сбросить, Все в 0 dB, Свернуть)
                        Flow {
                            width: parent.width
                            spacing: Theme.spacingS

                            DButton {
                                text: root.tr("Сохранить и применить")
                                iconName: "save"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.saveEditedSoftwarePreset()
                            }

                            DButton {
                                text: root.tr("Настроить в EasyEffects...")
                                iconName: "tune"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: {
                                    if (!root.isSoftwarePresetActive(swPresetCard.modelData.id, swPresetCard.modelData.label)) {
                                        root.setActiveSoftwarePreset(swPresetCard.modelData.id);
                                    }
                                    Quickshell.execDetached([root.ctlBin, "open-easyeffects"]);
                                    if (typeof ToastService !== "undefined") {
                                        ToastService.showInfo("EasyEffects", root.tr("Открыто окно EasyEffects. Настройте эквалайзер и нажмите «Считать из EasyEffects»."), "", "tune");
                                    }
                                }
                            }

                            DButton {
                                text: root.tr("Считать из EasyEffects")
                                iconName: "sync"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: {
                                    root.syncFromEEProc.command = [root.ctlBin, "software-eq-sync-ee", swPresetCard.modelData.id];
                                    root.syncFromEEProc.running = true;
                                }
                            }

                            DButton {
                                text: swPresetCard.modelData.builtin ? root.tr("Сбросить к заводским") : root.tr("Сбросить в 0 dB")
                                iconName: "restore"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.resetEditedSoftwarePreset()
                            }

                            DButton {
                                text: root.tr("Все в 0 dB")
                                iconName: "restart_alt"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.zeroAllSoftwareBands()
                            }

                            DButton {
                                text: root.tr("Свернуть")
                                iconName: "expand_less"
                                variant: "text"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.openSoftwarePresetEditor(swPresetCard.index)
                            }
                        }
                    }
                }
            }
        }
    }

    // Общие системные утилиты
    Flow {
        spacing: Theme.spacingS
        width: parent.width

        DButton {
            text: root.tr("Папка профилей (~/.config/blackshark)")
            iconName: "folder_open"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightS
            onClicked: {
                Quickshell.execDetached(["xdg-open", root.configDir]);
            }
        }

        DButton {
            text: "EasyEffects"
            iconName: "tune"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightS
            onClicked: {
                Quickshell.execDetached([root.ctlBin, "open-easyeffects"]);
            }
        }
    }
}
