import QtQuick
import qs.Commons as Commons
import qs.Ui
import "../lib/Glyphs.js" as Glyphs

BorderSurface {
    id: card

    property var bar: null
    readonly property var stats: bar !== null && bar.stats ? bar.stats : ({})

    color: bar.cWidgetBg
    radius: bar.cardRadius
    borderSpec: Commons.Border.flat(bar.cBorderIdle, 1)

    function tempColor(temp) {
        if (temp === null || temp === undefined) return card.bar.cMuted
        if (temp >= 90) return card.bar.cUrgent
        if (temp >= 80) return card.bar.cWarning
        return card.bar.cMuted
    }
    function tempText(temp) {
        if (temp === null || temp === undefined) return "—"
        return Math.round(temp) + "°C"
    }
    function pctText(value) {
        if (value === null || value === undefined) return "—"
        return Math.round(value) + "%"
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
            text: Glyphs.chip
            color: card.bar.cFg
            opacity: 0.75
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.left: titleGlyph.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: "rendimiento"
            color: card.bar.cFg
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.title
            font.weight: Font.DemiBold
        }
    }

    // CPU row
    Item {
        x: 16
        y: 48
        width: 424
        height: 36

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            text: "cpu"
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }
        Text {
            x: 38
            anchors.verticalCenter: parent.verticalCenter
            width: 62
            horizontalAlignment: Text.AlignRight
            text: card.pctText(card.stats.cpu)
            color: card.bar.cBright
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.heading
            font.weight: Font.DemiBold
        }
        Text {
            x: 108
            anchors.verticalCenter: parent.verticalCenter
            width: 100
            text: card.tempText(card.stats.cpu_temp)
            color: card.tempColor(card.stats.cpu_temp)
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }
        MeterBar {
            x: 216
            anchors.verticalCenter: parent.verticalCenter
            width: 208
            height: 4
            bar: card.bar
            value: card.stats.cpu !== null && card.stats.cpu !== undefined ? card.stats.cpu / 100 : 0
            fillColor: card.bar.cAccent
        }
    }

    // GPU row
    Item {
        x: 16
        y: 90
        width: 424
        height: 36

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            text: "gpu"
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }
        Text {
            x: 38
            anchors.verticalCenter: parent.verticalCenter
            width: 62
            horizontalAlignment: Text.AlignRight
            text: card.pctText(card.stats.gpu)
            color: card.bar.cBright
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.heading
            font.weight: Font.DemiBold
        }
        Text {
            x: 108
            anchors.verticalCenter: parent.verticalCenter
            width: 100
            text: {
                var t = card.stats.gpu_temp
                var p = card.stats.gpu_power
                if ((t === null || t === undefined) && (p === null || p === undefined)) return "—"
                var out = card.tempText(t)
                if (p !== null && p !== undefined) out += " · " + Math.round(p) + "W"
                return out
            }
            color: card.tempColor(card.stats.gpu_temp)
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }
        MeterBar {
            x: 216
            anchors.verticalCenter: parent.verticalCenter
            width: 208
            height: 4
            bar: card.bar
            value: card.stats.gpu !== null && card.stats.gpu !== undefined ? card.stats.gpu / 100 : 0
            fillColor: card.bar.cAccent
        }
    }

    // RAM row
    Item {
        x: 16
        y: 132
        width: 424
        height: 36

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            text: "ram"
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }
        Text {
            x: 38
            anchors.verticalCenter: parent.verticalCenter
            width: 62
            horizontalAlignment: Text.AlignRight
            text: card.stats.ram_used !== null && card.stats.ram_used !== undefined ? Number(card.stats.ram_used).toFixed(1) : "—"
            color: card.bar.cBright
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.heading
            font.weight: Font.DemiBold
        }
        Text {
            x: 108
            anchors.verticalCenter: parent.verticalCenter
            width: 100
            text: card.stats.ram_total !== null && card.stats.ram_total !== undefined ? "de " + Number(card.stats.ram_total).toFixed(1) + " GB" : "—"
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }
        MeterBar {
            x: 216
            anchors.verticalCenter: parent.verticalCenter
            width: 208
            height: 4
            bar: card.bar
            value: card.stats.ram_total > 0 ? card.stats.ram_used / card.stats.ram_total : 0
            fillColor: card.bar.cAccent
        }
    }
}
