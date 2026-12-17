import QtQuick
import qs.Commons as Commons
import qs.Ui
import "../lib/Glyphs.js" as Glyphs

BorderSurface {
    id: card

    property var bar: null
    readonly property bool hasFocus: bar !== null && bar.focusedId.indexOf("system.") === 0
    readonly property var profiles: [
        { key: "power-saver", label: "ahorro" },
        { key: "balanced", label: "equilibrado" },
        { key: "performance", label: "rendimiento" }
    ]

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
            text: Glyphs.sliders
            color: card.hasFocus ? card.bar.cAccent : card.bar.cFg
            opacity: card.hasFocus ? 1 : 0.75
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.left: titleGlyph.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: "sistema"
            color: card.hasFocus ? card.bar.cBright : card.bar.cFg
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.title
            font.weight: Font.DemiBold
        }
    }

    // Screen brightness (DDC)
    Item {
        id: brightnessRow
        x: 16
        y: 48
        width: 424
        height: 66

        readonly property bool focused: card.bar.focusedId === "system.brightness"
        readonly property bool hovered: bgMouse.containsMouse || faderMouse.containsMouse

        BorderSurface {
            anchors.fill: parent
            radius: 6
            color: brightnessRow.focused ? card.bar.cFillHover : (brightnessRow.hovered ? card.bar.cFillSubtle : "transparent")
            borderSpec: brightnessRow.focused
                ? Commons.Border.flat(card.bar.cAccent, 1)
                : Commons.Border.flat(Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0), 0)
        }

        Text {
            id: bGlyph
            x: 12
            y: 10
            text: Glyphs.sun
            color: !card.bar.brightnessAvailable ? card.bar.cMuted : (brightnessRow.focused ? card.bar.cAccent : card.bar.cFg)
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.body
        }

        Text {
            anchors.left: bGlyph.right
            anchors.leftMargin: 8
            anchors.top: parent.top
            anchors.topMargin: 9
            text: "brillo"
            color: brightnessRow.focused ? card.bar.cBright : card.bar.cFg
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.body
            opacity: brightnessRow.focused ? 1 : 0.85
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.top: parent.top
            anchors.topMargin: 7
            text: card.bar.brightnessAvailable ? Math.round(card.bar.brightness * 100) + "%" : "no disponible"
            color: !card.bar.brightnessAvailable ? card.bar.cMuted : (brightnessRow.focused ? card.bar.cAccent : card.bar.cBright)
            font.family: Commons.Style.font.family
            font.pixelSize: card.bar.brightnessAvailable ? Commons.Style.font.heading : Commons.Style.font.bodySmall
            font.weight: Font.DemiBold
        }

        FaderBar {
            x: 36
            y: 38
            width: 424 - 36 - 12
            height: 14
            bar: card.bar
            value: card.bar.brightness
            muted: false
            enabled: card.bar.brightnessAvailable
            fillColor: card.bar.cAccent
        }

        MouseArea {
            id: bgMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: card.bar.focusFromMouse("system.brightness")
        }

        MouseArea {
            id: faderMouse
            x: 36
            y: 26
            width: 424 - 36 - 12
            height: 36
            hoverEnabled: true
            enabled: card.bar.brightnessAvailable
            cursorShape: Qt.SizeHorCursor
            function apply(mx) {
                var fraction = Math.max(0.01, Math.min(1, mx / width))
                card.bar.queueBrightness(fraction)
            }
            onPressed: function(mouse) {
                card.bar.focusFromMouse("system.brightness")
                apply(mouse.x)
            }
            onPositionChanged: function(mouse) {
                if (pressed) apply(mouse.x)
            }
        }

        Component.onCompleted: if (card.bar) card.bar.registerFocus("system.brightness", brightnessRow)
        Component.onDestruction: if (card.bar) card.bar.unregisterFocus("system.brightness")
    }

    // Power profile segmented control
    Item {
        id: energyBlock
        x: 16
        y: 128
        width: 424
        height: 60

        readonly property bool focused: card.bar.focusedId === "system.energy"

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.top: parent.top
            text: "energía"
            color: energyBlock.focused ? card.bar.cBright : card.bar.cFg
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.body
            opacity: energyBlock.focused ? 1 : 0.85
        }

        BorderSurface {
            x: 0
            y: 24
            width: 424
            height: 36
            radius: 6
            color: energyBlock.focused ? card.bar.cFillHover : "transparent"
            borderSpec: energyBlock.focused
                ? Commons.Border.flat(card.bar.cAccent, 1)
                : Commons.Border.flat(card.bar.cBorderIdle, 1)

            Row {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 2

                Repeater {
                    model: card.profiles

                    Item {
                        required property var modelData
                        readonly property bool selected: card.bar.powerProfile === modelData.key
                        width: (424 - 6 - 2 * 2) / 3
                        height: 30

                        Rectangle {
                            anchors.fill: parent
                            radius: 4
                            color: parent.selected
                                ? Qt.rgba(card.bar.cAccent.r, card.bar.cAccent.g, card.bar.cAccent.b, 0.14)
                                : (segMouse.containsMouse ? card.bar.cFillSubtle : "transparent")
                        }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            color: parent.selected ? card.bar.cAccent : (segMouse.containsMouse ? card.bar.cFg : card.bar.cMuted)
                            font.family: Commons.Style.font.family
                            font.pixelSize: Commons.Style.font.bodySmall
                            font.weight: parent.selected ? Font.DemiBold : Font.Normal
                        }

                        MouseArea {
                            id: segMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                card.bar.focusFromMouse("system.energy")
                                card.bar.setPowerProfile(modelData.key)
                            }
                        }
                    }
                }
            }
        }

        Component.onCompleted: if (card.bar) card.bar.registerFocus("system.energy", energyBlock)
        Component.onDestruction: if (card.bar) card.bar.unregisterFocus("system.energy")
    }

    // Toggle rows
    Repeater {
        model: [
            { id: "system.night", label: "modo noche" },
            { id: "system.dnd", label: "no molestar" },
            { id: "system.awake", label: "mantener despierto" }
        ]

        Item {
            id: toggleRow
            required property var modelData
            required property int index
            readonly property bool focused: card.bar.focusedId === modelData.id
            readonly property bool on: modelData.id === "system.night"
                ? !!card.bar.nightlight
                : (modelData.id === "system.dnd" ? !!card.bar.dnd : !!card.bar.stayAwake)

            x: 16
            y: 204 + index * 50
            width: 424
            height: 46

            BorderSurface {
                anchors.fill: parent
                radius: 6
                color: toggleRow.focused ? card.bar.cFillHover : (toggleMouse.containsMouse ? card.bar.cFillSubtle : "transparent")
                borderSpec: toggleRow.focused
                    ? Commons.Border.flat(card.bar.cAccent, 1)
                    : Commons.Border.flat(Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0), 0)
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: toggleRow.modelData.label
                color: toggleRow.focused ? card.bar.cBright : card.bar.cFg
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.body
                opacity: toggleRow.focused ? 1 : 0.85
            }

            Rectangle {
                id: dot
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                radius: 3
                color: toggleRow.on ? card.bar.cGreen : Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.25)
            }

            Text {
                anchors.right: dot.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: toggleRow.on ? "activado" : "desactivado"
                color: toggleRow.on ? card.bar.cFg : card.bar.cMuted
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.bodySmall
            }

            MouseArea {
                id: toggleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    card.bar.focusFromMouse(toggleRow.modelData.id)
                    card.bar.activateFocused()
                }
            }

            Component.onCompleted: if (card.bar) card.bar.registerFocus(modelData.id, toggleRow)
            Component.onDestruction: if (card.bar) card.bar.unregisterFocus(modelData.id)
        }
    }

    Rectangle {
        x: 16
        y: 424
        width: 424
        height: 1
        color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.12)
    }

    // Lock session (two-step confirmation)
    GBButton {
        x: 16
        y: 440
        width: 424
        height: 48
        bar: card.bar
        focusId: "system.lock"
        glyph: Glyphs.lock
        danger: card.bar.lockArmed
        label: card.bar.lockArmed
            ? (card.bar.usePadHints ? "¿Bloquear? · pulsa A otra vez" : "¿Bloquear? · pulsa Enter otra vez")
            : "bloquear sesión"
        labelSize: Commons.Style.font.title
        onClicked: card.bar.pressLock()
    }
}
