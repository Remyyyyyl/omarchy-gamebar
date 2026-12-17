import QtQuick
import qs.Commons as Commons
import qs.Ui

Item {
    id: row

    property var bar: null
    property string focusId: ""
    property string kind: "out"
    property string label: ""
    property string glyphOn: ""
    property string glyphOff: ""
    property real value: 0
    property bool muted: false

    readonly property bool focused: bar !== null && bar.focusedId === focusId
    readonly property bool hovered: rowMouse.containsMouse || faderMouse.containsMouse
    property bool startedOnMute: false

    height: 60
    width: parent ? parent.width : 364

    BorderSurface {
        anchors.fill: parent
        radius: 6
        color: row.focused ? row.bar.cFillHover : (row.hovered ? row.bar.cFillSubtle : "transparent")
        borderSpec: row.focused
            ? Commons.Border.flat(row.bar.cAccent, 1)
            : Commons.Border.flat(Qt.rgba(row.bar.cFg.r, row.bar.cFg.g, row.bar.cFg.b, 0), 0)
    }

    Text {
        id: glyphText
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        text: row.muted ? row.glyphOff : row.glyphOn
        color: row.muted ? row.bar.cUrgent : (row.focused ? row.bar.cAccent : row.bar.cFg)
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.heading
    }

    Text {
        anchors.left: glyphText.right
        anchors.leftMargin: 8
        anchors.top: parent.top
        anchors.topMargin: 11
        text: row.label
        color: row.focused ? row.bar.cBright : row.bar.cFg
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.body
        opacity: row.focused ? 1 : 0.85
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.top: parent.top
        anchors.topMargin: 8
        width: 120
        horizontalAlignment: Text.AlignRight
        text: row.muted ? "silen." : Math.round(row.value * 100) + "%"
        color: row.muted ? row.bar.cUrgent : (row.focused ? row.bar.cAccent : row.bar.cBright)
        font.family: Commons.Style.font.family
        font.pixelSize: row.muted ? Commons.Style.font.body : Commons.Style.font.heading
        font.weight: Font.DemiBold
    }

    FaderBar {
        id: fader
        x: 36
        y: 36
        width: row.width - 36 - 12
        height: 14
        bar: row.bar
        value: row.value
        muted: row.muted
        enabled: true
        fillColor: row.bar.cAccent
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: function(mouse) {
            row.bar.focusFromMouse(row.focusId)
            if (mouse.x >= 4 && mouse.x <= 34) {
                row.startedOnMute = true
            } else {
                row.startedOnMute = false
            }
        }
        onClicked: function(mouse) {
            if (row.startedOnMute) row.bar.toggleMute(row.kind)
            row.startedOnMute = false
        }
    }

    MouseArea {
        id: faderMouse
        x: 36
        y: 24
        width: row.width - 36 - 12
        height: 34
        hoverEnabled: true
        cursorShape: Qt.SizeHorCursor
        function apply(mx) {
            var fraction = Math.max(0, Math.min(1, mx / width))
            fraction = Math.round(fraction * 20) / 20
            row.bar.setVolumeFromFraction(row.kind, fraction)
        }
        onPressed: function(mouse) {
            row.bar.focusFromMouse(row.focusId)
            apply(mouse.x)
        }
        onPositionChanged: function(mouse) {
            if (pressed) apply(mouse.x)
        }
    }

    Component.onCompleted: if (bar && focusId !== "") bar.registerFocus(focusId, row)
    Component.onDestruction: if (bar && focusId !== "") bar.unregisterFocus(focusId)
}
