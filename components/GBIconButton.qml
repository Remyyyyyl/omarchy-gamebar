import QtQuick
import qs.Commons as Commons
import qs.Ui

BorderSurface {
    id: btn

    property var bar: null
    property string focusId: ""
    property string glyph: ""
    property bool enabled: true
    property bool accent: false
    property real glyphSize: Commons.Style.font.title

    signal clicked()

    readonly property bool focused: bar !== null && bar.focusedId === focusId
    readonly property bool hovered: mouse.containsMouse && enabled
    readonly property bool down: mouse.pressed && enabled

    radius: Math.max(4, Commons.Style.cornerRadius - 4)

    color: {
        if (!enabled) return "transparent"
        if (down) return bar.cFillPressed
        if (focused) return bar.cFillHover
        if (hovered) return bar.cFillSubtle
        return "transparent"
    }

    borderSpec: {
        if (!enabled) return Commons.Border.flat(Qt.rgba(bar.cFg.r, bar.cFg.g, bar.cFg.b, 0.12), 1)
        if (focused) return Commons.Border.flat(bar.cAccent, 1)
        if (hovered) return Commons.Border.flat(Qt.rgba(bar.cFg.r, bar.cFg.g, bar.cFg.b, 0.35), 1)
        if (accent) return Commons.Border.flat(Qt.rgba(bar.cAccent.r, bar.cAccent.g, bar.cAccent.b, 0.4), 1)
        return Commons.Border.flat(bar.cBorderIdle, 1)
    }

    Text {
        anchors.centerIn: parent
        text: btn.glyph
        color: !btn.enabled ? bar.cMuted : (btn.focused || btn.accent ? bar.cAccent : bar.cFg)
        font.family: Commons.Style.font.family
        font.pixelSize: btn.glyphSize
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
