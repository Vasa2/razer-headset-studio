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
        border.color: Theme.outlineVariant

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
    spacing: Theme.spacingL

    function loadValue() {
        root.reloadTab(tabMic);
    }

    DspFeatureCard {
        id: sidetoneCard
        root: tabMic.root
        settingKey: "sidetoneEnabled"
        defaultEnabled: false
        title: root.tr("Самопрослушивание (Post-DSP Sidetone)")
        description: root.tr("Мониторинг собственного голоса в наушниках после всех фильтров в реальном времени")
        toggleCmd: "sidetone"
        hasSlider: true
        sliderSettingKey: "sidetoneLevel"
        defaultLevel: 10
        sliderMin: 0
        sliderMax: 15
        sliderUnit: " / 15"
        sliderIcon: "hearing"
        sliderCmd: "sidetone-vol"
        sliderCmdSub: ""
    }

    // Section: Улучшения микрофона (Razer Synapse Style)
    StyledText {
        width: parent.width
        text: root.tr("Улучшения микрофона (Стиль Razer Synapse)")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    DspFeatureCard {
        id: micNoiseGateCard
        root: tabMic.root
        settingKey: "micNoiseGateEnabled"
        defaultEnabled: false
        title: root.tr("Шумовой порог микрофона (Voice Gate)")
        description: root.tr("Отсекает фоновый шум, звуки дыхания и щелчки клавиш, когда вы молчите")
        toggleCmd: "mic-gate"
        hasSlider: true
        sliderSettingKey: "micNoiseGateThreshold"
        defaultLevel: 50
        sliderMin: 0
        sliderMax: 100
        sliderUnit: " %"
        sliderIcon: "tune"
        sliderCmd: "mic-gate-threshold"
        sliderCmdSub: ""
    }

    DspFeatureCard {
        id: micClearVoiceCard
        root: tabMic.root
        settingKey: "micClearVoiceEnabled"
        defaultEnabled: false
        title: root.tr("Очистка голоса (AI Clear Voice / RNNoise)")
        description: root.tr("Интеллектуальная фильтрация шума вентиляторов, клавиатуры и комнатного эха")
        toggleCmd: "mic-clarity"
    }

    DspFeatureCard {
        id: micNormCard
        root: tabMic.root
        settingKey: "micNormalizationEnabled"
        defaultEnabled: false
        title: root.tr("Авто-нормализация речи (Mic Normalization)")
        description: root.tr("Автоматическое выравнивание громкости тихой и громкой речи без искажений")
        toggleCmd: "mic-norm"
    }

    // Section: Профили эквалайзера микрофона (Mic EQ Profiles)
    StyledText {
        width: parent.width
        text: root.tr("Профили эквалайзера микрофона (Mic EQ Profiles)")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: root.tr("10-полосный эквалайзер микрофона (32 Hz – 16 kHz, от -12 dB до +12 dB). Создавайте свои профили под стримы, игры или общение, настраивайте частоты в реальном времени с контролем через самопрослушивание или импортируйте готовые профили из файлов.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Flow {
        width: parent.width
        spacing: Theme.spacingS

        DButton {
            text: root.tr("Создать свой профиль")
            iconName: "add"
            variant: "filled"
            buttonHeight: Theme.buttonHeightS
            onClicked: {
                root.isCreatingMicPreset = !root.isCreatingMicPreset;
            }
        }

        DButton {
            text: root.tr("Импорт из файлов EQ")
            iconName: "file_open"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightS
            onClicked: {
                root.micImportDialogProc.running = true;
            }
        }

        DButton {
            text: root.tr("Открыть EasyEffects")
            iconName: "tune"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightS
            onClicked: {
                Quickshell.execDetached([root.ctlBin, "mic-sync"]);
                Quickshell.execDetached([root.ctlBin, "open-easyeffects"]);
                if (typeof ToastService !== "undefined") {
                    ToastService.showInfo("EasyEffects", root.tr("Открыт микрофонный процессор EasyEffects"), "", "tune");
                }
            }
        }

        DButton {
            text: root.tr("Считать из EasyEffects")
            iconName: "sync"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightS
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
                radius: Theme.cornerRadius
                color: Theme.surfaceContainer
                border.color: micPresetCard.isEditingThis ? Theme.primary : (micPresetCard.isCurrentActive ? Theme.primary : Theme.surfaceContainerHighest)
                border.width: micPresetCard.isEditingThis ? 2 : 1
                clip: true

                Behavior on implicitHeight {
                    NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
                }

                Column {
                    id: cardMicCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: micPresetCard.isEditingThis ? Theme.spacingM : Theme.spacingS
                    spacing: Theme.spacingM

                    // Верхняя строка пресета
                    Item {
                        width: parent.width
                        height: 32

                        Row {
                            anchors.left: parent.left
                            anchors.right: micActionsRow.left
                            anchors.rightMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingS
                            clip: true

                            DIcon {
                                name: "mic"
                                size: Theme.fontSizeSmall
                                color: micPresetCard.isCurrentActive ? Theme.primary : Theme.surfaceTextAlpha
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                text: root.tr(micPresetCard.modelData.label ? micPresetCard.modelData.label : micPresetCard.modelData.id)
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, Math.max(80, parent.width - micBadgeRect.width - (micPresetCard.isCurrentActive ? activeMicBadgeRect.width + 8 : 0) - 42))
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // Бейдж типа: Заводской или Пользовательский
                            Rectangle {
                                id: micBadgeRect
                                anchors.verticalCenter: parent.verticalCenter
                                height: 18
                                width: micBadgeLabel.implicitWidth + 8
                                radius: 4
                                color: micPresetCard.modelData.builtin ? Theme.surfaceContainerHighest : Theme.primaryContainer

                                StyledText {
                                    id: micBadgeLabel
                                    anchors.centerIn: parent
                                    text: micPresetCard.modelData.builtin ? root.tr("Заводской") : root.tr("Пользовательский")
                                    font.pixelSize: Theme.fontSizeXSmall - 1
                                    font.weight: Font.Medium
                                    color: micPresetCard.modelData.builtin ? Theme.surfaceVariantText : Theme.primaryText
                                }
                            }

                            // Бейдж активности (Зеленый)
                            Rectangle {
                                id: activeMicBadgeRect
                                visible: micPresetCard.isCurrentActive
                                anchors.verticalCenter: parent.verticalCenter
                                height: 18
                                width: activeMicBadgeLabel.implicitWidth + 8
                                radius: 4
                                color: Theme.primaryContainer

                                StyledText {
                                    id: activeMicBadgeLabel
                                    anchors.centerIn: parent
                                    text: root.tr("Активен")
                                    font.pixelSize: Theme.fontSizeXSmall - 1
                                    font.weight: Font.Bold
                                    color: Theme.onPrimaryContainer
                                }
                            }
                        }

                        Row {
                            id: micActionsRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingS

                            DButton {
                                visible: !micPresetCard.isCurrentActive
                                text: root.tr("Выбрать")
                                iconName: "play_arrow"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.setActiveMicPreset(micPresetCard.modelData.id)
                            }

                            DButton {
                                iconName: micPresetCard.isEditingThis ? "expand_less" : "tune"
                                text: micPresetCard.isEditingThis ? root.tr("Свернуть") : root.tr("Настроить")
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.openMicPresetEditor(micPresetCard.pIdx)
                            }

                            DButton {
                                iconName: "restore"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.resetMicPreset(micPresetCard.pIdx)
                            }

                            DButton {
                                visible: !micPresetCard.modelData.builtin
                                iconName: "delete"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.deleteMicPreset(micPresetCard.pIdx)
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
                            spacing: Theme.spacingS

                            DButton {
                                text: root.tr("Сохранить профиль")
                                iconName: "save"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.saveEditedMicPreset()
                            }

                            DButton {
                                text: root.tr("Настроить в EasyEffects...")
                                iconName: "tune"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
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
                                text: root.tr("Считать из EasyEffects")
                                iconName: "sync"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: {
                                    root.syncFromEEMicProc.command = [root.ctlBin, "mic-eq-sync-ee", micPresetCard.modelData.id];
                                    root.syncFromEEMicProc.running = true;
                                }
                            }

                            DButton {
                                text: micPresetCard.modelData.builtin ? root.tr("Сбросить к заводским") : root.tr("Сбросить в 0 dB")
                                iconName: "restore"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.resetMicPreset(micPresetCard.pIdx)
                            }

                            DButton {
                                text: root.tr("Все в 0 dB")
                                iconName: "restart_alt"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.zeroAllMicBands()
                            }

                            DButton {
                                text: root.tr("Свернуть")
                                iconName: "expand_less"
                                variant: "text"
                                buttonHeight: Theme.buttonHeightS
                                onClicked: root.openMicPresetEditor(micPresetCard.pIdx)
                            }
                        }
                    }
                }
            }
        }
    }

    // Section: Системные аудиоинструменты микрофона
    StyledText {
        width: parent.width
        text: root.tr("Системные аудиоинструменты микрофона")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: root.tr("Для расширенной обработки микрофона (нейросетевое шумоподавление RNNoise, параметрический эквалайзер PipeWire, VST-плагины компрессора) используйте EasyEffects или системный микшер звука.")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Flow {
        spacing: Theme.spacingS
        width: parent.width

        DButton {
            text: root.tr("Открыть EasyEffects (Микрофон)")
            iconName: "tune"
            variant: "filled"
            buttonHeight: Theme.buttonHeightS
            onClicked: {
                Quickshell.execDetached([root.ctlBin, "open-easyeffects"]);
            }
        }

        DButton {
            text: root.tr("Системные настройки звука")
            iconName: "settings_voice"
            variant: "tonal"
            buttonHeight: Theme.buttonHeightS
            onClicked: {
                Quickshell.execDetached(["dms", "ipc", "call", "settings", "openWith", "audio"]);
            }
        }
    }
}
