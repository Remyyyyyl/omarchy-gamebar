import QtQuick
import qs.Commons as Commons
import qs.Ui
import "../lib/Glyphs.js" as Glyphs

BorderSurface {
    id: card

    property var bar: null
    readonly property bool hasFocus: bar !== null && bar.focusedId.indexOf("spotify.") === 0
    readonly property var player: bar !== null ? bar.spotifyPlayer : null

    color: bar.cWidgetBg
    radius: bar.cardRadius
    borderSpec: Commons.Border.flat(hasFocus ? bar.cBorderActive : bar.cBorderIdle, 1)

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
            text: Glyphs.spotify
            color: card.hasFocus ? card.bar.cAccent : card.bar.cFg
            opacity: card.hasFocus ? 1 : 0.75
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.left: titleGlyph.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: "spotify"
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
        visible: card.player !== null && String(card.player.identity || "") !== ""
        text: card.player ? String(card.player.identity || "").toLowerCase() : ""
        color: card.bar.cMuted
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.caption
    }

    Loader {
        anchors.fill: parent
        active: card.player !== null
        sourceComponent: playerContent
    }

    Component {
        id: playerContent

        Item {
            anchors.fill: parent

            BorderSurface {
                id: cover
                x: 16
                y: 46
                width: 96
                height: 96
                radius: 6
                color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.05)
                borderSpec: Commons.Border.flat(card.bar.cBorderIdle, 1)
                clip: true

                Image {
                    id: coverImage
                    anchors.fill: parent
                    anchors.margins: 1
                    source: card.player ? (card.player.trackArtUrl || "") : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 192
                    sourceSize.height: 192
                    cache: true
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: coverImage.status !== Image.Ready
                    text: Glyphs.music
                    color: card.bar.cMuted
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.display
                }
            }

            Text {
                x: 126
                y: 48
                width: 314
                height: 20
                text: card.player ? (card.player.trackTitle || "Sin título") : ""
                elide: Text.ElideRight
                color: card.bar.cBright
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.title
                font.weight: Font.DemiBold
            }

            Text {
                x: 126
                y: 70
                width: 314
                height: 18
                text: card.player ? (card.player.trackArtist || card.player.identity || "") : ""
                elide: Text.ElideRight
                color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.75)
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.body
            }

            MeterBar {
                x: 126
                y: 99
                width: 190
                height: 3
                bar: card.bar
                value: card.bar.spotifyProgress
                fillColor: card.bar.cAccent
            }

            Text {
                x: 324
                y: 92
                width: 116
                height: 16
                horizontalAlignment: Text.AlignRight
                text: card.bar.formatTime(card.bar.spotifyPosition) + " / " + card.bar.formatTime(card.bar.spotifyLength)
                color: card.bar.cMuted
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.caption
            }

            GBIconButton {
                x: 126
                y: 116
                width: 44
                height: 36
                bar: card.bar
                focusId: "spotify.prev"
                glyph: Glyphs.prev
                glyphSize: 12
                enabled: card.player !== null && !!card.player.canGoPrevious
                onClicked: card.bar.mediaPrev()
            }

            GBIconButton {
                x: 176
                y: 116
                width: 48
                height: 36
                bar: card.bar
                focusId: "spotify.play"
                glyph: card.player && card.player.isPlaying ? Glyphs.pause : Glyphs.play
                glyphSize: 13
                accent: true
                enabled: card.player !== null && !!card.player.canTogglePlaying
                onClicked: card.bar.mediaToggle()
            }

            GBIconButton {
                x: 230
                y: 116
                width: 44
                height: 36
                bar: card.bar
                focusId: "spotify.next"
                glyph: Glyphs.next
                glyphSize: 12
                enabled: card.player !== null && !!card.player.canGoNext
                onClicked: card.bar.mediaNext()
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: card.player === null

        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 14
            text: Glyphs.music
            color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.28)
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.display
        }

        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 50
            text: "Spotify no está abierto"
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }
    }
}
