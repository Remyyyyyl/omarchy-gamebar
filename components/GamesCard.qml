import QtQuick
import qs.Commons as Commons
import qs.Ui
import "../lib/Glyphs.js" as Glyphs

BorderSurface {
    id: card

    property var bar: null
    readonly property bool hasFocus: bar !== null && bar.focusedId.indexOf("games.") === 0
    readonly property int rowHeight: 32
    readonly property int rowGap: 4
    readonly property int rowStride: rowHeight + rowGap
    readonly property int count: bar !== null && bar.gamesList ? bar.gamesList.length : 0
    readonly property int visibleRows: Math.max(1, Math.floor((listArea.height + rowGap) / rowStride))
    property real scrollOffset: 0
    readonly property int focusedIndex: {
        if (bar === null) return -1
        var id = String(bar.focusedId)
        if (id.indexOf("games.") !== 0) return -1
        var n = Number(id.slice(6))
        return isFinite(n) ? n : -1
    }

    color: bar.cWidgetBg
    radius: bar.cardRadius
    borderSpec: Commons.Border.flat(hasFocus ? bar.cBorderActive : bar.cBorderIdle, 1)

    function ensureVisible(index) {
        if (index < 0) return
        var y = index * rowStride
        var viewH = listArea.height
        var maxOffset = Math.max(0, listContent.height - viewH)
        if (y + rowHeight - scrollOffset > viewH) scrollOffset = y + rowHeight - viewH
        if (y - scrollOffset < 0) scrollOffset = y
        if (scrollOffset > maxOffset) scrollOffset = maxOffset
        if (scrollOffset < 0) scrollOffset = 0
    }
    onFocusedIndexChanged: ensureVisible(focusedIndex)
    onCountChanged: {
        if (scrollOffset > Math.max(0, listContent.height - listArea.height))
            scrollOffset = Math.max(0, listContent.height - listArea.height)
    }

    Item {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.topMargin: 14
        width: 220
        height: 20

        Text {
            id: titleGlyph
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Glyphs.gamepad
            color: card.hasFocus ? card.bar.cAccent : card.bar.cFg
            opacity: card.hasFocus ? 1 : 0.75
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.left: titleGlyph.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: "juegos"
            color: card.hasFocus ? card.bar.cBright : card.bar.cFg
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.title
            font.weight: Font.DemiBold
        }
    }

    Text {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 16
        anchors.topMargin: 14
        height: 20
        verticalAlignment: Text.AlignVCenter
        text: {
            if (card.bar.gamesLoading && card.count === 0) return "cargando…"
            if (card.bar.gamesError !== "" && card.count === 0) return "no disponible"
            if (card.count === 0) return "vacío"
            return card.count === 1 ? "1 entrada" : card.count + " entradas"
        }
        color: card.bar.cMuted
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.caption
    }

    Item {
        id: listArea
        x: 16
        y: 44
        width: 424
        height: 256
        clip: true

        Item {
            id: listContent
            width: listArea.width
            height: card.count > 0 ? card.count * card.rowStride - card.rowGap : 0
            y: -card.scrollOffset

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: card.rowGap

                Repeater {
                    model: card.bar.gamesList

                    Item {
                        id: gameRow
                        required property var modelData
                        required property int index
                        readonly property bool focused: card.bar.focusedId === ("games." + index)

                        width: listContent.width
                        height: card.rowHeight

                        BorderSurface {
                            anchors.fill: parent
                            radius: 5
                            color: gameRow.focused ? card.bar.cFillHover : (rowMouse.containsMouse ? card.bar.cFillSubtle : "transparent")
                            borderSpec: gameRow.focused
                                ? Commons.Border.flat(card.bar.cAccent, 1)
                                : Commons.Border.flat(Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0), 0)
                        }

                        Text {
                            id: gameGlyph
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: gameRow.modelData.icon ? String(gameRow.modelData.icon) : Glyphs.gamepad
                            color: gameRow.focused ? card.bar.cAccent : card.bar.cFg
                            opacity: gameRow.focused ? 1 : 0.7
                            font.family: Commons.Style.font.family
                            font.pixelSize: Commons.Style.font.bodySmall
                        }

                        Text {
                            anchors.left: gameGlyph.right
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: gameRow.modelData.label ? String(gameRow.modelData.label) : String(gameRow.modelData.id || "")
                            elide: Text.ElideRight
                            color: gameRow.focused ? card.bar.cBright : card.bar.cFg
                            font.family: Commons.Style.font.family
                            font.pixelSize: Commons.Style.font.subtitle
                            font.weight: gameRow.focused ? Font.DemiBold : Font.Normal
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                card.bar.focusFromMouse("games." + gameRow.index)
                                card.bar.launchGame(gameRow.index)
                            }
                        }

                        Component.onCompleted: if (card.bar) card.bar.registerFocus("games." + index, gameRow)
                        Component.onDestruction: if (card.bar) card.bar.unregisterFocus("games." + index)
                    }
                }
            }
        }

        // Estados vacío / cargando / error
        Column {
            anchors.centerIn: parent
            spacing: 8
            visible: card.count === 0
            opacity: 0.9

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Glyphs.gamepad
                color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.28)
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.display
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    if (card.bar.gamesLoading) return "Cargando juegos…"
                    if (card.bar.gamesError !== "") return "No se pudo leer el menú de Omarchy"
                    return "Sin juegos visibles en el menú de Omarchy"
                }
                color: card.bar.cMuted
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.bodySmall
            }
        }
    }

    // Indicador de desplazamiento cuando la lista no cabe entera
    Rectangle {
        x: card.width - 10
        y: 44
        width: 3
        height: 256
        radius: 1.5
        color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.08)
        visible: listContent.height > listArea.height

        Rectangle {
            width: parent.width
            height: listContent.height > listArea.height
                ? Math.max(18, listArea.height * listArea.height / listContent.height)
                : 0
            radius: 1.5
            color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.38)
            y: {
                var maxOffset = Math.max(0, listContent.height - listArea.height)
                if (maxOffset <= 0) return 0
                return Math.max(0, Math.min(parent.height - height, (card.scrollOffset / maxOffset) * (parent.height - height)))
            }
        }
    }
}
