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
        property var badgeFormatter: null

        property alias toggleItem: featureToggle
        property alias sliderItem: featureSlider

        width: parent.width
        implicitHeight: cardCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: featureToggle.checked ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35) : Theme.outlineVariant

        Behavior on border.color { ColorAnimation { duration: 150 } }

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
            spacing: (card.hasSlider && featureToggle.checked) ? Theme.spacingS : 0

            Row {
                width: parent.width
                spacing: Theme.spacingS

                Column {
                    width: parent.width - featureToggle.width - (levelBadge.visible ? levelBadge.width + Theme.spacingS : 0) - Theme.spacingS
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

                Rectangle {
                    id: levelBadge
                    visible: card.hasSlider && featureToggle.checked
                    anchors.verticalCenter: parent.verticalCenter
                    height: 22
                    width: levelBadgeText.implicitWidth + 12
                    radius: 11
                    color: Theme.primaryContainer

                    StyledText {
                        id: levelBadgeText
                        anchors.centerIn: parent
                        text: card.badgeFormatter ? card.badgeFormatter(featureSlider.value) : (Math.round(featureSlider.value) + card.sliderUnit)
                        font.pixelSize: Theme.fontSizeXSmall
                        font.weight: Font.Medium
                        color: Theme.onPrimaryContainer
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
                visible: card.hasSlider && (featureToggle.checked || height > 0)
                width: parent.width
                implicitHeight: (card.hasSlider && featureToggle.checked) ? Math.max(featureSlider.implicitHeight, featureSlider.height) : 0
                height: implicitHeight
                opacity: featureToggle.checked ? 1.0 : 0.0
                enabled: featureToggle.checked
                clip: true

                Behavior on implicitHeight { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 140 } }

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
        required property bool isEditing
        signal selected()
        signal editToggled()
        signal visibilityToggled()
        signal moveUp()
        signal moveDown()
        signal deleted()

        width: parent.width
        height: 32

        MouseArea {
            id: hdrSelectArea
            anchors.left: parent.left
            anchors.right: presetActionsRow.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.rightMargin: Theme.spacingXS
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: hdr.selected()

            Row {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingS
                clip: true

                DIcon {
                    name: hdr.isActive ? "check_circle" : (hdr.presetData.visible ? hdr.iconName : "visibility_off")
                    size: 18
                    color: hdr.isActive ? Theme.primary : (hdr.presetData.visible ? Theme.surfaceVariantText : Theme.surfaceTextAlpha)
                    anchors.verticalCenter: parent.verticalCenter
                }
                StyledText {
                    text: root.tr(((hdr.presetData.label ? hdr.presetData.label : hdr.presetData.id) || "").replace(/[🎯🎮🎬🎵🎧]/g, "").trim())
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: hdr.isActive ? Font.DemiBold : Font.Medium
                    color: hdr.isActive ? Theme.surfaceText : (hdr.presetData.visible ? Theme.surfaceText : Theme.surfaceTextAlpha)
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, Math.max(80, parent.width - (!hdr.presetData.builtin ? customTagRect.width + Theme.spacingS : 0) - 28))
                    anchors.verticalCenter: parent.verticalCenter
                }
                Rectangle {
                    id: customTagRect
                    visible: !hdr.presetData.builtin
                    anchors.verticalCenter: parent.verticalCenter
                    height: 18
                    width: typeLbl.implicitWidth + 8
                    radius: 9
                    color: Theme.surfaceContainerHighest
                    StyledText {
                        id: typeLbl
                        anchors.centerIn: parent
                        text: root.tr("Пользовательский")
                        font.pixelSize: Theme.fontSizeXSmall - 1
                        font.weight: Font.Medium
                        color: Theme.surfaceVariantText
                    }
                }
            }
        }

        Row {
            id: presetActionsRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            DActionButton {
                iconName: hdr.isEditing ? "expand_less" : "tune"
                iconSize: 18
                buttonSize: Theme.buttonHeightXS
                backgroundColor: hdr.isEditing ? Theme.primaryContainer : "transparent"
                iconColor: hdr.isEditing ? Theme.onPrimaryContainer : Theme.surfaceVariantText
                tooltipText: hdr.isEditing ? root.tr("Свернуть") : root.tr("Настроить")
                onClicked: hdr.editToggled()
            }
            DActionButton {
                iconName: hdr.presetData.visible ? "visibility" : "visibility_off"
                iconSize: 18
                buttonSize: Theme.buttonHeightXS
                iconColor: hdr.presetData.visible ? Theme.primary : Theme.surfaceTextAlpha
                tooltipText: hdr.presetData.visible ? root.tr("В трее") : root.tr("Скрыт")
                onClicked: hdr.visibilityToggled()
            }
            DActionButton {
                iconName: "keyboard_arrow_up"
                iconSize: 18
                buttonSize: Theme.buttonHeightXS
                iconColor: Theme.surfaceVariantText
                enabled: hdr.rowIndex > 0
                tooltipText: root.tr("Выше")
                onClicked: hdr.moveUp()
            }
            DActionButton {
                iconName: "keyboard_arrow_down"
                iconSize: 18
                buttonSize: Theme.buttonHeightXS
                iconColor: Theme.surfaceVariantText
                enabled: hdr.rowIndex < hdr.totalCount - 1
                tooltipText: root.tr("Ниже")
                onClicked: hdr.moveDown()
            }
            DActionButton {
                id: delPresetBtn
                property bool confirming: false
                visible: !hdr.presetData.builtin
                iconName: confirming ? "delete_forever" : "delete"
                iconSize: 18
                buttonSize: Theme.buttonHeightXS
                backgroundColor: confirming ? Theme.errorContainer : "transparent"
                iconColor: confirming ? Theme.onErrorContainer : Theme.error
                tooltipText: root.tr("Удалить")
                onClicked: {
                    if (!confirming) {
                        confirming = true;
                        delResetTimer.restart();
                        return;
                    }
                    delResetTimer.stop();
                    confirming = false;
                    hdr.deleted();
                }
                Timer {
                    id: delResetTimer
                    interval: 3000
                    repeat: false
                    onTriggered: delPresetBtn.confirming = false
                }
            }
        }
    }

    property alias bassBoostToggle: bassBoostCard.toggleItem
    property alias bassBoostSlider: bassBoostCard.sliderItem
    property alias voiceClarityToggle: voiceClarityCard.toggleItem
    property alias voiceClaritySlider: voiceClarityCard.sliderItem
    property alias soundNormToggle: soundNormCard.toggleItem
    property alias soundNormSlider: soundNormCard.sliderItem
    property alias airClarityToggle: airClarityCard.toggleItem
    property alias airClaritySlider: airClarityCard.sliderItem
    property alias crossfeedToggle: crossfeedCard.toggleItem
    property alias spatialAudioToggle: spatialAudioToggle
    width: parent ? parent.width : 0
    visible: root.selectedTab === 1
    spacing: Theme.spacingM

    function loadValue() {
        root.reloadTab(tabAudio);
    }

    // Section: Sound Enhancements
    StyledText {
        width: parent.width
        text: root.tr("Улучшения")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    DspFeatureCard {
        id: bassBoostCard
        root: tabAudio.root
        settingKey: "bassBoostEnabled"
        defaultEnabled: false
        title: "Bass Boost"
        description: root.tr("Студийное насыщение суб-баса гармониками до 100 Гц без искажения средних и высоких частот")
        toggleCmd: "bass-boost"
        hasSlider: true
        sliderSettingKey: "bassBoostLevel"
        defaultLevel: 4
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
        title: "Voice Clarity"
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
        title: "Sound Normalization"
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
        badgeFormatter: function(v) { return (-23 + Math.round(v)) + " LUFS"; }
    }

    DspFeatureCard {
        id: airClarityCard
        root: tabAudio.root
        settingKey: "airClarityEnabled"
        defaultEnabled: false
        title: "Air Clarity"
        description: root.tr("Воздушный блеск и чёткость ВЧ (5.5–16 кГц) через Calf Exciter без лишней задержки")
        toggleCmd: "air-clarity"
        hasSlider: true
        sliderSettingKey: "airClarityLevel"
        defaultLevel: 3
        sliderMin: 1
        sliderMax: 15
        sliderUnit: root.tr(" дБ")
        sliderIcon: "auto_awesome"
        sliderCmd: "air-clarity"
    }

    DspFeatureCard {
        id: crossfeedCard
        root: tabAudio.root
        settingKey: "crossfeedEnabled"
        defaultEnabled: false
        title: "Crossfeed"
        description: root.tr("Естественная стерео-сцена в наушниках (BS2B); авто-обход при 7.1 Spatial")
        toggleCmd: "crossfeed"
    }

    Rectangle {
        id: dspQualityCard
        property string value: root.loadValue("dspQuality", "low-latency")
        width: parent.width
        implicitHeight: dspQualityCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: value === "hifi" ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35) : Theme.outlineVariant
        function loadValue() { value = root.loadValue("dspQuality", "low-latency"); }
        Column {
            id: dspQualityCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS
            Column {
                width: parent.width
                spacing: 2
                StyledText { text: root.tr("Качество лимитера"); font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.surfaceText }
                StyledText { text: root.tr("Низкая задержка (2 мс, Half x2) или студийный True Peak (5 мс, 24 бит)"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; width: parent.width; wrapMode: Text.WordWrap }
            }
            Row {
                spacing: Theme.spacingS
                DButton {
                    text: root.tr("Отклик (2 мс)")
                    iconName: "bolt"
                    variant: dspQualityCard.value !== "hifi" ? "filled" : "tonal"
                    buttonHeight: Theme.buttonHeightXS
                    onClicked: {
                        dspQualityCard.value = "low-latency";
                        if (root.isSyncingFromDisk) return;
                        Quickshell.execDetached([root.ctlBin, "dsp-quality", "low-latency"]);
                        root.saveSetting("dspQuality", "low-latency");
                    }
                }
                DButton {
                    text: root.tr("True Peak (5 мс)")
                    iconName: "graphic_eq"
                    variant: dspQualityCard.value === "hifi" ? "filled" : "tonal"
                    buttonHeight: Theme.buttonHeightXS
                    onClicked: {
                        dspQualityCard.value = "hifi";
                        if (root.isSyncingFromDisk) return;
                        Quickshell.execDetached([root.ctlBin, "dsp-quality", "hifi"]);
                        root.saveSetting("dspQuality", "hifi");
                    }
                }
            }
        }
    }

    Rectangle {
        id: preLimiterBoostCard
        width: parent.width
        implicitHeight: preBoostCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: preBoostSlider.value > 0 ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35) : Theme.outlineVariant
        function loadValue() { preBoostSlider.value = root.loadValue("preLimiterBoostLevel", 0); }
        Column {
            id: preBoostCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS
            Row {
                width: parent.width
                spacing: Theme.spacingS
                Column {
                    width: parent.width - preBoostBadge.width - Theme.spacingS
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText { text: "Pre-Limiter Boost"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.surfaceText }
                    StyledText { text: root.tr("Чистое усиление перед лимитером True Peak (0..+12 дБ) вместо перегруза PipeWire >100%"); font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; width: parent.width; wrapMode: Text.WordWrap }
                }
                Rectangle {
                    id: preBoostBadge
                    anchors.verticalCenter: parent.verticalCenter
                    height: 22
                    width: preBoostBadgeText.implicitWidth + 12
                    radius: 11
                    color: preBoostSlider.value > 0 ? Theme.primaryContainer : Theme.surfaceContainerHigh
                    StyledText {
                        id: preBoostBadgeText
                        anchors.centerIn: parent
                        text: (Math.round(preBoostSlider.value) > 0 ? "+" : "") + Math.round(preBoostSlider.value) + root.tr(" дБ")
                        font.pixelSize: Theme.fontSizeXSmall
                        font.weight: Font.Medium
                        color: preBoostSlider.value > 0 ? Theme.onPrimaryContainer : Theme.surfaceVariantText
                    }
                }
            }
            DSlider {
                id: preBoostSlider
                width: parent.width
                minimum: 0
                maximum: 12
                unit: root.tr(" дБ")
                startIcon: "volume_up"
                wheelEnabled: false
                upDownKeysStep: false
                value: root.loadValue("preLimiterBoostLevel", 0)
                function loadValue() { value = root.loadValue("preLimiterBoostLevel", 0); }
                onSliderValueChanged: newValue => {
                    value = newValue;
                    if (root.isSyncingFromDisk) return;
                    var rounded = Math.round(newValue);
                    Quickshell.execDetached([root.ctlBin, "pre-limiter-boost", String(rounded)]);
                    root.saveSetting("preLimiterBoostLevel", rounded);
                }
            }
        }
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
        border.color: spatialAudioToggle.checked ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35) : Theme.outlineVariant

        Behavior on border.color { ColorAnimation { duration: 150 } }

        readonly property var spatialProfiles: [
            { id: "razer_thx", label: "Razer THX" },
            { id: "gsx",       label: "Sennheiser GSX" },
            { id: "atmos",     label: "Dolby Atmos" },
            { id: "dtshx",     label: "DTS Headphone:X" },
            { id: "sbx100",    label: "Sound BlasterX" },
            { id: "sbx33",     label: "Sound BlasterX 33%" },
            { id: "cmss",      label: "Creative CMSS-3D" },
            { id: "waves",     label: "Waves Nx" },
            { id: "sonic",     label: "Windows Sonic" }
        ]

        readonly property string activeSpatialLabel: {
            for (var i = 0; i < spatialProfiles.length; i++) {
                if (spatialProfiles[i].id === root.activeSpatialProfile) return spatialProfiles[i].label;
            }
            return "Razer THX";
        }

        function loadValue() {
            spatialAudioToggle.value = root.loadValue("spatialAudioEnabled", false);
        }

        Column {
            id: spatialCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: spatialAudioToggle.checked ? Theme.spacingM : 0

            Row {
                width: parent.width
                spacing: Theme.spacingS

                Column {
                    width: parent.width - spatialAudioToggle.width - (spatialActivePill.visible ? spatialActivePill.width + Theme.spacingS : 0) - Theme.spacingS
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        text: "7.1 Spatial Audio"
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

                Rectangle {
                    id: spatialActivePill
                    visible: spatialAudioToggle.checked
                    anchors.verticalCenter: parent.verticalCenter
                    height: 22
                    width: spatialPillText.implicitWidth + 12
                    radius: 11
                    color: Theme.primaryContainer

                    StyledText {
                        id: spatialPillText
                        anchors.centerIn: parent
                        text: spatialAudioCard.activeSpatialLabel
                        font.pixelSize: Theme.fontSizeXSmall
                        font.weight: Font.Medium
                        color: Theme.onPrimaryContainer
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
                visible: spatialAudioToggle.checked || height > 0
                width: parent.width
                implicitHeight: spatialAudioToggle.checked ? spatialBodyCol.implicitHeight : 0
                height: implicitHeight
                opacity: spatialAudioToggle.checked ? 1.0 : 0.0
                enabled: spatialAudioToggle.checked
                clip: true

                Behavior on implicitHeight { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 140 } }

                Column {
                    id: spatialBodyCol
                    width: parent.width
                    spacing: Theme.spacingS

                    Item {
                        width: parent.width
                        height: spatialTestBtn.height

                        StyledText {
                            anchors.left: parent.left
                            anchors.right: spatialTestBtn.left
                            anchors.rightMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.tr("Профиль")
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.surfaceVariantText
                            elide: Text.ElideRight
                        }

                        DButton {
                            id: spatialTestBtn
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.tr("Тест каналов 7.1")
                            iconName: "surround_sound"
                            variant: "tonal"
                            buttonHeight: Theme.buttonHeightXS
                            onClicked: {
                                Quickshell.execDetached([root.ctlBin, "spatial-test"]);
                            }
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: Theme.spacingXS

                        Repeater {
                            model: spatialAudioCard.spatialProfiles

                            DButton {
                                required property var modelData
                                text: modelData.label
                                variant: root.activeSpatialProfile === modelData.id ? "filled" : "tonal"
                                buttonHeight: Theme.buttonHeightXS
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

    // Section: Equalizer
    Item { width: parent.width; height: Theme.spacingXS }

    StyledText {
        width: parent.width
        text: root.tr("Эквалайзер")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    // Compact EQ mode switcher (clicking activates mode and opens its preset list)
    Row {
        width: parent.width
        spacing: Theme.spacingS

        Repeater {
            model: [
                { mode: "hardware", tab: 0, show: root.hasHwEq, icon: "memory", title: root.tr("Аппаратный DSP (Чип)"), meta: "0 ms • -9..+6 dB" },
                { mode: "software", tab: 1, show: true, icon: "equalizer", title: root.tr("Студийный 64-bit EQ"), meta: "EasyEffects • -15..+15 dB" }
            ]

            Rectangle {
                id: modeCard
                required property var modelData
                readonly property bool isModeActive: root.currentEqMode === modeCard.modelData.mode
                visible: modeCard.modelData.show
                width: root.hasHwEq ? (parent.width - Theme.spacingS) / 2 : parent.width
                implicitHeight: modeCardCol.implicitHeight + Theme.spacingS * 2.5
                height: implicitHeight
                radius: Theme.cornerRadius
                color: modeCard.isModeActive ? Theme.primaryContainer : Theme.surfaceContainer
                border.color: modeCard.isModeActive ? Theme.primary : Theme.outlineVariant
                border.width: modeCard.isModeActive ? 1.5 : 1

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.setEqMode(modeCard.modelData.mode);
                        root.selectedEqTab = modeCard.modelData.tab;
                    }
                }

                Column {
                    id: modeCardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Theme.spacingM
                    spacing: 2

                    Row {
                        width: parent.width
                        spacing: Theme.spacingXS

                        DIcon {
                            name: modeCard.isModeActive ? "check_circle" : modeCard.modelData.icon
                            size: 18
                            color: modeCard.isModeActive ? Theme.primary : Theme.surfaceVariantText
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        StyledText {
                            width: parent.width - 24
                            text: modeCard.modelData.title
                            font.pixelSize: Theme.fontSizeSmall + 1
                            font.weight: modeCard.isModeActive ? Font.DemiBold : Font.Medium
                            color: modeCard.isModeActive ? Theme.onPrimaryContainer : Theme.surfaceText
                            elide: Text.ElideRight
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    StyledText {
                        width: parent.width
                        text: modeCard.modelData.meta
                        font.pixelSize: Theme.fontSizeXSmall
                        color: modeCard.isModeActive ? Theme.onPrimaryContainer : Theme.surfaceVariantText
                        opacity: modeCard.isModeActive ? 0.8 : 1.0
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Subtle single-line mutual-exclusion caption + preset list switcher when viewing inactive mode
    Item {
        width: parent.width
        implicitHeight: Math.max(modeHintText.implicitHeight, tabSwitchRow.implicitHeight)
        height: implicitHeight

        StyledText {
            id: modeHintText
            anchors.left: parent.left
            anchors.right: tabSwitchRow.visible ? tabSwitchRow.left : parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            text: root.hasHwEq
                ? (root.currentEqMode === "software" ? root.tr("Чип: Flat (0 дБ) • EasyEffects EQ активен") : root.tr("Чип: 10 полос (0 мс) • EasyEffects EQ: Обход"))
                : "EasyEffects • 64-bit IIR"
            font.pixelSize: Theme.fontSizeXSmall
            color: Theme.surfaceVariantText
            elide: Text.ElideRight
        }

        Row {
            id: tabSwitchRow
            visible: root.hasHwEq
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            DButton {
                text: root.tr("Чип") + " (" + root.currentPresetConfig.length + ")"
                variant: root.selectedEqTab === 0 ? "tonal" : "text"
                buttonHeight: Theme.buttonHeightXS
                onClicked: root.selectedEqTab = 0
            }

            DButton {
                text: root.tr("Студийный EQ") + " (" + root.currentSoftwarePresetConfig.length + ")"
                variant: root.selectedEqTab === 1 ? "tonal" : "text"
                buttonHeight: Theme.buttonHeightXS
                onClicked: root.selectedEqTab = 1
            }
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
                text: root.tr("Создать")
                iconName: "add"
                variant: "filled"
                buttonHeight: Theme.buttonHeightXS
                onClicked: {
                    root.isCreatingPreset = !root.isCreatingPreset;
                }
            }

            DButton {
                text: root.tr("Импорт EQ...")
                iconName: "file_open"
                variant: "tonal"
                buttonHeight: Theme.buttonHeightXS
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
                readonly property bool isActiveCard: root.isPresetActive(presetCard.modelData.id, presetCard.modelData.label)
                width: parent.width
                implicitHeight: (root.editingIndex === presetCard.index) ? (cardCol.implicitHeight + Theme.spacingM * 2) : 48
                height: implicitHeight
                radius: Theme.cornerRadius
                color: presetCard.isActiveCard ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.08) : Theme.surfaceContainer
                border.color: (root.editingIndex === presetCard.index || presetCard.isActiveCard) ? Theme.primary : Theme.outlineVariant
                border.width: (root.editingIndex === presetCard.index) ? 1.5 : 1
                clip: true

                Behavior on implicitHeight {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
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
                        isActive: presetCard.isActiveCard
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
                            spacing: Theme.spacingXS

                            DButton {
                                text: root.tr("Сохранить")
                                iconName: "save"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.saveEditedPreset()
                            }

                            DButton {
                                text: root.tr("Сброс")
                                iconName: "restore"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: presetCard.modelData.builtin ? root.tr("Сбросить к заводским") : root.tr("Сбросить в 0 dB")
                                onClicked: root.resetEditedPreset()
                            }

                            DButton {
                                text: "0 dB"
                                iconName: "restart_alt"
                                variant: "text"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: root.tr("Все в 0 dB")
                                onClicked: root.zeroAllBands()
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
                text: root.tr("Создать")
                iconName: "add"
                variant: "filled"
                buttonHeight: Theme.buttonHeightXS
                onClicked: {
                    root.isCreatingSoftwarePreset = !root.isCreatingSoftwarePreset;
                }
            }

            DButton {
                text: root.tr("Импорт EQ...")
                iconName: "file_open"
                variant: "tonal"
                buttonHeight: Theme.buttonHeightXS
                onClicked: {
                    root.softwareImportDialogProc.running = true;
                }
            }

            DButton {
                text: "EasyEffects"
                iconName: "tune"
                variant: "tonal"
                buttonHeight: Theme.buttonHeightXS
                tooltipText: root.tr("Открыть EasyEffects")
                onClicked: {
                    Quickshell.execDetached([root.ctlBin, "open-easyeffects"]);
                    if (typeof ToastService !== "undefined") {
                        ToastService.showInfo("EasyEffects", root.tr("Открыто окно EasyEffects"), "", "tune");
                    }
                }
            }

            DButton {
                text: root.tr("Считать из EE")
                iconName: "sync"
                variant: "tonal"
                buttonHeight: Theme.buttonHeightXS
                tooltipText: root.tr("Считать из EasyEffects")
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
                readonly property bool isActiveCard: root.isSoftwarePresetActive(swPresetCard.modelData.id, swPresetCard.modelData.label)
                width: parent.width
                implicitHeight: (root.editingSoftwareIndex === swPresetCard.index) ? (swCardColItem.implicitHeight + Theme.spacingM * 2) : 48
                height: implicitHeight
                radius: Theme.cornerRadius
                color: swPresetCard.isActiveCard ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.08) : Theme.surfaceContainer
                border.color: (root.editingSoftwareIndex === swPresetCard.index || swPresetCard.isActiveCard) ? Theme.primary : Theme.outlineVariant
                border.width: (root.editingSoftwareIndex === swPresetCard.index) ? 1.5 : 1
                clip: true

                Behavior on implicitHeight {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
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
                        isActive: swPresetCard.isActiveCard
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
                                    text: "Pre-Amp"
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
                                    tooltipText: root.tr("Компенсация цифрового клиппинга при усилении частот")
                                    onClicked: root.autoComputePreamp()
                                }

                                StyledText {
                                    visible: root.editingSoftwarePreamp > 0
                                    text: root.tr("Компенсация цифрового клиппинга при усилении частот")
                                    font.pixelSize: Theme.fontSizeXSmall - 1
                                    color: Theme.error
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

                        // 2a. Interactive 10-band EQ curve canvas (or preview in IIR mode)
                        EqCurveLoader {
                            id: swCurveLoader
                            active: root.editingSoftwareIndex === swPresetCard.index
                            minDb: -15.0
                            maxDb: 15.0
                            integerMode: false
                            repaintEnabled: root.editingSoftwareIndex === swPresetCard.index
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
                                    color: paramRowCard.modelData.mute ? Theme.surfaceContainerHigh : Theme.surfaceContainerHighest
                                    opacity: paramRowCard.modelData.mute ? 0.65 : 1.0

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

                                        DActionButton {
                                            iconName: paramRowCard.modelData.mute ? "volume_off" : "volume_up"
                                            iconSize: 18
                                            buttonSize: Theme.buttonHeightXS
                                            backgroundColor: paramRowCard.modelData.mute ? Theme.primaryContainer : "transparent"
                                            iconColor: paramRowCard.modelData.mute ? Theme.onPrimaryContainer : Theme.surfaceVariantText
                                            tooltipText: paramRowCard.modelData.mute ? root.tr("Вкл") : root.tr("Выкл")
                                            onClicked: root.toggleParametricBandMute(paramRowCard.index)
                                        }

                                        DActionButton {
                                            iconName: "delete"
                                            iconSize: 18
                                            buttonSize: Theme.buttonHeightXS
                                            iconColor: Theme.error
                                            tooltipText: root.tr("Удалить")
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

                        // 3. Editor actions (single clean row)
                        Flow {
                            width: parent.width
                            spacing: Theme.spacingXS

                            DButton {
                                text: root.tr("Сохранить")
                                iconName: "save"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.saveEditedSoftwarePreset()
                            }

                            DButton {
                                text: "EasyEffects"
                                iconName: "tune"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: root.tr("Настроить в EasyEffects...")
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
                                text: root.tr("Считать из EE")
                                iconName: "sync"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: root.tr("Считать из EasyEffects")
                                onClicked: {
                                    root.syncFromEEProc.command = [root.ctlBin, "software-eq-sync-ee", swPresetCard.modelData.id];
                                    root.syncFromEEProc.running = true;
                                }
                            }

                            DButton {
                                text: root.tr("Сброс")
                                iconName: "restore"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: swPresetCard.modelData.builtin ? root.tr("Сбросить к заводским") : root.tr("Сбросить в 0 dB")
                                onClicked: root.resetEditedSoftwarePreset()
                            }

                            DButton {
                                text: "0 dB"
                                iconName: "restart_alt"
                                variant: "text"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: root.tr("Все в 0 dB")
                                onClicked: root.zeroAllSoftwareBands()
                            }
                        }
                    }
                }
            }
        }
    }

    // Quiet footer shortcut (avoid duplicating EasyEffects button on same tab)
    Flow {
        spacing: Theme.spacingS
        width: parent.width

        DButton {
            text: root.tr("Папка профилей (~/.config/blackshark)")
            iconName: "folder_open"
            variant: "text"
            buttonHeight: Theme.buttonHeightXS
            onClicked: {
                Quickshell.execDetached(["xdg-open", root.configDir]);
            }
        }
    }
}
