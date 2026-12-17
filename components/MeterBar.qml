import QtQuick

Item {
    id: meter

    property var bar: null
    property real value: 0
    property color fillColor: bar ? bar.cAccent : "#7aa2f7"

    implicitHeight: 4
    height: 4

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(meter.bar.cFg.r, meter.bar.cFg.g, meter.bar.cFg.b, 0.12)
    }

    Rectangle {
        width: Math.max(0, Math.min(1, meter.value)) * meter.width
        height: parent.height
        radius: height / 2
        color: meter.fillColor

        Behavior on width {
            NumberAnimation { duration: 240; easing.type: Easing.Linear }
        }
    }
}
