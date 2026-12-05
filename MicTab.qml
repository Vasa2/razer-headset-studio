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
    property alias sidetoneToggle: sidetoneToggle
    property alias sidetoneSlider: sidetoneSlider
    property alias micNoiseGateToggle: micNoiseGateToggle
    property alias micNoiseGateSlider: micNoiseGateSlider
    property alias micClearVoiceToggle: micClearVoiceToggle
    property alias micNormToggle: micNormToggle
    width: parent ? parent.width : 0
    visible: root.selectedTab === 2
    spacing: Theme.spacingL

    function loadValue() {
        root.reloadTab(tabMic);
    }

    // Section: Самопрослушивание микрофона (Post-DSP Sidetone)
    Rectangle {
        id: sidetoneCard
        width: parent.width
        implicitHeight: stCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outlineVariant

        function loadValue() {
            sidetoneToggle.value = root.loadValue("sidetoneEnabled", false);
            sidetoneSlider.value = root.loadValue("sidetoneLevel", 10);
        }

        Column {
            id: stCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            Row {
                width: parent.width
                spacing: Theme.spacingM

                Column {
                    width: parent.width - sidetoneToggle.width - Theme.spacingM
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        text: root.tr("Самопрослушивание (Post-DSP Sidetone)")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        width: parent.width
                    }

                    StyledText {
                        text: root.tr("Мониторинг собственного голоса в наушниках после всех фильтров в реальном времени")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        width: parent.width
                        wrapMode: Text.WordWrap
                    }
                }

                DToggle {
                    id: sidetoneToggle
                    anchors.verticalCenter: parent.verticalCenter
                    property bool value: root.loadValue("sidetoneEnabled", false)
                    checked: value
                    onValueChanged: checked = value
                    function loadValue() {
                        value = root.loadValue("sidetoneEnabled", false);
                    }
                    onToggled: isChecked => {
                        value = isChecked;
                        checked = isChecked;
                        if (root.isSyncingFromDisk) return;
                        Quickshell.execDetached([root.ctlBin, "sidetone", isChecked ? "on" : "off"]);
                        root.saveSetting("sidetoneEnabled", isChecked);
                    }
                }
            }

            Item {
                width: parent.width
                implicitHeight: sidetoneSlider.implicitHeight
                opacity: sidetoneToggle.checked ? 1.0 : 0.35
                enabled: sidetoneToggle.checked
                Behavior on opacity { NumberAnimation { duration: 150 } }

                DSlider {
                    id: sidetoneSlider
                    width: parent.width
                    minimum: 0
                    maximum: 15
                    unit: " / 15"
                    startIcon: "hearing"
                    wheelEnabled: false
                    upDownKeysStep: false
                    value: root.loadValue("sidetoneLevel", 10)
                    function loadValue() {
                        value = root.loadValue("sidetoneLevel", 10);
                    }
                    onSliderValueChanged: newValue => {
                        value = newValue;
                        if (root.isSyncingFromDisk) return;
                        Quickshell.execDetached([root.ctlBin, "sidetone-vol", String(newValue)]);
                        root.saveSetting("sidetoneLevel", newValue);
                    }
                }
            }
        }
    }

    // Section: Улучшения микрофона (Razer Synapse Style)
    StyledText {
        width: parent.width
        text: root.tr("Улучшения микрофона (Стиль Razer Synapse)")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Medium
        color: Theme.surfaceText
    }

    Rectangle {
        id: micNoiseGateCard
        width: parent.width
        implicitHeight: mgCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outlineVariant

        function loadValue() {
            micNoiseGateToggle.value = root.loadValue("micNoiseGateEnabled", false);
            micNoiseGateSlider.value = root.loadValue("micNoiseGateThreshold", 50);
        }

        Column {
            id: mgCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            Row {
                width: parent.width
                spacing: Theme.spacingM

                Column {
                    width: parent.width - micNoiseGateToggle.width - Theme.spacingM
                    spacing: 2
                    anchors.verticalCenter: parent.verticalCenter

                    StyledText {
                        text: root.tr("Шумовой порог микрофона (Voice Gate)")
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                        width: parent.width
                    }

                    StyledText {
                        text: root.tr("Отсекает фоновый шум, звуки дыхания и щелчки клавиш, когда вы молчите")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        width: parent.width
                        wrapMode: Text.WordWrap
                    }
                }

                DToggle {
                    id: micNoiseGateToggle
                    anchors.verticalCenter: parent.verticalCenter
                    property bool value: root.loadValue("micNoiseGateEnabled", false)
                    checked: value
                    onValueChanged: checked = value
                    function loadValue() {
                        value = root.loadValue("micNoiseGateEnabled", false);
                    }
                    onToggled: isChecked => {
                        value = isChecked;
                        checked = isChecked;
                        if (root.isSyncingFromDisk) return;
                        Quickshell.execDetached([root.ctlBin, "mic-gate", isChecked ? "on" : "off"]);
                        root.saveSetting("micNoiseGateEnabled", isChecked);
                    }
                }
            }

            Item {
                width: parent.width
                implicitHeight: micNoiseGateSlider.implicitHeight
                opacity: micNoiseGateToggle.checked ? 1.0 : 0.35
                enabled: micNoiseGateToggle.checked
                Behavior on opacity { NumberAnimation { duration: 150 } }

                DSlider {
                    id: micNoiseGateSlider
                    width: parent.width
                    minimum: 0
                    maximum: 100
                    unit: " %"
                    startIcon: "tune"
                    wheelEnabled: false
                    upDownKeysStep: false
                    value: root.loadValue("micNoiseGateThreshold", 50)
                    function loadValue() {
                        value = root.loadValue("micNoiseGateThreshold", 50);
                    }
                    onSliderValueChanged: newValue => {
                        value = newValue;
                        if (root.isSyncingFromDisk) return;
                        Quickshell.execDetached([root.ctlBin, "mic-gate-threshold", String(Math.round(newValue))]);
                        root.saveSetting("micNoiseGateThreshold", newValue);
                    }
                }
            }
        }
    }

    Rectangle {
        width: parent.width
        implicitHeight: cvCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outlineVariant

        function loadValue() {
            micClearVoiceToggle.value = root.loadValue("micClearVoiceEnabled", false);
        }

        Row {
            id: cvCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingM

            Column {
                width: parent.width - micClearVoiceToggle.width - Theme.spacingM
                spacing: 2
                anchors.verticalCenter: parent.verticalCenter

                StyledText {
                    text: root.tr("Очистка голоса (AI Clear Voice / RNNoise)")
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    width: parent.width
                }

                StyledText {
                    text: root.tr("Интеллектуальная фильтрация шума вентиляторов, клавиатуры и комнатного эха")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    width: parent.width
                    wrapMode: Text.WordWrap
                }
            }

            DToggle {
                id: micClearVoiceToggle
                anchors.verticalCenter: parent.verticalCenter
                property bool value: root.loadValue("micClearVoiceEnabled", false)
                checked: value
                onValueChanged: checked = value
                function loadValue() {
                    value = root.loadValue("micClearVoiceEnabled", false);
                }
                onToggled: isChecked => {
                    value = isChecked;
                    checked = isChecked;
                    if (root.isSyncingFromDisk) return;
                    Quickshell.execDetached([root.ctlBin, "mic-clarity", isChecked ? "on" : "off"]);
                    root.saveSetting("micClearVoiceEnabled", isChecked);
                }
            }
        }
    }

    Rectangle {
        width: parent.width
        implicitHeight: mnCol.implicitHeight + Theme.spacingM * 2
        height: implicitHeight
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.outlineVariant

        function loadValue() {
            micNormToggle.value = root.loadValue("micNormalizationEnabled", false);
        }

        Row {
            id: mnCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingM

            Column {
                width: parent.width - micNormToggle.width - Theme.spacingM
                spacing: 2
                anchors.verticalCenter: parent.verticalCenter

                StyledText {
                    text: root.tr("Авто-нормализация речи (Mic Normalization)")
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    width: parent.width
                }

                StyledText {
                    text: root.tr("Автоматическое выравнивание громкости тихой и громкой речи без искажений")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    width: parent.width
                    wrapMode: Text.WordWrap
                }
            }

            DToggle {
                id: micNormToggle
                anchors.verticalCenter: parent.verticalCenter
                property bool value: root.loadValue("micNormalizationEnabled", false)
                checked: value
                onValueChanged: checked = value
                function loadValue() {
                    value = root.loadValue("micNormalizationEnabled", false);
                }
                onToggled: isChecked => {
                    value = isChecked;
                    checked = isChecked;
                    if (root.isSyncingFromDisk) return;
                    Quickshell.execDetached([root.ctlBin, "mic-norm", isChecked ? "on" : "off"]);
                    root.saveSetting("micNormalizationEnabled", isChecked);
                }
            }
        }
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

    Row {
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

    // Форма создания нового профиля микрофона
    Rectangle {
        visible: root.isCreatingMicPreset
        width: parent.width
        implicitHeight: createMicCol.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.primary
        border.width: 1

        Column {
            id: createMicCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.spacingM
            spacing: Theme.spacingS

            StyledText {
                text: root.tr("Создание нового профиля микрофона")
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            DTextField {
                id: newMicPresetInput
                width: parent.width
                placeholderText: root.tr("Введите название (например: Стрим, Радио, Подкаст, Теплый голос...)")
                onAccepted: {
                    root.createNewMicPreset(newMicPresetInput.text);
                    newMicPresetInput.text = "";
                }
            }

            Row {
                spacing: Theme.spacingS

                DButton {
                    text: root.tr("Создать и настроить")
                    iconName: "check"
                    variant: "filled"
                    buttonHeight: Theme.buttonHeightS
                    onClicked: {
                        root.createNewMicPreset(newMicPresetInput.text);
                        newMicPresetInput.text = "";
                    }
                }

                DButton {
                    text: root.tr("Отмена")
                    iconName: "close"
                    variant: "tonal"
                    buttonHeight: Theme.buttonHeightS
                    onClicked: {
                        root.isCreatingMicPreset = false;
                        newMicPresetInput.text = "";
                    }
                }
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
                readonly property int pIdx: index
                readonly property bool isCurrentActive: root.isMicPresetActive(modelData.id, modelData.label)
                readonly property bool isEditingThis: root.editingMicIndex === index

                width: parent.width
                implicitHeight: isEditingThis ? (cardMicCol.implicitHeight + Theme.spacingM * 2) : 48
                radius: Theme.cornerRadius
                color: Theme.surfaceContainer
                border.color: isEditingThis ? Theme.primary : (isCurrentActive ? Theme.primary : Theme.surfaceContainerHighest)
                border.width: isEditingThis ? 2 : 1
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
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingS

                            DIcon {
                                name: "mic"
                                size: Theme.fontSizeSmall
                                color: micPresetCard.isCurrentActive ? Theme.primary : Theme.surfaceTextAlpha
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                text: root.tr(modelData.label ? modelData.label : modelData.id)
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.surfaceText
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // Бейдж типа: Заводской или Пользовательский
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                height: 18
                                width: micBadgeLabel.implicitWidth + 8
                                radius: 4
                                color: modelData.builtin ? Theme.surfaceContainerHighest : Theme.primaryContainer

                                StyledText {
                                    id: micBadgeLabel
                                    anchors.centerIn: parent
                                    text: modelData.builtin ? root.tr("Заводской") : root.tr("Пользовательский")
                                    font.pixelSize: Theme.fontSizeXSmall - 1
                                    font.weight: Font.Medium
                                    color: modelData.builtin ? Theme.surfaceVariantText : Theme.primaryText
                                }
                            }

                            // Бейдж активности (Зеленый)
                            Rectangle {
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
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingS

                            DButton {
                                visible: !micPresetCard.isCurrentActive
                                text: root.tr("Выбрать")
                                iconName: "play_arrow"
                                variant: "filled"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.setActiveMicPreset(modelData.id)
                            }

                            DButton {
                                iconName: micPresetCard.isEditingThis ? "expand_less" : "tune"
                                text: micPresetCard.isEditingThis ? root.tr("Свернуть") : root.tr("Настроить")
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.openMicPresetEditor(index)
                            }

                            DButton {
                                iconName: "restore"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.resetMicPreset(index)
                            }

                            DButton {
                                visible: !modelData.builtin
                                iconName: "delete"
                                variant: "tonal"
                                buttonHeight: Theme.buttonHeightXS
                                onClicked: root.deleteMicPreset(index)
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
                                function onBandEdited(bandIndex, dbVal) {
                                    root.setMicBandValue(bandIndex, dbVal);
                                }
                            }

                            Connections {
                                target: root
                                function onMicCanvasRepaintRequested() {
                                    if (micCurveLoader.item) micCurveLoader.item.requestCurvePaint();
                                }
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
                                        root.setActiveMicPreset(modelData.id);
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
                                    root.syncFromEEMicProc.command = [root.ctlBin, "mic-eq-sync-ee", modelData.id];
                                    root.syncFromEEMicProc.running = true;
                                }
                            }

                            DButton {
                                text: modelData.builtin ? root.tr("Сбросить к заводским") : root.tr("Сбросить в 0 dB")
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

    Row {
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
