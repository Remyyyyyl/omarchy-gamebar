import QtQuick

Item {
    id: fb

    property var bar: null
    property real value: 0
    property bool muted: false
    property bool enabled: true
    property color fillColor: bar ? bar.cAccent : "#7aa2f7"
    property int segments: 20
    property real gap: 2

    implicitHeight: 14
    width: 120

    Row {
        anchors.fill: parent
        spacing: fb.gap

        Repeater {
            model: fb.segments

            Rectangle {
                width: (fb.width - fb.gap * (fb.segments - 1)) / fb.segments
                height: fb.height
                radius: 1
                color: {
                    if (!fb.bar) return "transparent"
                    var count = fb.value <= 0 ? 0 : Math.max(1, Math.round(fb.value * fb.segments))
                    var filled = index < count
                    if (!fb.enabled) {
                        return Qt.rgba(fb.bar.cFg.r, fb.bar.cFg.g, fb.bar.cFg.b, filled ? 0.18 : 0.06)
                    }
                    if (fb.muted) {
                        return Qt.rgba(fb.bar.cFg.r, fb.bar.cFg.g, fb.bar.cFg.b, filled ? 0.32 : 0.08)
                    }
                    return filled ? fb.fillColor : Qt.rgba(fb.bar.cFg.r, fb.bar.cFg.g, fb.bar.cFg.b, 0.12)
                }
            }
        }
    }
}
