import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

Column {
    id: tabMic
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
        border.color: featureToggle.checked ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.35) : Theme.outlineVariant

        Behavior on border.color { ColorAnimation { duration: 150 } }

        function loadValue() {
            featureToggle.value = card.root.loadValue(card.settingKey, card.defaultEnabled);
            if (card.hasSlider) featureSlider.value = card.root.loadValue(card.sliderSettingKey, card.defaultLevel);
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
                        text: Math.round(featureSlider.value) + card.sliderUnit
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
                    value: card.hasSlider ? card.root.loadValue(card.sliderSettingKey, card.defaultLevel) : 0
                    function loadValue() {
                        if (card.hasSlider) value = card.root.loadValue(card.sliderSettingKey, card.defaultLevel);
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

    property alias sidetoneToggle: sidetoneCard.toggleItem
    property alias sidetoneSlider: sidetoneCard.sliderItem
    property alias micNoiseGateToggle: micNoiseGateCard.toggleItem
    property alias micNoiseGateSlider: micNoiseGateCard.sliderItem
    property alias micClearVoiceToggle: micClearVoiceCard.toggleItem
    property alias micNormToggle: micNormCard.toggleItem
    width: parent ? parent.width : 0
    visible: root.selectedTab === 2
    spacing: Theme.spacingM

    function loadValue() {
        root.reloadTab(tabMic);
    }

    // Section: Microphone Processing & Monitoring
    StyledText {
        width: parent.width
        text: root.tr("Обработка")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    DspFeatureCard {
        id: sidetoneCard
        root: tabMic.root
        settingKey: "sidetoneEnabled"
        defaultEnabled: false
        title: root.tr("Самопрослушивание")
        description: root.tr("Мониторинг собственного голоса в наушниках после всех фильтров в реальном времени")
        toggleCmd: "sidetone"
        hasSlider: true
        sliderSettingKey: "sidetoneLevel"
        defaultLevel: 10
        sliderMin: 0
        sliderMax: 15
        sliderUnit: "/15"
        sliderIcon: "hearing"
        sliderCmd: "sidetone-vol"
        sliderCmdSub: ""
    }

    DspFeatureCard {
        id: micNoiseGateCard
        root: tabMic.root
        settingKey: "micNoiseGateEnabled"
        defaultEnabled: false
        title: root.tr("Шумовой порог")
        description: root.tr("Отсекает фоновый шум, звуки дыхания и щелчки клавиш, когда вы молчите")
        toggleCmd: "mic-gate"
        hasSlider: true
        sliderSettingKey: "micNoiseGateThreshold"
        defaultLevel: 50
        sliderMin: 0
        sliderMax: 100
        sliderUnit: "%"
        sliderIcon: "tune"
        sliderCmd: "mic-gate-threshold"
        sliderCmdSub: ""
    }

    DspFeatureCard {
        id: micClearVoiceCard
        root: tabMic.root
        settingKey: "micClearVoiceEnabled"
        defaultEnabled: false
        title: root.tr("Очистка голоса")
        description: root.tr("Интеллектуальная фильтрация шума вентиляторов, клавиатуры и комнатного эха")
        toggleCmd: "mic-clarity"
    }

    DspFeatureCard {
        id: micNormCard
        root: tabMic.root
        settingKey: "micNormalizationEnabled"
        defaultEnabled: false
        title: root.tr("Нормализация речи")
        description: root.tr("Автоматическое выравнивание громкости тихой и громкой речи без искажений")
        toggleCmd: "mic-norm"
    }

    // Section: Mic EQ Profiles
    Item { width: parent.width; height: Theme.spacingXS }

    Item {
        width: parent.width
        implicitHeight: micEqTitle.implicitHeight
        height: implicitHeight

        StyledText {
            id: micEqTitle
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.tr("Эквалайзер микрофона")
            font.pixelSize: Theme.fontSizeLarge
            font.weight: Font.Medium
            color: Theme.surfaceText
        }

        StyledText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "32 Hz – 16 kHz • ±12 dB"
            font.pixelSize: Theme.fontSizeXSmall
            color: Theme.surfaceVariantText
        }
    }

    Flow {
        width: parent.width
        spacing: Theme.spacingS

        DButton {
            text: root.tr("Создать")
            iconName: "add"
            variant: "filled"
            buttonHeight: Theme.buttonHeightXS
            onClicked: {
                root.isCreatingMicPreset = !root.isCreatingMicPreset;
            }
        }

        DButton {
            text: root.tr("Импорт EQ...")
            iconName: "file_open"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightXS
            onClicked: {
                root.micImportDialogProc.running = true;
            }
        }

        DButton {
            text: "EasyEffects"
            iconName: "tune"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightXS
            tooltipText: root.tr("Открыть EasyEffects")
            onClicked: {
                Quickshell.execDetached([root.ctlBin, "mic-sync"]);
                Quickshell.execDetached([root.ctlBin, "open-easyeffects"]);
                if (typeof ToastService !== "undefined") {
                    ToastService.showInfo("EasyEffects", root.tr("Открыт микрофонный процессор EasyEffects"), "", "tune");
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
                root.syncFromEEMicProc.command = [root.ctlBin, "mic-eq-sync-ee", root.currentActiveMicPreset || ""];
                root.syncFromEEMicProc.running = true;
            }
        }
    }

    Rectangle {
        id: createMicCard
        visible: root.isCreatingMicPreset
        width: parent.width
        implicitHeight: newMicCol.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.primary
        border.width: 1

        function _submitMic() { root.createNewMicPreset(newMicNameInput.text); newMicNameInput.text = ""; }

        Column {
            id: newMicCol
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: Theme.spacingM
            spacing: Theme.spacingS
            StyledText { text: root.tr("Создание нового профиля микрофона"); font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Medium; color: Theme.surfaceText }
            DTextField { id: newMicNameInput; width: parent.width; placeholderText: root.tr("Введите название (например: Стрим, Радио, Подкаст, Теплый голос...)"); onAccepted: createMicCard._submitMic() }
            Row {
                spacing: Theme.spacingS
                DButton { text: root.tr("Создать и настроить"); iconName: "check"; variant: "filled"; buttonHeight: Theme.buttonHeightS; onClicked: createMicCard._submitMic() }
                DButton { text: root.tr("Отмена"); iconName: "close"; variant: "tonal"; buttonHeight: Theme.buttonHeightS; onClicked: { newMicNameInput.text = ""; root.isCreatingMicPreset = false; } }
            }
        }
    }

    // Список профилей эквалайзера микрофона
    Column {
        width: parent.width
        spacing: Theme.spacingS

        Repeater {
            model: root.currentMicPresetConfig

            Rectangle {
                id: micPresetCard
                required property var modelData
                required property int index
                readonly property int pIdx: micPresetCard.index
                readonly property bool isCurrentActive: root.isMicPresetActive(micPresetCard.modelData.id, micPresetCard.modelData.label)
                readonly property bool isEditingThis: root.editingMicIndex === micPresetCard.index

                width: parent.width
                implicitHeight: micPresetCard.isEditingThis ? (cardMicCol.implicitHeight + Theme.spacingM * 2) : 48
                height: implicitHeight
                radius: Theme.cornerRadius
                color: micPresetCard.isCurrentActive ? Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.08) : Theme.surfaceContainer
                border.color: (micPresetCard.isEditingThis || micPresetCard.isCurrentActive) ? Theme.primary : Theme.outlineVariant
                border.width: micPresetCard.isEditingThis ? 1.5 : 1
                clip: true

                Behavior on implicitHeight {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }

                Column {
                    id: cardMicCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: micPresetCard.isEditingThis ? Theme.spacingM : Theme.spacingS
                    spacing: Theme.spacingM

                    // Preset row header (click left area to activate)
                    Item {
                        width: parent.width
                        height: 32

                        MouseArea {
                            anchors.left: parent.left
                            anchors.right: micActionsRow.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: Theme.spacingXS
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setActiveMicPreset(micPresetCard.modelData.id)

                            Row {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.spacingS
                                clip: true

                                DIcon {
                                    name: micPresetCard.isCurrentActive ? "check_circle" : "mic"
                                    size: 18
                                    color: micPresetCard.isCurrentActive ? Theme.primary : Theme.surfaceVariantText
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                StyledText {
                                    text: root.tr(micPresetCard.modelData.label ? micPresetCard.modelData.label : micPresetCard.modelData.id)
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: micPresetCard.isCurrentActive ? Font.DemiBold : Font.Medium
                                    color: Theme.surfaceText
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, Math.max(80, parent.width - (!micPresetCard.modelData.builtin ? micBadgeRect.width + Theme.spacingS : 0) - 28))
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    id: micBadgeRect
                                    visible: !micPresetCard.modelData.builtin
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 18
                                    width: micBadgeLabel.implicitWidth + 8
                                    radius: 9
                                    color: Theme.surfaceContainerHighest

                                    StyledText {
                                        id: micBadgeLabel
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
                            id: micActionsRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            DActionButton {
                                iconName: micPresetCard.isEditingThis ? "expand_less" : "tune"
                                iconSize: 18
                                buttonSize: Theme.buttonHeightXS
                                backgroundColor: micPresetCard.isEditingThis ? Theme.primaryContainer : "transparent"
                                iconColor: micPresetCard.isEditingThis ? Theme.onPrimaryContainer : Theme.surfaceVariantText
                                tooltipText: micPresetCard.isEditingThis ? root.tr("Свернуть") : root.tr("Настроить")
                                onClicked: root.openMicPresetEditor(micPresetCard.pIdx)
                            }

                            DActionButton {
                                iconName: "restore"
                                iconSize: 18
                                buttonSize: Theme.buttonHeightXS
                                iconColor: Theme.surfaceVariantText
                                tooltipText: root.tr("Сброс")
                                onClicked: root.resetMicPreset(micPresetCard.pIdx)
                            }

                            DActionButton {
                                id: delMicBtn
                                property bool confirming: false
                                visible: !micPresetCard.modelData.builtin
                                iconName: confirming ? "delete_forever" : "delete"
                                iconSize: 18
                                buttonSize: Theme.buttonHeightXS
                                backgroundColor: confirming ? Theme.errorContainer : "transparent"
                                iconColor: confirming ? Theme.onErrorContainer : Theme.error
                                tooltipText: root.tr("Удалить")
                                onClicked: {
                                    if (!confirming) {
                                        confirming = true;
                                        delMicResetTimer.restart();
                                        return;
                                    }
                                    delMicResetTimer.stop();
                                    confirming = false;
                                    root.deleteMicPreset(micPresetCard.pIdx);
                                }
                                Timer {
                                    id: delMicResetTimer
                                    interval: 3000
                                    repeat: false
                                    onTriggered: delMicBtn.confirming = false
                                }
                            }
                        }
                    }

                    // Раскрывающийся детальный 10-полосный редактор эквалайзера микрофона
                    Column {
                        width: parent.width
                        spacing: Theme.spacingS
                        visible: micPresetCard.isEditingThis

                        Loader {
                            id: micCurveLoader
                            width: parent.width
                            height: 140
                            active: micPresetCard.isEditingThis
                            source: Qt.resolvedUrl("EqCurveEditor.qml")
                            Binding { target: micCurveLoader.item; property: "showBackground"; value: true; when: micCurveLoader.status === Loader.Ready }
                            Binding { target: micCurveLoader.item; property: "topY"; value: 16; when: micCurveLoader.status === Loader.Ready }
                            Binding { target: micCurveLoader.item; property: "trackHeight"; value: 74; when: micCurveLoader.status === Loader.Ready }
                            Binding { target: micCurveLoader.item; property: "minDb"; value: -12.0; when: micCurveLoader.status === Loader.Ready }
                            Binding { target: micCurveLoader.item; property: "maxDb"; value: 12.0; when: micCurveLoader.status === Loader.Ready }
                            Binding { target: micCurveLoader.item; property: "integerMode"; value: false; when: micCurveLoader.status === Loader.Ready }
                            Binding { target: micCurveLoader.item; property: "repaintEnabled"; value: micPresetCard.isEditingThis; when: micCurveLoader.status === Loader.Ready }
                            Binding { target: micCurveLoader.item; property: "bands"; value: root.editingMicBands; when: micCurveLoader.status === Loader.Ready }
                            Binding { target: micCurveLoader.item; property: "freqLabels"; value: root.micFreqLabels; when: micCurveLoader.status === Loader.Ready }
                            Connections {
                                target: micCurveLoader.item
                                ignoreUnknownSignals: true
                                function onBandEdited(bandIndex, dbVal) { root.setMicBandValue(bandIndex, dbVal); }
                            }
                            Connections {
                                target: root
                                function onMicCanvasRepaintRequested() { if (micCurveLoader.item) micCurveLoader.item.requestCurvePaint(); }
                            }
                        }

                        Flow {
                            width: parent.width
                            spacing: Theme.spacingXS

                            DButton {
                                text: root.tr("Сохранить")
                                iconName: "save"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.saveEditedMicPreset()
                            }

                            DButton {
                                text: "EasyEffects"
                                iconName: "tune"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: root.tr("Настроить в EasyEffects...")
                                onClicked: {
                                    if (!micPresetCard.isCurrentActive) {
                                        root.setActiveMicPreset(micPresetCard.modelData.id);
                                    }
                                    Quickshell.execDetached([root.ctlBin, "mic-sync"]);
                                    Quickshell.execDetached([root.ctlBin, "open-easyeffects"]);
                                    if (typeof ToastService !== "undefined") {
                                        ToastService.showInfo("EasyEffects", root.tr("Открыт микрофон в EasyEffects. Настройте эквалайзер и нажмите «Считать из EasyEffects»."), "", "tune");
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
                                    root.syncFromEEMicProc.command = [root.ctlBin, "mic-eq-sync-ee", micPresetCard.modelData.id];
                                    root.syncFromEEMicProc.running = true;
                                }
                            }

                            DButton {
                                text: root.tr("Сброс")
                                iconName: "restore"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: micPresetCard.modelData.builtin ? root.tr("Сбросить к заводским") : root.tr("Сбросить в 0 dB")
                                onClicked: root.resetMicPreset(micPresetCard.pIdx)
                            }

                            DButton {
                                text: "0 dB"
                                iconName: "restart_alt"
                                variant: "text"
                                buttonHeight: Theme.buttonHeightXS
                                tooltipText: root.tr("Все в 0 dB")
                                onClicked: root.zeroAllMicBands()
                            }
                        }
                    }
                }
            }
        }
    }

    // Quiet system shortcut (EasyEffects is already in the toolbar above)
    Flow {
        spacing: Theme.spacingS
        width: parent.width

        DButton {
            text: root.tr("Системные настройки звука")
            iconName: "settings_voice"
            variant: "text"
            buttonHeight: Theme.buttonHeightXS
            onClicked: {
                Quickshell.execDetached(["dms", "ipc", "call", "settings", "openWith", "audio"]);
            }
        }
    }
}
