import QtQuick

// Zona transparente sobre la cabecera de un widget: arrastrar mueve el widget,
// doble clic lo devuelve a su posición por defecto.
Item {
    id: area

    property var bar: null
    property string widgetId: ""
    property Item target: null

    width: target ? target.width : 100
    height: 40

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        cursorShape: Qt.SizeAllCursor

        onPressed: function(m) {
            if (!area.bar || !area.target) return
            var p = mapToItem(null, m.x, m.y)
            area.bar.beginWidgetDrag(area.widgetId, p.x, p.y)
        }
        onPositionChanged: function(m) {
            if (!pressed) return
            var p = mapToItem(null, m.x, m.y)
            area.bar.moveWidgetDrag(p.x, p.y)
        }
        onReleased: if (area.bar) area.bar.endWidgetDrag()
        onDoubleClicked: if (area.bar) area.bar.resetWidget(area.widgetId)
    }
}
