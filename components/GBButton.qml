import QtQuick
import qs.Commons as Commons
import qs.Ui

BorderSurface {
    id: btn

    property var bar: null
    property string focusId: ""
    property string glyph: ""
    property string label: ""
    property string hint: ""
    property bool primary: false
    property bool danger: false
    property bool busy: false
    property bool enabled: true
    property real labelSize: Commons.Style.font.title
    property real glyphSize: Commons.Style.font.title

    signal clicked()

    readonly property bool focused: bar !== null && bar.focusedId === focusId
    readonly property bool hovered: mouse.containsMouse && enabled
    readonly property bool down: mouse.pressed && enabled

    readonly property color textColor: {
        if (!enabled) return bar.cMuted
        if (primary) return bar.cBg
        if (danger) return bar.cUrgent
        if (focused) return bar.cAccent
        return bar.cFg
    }
    readonly property color subColor: {
        if (!enabled) return Qt.rgba(bar.cMuted.r, bar.cMuted.g, bar.cMuted.b, 0.65)
        if (primary) return Qt.rgba(bar.cBg.r, bar.cBg.g, bar.cBg.b, 0.72)
        return Qt.rgba(bar.cFg.r, bar.cFg.g, bar.cFg.b, 0.5)
    }

    radius: Math.max(4, Commons.Style.cornerRadius - 4)

    color: {
        if (primary) {
            if (!enabled) return Qt.rgba(bar.cFg.r, bar.cFg.g, bar.cFg.b, 0.06)
            if (down) return Qt.lighter(bar.cAccent, 1.12)
            if (hovered) return Qt.lighter(bar.cAccent, 1.06)
            return bar.cAccent
        }
        if (danger) {
            if (down) return Qt.rgba(bar.cUrgent.r, bar.cUrgent.g, bar.cUrgent.b, 0.2)
            if (focused || hovered) return Qt.rgba(bar.cUrgent.r, bar.cUrgent.g, bar.cUrgent.b, 0.12)
            return Qt.rgba(bar.cUrgent.r, bar.cUrgent.g, bar.cUrgent.b, 0.06)
        }
        if (!enabled) return "transparent"
        if (down) return bar.cFillPressed
        if (focused) return bar.cFillHover
        if (hovered) return bar.cFillSubtle
        return "transparent"
    }

    borderSpec: {
        if (primary) {
            if (!enabled) return Commons.Border.flat(bar.cBorderIdle, 1)
            if (focused) return Commons.Border.flat(bar.cBright, 2)
            return Commons.Border.flat(Qt.rgba(bar.cAccent.r, bar.cAccent.g, bar.cAccent.b, 0), 0)
        }
        if (!enabled) return Commons.Border.flat(Qt.rgba(bar.cFg.r, bar.cFg.g, bar.cFg.b, 0.12), 1)
        if (danger) {
            if (focused) return Commons.Border.flat(bar.cUrgent, 1)
            return Commons.Border.flat(Qt.rgba(bar.cUrgent.r, bar.cUrgent.g, bar.cUrgent.b, 0.55), 1)
        }
        if (focused) return Commons.Border.flat(bar.cAccent, 1)
        if (hovered) return Commons.Border.flat(Qt.rgba(bar.cFg.r, bar.cFg.g, bar.cFg.b, 0.35), 1)
        return Commons.Border.flat(bar.cBorderIdle, 1)
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12

        Text {
            id: hintText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: btn.busy ? "…" : btn.hint
            color: btn.subColor
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.caption
            font.letterSpacing: 0.2
        }

        Row {
            id: leftRow
            anchors.left: parent.left
            anchors.right: hintText.visible ? hintText.left : parent.right
            anchors.rightMargin: hintText.visible ? 8 : 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            clip: true

            Text {
                id: glyphText
                visible: btn.glyph !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: btn.glyph
                color: btn.textColor
                font.family: Commons.Style.font.family
                font.pixelSize: btn.glyphSize
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(0, leftRow.width - (glyphText.visible ? glyphText.implicitWidth + leftRow.spacing : 0)))
                text: btn.label
                elide: Text.ElideRight
                color: btn.textColor
                font.family: Commons.Style.font.family
                font.pixelSize: btn.labelSize
                font.weight: btn.primary || btn.focused ? Font.DemiBold : Font.Normal
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.enabled
        cursorShape: btn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!btn.enabled) return
            if (btn.bar) btn.bar.focusFromMouse(btn.focusId)
            btn.clicked()
        }
    }

    Component.onCompleted: if (bar && focusId !== "") bar.registerFocus(focusId, btn)
    Component.onDestruction: if (bar && focusId !== "") bar.unregisterFocus(focusId)
}
