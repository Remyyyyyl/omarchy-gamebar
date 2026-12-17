import QtQuick
import qs.Commons as Commons
import qs.Ui
import "../lib/Glyphs.js" as Glyphs

BorderSurface {
    id: card

    property var bar: null
    readonly property bool hasFocus: bar !== null && bar.focusedId.indexOf("capture.") === 0
    readonly property int marks: bar !== null && bar.replayRunning ? Math.min(30, Math.floor(bar.replayUptime || 0)) : 0

    color: bar.cWidgetBg
    radius: bar.cardRadius
    borderSpec: Commons.Border.flat(hasFocus ? bar.cBorderActive : bar.cBorderIdle, 1)

    // Header: title + live buffer status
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
            text: Glyphs.record
            color: card.hasFocus ? card.bar.cAccent : card.bar.cFg
            opacity: card.hasFocus ? 1 : 0.75
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.left: titleGlyph.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: "captura"
            color: card.hasFocus ? card.bar.cBright : card.bar.cFg
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.title
            font.weight: Font.DemiBold
        }
    }

    Item {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: 16
        anchors.topMargin: 14
        height: 20
        width: bufferRow.width

        Row {
            id: bufferRow
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                radius: 3
                color: card.bar.replayRunning ? card.bar.cGreen : card.bar.cMuted
                opacity: card.bar.bufferStarting ? 0.45 : 1
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    if (card.bar.bufferStarting) return "activando búfer…"
                    if (!card.bar.replayRunning) return "búfer apagado"
                    if (card.marks >= 30) return "búfer listo"
                    return "búfer llenando · " + card.marks + "/30 s"
                }
                color: card.bar.replayRunning ? card.bar.cFg : card.bar.cMuted
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.bodySmall
            }
        }
    }

    // Hero action
    GBButton {
        x: 16
        y: 52
        width: 424
        height: 60
        bar: card.bar
        focusId: "capture.clip"
        primary: true
        glyph: Glyphs.record
        glyphSize: 15
        labelSize: Commons.Style.font.heading
        label: card.bar.bufferStarting ? "Activando búfer…"
            : (card.bar.replayRunning ? "Guardar clip · 30 s"
            : ((card.bar.recActive || card.bar.recBusy) ? "Búfer en pausa" : "Activar búfer"))
        busy: card.bar.clipBusy || card.bar.bufferStarting
        enabled: !(card.bar.clipBusy || card.bar.bufferStarting)
            && !((card.bar.recActive || card.bar.recBusy) && !card.bar.replayRunning)
        onClicked: card.bar.activateClip()
    }

    // Signature: the 30-second replay ruler
    Item {
        id: ruler
        x: 16
        y: 120
        width: 424
        height: 12

        readonly property real markGap: 3

        Row {
            anchors.fill: parent
            spacing: ruler.markGap

            Repeater {
                model: 30

                Rectangle {
                    width: (ruler.width - ruler.markGap * 29) / 30
                    height: ruler.height
                    radius: 2
                    color: {
                        if (card.bar.clipSweepActive && index < card.bar.clipSweep * 30) return card.bar.cGreen
                        if (index < card.marks) return Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.5)
                        return Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.1)
                    }
                }
            }
        }
    }

    // Secondary capture actions
    GBButton {
        x: 16
        y: 156
        width: 208
        height: 56
        bar: card.bar
        focusId: "capture.region"
        glyph: Glyphs.crop
        label: "Región"
        labelSize: Commons.Style.font.title
        onClicked: card.bar.captureRegion()
    }

    GBButton {
        x: 232
        y: 156
        width: 208
        height: 56
        bar: card.bar
        focusId: "capture.screen"
        glyph: Glyphs.expand
        label: "Pantalla completa"
        labelSize: Commons.Style.font.title
        onClicked: card.bar.captureFull()
    }

    // Screen recording
    GBButton {
        x: 16
        y: 228
        width: 424
        height: 56
        bar: card.bar
        focusId: "capture.rec"
        glyph: card.bar.recActive ? Glyphs.stop : Glyphs.record
        danger: card.bar.recActive
        labelSize: Commons.Style.font.title
        label: {
            if (card.bar.recBusy) return card.bar.recActive ? "Deteniendo…" : "Iniciando…"
            if (card.bar.recActive) return "Detener · " + card.bar.formatTime(card.bar.recElapsed)
            return "Grabar pantalla"
        }
        hint: card.bar.recActive ? "" : "ALT+PRINT"
        busy: card.bar.recBusy
        enabled: !card.bar.recBusy
        onClicked: card.bar.toggleRecording()
    }
}
