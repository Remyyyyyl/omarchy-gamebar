import QtQuick
import qs.Commons as Commons
import qs.Ui
import "../lib/Glyphs.js" as Glyphs

BorderSurface {
    id: card

    property var bar: null
    readonly property bool hasFocus: bar !== null && bar.focusedId.indexOf("audio.") === 0
    readonly property var apps: bar !== null && bar.audioApps ? bar.audioApps : []
    readonly property int count: apps.length
    readonly property string appsError: bar !== null ? String(bar.audioAppsError || "") : ""
    readonly property bool appsLoading: bar !== null && !!bar.audioAppsLoading
    readonly property int rowHeight: 46
    readonly property int rowGap: 4
    readonly property int rowStride: rowHeight + rowGap
    property real scrollOffset: 0

    // ListModel estable: las actualizaciones de volumen/mute no recrean filas
    // ni pierden el foco mientras la app siga sonando.
    ListModel { id: appsModel }
    function syncModel() {
        var src = card.apps || []
        for (var i = appsModel.count - 1; i >= 0; i--) {
            var oldKey = String(appsModel.get(i).appKey)
            var exists = false
            for (var j = 0; j < src.length; j++) {
                if (String(src[j].key) === oldKey) { exists = true; break }
            }
            if (!exists) appsModel.remove(i)
        }
        for (var k = 0; k < src.length; k++) {
            var a = src[k]
            var key = String(a.key !== undefined ? a.key : a.name || "")
            var name = String(a.name || key || "App")
            var vol = Number(a.volume)
            if (!isFinite(vol)) vol = 0
            vol = Math.max(0, Math.min(1, vol))
            var muted = !!a.muted
            var media = String(a.media || "")
            var pos = -1
            for (var r = 0; r < appsModel.count; r++) {
                if (String(appsModel.get(r).appKey) === key) { pos = r; break }
            }
            if (pos < 0) {
                appsModel.append({
                    appKey: key,
                    appName: name,
                    appVolume: vol,
                    appMuted: muted,
                    appMedia: media
                })
            } else {
                if (pos !== k) appsModel.move(pos, k, 1)
                var row = appsModel.get(k)
                if (row.appKey !== key) appsModel.setProperty(k, "appKey", key)
                if (row.appName !== name) appsModel.setProperty(k, "appName", name)
                if (Number(row.appVolume) !== vol) appsModel.setProperty(k, "appVolume", vol)
                if (!!row.appMuted !== muted) appsModel.setProperty(k, "appMuted", muted)
                if (row.appMedia !== media) appsModel.setProperty(k, "appMedia", media)
            }
        }
    }
    onAppsChanged: syncModel()
    Component.onCompleted: syncModel()

    color: bar.cWidgetBg
    radius: bar.cardRadius
    borderSpec: Commons.Border.flat(hasFocus ? bar.cBorderActive : bar.cBorderIdle, 1)

    function decodeAppKey(focusId) {
        var s = String(focusId || "")
        if (s.indexOf("audio.app.") !== 0) return ""
        try { return decodeURIComponent(s.slice(10)) } catch (e) { return "" }
    }
    readonly property int focusedIndex: {
        if (bar === null) return -1
        var key = decodeAppKey(bar.focusedId)
        if (key === "") return -1
        for (var i = 0; i < apps.length; i++) {
            if (String(apps[i].key) === key) return i
        }
        return -1
    }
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

    // Cabecera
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
            text: Glyphs.volumeUp
            color: card.hasFocus ? card.bar.cAccent : card.bar.cFg
            opacity: card.hasFocus ? 1 : 0.75
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.left: titleGlyph.right
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: "audio"
            color: card.hasFocus ? card.bar.cBright : card.bar.cFg
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.title
            font.weight: Font.DemiBold
        }
    }

    // Serein arriba: botones momentáneos, sin estado propio
    Item {
        x: 16
        y: 42
        width: 424
        height: 16

        Text {
            id: sereinGlyph
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: Glyphs.headphones
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.left: sereinGlyph.right
            anchors.leftMargin: 7
            anchors.verticalCenter: parent.verticalCenter
            text: "serein · chat de voz"
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: card.bar.sereinMuteReady && card.bar.sereinDeafenReady ? "sin estado" : "faltan atajos"
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.caption
        }
    }

    GBButton {
        x: 16
        y: 62
        width: 208
        height: 34
        bar: card.bar
        focusId: "audio.mute"
        glyph: Glyphs.micOff
        label: "Mute"
        labelSize: Commons.Style.font.body
        glyphSize: Commons.Style.font.body
        enabled: card.bar.sereinMuteReady
        onClicked: card.bar.triggerSerein("mute")
    }

    GBButton {
        x: 232
        y: 62
        width: 208
        height: 34
        bar: card.bar
        focusId: "audio.deafen"
        glyph: Glyphs.volumeOff
        label: "Deafen"
        labelSize: Commons.Style.font.body
        glyphSize: Commons.Style.font.body
        enabled: card.bar.sereinDeafenReady
        onClicked: card.bar.triggerSerein("deafen")
    }

    Rectangle {
        x: 16
        y: 104
        width: 424
        height: 1
        color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.12)
    }

    // Sistema: salida y micrófono
    VolumeRow {
        x: 16
        y: 110
        width: 424
        bar: card.bar
        focusId: "audio.out"
        kind: "out"
        label: "salida"
        glyphOn: Glyphs.volumeUp
        glyphOff: Glyphs.volumeOff
        value: card.bar.outVolume
        muted: card.bar.outMuted
    }

    VolumeRow {
        x: 16
        y: 170
        width: 424
        bar: card.bar
        focusId: "audio.mic"
        kind: "mic"
        label: "micrófono"
        glyphOn: Glyphs.mic
        glyphOff: Glyphs.micOff
        value: card.bar.micVolume
        muted: card.bar.micMuted
    }

    Rectangle {
        x: 16
        y: 234
        width: 424
        height: 1
        color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.12)
    }

    // Apps que están sacando sonido
    Item {
        x: 16
        y: 240
        width: 424
        height: 16

        Text {
            id: appsGlyph
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: Glyphs.music
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.left: appsGlyph.right
            anchors.leftMargin: 7
            anchors.verticalCenter: parent.verticalCenter
            text: "apps con sonido"
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: {
                if (card.count > 0) return card.count === 1 ? "1 app" : card.count + " apps"
                if (card.appsLoading) return "buscando…"
                if (card.appsError !== "") return "no disponible"
                return "ninguna"
            }
            color: card.bar.cMuted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.caption
        }
    }

    Item {
        id: listArea
        x: 16
        y: 262
        width: 424
        height: 252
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
                    model: appsModel

                    Item {
                        id: appRow
                        required property string appKey
                        required property string appName
                        required property real appVolume
                        required property bool appMuted
                        required property string appMedia
                        required property int index

                        readonly property string focusId: "audio.app." + encodeURIComponent(appKey)
                        readonly property bool focused: card.bar.focusedId === focusId
                        readonly property bool hovered: rowMouse.containsMouse || faderMouse.containsMouse
                        readonly property bool muted: !!appMuted
                        readonly property real value: {
                            var v = Number(appVolume)
                            return isFinite(v) ? Math.max(0, Math.min(1, v)) : 0
                        }
                        property string registeredFocusId: ""

                        width: listContent.width
                        height: card.rowHeight

                        function syncFocusRegistration() {
                            if (registeredFocusId === focusId) return
                            if (registeredFocusId !== "" && card.bar) card.bar.unregisterFocus(registeredFocusId)
                            registeredFocusId = focusId
                            if (registeredFocusId !== "" && card.bar) card.bar.registerFocus(registeredFocusId, appRow)
                        }
                        Component.onCompleted: syncFocusRegistration()
                        Component.onDestruction: {
                            if (registeredFocusId !== "" && card.bar) card.bar.unregisterFocus(registeredFocusId)
                        }
                        onFocusIdChanged: syncFocusRegistration()

                        BorderSurface {
                            anchors.fill: parent
                            radius: 5
                            color: appRow.focused
                                ? card.bar.cFillHover
                                : (appRow.hovered ? card.bar.cFillSubtle : "transparent")
                            borderSpec: appRow.focused
                                ? Commons.Border.flat(card.bar.cAccent, 1)
                                : Commons.Border.flat(Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0), 0)
                        }

                        Text {
                            id: appGlyph
                            x: 10
                            y: 5
                            width: 20
                            height: 18
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: appRow.muted ? Glyphs.volumeOff : Glyphs.volumeUp
                            color: appRow.muted
                                ? card.bar.cUrgent
                                : (appRow.focused ? card.bar.cAccent : card.bar.cFg)
                            opacity: appRow.focused || appRow.muted ? 1 : 0.75
                            font.family: Commons.Style.font.family
                            font.pixelSize: Commons.Style.font.bodySmall
                        }

                        Text {
                            id: appPct
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            y: 5
                            height: 18
                            width: 64
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                            text: appRow.muted ? "silen." : Math.round(appRow.value * 100) + "%"
                            color: appRow.muted
                                ? card.bar.cUrgent
                                : (appRow.focused ? card.bar.cAccent : card.bar.cBright)
                            font.family: Commons.Style.font.family
                            font.pixelSize: Commons.Style.font.bodySmall
                            font.weight: Font.DemiBold
                        }

                        Text {
                            anchors.left: appGlyph.right
                            anchors.leftMargin: 2
                            anchors.right: appPct.left
                            anchors.rightMargin: 8
                            y: 5
                            height: 18
                            verticalAlignment: Text.AlignVCenter
                            text: appRow.appName !== "" ? appRow.appName : appRow.appKey
                            elide: Text.ElideRight
                            color: appRow.focused ? card.bar.cBright : card.bar.cFg
                            opacity: appRow.focused ? 1 : 0.85
                            font.family: Commons.Style.font.family
                            font.pixelSize: Commons.Style.font.body
                            font.weight: appRow.focused ? Font.DemiBold : Font.Normal
                        }

                        FaderBar {
                            x: 10
                            y: 30
                            width: parent.width - 20
                            height: 10
                            bar: card.bar
                            value: appRow.value
                            muted: appRow.muted
                            enabled: true
                            fillColor: card.bar.cAccent
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: function(mouse) {
                                card.bar.focusFromMouse(appRow.focusId)
                            }
                            onClicked: function(mouse) {
                                if (mouse.y < 26) card.bar.toggleAudioAppMute(appRow.appKey)
                            }
                        }

                        MouseArea {
                            id: faderMouse
                            x: 8
                            y: 26
                            width: parent.width - 16
                            height: 20
                            hoverEnabled: true
                            cursorShape: Qt.SizeHorCursor
                            function apply(mx) {
                                var fraction = Math.max(0, Math.min(1, mx / width))
                                card.bar.setAudioAppFraction(appRow.appKey, fraction)
                            }
                            onPressed: function(mouse) {
                                card.bar.focusFromMouse(appRow.focusId)
                                apply(mouse.x)
                            }
                            onPositionChanged: function(mouse) {
                                if (pressed) apply(mouse.x)
                            }
                        }
                    }
                }
            }
        }

        // Estados vacío / cargando / error
        Column {
            anchors.centerIn: parent
            width: 320
            spacing: 8
            visible: card.count === 0

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: card.appsError !== "" && !card.appsLoading ? Glyphs.warning : Glyphs.music
                color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.28)
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.display
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: {
                    if (card.appsLoading) return "Buscando audio…"
                    if (card.appsError !== "") return "No se pudo leer el audio de las apps"
                    return "Ninguna app está sonando"
                }
                color: card.bar.cMuted
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.bodySmall
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: card.appsError !== "" && !card.appsLoading
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: card.appsError
                color: Qt.rgba(card.bar.cFg.r, card.bar.cFg.g, card.bar.cFg.b, 0.45)
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.caption
            }
        }
    }

    // Indicador de desplazamiento cuando hay más de 5 apps
    Rectangle {
        x: card.width - 10
        y: 262
        width: 3
        height: 252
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
