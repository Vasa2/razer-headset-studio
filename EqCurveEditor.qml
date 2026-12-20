import QtQuick
import qs.Common
import qs.DCommon.Widgets

Rectangle {
    id: editorRoot

    property var bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property var freqLabels: ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    property real minDb: -9.0
    property real maxDb: 6.0
    property bool integerMode: true
    property real topY: 16
    property real trackHeight: 74
    property bool repaintEnabled: true
    property bool showBackground: true
    property color zeroLineColor: showBackground ? Theme.surfaceContainerHigh : Theme.surfaceTextAlpha
    property real zeroLineOpacity: showBackground ? 0.6 : 0.3
    property color trackLineColor: showBackground ? Theme.surfaceContainer : Theme.surfaceContainerHighest
    property real trackLineOpacity: showBackground ? 0.8 : 0.6

    signal bandEdited(int bandIndex, real dbVal)
    signal editingReleased()

    readonly property real rangeDb: Math.max(1.0, maxDb - minDb)
    readonly property real zeroY: topY + trackHeight * (maxDb / rangeDb)

    radius: showBackground ? Theme.cornerRadius : 0
    color: showBackground ? Theme.surfaceContainerHighest : "transparent"
    clip: showBackground
    implicitHeight: showBackground ? 140 : 120
    height: implicitHeight

    function requestCurvePaint() {
        if (repaintEnabled && width > 0 && height > 0) {
            curveCanvas.requestPaint();
        }
    }

    function _bandAt(idx) {
        if (!bands || idx < 0 || idx >= bands.length)
            return 0.0;
        const v = Number(bands[idx]);
        return isNaN(v) ? 0.0 : v;
    }

    function _quantizeDb(rawDb) {
        const clamped = Math.max(minDb, Math.min(maxDb, rawDb));
        return integerMode ? Math.round(clamped) : (Math.round(clamped * 2.0) / 2.0);
    }

    function _formatDb(val) {
        const prefix = val > 0 ? "+" : "";
        if (integerMode)
            return prefix + Math.round(val);
        return prefix + ((val % 1 === 0) ? val : Number(val).toFixed(1));
    }

    onBandsChanged: requestCurvePaint()
    onMinDbChanged: requestCurvePaint()
    onMaxDbChanged: requestCurvePaint()
    onRepaintEnabledChanged: {
        if (repaintEnabled)
            requestCurvePaint();
    }
    onWidthChanged: requestCurvePaint()
    onHeightChanged: requestCurvePaint()

    Connections {
        target: Theme
        function onPrimaryChanged() {
            editorRoot.requestCurvePaint();
        }
    }

    Rectangle {
        x: 0
        y: editorRoot.zeroY
        width: parent.width
        height: 1
        color: editorRoot.zeroLineColor
        opacity: editorRoot.zeroLineOpacity
    }

    StyledText {
        visible: editorRoot.showBackground && Math.abs(editorRoot._bandAt(0)) >= 1.2
        x: 6
        y: editorRoot.zeroY - 12
        text: "0"
        font.pixelSize: Theme.fontSizeXSmall - 1
        color: Theme.surfaceTextAlpha
        opacity: 0.45
    }

    Canvas {
        id: curveCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Threaded

        onPaint: {
            if (!editorRoot.repaintEnabled || width <= 0 || height <= 0)
                return;
            var ctx = getContext("2d");
            ctx.reset();

            var trackH = editorRoot.trackHeight;
            var tY = editorRoot.topY;
            var maxD = editorRoot.maxDb;
            var rng = editorRoot.rangeDb;
            var zY = editorRoot.zeroY;
            var colW = width / 10;

            var pts = [];
            for (var i = 0; i < 10; i++) {
                var db = editorRoot._bandAt(i);
                var px = (i + 0.5) * colW;
                var py = tY + trackH * ((maxD - db) / rng);
                pts.push({ x: px, y: py });
            }

            ctx.beginPath();
            ctx.moveTo(pts[0].x, pts[0].y);

            for (var j = 0; j < pts.length - 1; j++) {
                var p0 = (j > 0) ? pts[j - 1] : pts[0];
                var p1 = pts[j];
                var p2 = pts[j + 1];
                var p3 = (j < pts.length - 2) ? pts[j + 2] : p2;

                var cp1x = p1.x + (p2.x - p0.x) / 6;
                var cp1y = p1.y + (p2.y - p0.y) / 6;
                var cp2x = p2.x - (p3.x - p1.x) / 6;
                var cp2y = p2.y - (p3.y - p1.y) / 6;

                ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, p2.x, p2.y);
            }

            ctx.strokeStyle = Theme.primary;
            ctx.lineWidth = 2.5;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.stroke();

            ctx.lineTo(pts[pts.length - 1].x, zY);
            ctx.lineTo(pts[0].x, zY);
            ctx.closePath();

            var grad = ctx.createLinearGradient(0, tY, 0, tY + trackH);
            grad.addColorStop(0, Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.25));
            grad.addColorStop(1, Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.02));
            ctx.fillStyle = grad;
            ctx.fill();
        }
    }

    Row {
        anchors.fill: parent

        Repeater {
            model: 10

            Item {
                id: colItem
                required property int index
                width: editorRoot.width / 10
                height: editorRoot.height
                activeFocusOnTab: true

                readonly property real bandVal: editorRoot._bandAt(colItem.index)
                readonly property real trackH: editorRoot.trackHeight
                readonly property real tY: editorRoot.topY
                readonly property real stepDb: editorRoot.integerMode ? 1.0 : 0.5

                Keys.onUpPressed: {
                    var next = editorRoot._quantizeDb(colItem.bandVal + colItem.stepDb);
                    editorRoot.bandEdited(colItem.index, next);
                    editorRoot.editingReleased();
                }

                Keys.onDownPressed: {
                    var next = editorRoot._quantizeDb(colItem.bandVal - colItem.stepDb);
                    editorRoot.bandEdited(colItem.index, next);
                    editorRoot.editingReleased();
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_0 || event.key === Qt.Key_Backspace) {
                        editorRoot.bandEdited(colItem.index, 0.0);
                        editorRoot.editingReleased();
                        event.accepted = true;
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: colItem.tY - 4
                    width: 24
                    height: colItem.trackH + 8
                    radius: 12
                    color: Theme.primary
                    opacity: colMouse.containsMouse || colMouse.pressed ? 0.08 : (colItem.activeFocus ? 0.06 : 0.0)
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }

                StyledText {
                    anchors.top: parent.top
                    anchors.topMargin: editorRoot.showBackground ? 2 : 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: editorRoot._formatDb(colItem.bandVal)
                    font.pixelSize: Theme.fontSizeXSmall
                    font.bold: colItem.bandVal !== 0 || colMouse.containsMouse || colMouse.pressed
                    color: (colItem.bandVal !== 0 || colMouse.containsMouse || colMouse.pressed) ? Theme.primary : Theme.surfaceTextAlpha
                }

                Rectangle {
                    x: parent.width / 2 - 1
                    y: colItem.tY
                    width: 2
                    height: colItem.trackH
                    radius: 1
                    color: editorRoot.trackLineColor
                    opacity: editorRoot.trackLineOpacity
                }

                Rectangle {
                    width: (colMouse.containsMouse || colMouse.pressed || colItem.activeFocus) ? 16 : 14
                    height: width
                    radius: width / 2
                    x: parent.width / 2 - width / 2
                    y: colItem.tY + colItem.trackH * ((editorRoot.maxDb - colItem.bandVal) / editorRoot.rangeDb) - height / 2
                    color: Theme.surface
                    border.color: (colItem.activeFocus || colMouse.containsMouse || colMouse.pressed || colItem.bandVal !== 0) ? Theme.primary : Theme.surfaceVariantText
                    border.width: (colItem.activeFocus || colMouse.pressed) ? 2.5 : 2

                    Behavior on width { NumberAnimation { duration: 100 } }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 4
                        height: 4
                        radius: 2
                        color: colItem.bandVal !== 0 ? Theme.primary : Theme.surfaceVariantText
                    }
                }

                StyledText {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: editorRoot.showBackground ? 4 : 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: (editorRoot.freqLabels && colItem.index < editorRoot.freqLabels.length) ? editorRoot.freqLabels[colItem.index] : ""
                    font.pixelSize: editorRoot.showBackground ? (Theme.fontSizeXSmall - 1) : Theme.fontSizeXSmall
                    color: (colMouse.containsMouse || colMouse.pressed) ? Theme.surfaceText : Theme.surfaceVariantText
                }

                MouseArea {
                    id: colMouse
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: editorRoot.showBackground ? 0 : colItem.tY
                    height: editorRoot.showBackground ? parent.height : colItem.trackH
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor

                    function applyMouse(localY) {
                        var my = editorRoot.showBackground ? localY : (localY + colItem.tY);
                        var rawDb = editorRoot.maxDb - ((my - colItem.tY) / colItem.trackH) * editorRoot.rangeDb;
                        editorRoot.bandEdited(colItem.index, editorRoot._quantizeDb(rawDb));
                    }

                    onPositionChanged: mouse => {
                        if (pressed)
                            applyMouse(mouse.y);
                    }

                    onPressed: mouse => {
                        colItem.forceActiveFocus();
                        applyMouse(mouse.y);
                    }

                    onReleased: editorRoot.editingReleased()

                    onDoubleClicked: {
                        editorRoot.bandEdited(colItem.index, 0.0);
                        editorRoot.editingReleased();
                    }
                }
            }
        }
    }
}
