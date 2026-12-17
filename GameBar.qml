import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.Commons as Commons
import qs.Ui
import "components"
import "lib/Glyphs.js" as Glyphs
import "lib/Palette.js" as Palette

Item {
    id: root

    // ------------------------------------------------------------ plugin API
    property var shell: null
    property var manifest: null
    property string omarchyPath: ""
    property var service: null
    property bool opened: false
    onServiceChanged: if (root.service && root.opened) root.service.setVisible(true)

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || ""
    readonly property string socketPath: root.runtimeDir + "/gsr-replay.sock"
    readonly property string configBase: Quickshell.env("XDG_CONFIG_HOME") || (root.home + "/.config")
    readonly property string pluginDir: {
        if (manifest && manifest.__sourceDir) return String(manifest.__sourceDir)
        var u = String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "")
        try { u = decodeURIComponent(u) } catch (e) {}
        return u
    }
    function pluginPath(rel) {
        var base = root.pluginDir
        if (base.charAt(base.length - 1) === "/") base = base.slice(0, -1)
        return base + "/" + rel
    }

    // ---------------------------------------------------------------- theme
    property var palette: Palette.parse("")
    FileView {
        id: colorsFile
        path: Commons.Color.currentThemePath + "/colors.toml"
        watchChanges: true
        onLoaded: root.palette = Palette.parse(text())
        onFileChanged: reload()
    }
    property string themeSig: String(Commons.Color.accent) + "|" + String(Commons.Color.background)
    onThemeSigChanged: colorsFile.reload()

    readonly property color cBg: Commons.Color.menu.background
    readonly property color cFg: Commons.Color.menu.text
    readonly property color cAccent: Commons.Color.accent
    readonly property color cUrgent: Commons.Color.urgent
    readonly property color cWarning: Commons.Color.warning
    // Texto secundario legible sobre el fondo oscuro (el muted del tema es muy tenue).
    readonly property color cMuted: Qt.rgba(cFg.r, cFg.g, cFg.b, 0.60)
    readonly property color cScrim: Commons.Color.menu.scrim
    readonly property color cWidgetBg: Qt.rgba(cBg.r, cBg.g, cBg.b, 0.94)
    readonly property color cBright: root.palette.bright
    readonly property color cGreen: root.palette.green
    // Mismo radio que las pestañas de workspace de la barra (píldora de 20 px
    // por el 0.32 de PILL_LIMITS.radiusRatio en el tema redondeado).
    readonly property real cardRadius: Commons.Style.cornerRadius > 0
        ? Math.round(Math.max(16, Commons.Style.bar.sizeHorizontal - Commons.Style.space(6)) * 0.32)
        : 0
    readonly property color cBorderIdle: Qt.rgba(cFg.r, cFg.g, cFg.b, 0.25)
    readonly property color cBorderActive: Qt.rgba(cFg.r, cFg.g, cFg.b, 0.45)
    readonly property color cFillSubtle: Qt.rgba(cFg.r, cFg.g, cFg.b, 0.04)
    readonly property color cFillHover: Qt.rgba(cFg.r, cFg.g, cFg.b, 0.08)
    readonly property color cFillPressed: Qt.rgba(cFg.r, cFg.g, cFg.b, 0.14)

    // -------------------------------------------------------------- config
    property string keyboardFocusMode: "exclusive"
    property string configSereinMute: ""
    property string configSereinDeafen: ""
    FileView {
        id: configFile
        path: root.configBase + "/omarchy-gamebar/config.json"
        watchChanges: true
        printErrors: false
        onLoaded: {
            try {
                var cfg = JSON.parse(text())
                root.keyboardFocusMode = cfg.keyboardFocus === "none" ? "none" : "exclusive"
                root.configSereinMute = cfg.sereinMute ? String(cfg.sereinMute) : ""
                root.configSereinDeafen = cfg.sereinDeafen ? String(cfg.sereinDeafen) : ""
            } catch (e) {
                root.keyboardFocusMode = "exclusive"
                root.configSereinMute = ""
                root.configSereinDeafen = ""
            }
        }
        onFileChanged: reload()
        onLoadFailed: {
            root.keyboardFocusMode = "exclusive"
            root.configSereinMute = ""
            root.configSereinDeafen = ""
        }
    }

    // Posiciones de los widgets: layout.json guarda solo lo que el usuario movió.
    property var savedLayout: ({})
    property var widgetPos: ({})
    property string draggingWidget: ""
    property real dragOffsetX: 0
    property real dragOffsetY: 0
    property bool dragMoved: false
    property string pendingLayoutJson: ""
    property bool layoutSaveRequested: false
    FileView {
        id: layoutFile
        path: root.configBase + "/omarchy-gamebar/layout.json"
        watchChanges: true
        printErrors: false
        onLoaded: {
            try {
                var obj = JSON.parse(text())
                if (obj && obj.version === 2 && obj.widgets && typeof obj.widgets === "object" && !Array.isArray(obj.widgets))
                    root.savedLayout = obj.widgets
                else
                    root.savedLayout = ({})
            } catch (e) {
                root.savedLayout = ({})
            }
            if (root.opened) root.ensureLayout()
        }
        onFileChanged: reload()
        onLoadFailed: {
            root.savedLayout = ({})
            if (root.opened) root.ensureLayout()
        }
    }

    // Juegos del menú de Omarchy (los carga bin/gamebar-games)
    property var gamesList: []
    property bool gamesLoading: false
    property string gamesError: ""
    property string pendingGameAction: ""

    // ------------------------------------------------------------- runtime
    property string focusedId: "capture.clip"
    property string lastInput: "keyboard"
    property bool inputBlocked: false
    property int focusVersion: 0
    property var focusTargets: ({})
    property real panelProgress: 0
    property string displayMonitor: Hyprland.focusedMonitor && Hyprland.focusedMonitor.name ? Hyprland.focusedMonitor.name : "HDMI-A-1"

    // Stats / capture
    property var stats: ({})
    property bool replayRunning: false
    property real replayUptime: 0
    property bool recActive: false
    property real recElapsed: 0
    property bool recBusy: false
    property bool clipBusy: false
    property bool bufferStarting: false
    property bool clipSweepActive: false
    property real clipSweep: 0
    property string pendingCapture: ""

    // Audio
    property real outVolume: 0.6
    property bool outMuted: false
    property real micVolume: 1.0
    property bool micMuted: false
    property var pendingVolumes: ({})
    property var audioApps: []
    property string audioAppsError: ""
    property bool audioAppsLoading: false
    property int audioAppPending: 0

    // System
    property real brightness: 1.0
    property bool brightnessAvailable: true
    property real pendingBrightness: -1
    property string powerProfile: "balanced"
    property bool nightlight: false
    property bool stayAwake: false
    property bool dnd: false
    property bool lockArmed: false

    // Serein
    property string sereinMuteName: ""
    property string sereinDeafenName: ""
    readonly property bool sereinMuteReady: root.sereinMuteName !== ""
    readonly property bool sereinDeafenReady: root.sereinDeafenName !== ""

    // Status line
    property string statusMessage: ""
    property string statusKind: "info"

    readonly property bool padConnected: root.service !== null ? !!root.service.padConnected : false
    readonly property bool usePadHints: root.padConnected && root.lastInput === "pad"
    onPadConnectedChanged: {
        if (!root.opened) return
        if (root.padConnected) {
            root.lastInput = "pad"
            root.showStatus("Mando conectado", "ok")
        } else {
            root.lastInput = "keyboard"
            root.showStatus("Mando desconectado", "info")
        }
    }

    // Spotify (MPRIS)
    readonly property var spotifyPlayer: {
        var ps = (typeof Mpris !== "undefined" && Mpris.players && Mpris.players.values) ? Mpris.players.values : []
        var match = null
        for (var i = 0; i < ps.length; i++) {
            var p = ps[i]
            var ident = String(p.identity || "") + " " + String(p.desktopEntry || "")
            if (/spotify/i.test(ident)) {
                if (!match || (!match.isPlaying && p.isPlaying)) match = p
            }
        }
        return match
    }
    readonly property real spotifyPosition: root.spotifyPlayer ? Number(root.spotifyPlayer.position || 0) : 0
    readonly property real spotifyLength: root.spotifyPlayer ? Number(root.spotifyPlayer.length || 0) : 0
    readonly property real spotifyProgress: root.spotifyLength > 0 ? Math.max(0, Math.min(1, root.spotifyPosition / root.spotifyLength)) : 0
    onSpotifyPlayerChanged: if (root.spotifyPlayer) root.spotifyPlayer.positionChanged()

    Connections {
        target: root.spotifyPlayer
        function onTrackChanged() {
            if (root.spotifyPlayer) root.spotifyPlayer.positionChanged()
        }
    }

    Timer {
        interval: 500
        repeat: true
        running: root.opened && root.spotifyPlayer !== null && !!root.spotifyPlayer.isPlaying
        onTriggered: if (root.spotifyPlayer) root.spotifyPlayer.positionChanged()
    }

    // -------------------------------------------------------------- helpers
    function pad2(n) {
        return n < 10 ? "0" + n : String(n)
    }
    function formatTime(seconds) {
        var s = Math.max(0, Math.floor(Number(seconds) || 0))
        var m = Math.floor(s / 60)
        var r = s % 60
        return m + ":" + pad2(r)
    }
    Component.onCompleted: {
        Hyprland.refreshMonitors()
    }

    // ------------------------------------------------------ widget layout
    readonly property var widgetSpecs: ({
        capture: { w: 456, h: 316 },
        spotify: { w: 456, h: 180 },
        games: { w: 456, h: 326 },
        system: { w: 456, h: 504 },
        audio: { w: 456, h: 526 },
        performance: { w: 456, h: 192 }
    })
    function screenW() { return overlayWindow.width > 100 ? overlayWindow.width : 1920 }
    function screenH() { return overlayWindow.height > 100 ? overlayWindow.height : 1080 }
    function edgeMargin() { return 8 }
    function topInset() { return (Commons.Style.bar.sizeHorizontal || 26) + root.edgeMargin() }
    function defaultWidgetPos(id) {
        var W = root.screenW()
        var H = root.screenH()
        var left = root.edgeMargin()
        var top = root.topInset()
        var gap = 8
        var rx = Math.max(left, W - root.edgeMargin() - root.widgetSpecs.system.w)
        if (id === "capture") return { x: left, y: top }
        if (id === "spotify") return { x: left, y: top + 316 + gap }
        if (id === "games") return { x: left, y: top + 316 + gap + 180 + gap }
        if (id === "performance") return { x: left, y: top + 316 + gap + 180 + gap + 326 + gap }
        if (id === "system") return { x: rx, y: top }
        if (id === "audio") return { x: rx, y: top + 504 + gap }
        return { x: left, y: top }
    }
    function clampWidgetPos(id, x, y) {
        var spec = root.widgetSpecs[id]
        if (!spec) return { x: x, y: y }
        var W = root.screenW()
        var H = root.screenH()
        var m = root.edgeMargin()
        return {
            x: Math.max(m, Math.min(W - spec.w - m, x)),
            y: Math.max(root.topInset(), Math.min(H - spec.h - m, y))
        }
    }
    function currentWidgetPos(id) {
        var p = root.widgetPos[id]
        if (!p) p = root.defaultWidgetPos(id)
        return root.clampWidgetPos(id, Number(p.x), Number(p.y))
    }
    function widgetX(id) { return root.currentWidgetPos(id).x }
    function widgetY(id) { return root.currentWidgetPos(id).y }
    function ensureLayout() {
        var next = {}
        for (var id in root.widgetSpecs) {
            var existing = root.widgetPos[id]
            var saved = root.savedLayout ? root.savedLayout[id] : null
            var p = existing
            if (!p && saved && typeof saved.x === "number" && typeof saved.y === "number"
                    && isFinite(saved.x) && isFinite(saved.y))
                p = { x: saved.x, y: saved.y }
            if (!p) p = root.defaultWidgetPos(id)
            next[id] = root.clampWidgetPos(id, Number(p.x), Number(p.y))
        }
        root.widgetPos = next
    }
    function beginWidgetDrag(id, sceneX, sceneY) {
        if (!root.widgetSpecs[id]) return
        var p = root.currentWidgetPos(id)
        root.draggingWidget = id
        root.dragOffsetX = sceneX - p.x
        root.dragOffsetY = sceneY - p.y
        root.dragMoved = false
    }
    function moveWidgetDrag(sceneX, sceneY) {
        var id = root.draggingWidget
        if (!id) return
        var cl = root.clampWidgetPos(id, sceneX - root.dragOffsetX, sceneY - root.dragOffsetY)
        var next = {}
        for (var k in root.widgetPos) next[k] = root.widgetPos[k]
        next[id] = { x: cl.x, y: cl.y }
        root.widgetPos = next
        root.dragMoved = true
    }
    function endWidgetDrag() {
        var id = root.draggingWidget
        if (!id) return
        root.draggingWidget = ""
        var p = root.currentWidgetPos(id)
        var spec = root.widgetSpecs[id]
        var W = root.screenW()
        var H = root.screenH()
        var margin = root.edgeMargin()
        var top = root.topInset()
        var sx = Math.round(p.x / 8) * 8
        var sy = Math.round(p.y / 8) * 8
        if (Math.abs(p.x - margin) <= 12) sx = margin
        if (Math.abs(p.x - (W - margin - spec.w)) <= 12) sx = W - margin - spec.w
        if (Math.abs(p.y - top) <= 12) sy = top
        if (Math.abs(p.y - (H - margin - spec.h)) <= 12) sy = H - margin - spec.h
        var cl = root.clampWidgetPos(id, sx, sy)
        var next = {}
        for (var k in root.widgetPos) next[k] = root.widgetPos[k]
        next[id] = { x: cl.x, y: cl.y }
        root.widgetPos = next
        if (root.dragMoved) root.saveLayout()
        root.dragMoved = false
    }
    function resetWidget(id) {
        if (!root.widgetSpecs[id]) return
        var next = {}
        for (var k in root.widgetPos) next[k] = root.widgetPos[k]
        next[id] = root.defaultWidgetPos(id)
        root.widgetPos = next
        root.saveLayout()
        root.showStatus("Widget restablecido", "info")
    }
    function saveLayout() {
        var widgets = {}
        for (var id in root.widgetSpecs) {
            var p = root.currentWidgetPos(id)
            widgets[id] = { x: Math.round(p.x), y: Math.round(p.y) }
        }
        root.startLayoutSave(JSON.stringify({ version: 2, widgets: widgets }))
    }
    function startLayoutSave(payload) {
        if (layoutProc.running) {
            root.pendingLayoutJson = payload
            root.layoutSaveRequested = true
            return
        }
        layoutProc.command = ["python3", root.pluginPath("bin/gamebar-layout"), "save", payload]
        layoutProc.running = true
    }
    Process {
        id: layoutProc
        stdout: StdioCollector { id: layoutOut; waitForEnd: true }
        stderr: StdioCollector { id: layoutErr; waitForEnd: true }
        onExited: function(code) {
            if (code !== 0) console.warn("gamebar-layout:", String(layoutErr.text || ""))
            if (root.layoutSaveRequested) {
                var next = root.pendingLayoutJson
                root.layoutSaveRequested = false
                root.pendingLayoutJson = ""
                root.startLayoutSave(next)
            }
        }
    }

    // --------------------------------------------------------------- games
    function refreshGames() {
        if (root.gamesLoading) return
        root.gamesLoading = true
        root.runRead(["python3", root.pluginPath("bin/gamebar-games")], function(code, out) {
            root.gamesLoading = false
            if (code !== 0) {
                root.gamesError = "no disponible"
                return
            }
            try {
                var list = JSON.parse(out)
                if (Array.isArray(list)) {
                    root.gamesList = list.filter(function(g) { return g && g.action && typeof g.action === "string" })
                    root.gamesError = ""
                } else {
                    root.gamesError = "respuesta inválida"
                }
            } catch (e) {
                root.gamesError = "respuesta inválida"
            }
        })
    }
    function launchGame(index) {
        if (index < 0 || index >= root.gamesList.length) return
        var g = root.gamesList[index]
        if (!g || !g.action) return
        root.pendingGameAction = String(g.action)
        root.dismiss()
        gameLaunchTimer.restart()
    }
    Timer {
        id: gameLaunchTimer
        interval: 220
        repeat: false
        onTriggered: {
            var action = root.pendingGameAction
            root.pendingGameAction = ""
            if (action !== "") root.runCmd(["setsid", "-f", "bash", "-lc", action])
        }
    }

    // -------------------------------------------------------- focus registry
    function registerFocus(id, item) {
        if (!id || !item) return
        root.focusTargets[id] = item
        root.focusVersion++
    }
    function focusFallback() {
        if (root.focusTargets["capture.clip"]) return "capture.clip"
        var keys = Object.keys(root.focusTargets)
        return keys.length > 0 ? keys[0] : "capture.clip"
    }
    readonly property var cardFallbacks: ({
        capture: "capture.clip",
        spotify: "spotify.play",
        games: "games.0",
        system: "system.brightness",
        audio: "audio.mute"
    })
    function cardFallback(card) {
        var pref = root.cardFallbacks[card]
        if (pref && root.focusTargets[pref] !== undefined) return pref
        var keys = Object.keys(root.focusTargets)
        for (var i = 0; i < keys.length; i++) {
            if (String(keys[i]).indexOf(card + ".") === 0) return keys[i]
        }
        return root.focusFallback()
    }
    function unregisterFocus(id) {
        if (root.focusTargets[id] !== undefined) {
            delete root.focusTargets[id]
            root.focusVersion++
            if (root.focusedId === id) {
                var card = String(id).split(".")[0]
                if (card === "audio" && String(id).indexOf("audio.app.") === 0 && root.focusTargets["audio.out"] !== undefined)
                    root.focusedId = "audio.out"
                else
                    root.focusedId = root.cardFallback(card)
            }
        }
    }
    function focusFromMouse(id) {
        if (root.focusTargets[id] !== undefined) root.focusedId = id
    }
    readonly property var navOverrides: ({
        "capture.clip": { "down": "capture.region" },
        "capture.region": { "right": "capture.screen", "up": "capture.clip", "down": "capture.rec" },
        "capture.screen": { "left": "capture.region", "up": "capture.clip", "down": "capture.rec" },
        "capture.rec": { "up": "capture.region", "down": "spotify.play" },
        "spotify.prev": { "right": "spotify.play", "up": "capture.region" },
        "spotify.play": { "left": "spotify.prev", "right": "spotify.next", "up": "capture.rec" },
        "spotify.next": { "left": "spotify.play", "up": "capture.rec" },
        "audio.mute": { "right": "audio.deafen", "down": "audio.out" },
        "audio.deafen": { "left": "audio.mute", "down": "audio.out" },
        "audio.out": { "up": "audio.mute", "down": "audio.mic" },
        "audio.mic": { "up": "audio.out" },
        "system.brightness": { "down": "system.energy" },
        "system.energy": { "up": "system.brightness", "down": "system.night" },
        "system.night": { "up": "system.energy", "down": "system.dnd" },
        "system.dnd": { "up": "system.night", "down": "system.awake" },
        "system.awake": { "up": "system.dnd", "down": "system.lock" },
        "system.lock": { "up": "system.awake" }
    })
    function moveFocus(dir) {
        var curId = root.focusedId
        var cur = root.focusTargets[curId]
        if (!cur || !cur.visible) {
            if (root.focusTargets["capture.clip"]) root.focusedId = "capture.clip"
            return
        }
        var override = root.navOverrides[curId]
        if (override && override[dir] && root.focusTargets[override[dir]]) {
            root.focusedId = override[dir]
            return
        }
        if (curId === "games.0" && dir === "up" && root.focusTargets["spotify.play"]) {
            root.focusedId = "spotify.play"
            return
        }
        var c = cur.mapToItem(null, cur.width / 2, cur.height / 2)
        var bestId = ""
        var bestScore = Infinity
        var ids = Object.keys(root.focusTargets)
        for (var i = 0; i < ids.length; i++) {
            var id = ids[i]
            if (id === curId) continue
            var it = root.focusTargets[id]
            if (!it || !it.visible || it.width <= 0 || it.height <= 0) continue
            var p = it.mapToItem(null, it.width / 2, it.height / 2)
            var dx = p.x - c.x
            var dy = p.y - c.y
            var primary = 0
            var perp = 0
            if (dir === "right") {
                if (dx <= 4) continue
                primary = dx
                perp = Math.abs(dy)
            } else if (dir === "left") {
                if (dx >= -4) continue
                primary = -dx
                perp = Math.abs(dy)
            } else if (dir === "down") {
                if (dy <= 4) continue
                primary = dy
                perp = Math.abs(dx)
            } else if (dir === "up") {
                if (dy >= -4) continue
                primary = -dy
                perp = Math.abs(dx)
            } else {
                continue
            }
            // Keep directional jumps within a narrow cone so a lone control far
            // away (e.g. the bottom-right lock button) is not picked diagonally.
            if (perp > primary * 0.45 + 35) continue
            var score = primary + perp * 1.2
            var sameCard = String(id).split(".")[0] === String(curId).split(".")[0]
            // Entre widgets distintos solo se salta si están cerca (misma
            // columna). Cruzar el centro despejado se hace con LB/RB.
            if (!sameCard && primary > 460) continue
            if (!sameCard) score += 40
            if (score < bestScore) {
                bestScore = score
                bestId = id
            }
        }
        if (bestId !== "") root.focusedId = bestId
    }
    function cycleCard(dir) {
        var order = ["capture", "spotify", "games", "system", "audio"]
        var preferred = {
            capture: "capture.clip",
            spotify: "spotify.play",
            games: "games.0",
            system: "system.brightness",
            audio: "audio.mute"
        }
        var curCard = String(root.focusedId).split(".")[0]
        var idx = order.indexOf(curCard)
        if (idx < 0) idx = 0
        for (var step = 1; step <= order.length; step++) {
            var next = order[(((idx + dir * step) % order.length) + order.length) % order.length]
            var pid = preferred[next]
            if (root.focusTargets[pid]) {
                root.focusedId = pid
                return
            }
            var keys = Object.keys(root.focusTargets)
            for (var k = 0; k < keys.length; k++) {
                if (String(keys[k]).indexOf(next + ".") === 0) {
                    root.focusedId = keys[k]
                    return
                }
            }
        }
    }
    function audioAppKeyFromFocus(id) {
        var s = String(id || "")
        if (s.indexOf("audio.app.") !== 0) return ""
        try { return decodeURIComponent(s.slice(10)) } catch (e) { return "" }
    }
    function adjustFocused(dir) {
        if (root.focusedId === "audio.out") root.adjustVolume("out", dir * 0.05)
        else if (root.focusedId === "audio.mic") root.adjustVolume("mic", dir * 0.05)
        else if (root.focusedId.indexOf("audio.app.") === 0) {
            var appKey = root.audioAppKeyFromFocus(root.focusedId)
            if (appKey !== "") root.adjustAudioApp(appKey, dir * 0.05)
        }
        else if (root.focusedId === "system.brightness") {
            if (root.brightnessAvailable) root.queueBrightness(root.brightness + dir * 0.05)
        } else if (root.focusedId === "system.energy") {
            root.cycleEnergy(dir)
        }
    }
    function activateFocused() {
        if (root.focusTargets[root.focusedId] === undefined) return
        if (root.focusedId.indexOf("games.") === 0) {
            var gi = Number(root.focusedId.slice(6))
            if (isFinite(gi)) root.launchGame(gi)
            return
        }
        if (root.focusedId.indexOf("audio.app.") === 0) {
            var appKey = root.audioAppKeyFromFocus(root.focusedId)
            if (appKey !== "") root.toggleAudioAppMute(appKey)
            return
        }
        switch (root.focusedId) {
        case "capture.clip": root.activateClip(); break
        case "capture.region": root.captureRegion(); break
        case "capture.screen": root.captureFull(); break
        case "capture.rec": root.toggleRecording(); break
        case "spotify.prev": root.mediaPrev(); break
        case "spotify.play": root.mediaToggle(); break
        case "spotify.next": root.mediaNext(); break
        case "audio.out": root.toggleMute("out"); break
        case "audio.mic": root.toggleMute("mic"); break
        case "audio.mute": root.triggerSerein("mute"); break
        case "audio.deafen": root.triggerSerein("deafen"); break
        case "system.energy": root.cycleEnergy(1); break
        case "system.night": root.toggleNight(); break
        case "system.dnd": root.toggleDnd(); break
        case "system.awake": root.toggleAwake(); break
        case "system.lock": root.pressLock(); break
        default: break
        }
    }
    onFocusedIdChanged: {
        if (root.focusedId !== "system.lock") {
            root.lockArmed = false
            lockTimer.stop()
        }
    }

    // --------------------------------------------------------------- status
    function showStatus(message, kind) {
        root.statusMessage = message
        root.statusKind = kind || "info"
        statusTimer.restart()
    }
    Timer {
        id: statusTimer
        interval: 2800
        repeat: false
        onTriggered: root.statusMessage = ""
    }
    Timer {
        id: lockTimer
        interval: 2800
        repeat: false
        onTriggered: root.lockArmed = false
    }
    readonly property string statusGlyph: root.statusKind === "ok" ? Glyphs.check : (root.statusKind === "error" ? Glyphs.warning : Glyphs.info)
    readonly property color statusColor: root.statusKind === "ok" ? root.cGreen : (root.statusKind === "error" ? root.cUrgent : root.cAccent)

    // ------------------------------------------------------ command queues
    property var _cmdQueue: []
    property var _cmdCurrent: null
    property bool cmdActive: false
    function runCmd(argv, cb) {
        root._cmdQueue.push({ argv: argv, cb: cb })
        root._pumpCmd()
    }
    function _pumpCmd() {
        if (root.cmdActive) return
        if (root._cmdQueue.length === 0) {
            root._cmdCurrent = null
            return
        }
        root._cmdCurrent = root._cmdQueue.shift()
        root.cmdActive = true
        execProc.command = root._cmdCurrent.argv
        execProc.running = true
        cmdWatchdog.restart()
        cmdKillFallback.stop()
    }
    Timer {
        id: cmdWatchdog
        interval: 20000
        repeat: false
        onTriggered: {
            if (!root.cmdActive) return
            console.warn("gamebar: comando excedió el tiempo límite")
            try { execProc.signal(15) } catch (e) {}
            cmdKillFallback.restart()
        }
    }
    Timer {
        id: cmdKillFallback
        interval: 1500
        repeat: false
        onTriggered: if (root.cmdActive) { try { execProc.signal(9) } catch (e) {} }
    }
    Process {
        id: execProc
        stdout: StdioCollector { id: execOut; waitForEnd: true }
        stderr: StdioCollector { id: execErr; waitForEnd: true }
        onExited: function(exitCode, exitStatus) {
            cmdWatchdog.stop()
            cmdKillFallback.stop()
            var cur = root._cmdCurrent
            root._cmdCurrent = null
            root.cmdActive = false
            if (cur && typeof cur.cb === "function") {
                try {
                    cur.cb(exitCode, String(execOut.text || ""), String(execErr.text || ""))
                } catch (e) {
                    console.warn("gamebar cmd callback:", e)
                }
            }
            root._pumpCmd()
        }
    }

    property var _readQueue: []
    property var _readCurrent: null
    property bool readActive: false
    function runRead(argv, cb) {
        root._readQueue.push({ argv: argv, cb: cb })
        root._pumpRead()
    }
    function _pumpRead() {
        if (root.readActive) return
        if (root._readQueue.length === 0) {
            root._readCurrent = null
            return
        }
        root._readCurrent = root._readQueue.shift()
        root.readActive = true
        readProc.command = root._readCurrent.argv
        readProc.running = true
        readWatchdog.restart()
        readKillFallback.stop()
    }
    Timer {
        id: readWatchdog
        interval: 5000
        repeat: false
        onTriggered: {
            if (!root.readActive) return
            console.warn("gamebar: lectura excedió el tiempo límite")
            try { readProc.signal(15) } catch (e) {}
            readKillFallback.restart()
        }
    }
    Timer {
        id: readKillFallback
        interval: 1200
        repeat: false
        onTriggered: if (root.readActive) { try { readProc.signal(9) } catch (e) {} }
    }
    Process {
        id: readProc
        stdout: StdioCollector { id: readOut; waitForEnd: true }
        stderr: StdioCollector { id: readErr; waitForEnd: true }
        onExited: function(exitCode, exitStatus) {
            readWatchdog.stop()
            readKillFallback.stop()
            var cur = root._readCurrent
            root._readCurrent = null
            root.readActive = false
            if (cur && typeof cur.cb === "function") {
                try {
                    cur.cb(exitCode, String(readOut.text || ""))
                } catch (e) {
                    console.warn("gamebar read callback:", e)
                }
            }
            root._pumpRead()
        }
    }

    // ----------------------------------------------------- stats / capture
    Process {
        id: statsProc
        command: ["python3", root.pluginPath("bin/gamebar-stats")]
        running: false
        stdout: SplitParser { onRead: function(line) { root.handleStatsLine(line) } }
        stderr: SplitParser { onRead: function(line) { console.warn("gamebar-stats:", line) } }
        onExited: function(exitCode) {
            if (root.opened) statsRestartTimer.restart()
        }
    }
    Timer {
        id: statsRestartTimer
        interval: 1000
        repeat: false
        onTriggered: if (root.opened && !statsProc.running) statsProc.running = true
    }
    function handleStatsLine(line) {
        var obj
        try { obj = JSON.parse(line) } catch (e) { return }
        if (!obj || obj.v !== 1) return
        root.stats = obj
        if (obj.capture) {
            root.replayRunning = !!obj.capture.replay
            root.replayUptime = Number(obj.capture.replay_uptime || 0)
            root.recActive = !!obj.capture.recording
            root.recElapsed = Number(obj.capture.recording_elapsed || 0)
            if (root.bufferStarting && root.replayRunning) {
                root.bufferStarting = false
                bufferWaitTimer.stop()
            }
            if (root.recBusy && root.recTransition === "starting" && root.recActive) {
                root.recBusy = false
                root.recTransition = ""
                recWaitTimer.stop()
            } else if (root.recBusy && root.recTransition === "stopping" && !root.recActive) {
                root.recBusy = false
                root.recTransition = ""
                recWaitTimer.stop()
            }
        }
    }
    NumberAnimation {
        id: clipSweepAnim
        target: root
        property: "clipSweep"
        from: 0
        to: 1
        duration: Commons.Style.duration(420)
        easing.type: Easing.InOutQuad
        onStarted: root.clipSweepActive = true
        onFinished: root.clipSweepActive = false
    }
    function activateClip() {
        if (!root.replayRunning) {
            if (root.bufferStarting) return
            if (root.recActive || root.recBusy) {
                root.showStatus("Búfer en pausa mientras grabas", "info")
                return
            }
            root.toggleBuffer()
            return
        }
        if (root.clipBusy) return
        root.clipBusy = true
        root.runCmd(["gsr-cli", "-ipc", root.socketPath, "save-replay", "30"], function(code, out) {
            root.clipBusy = false
            if (code === 0) {
                var lines = String(out || "").trim().split("\n")
                var file = lines[lines.length - 1] || ""
                var shown = file.split("/").pop()
                root.clipSweep = 0
                clipSweepAnim.restart()
                root.showStatus("Clip de 30 s guardado" + (shown ? " · " + shown : ""), "ok")
            } else {
                root.showStatus("No se pudo guardar el clip", "error")
            }
        })
    }
    function toggleBuffer() {
        if (root.bufferStarting) return
        if (root.recActive || root.recBusy) {
            root.showStatus("Detén la grabación para activar el búfer", "info")
            return
        }
        root.bufferStarting = true
        root.runCmd(["setsid", "-f", root.home + "/.local/bin/gsr-replay-daemon.sh"], function(code) {
            if (code !== 0) {
                root.bufferStarting = false
                root.showStatus("No se pudo activar el búfer", "error")
                return
            }
            root.showStatus("Activando búfer de repetición…", "info")
            bufferWaitTimer.restart()
        })
    }
    Timer {
        id: bufferWaitTimer
        interval: 2500
        repeat: false
        onTriggered: {
            if (!root.bufferStarting) return
            root.bufferStarting = false
            if (!root.replayRunning) root.showStatus("El búfer de repetición no respondió", "error")
        }
    }
    Timer {
        id: captureTimer
        interval: Commons.Style.reduceMotion ? 120 : 200
        repeat: false
        onTriggered: {
            var mode = root.pendingCapture
            root.pendingCapture = ""
            // Desacoplado de la cola: el selector de región puede tardar lo que
            // el usuario necesite y no debe bloquear las siguientes acciones.
            if (mode === "region") root.runCmd(["setsid", "-f", "omarchy", "capture", "screenshot", "region"])
            else if (mode === "full") root.runCmd(["setsid", "-f", "omarchy", "capture", "screenshot", "fullscreen", "save"])
        }
    }
    function captureRegion() {
        if (root.pendingCapture !== "") return
        root.pendingCapture = "region"
        root.dismiss()
        captureTimer.restart()
    }
    function captureFull() {
        if (root.pendingCapture !== "") return
        root.pendingCapture = "full"
        root.dismiss()
        captureTimer.restart()
    }
    property bool resumeReplayAfterRecording: false
    property string recTransition: ""
    function toggleRecording() {
        if (root.recBusy) return
        if (root.recActive) root.stopRecording()
        else root.startRecording()
    }
    function restartReplay() {
        root.bufferStarting = true
        root.runCmd(["setsid", "-f", root.home + "/.local/bin/gsr-replay-daemon.sh"], function(code) {
            if (code !== 0) {
                root.bufferStarting = false
                root.showStatus("No se pudo reactivar el búfer", "error")
                return
            }
            bufferWaitTimer.restart()
        })
    }
    function startRecording() {
        root.recBusy = true
        root.recTransition = "starting"
        root.resumeReplayAfterRecording = root.replayRunning
        if (root.replayRunning) {
            // gpu-screen-recorder solo admite una instancia estable a la vez en
            // este equipo: el búfer de repetición se pausa antes de grabar.
            root.showStatus("Preparando grabación…", "info")
            root.runCmd(["gsr-cli", "-ipc", root.socketPath, "stop"], function(code) {
                if (code !== 0) {
                    root.recBusy = false
                    root.recTransition = ""
                    root.resumeReplayAfterRecording = false
                    root.showStatus("No se pudo pausar el búfer para grabar", "error")
                    return
                }
                root.replayRunning = false
                root.replayUptime = 0
                recordStartTimer.restart()
            })
        } else {
            root.startRecordingNow()
        }
    }
    function startRecordingNow() {
        root.runCmd(["omarchy", "capture", "screenrecording", "--fullscreen"], function(code) {
            if (code !== 0) {
                root.recBusy = false
                root.recTransition = ""
                root.showStatus("No se pudo iniciar la grabación", "error")
                if (root.resumeReplayAfterRecording) {
                    root.resumeReplayAfterRecording = false
                    root.restartReplay()
                }
                return
            }
            root.showStatus(root.resumeReplayAfterRecording ? "Grabando pantalla · búfer en pausa" : "Grabando pantalla", "ok")
            recWaitTimer.restart()
        })
    }
    function stopRecording() {
        root.recBusy = true
        root.recTransition = "stopping"
        root.runCmd(["omarchy", "capture", "screenrecording", "--stop-recording"], function(code) {
            if (code !== 0) {
                root.recBusy = false
                root.recTransition = ""
                root.showStatus("No se pudo detener la grabación", "error")
                return
            }
            var resume = root.resumeReplayAfterRecording
            root.resumeReplayAfterRecording = false
            root.showStatus(resume ? "Grabación guardada · reactivando búfer" : "Grabación guardada", "ok")
            if (resume) root.restartReplay()
            recWaitTimer.restart()
        })
    }
    Timer {
        id: recWaitTimer
        interval: 2800
        repeat: false
        onTriggered: {
            if (!root.recBusy) return
            var was = root.recTransition
            root.recBusy = false
            root.recTransition = ""
            if (was === "starting" && !root.recActive) {
                root.showStatus("No se pudo confirmar el inicio de la grabación", "error")
                if (root.resumeReplayAfterRecording) {
                    root.resumeReplayAfterRecording = false
                    root.restartReplay()
                }
            } else if (was === "stopping" && root.recActive) {
                root.showStatus("La grabación no se detuvo", "error")
            }
        }
    }

    Timer {
        id: recordStartTimer
        interval: 260
        repeat: false
        onTriggered: root.startRecordingNow()
    }

    // -------------------------------------------------------------- audio
    function parseWpctl(text) {
        var m = /Volume:\s*([0-9.]+)/.exec(String(text || ""))
        if (!m) return null
        var v = parseFloat(m[1])
        if (!isFinite(v)) return null
        return { volume: Math.max(0, Math.min(1, v)), muted: /\[MUTED\]/.test(String(text)) }
    }
    function refreshAudio() {
        root.runRead(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"], function(code, out) {
            if (code !== 0) return
            if (root.pendingVolumes["out"] !== undefined) return
            var p = root.parseWpctl(out)
            if (p) { root.outVolume = p.volume; root.outMuted = p.muted }
        })
        root.runRead(["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"], function(code, out) {
            if (code !== 0) return
            if (root.pendingVolumes["mic"] !== undefined) return
            var p = root.parseWpctl(out)
            if (p) { root.micVolume = p.volume; root.micMuted = p.muted }
        })
        root.refreshAudioApps()
    }
    function volumeTarget(kind) {
        return kind === "out" ? "@DEFAULT_AUDIO_SINK@" : "@DEFAULT_AUDIO_SOURCE@"
    }
    Timer {
        id: volumeTimer
        interval: 90
        repeat: false
        onTriggered: {
            var keys = Object.keys(root.pendingVolumes)
            for (var i = 0; i < keys.length; i++) {
                var kind = keys[i]
                var value = root.pendingVolumes[kind]
                delete root.pendingVolumes[kind]
                if (value === undefined || value === null) continue
                var pct = Math.max(0, Math.min(100, Math.round(value * 100)))
                root.runCmd(["wpctl", "set-volume", root.volumeTarget(kind), pct + "%"])
            }
        }
    }
    function queueVolume(kind, value) {
        value = Math.max(0, Math.min(1, value))
        if (kind === "out") root.outVolume = value
        else root.micVolume = value
        root.pendingVolumes[kind] = value
        if (!volumeTimer.running) volumeTimer.start()
    }
    function unmute(kind) {
        if (kind === "out") {
            if (!root.outMuted) return
            root.outMuted = false
        } else {
            if (!root.micMuted) return
            root.micMuted = false
        }
        root.runCmd(["wpctl", "set-mute", root.volumeTarget(kind), "0"])
    }
    function setVolumeFromFraction(kind, fraction) {
        root.unmute(kind)
        root.queueVolume(kind, fraction)
    }
    function adjustVolume(kind, delta) {
        var cur = kind === "out" ? root.outVolume : root.micVolume
        var next = Math.max(0, Math.min(1, Math.round((cur + delta) * 20) / 20))
        if (delta > 0) root.unmute(kind)
        root.queueVolume(kind, next)
    }
    function toggleMute(kind) {
        var wasMuted = kind === "out" ? root.outMuted : root.micMuted
        var nextMuted = !wasMuted
        if (kind === "out") root.outMuted = nextMuted
        else root.micMuted = nextMuted
        root.runCmd(["wpctl", "set-mute", root.volumeTarget(kind), nextMuted ? "1" : "0"], function(code) {
            if (code !== 0) {
                if (kind === "out") root.outMuted = wasMuted
                else root.micMuted = wasMuted
                root.showStatus("No se pudo cambiar el silencio", "error")
                root.refreshAudio()
                return
            }
            if (kind === "out") root.showStatus(nextMuted ? "Salida silenciada" : "Salida activada", "ok")
            else root.showStatus(nextMuted ? "Micrófono silenciado" : "Micrófono activado", "ok")
        })
    }

    // Apps que están sacando sonido (bin/gamebar-audio)
    function refreshAudioApps() {
        if (!root.opened || root.audioAppsLoading || root.audioAppPending > 0) return
        root.audioAppsLoading = true
        root.runRead(["python3", root.pluginPath("bin/gamebar-audio")], function(code, out) {
            root.audioAppsLoading = false
            if (!root.opened) return
            if (code !== 0) {
                root.audioAppsError = "no disponible"
                return
            }
            try {
                var obj = JSON.parse(String(out || "").trim())
                if (!obj || !Array.isArray(obj.apps)) throw new Error("respuesta inválida")
                var list = []
                for (var i = 0; i < obj.apps.length; i++) {
                    var a = obj.apps[i]
                    if (!a || typeof a !== "object") continue
                    var streams = []
                    if (Array.isArray(a.streams)) {
                        for (var j = 0; j < a.streams.length; j++) {
                            var idx = Number(a.streams[j])
                            if (isFinite(idx) && Math.floor(idx) === idx && idx >= 0) streams.push(idx)
                        }
                    }
                    if (streams.length === 0) continue
                    var vol = Number(a.volume)
                    if (!isFinite(vol)) vol = 0
                    list.push({
                        key: String(a.key !== undefined ? a.key : a.name || ""),
                        name: String(a.name || a.key || "App"),
                        volume: Math.max(0, Math.min(1, vol)),
                        muted: !!a.muted,
                        media: String(a.media || ""),
                        streams: streams
                    })
                }
                root.audioApps = list
                root.audioAppsError = obj.error ? String(obj.error) : ""
            } catch (e) {
                root.audioAppsError = "respuesta inválida"
            }
        })
    }
    Timer {
        id: audioAppsTimer
        interval: 1800
        repeat: true
        running: root.opened
        onTriggered: root.refreshAudioApps()
    }
    function audioAppByKey(key) {
        var list = root.audioApps || []
        for (var i = 0; i < list.length; i++) {
            if (String(list[i].key) === String(key)) return list[i]
        }
        return null
    }
    function updateAudioAppLocal(key, patch) {
        var list = root.audioApps || []
        var next = []
        for (var i = 0; i < list.length; i++) {
            var a = list[i]
            if (String(a.key) === String(key)) {
                next.push({
                    key: a.key,
                    name: a.name,
                    volume: patch.volume !== undefined ? patch.volume : a.volume,
                    muted: patch.muted !== undefined ? patch.muted : a.muted,
                    media: a.media,
                    streams: a.streams
                })
            } else {
                next.push(a)
            }
        }
        root.audioApps = next
    }
    function queueAudioAppCmd(argv) {
        root.audioAppPending++
        root.runCmd(argv, function(code) {
            root.audioAppPending = Math.max(0, root.audioAppPending - 1)
            if (code !== 0) root.showStatus("No se pudo cambiar el audio de la app", "error")
            if (root.audioAppPending === 0 && root.opened) root.refreshAudioApps()
        })
    }
    function applyAudioAppVolume(app, value, unmute) {
        var streams = app.streams || []
        var pct = Math.max(0, Math.min(100, Math.round(value * 100)))
        for (var i = 0; i < streams.length; i++) {
            root.queueAudioAppCmd(["pactl", "set-sink-input-volume", String(streams[i]), pct + "%"])
            if (unmute) root.queueAudioAppCmd(["pactl", "set-sink-input-mute", String(streams[i]), "0"])
        }
    }
    function setAudioAppFraction(key, fraction) {
        var app = root.audioAppByKey(key)
        if (!app) return
        var value = Math.max(0, Math.min(1, Math.round(fraction * 20) / 20))
        var wasMuted = app.muted
        root.updateAudioAppLocal(key, { volume: value, muted: false })
        root.applyAudioAppVolume(app, value, wasMuted)
    }
    function adjustAudioApp(key, delta) {
        var app = root.audioAppByKey(key)
        if (!app) return
        var value = Math.max(0, Math.min(1, Math.round((app.volume + delta) * 20) / 20))
        var unmute = delta > 0 && app.muted
        root.updateAudioAppLocal(key, { volume: value, muted: unmute ? false : app.muted })
        root.applyAudioAppVolume(app, value, unmute)
    }
    function toggleAudioAppMute(key) {
        var app = root.audioAppByKey(key)
        if (!app) return
        var nextMuted = !app.muted
        root.updateAudioAppLocal(key, { muted: nextMuted })
        var streams = app.streams || []
        for (var i = 0; i < streams.length; i++)
            root.queueAudioAppCmd(["pactl", "set-sink-input-mute", String(streams[i]), nextMuted ? "1" : "0"])
        root.showStatus(nextMuted ? "App silenciada" : "App activada", "ok")
    }

    // ------------------------------------------------------------ spotify
    function mediaPrev() {
        if (root.spotifyPlayer && root.spotifyPlayer.canGoPrevious) root.spotifyPlayer.previous()
    }
    function mediaToggle() {
        if (root.spotifyPlayer && root.spotifyPlayer.canTogglePlaying) root.spotifyPlayer.togglePlaying()
    }
    function mediaNext() {
        if (root.spotifyPlayer && root.spotifyPlayer.canGoNext) root.spotifyPlayer.next()
    }

    // ------------------------------------------------------------- system
    function parsePercent(text) {
        var m = /(\d+)\s*%?/.exec(String(text || "").trim())
        return m ? parseInt(m[1], 10) : -1
    }
    property bool brightnessReadBusy: false
    property int brightnessSeq: 0
    property int _brightnessReadSeq: 0
    Process {
        id: brightnessReadProc
        stdout: StdioCollector { id: brightnessReadOut; waitForEnd: true }
        stderr: StdioCollector { id: brightnessReadErr; waitForEnd: true }
        onExited: function(code) {
            brightnessReadWatchdog.stop()
            brightnessReadKill.stop()
            root.brightnessReadBusy = false
            if (root._brightnessReadSeq !== root.brightnessSeq) return
            if (code !== 0) {
                root.brightnessAvailable = false
                return
            }
            var pct = root.parsePercent(String(brightnessReadOut.text || ""))
            if (pct < 1 || pct > 100) {
                root.brightnessAvailable = false
                return
            }
            root.brightnessAvailable = true
            root.brightness = pct / 100
        }
    }
    Timer {
        id: brightnessReadWatchdog
        interval: 6000
        repeat: false
        onTriggered: {
            if (!root.brightnessReadBusy) return
            try { brightnessReadProc.signal(15) } catch (e) {}
            brightnessReadKill.restart()
        }
    }
    Timer {
        id: brightnessReadKill
        interval: 1500
        repeat: false
        onTriggered: if (root.brightnessReadBusy) { try { brightnessReadProc.signal(9) } catch (e) {} }
    }
    function refreshBrightness() {
        if (brightnessReadProc.running) return
        root.brightnessReadBusy = true
        root._brightnessReadSeq = root.brightnessSeq
        brightnessReadProc.command = ["omarchy", "brightness", "display", "--no-osd", "--monitor", root.displayMonitor]
        brightnessReadProc.running = true
        brightnessReadWatchdog.restart()
        brightnessReadKill.stop()
    }
    Timer {
        id: brightnessTimer
        interval: 180
        repeat: false
        onTriggered: {
            var v = root.pendingBrightness
            root.pendingBrightness = -1
            if (v < 0) return
            root.runCmd(["omarchy", "brightness", "display", "--no-osd", "--monitor", root.displayMonitor, Math.round(v * 100) + "%"], function(code) {
                if (code !== 0) {
                    root.showStatus("No se pudo cambiar el brillo", "error")
                    root.refreshBrightness()
                }
            })
        }
    }
    function queueBrightness(value) {
        var v = Math.max(0.01, Math.min(1, value))
        v = Math.round(v * 100) / 100
        root.brightnessSeq++
        root.brightness = v
        root.pendingBrightness = v
        brightnessTimer.restart()
    }
    function profileLabel(key) {
        if (key === "power-saver") return "ahorro"
        if (key === "performance") return "rendimiento"
        return "equilibrado"
    }
    function refreshPower() {
        root.runRead(["powerprofilesctl", "get"], function(code, out) {
            if (code !== 0) return
            var p = String(out || "").trim()
            if (["power-saver", "balanced", "performance"].indexOf(p) >= 0) root.powerProfile = p
        })
    }
    function setPowerProfile(key) {
        if (key === root.powerProfile) return
        var prev = root.powerProfile
        root.powerProfile = key
        root.runCmd(["powerprofilesctl", "set", key], function(code) {
            if (code !== 0) {
                root.powerProfile = prev
                root.showStatus("No se pudo cambiar el perfil de energía", "error")
                root.refreshPower()
                return
            }
            root.showStatus("Energía: " + root.profileLabel(key), "ok")
        })
    }
    function cycleEnergy(dir) {
        var order = ["power-saver", "balanced", "performance"]
        var idx = order.indexOf(root.powerProfile)
        if (idx < 0) idx = 1
        var next = order[(((idx + dir) % order.length) + order.length) % order.length]
        root.setPowerProfile(next)
    }
    function refreshNight() {
        root.runRead(["omarchy", "toggle", "nightlight", "--status"], function(code, out) {
            if (code !== 0) return
            try {
                var obj = JSON.parse(out)
                root.nightlight = !!obj.enabled
            } catch (e) {}
        })
    }
    Timer {
        id: nightSyncTimer
        interval: 550
        repeat: false
        onTriggered: root.refreshNight()
    }
    function toggleNight() {
        var next = !root.nightlight
        root.nightlight = next
        root.runCmd(["omarchy", "toggle", "nightlight"], function(code) {
            if (code !== 0) {
                root.nightlight = !next
                root.showStatus("No se pudo cambiar el modo noche", "error")
                return
            }
            root.showStatus(next ? "Modo noche activado" : "Modo noche desactivado", "ok")
            nightSyncTimer.restart()
        })
    }
    function refreshDnd() {
        root.runRead(["omarchy-shell", "notifications", "isDnd"], function(code, out) {
            if (code !== 0) return
            var s = String(out || "").trim().toLowerCase()
            root.dnd = s === "on" || s === "true" || s === "1"
        })
    }
    function toggleDnd() {
        var next = !root.dnd
        root.dnd = next
        root.runCmd(["omarchy-shell", "notifications", "toggleDnd"], function(code) {
            if (code !== 0) {
                root.dnd = !next
                root.showStatus("No se pudo cambiar No molestar", "error")
                return
            }
            root.showStatus(next ? "No molestar activado" : "No molestar desactivado", "ok")
        })
    }
    function refreshAwake() {
        root.runRead(["omarchy-toggle-idle", "--status"], function(code, out) {
            if (code !== 0) return
            try {
                var obj = JSON.parse(out)
                root.stayAwake = !!obj.enabled
            } catch (e) {}
        })
    }
    function toggleAwake() {
        var next = !root.stayAwake
        root.stayAwake = next
        root.runCmd(["omarchy", "toggle", "idle", next ? "stay-awake" : "allow-idle"], function(code) {
            if (code !== 0) {
                root.stayAwake = !next
                root.showStatus("No se pudo cambiar Mantener despierto", "error")
                return
            }
            root.showStatus(next ? "Mantener despierto activado" : "Mantener despierto desactivado", "ok")
        })
    }
    function pressLock() {
        if (!root.lockArmed) {
            root.lockArmed = true
            lockTimer.restart()
            root.showStatus(root.usePadHints ? "Pulsa A otra vez para confirmar" : "Pulsa Enter otra vez para confirmar", "info")
            return
        }
        root.lockArmed = false
        lockTimer.stop()
        root.showStatus("Bloqueando sesión…", "info")
        root.runCmd(["omarchy", "system", "lock"])
    }

    // ------------------------------------------------------------- serein
    function validShortcutName(name) {
        return /^[A-Za-z0-9_.:-]+$/.test(String(name || ""))
    }
    function refreshSerein() {
        root.runRead(["hyprctl", "globalshortcuts"], function(code, out) {
            if (code !== 0) return
            var mute = ""
            var deafen = ""
            var lines = String(out || "").split("\n")
            for (var i = 0; i < lines.length; i++) {
                var line = lines[i].trim()
                if (!line) continue
                var name = line.split("->")[0].trim()
                if (!root.validShortcutName(name)) continue
                if (name.indexOf(":") < 0) continue
                var low = name.toLowerCase()
                if (low.indexOf("serein") < 0) continue
                if (low.indexOf("deafen") >= 0 && deafen === "") deafen = name
                else if (low.indexOf("mute") >= 0 && mute === "") mute = name
            }
            if (root.configSereinMute !== "" && root.validShortcutName(root.configSereinMute)) mute = root.configSereinMute
            if (root.configSereinDeafen !== "" && root.validShortcutName(root.configSereinDeafen)) deafen = root.configSereinDeafen
            root.sereinMuteName = mute
            root.sereinDeafenName = deafen
        })
    }
    function triggerSerein(which) {
        var name = which === "mute" ? root.sereinMuteName : root.sereinDeafenName
        if (!name || !root.validShortcutName(name)) {
            root.showStatus("Serein no está abierto o faltan sus atajos globales", "error")
            return
        }
        var label = which === "mute" ? "Mute" : "Deafen"
        root.runCmd(["hyprctl", "dispatch", "hl.dsp.global(\"" + name + "\")"], function(code) {
            if (code === 0) root.showStatus(label + " enviado a Serein", "ok")
            else root.showStatus("No se pudo comunicar con Serein", "error")
        })
    }

    // --------------------------------------------------------------- input
    function handlePadEvent(ev) {
        if (!root.opened || !ev) return
        if (root.inputBlocked) return
        root.lastInput = "pad"
        if (ev.a === "nav") root.moveFocus(ev.d)
        else if (ev.a === "accept") root.activateFocused()
        else if (ev.a === "back") root.dismiss()
        else if (ev.a === "lb") root.cycleCard(-1)
        else if (ev.a === "rb") root.cycleCard(1)
        else if (ev.a === "lt") root.adjustFocused(-1)
        else if (ev.a === "rt") root.adjustFocused(1)
    }
    Connections {
        target: root.service
        function onInputEvent(ev) {
            root.handlePadEvent(ev)
        }
    }
    function handleKey(event) {
        if (!root.opened) return
        if (root.inputBlocked) {
            event.accepted = true
            return
        }
        var key = event.key
        var mods = event.modifiers
        var handled = true
        root.lastInput = "keyboard"
        if (key === Qt.Key_Left) root.moveFocus("left")
        else if (key === Qt.Key_Right) root.moveFocus("right")
        else if (key === Qt.Key_Up) root.moveFocus("up")
        else if (key === Qt.Key_Down) root.moveFocus("down")
        else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) root.activateFocused()
        else if (key === Qt.Key_Escape) root.dismiss()
        else if (key === Qt.Key_Tab) root.cycleCard((mods & Qt.ShiftModifier) ? -1 : 1)
        else if (key === Qt.Key_Backtab) root.cycleCard(-1)
        else if (key === Qt.Key_Plus || key === Qt.Key_Equal || key === Qt.Key_PageUp) root.adjustFocused(1)
        else if (key === Qt.Key_Minus || key === Qt.Key_PageDown) root.adjustFocused(-1)
        else handled = false
        if (handled) event.accepted = true
    }

    // ------------------------------------------------------- open / close
    function refreshAll() {
        root.refreshAudio()
        root.refreshBrightness()
        root.refreshPower()
        root.refreshNight()
        root.refreshDnd()
        root.refreshAwake()
        root.refreshSerein()
        root.refreshGames()
        if (root.spotifyPlayer) root.spotifyPlayer.positionChanged()
    }
    function open(payloadJson) {
        root.ensureLayout()
        root._readQueue = []
        root.opened = true
        root.focusedId = "capture.clip"
        root.statusMessage = ""
        root.lockArmed = false
        root.draggingWidget = ""
        root.audioAppPending = 0
        root.lastInput = root.padConnected ? "pad" : "keyboard"
        root.panelProgress = 0
        panelIntro.restart()
        root.inputBlocked = true
        inputBlockTimer.restart()
        root.refreshAll()
        statsProc.running = true
        if (root.service) root.service.setVisible(true)
        Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    }
    function close(arg) {
        if (root.opened) {
            root.opened = false
            root.lockArmed = false
            root.draggingWidget = ""
            root.stats = ({})
            root._readQueue = []
            root.recBusy = false
            root.recTransition = ""
            root.recActive = false
            root.recElapsed = 0
            root.clipBusy = false
            root.bufferStarting = false
            root.audioAppPending = 0
            statsRestartTimer.stop()
            bufferWaitTimer.stop()
            recWaitTimer.stop()
            recordStartTimer.stop()
            statsProc.running = false
            root.panelProgress = 0
        }
        if (root.service) root.service.setVisible(false)
    }
    function dismiss() {
        if (!root.opened) return
        if (root.shell && typeof root.shell.hide === "function") {
            root.shell.hide(String(root.manifest && root.manifest.id ? root.manifest.id : "oscar.gamebar"))
        } else {
            root.close(null)
        }
    }
    function ping() {
        return "pong"
    }
    function getState() {
        var p = root.spotifyPlayer
        return JSON.stringify({
            opened: root.opened,
            focused: root.focusedId,
            message: root.statusMessage,
            messageKind: root.statusKind,
            clipBusy: root.clipBusy,
            sereinMutedName: root.sereinMuteName,
            pad: root.padConnected,
            replay: root.replayRunning,
            replayUptime: root.replayUptime,
            rec: root.recActive,
            recElapsed: root.recElapsed,
            brightness: root.brightness,
            brightnessAvailable: root.brightnessAvailable,
            out: root.outVolume,
            outMuted: root.outMuted,
            mic: root.micVolume,
            micMuted: root.micMuted,
            audioApps: (root.audioApps || []).map(function(a) {
                return { key: a.key, name: a.name, volume: a.volume, muted: a.muted, streams: a.streams }
            }),
            audioAppsError: root.audioAppsError,
            audioAppsLoading: root.audioAppsLoading,
            power: root.powerProfile,
            night: root.nightlight,
            dnd: root.dnd,
            awake: root.stayAwake,
            sereinMute: root.sereinMuteName,
            sereinDeafen: root.sereinDeafenName,
            focusedId: root.focusedId,
            games: root.gamesList.length,
            gamesLoading: root.gamesLoading,
            gamesError: root.gamesError,
            gamesList: root.gamesList.map(function(g) { return g.label || g.id }),
            widgetPositions: root.widgetPos,
            targets: Object.keys(root.focusTargets),
            spotify: p ? {
                title: p.trackTitle,
                artist: p.trackArtist,
                length: p.length,
                position: p.position,
                lengthSupported: p.lengthSupported,
                positionSupported: p.positionSupported,
                canSeek: p.canSeek,
                isPlaying: p.isPlaying,
                playbackState: p.playbackState,
                artUrl: p.trackArtUrl
            } : null
        })
    }
    Component.onDestruction: if (root.service) root.service.setVisible(false)

    Timer {
        id: inputBlockTimer
        interval: 140
        repeat: false
        onTriggered: root.inputBlocked = false
    }
    NumberAnimation {
        id: panelIntro
        target: root
        property: "panelProgress"
        from: 0
        to: 1
        duration: Commons.Style.duration(180)
        easing.type: Easing.Bezier
        easing.bezierCurve: Commons.Style.easeOut
    }

    // ------------------------------------------------------ global shortcut
    GlobalShortcut {
        appid: "oscar.gamebar"
        name: "toggle"
        description: "Toggle omarchy game bar"
        onPressed: {
            if (root.shell && typeof root.shell.toggle === "function") root.shell.toggle("oscar.gamebar", "{}")
            else if (root.opened) root.dismiss()
            else root.open("{}")
        }
    }

    // ------------------------------------------------------------ overlay UI
    OverlayWindow {
        id: overlayWindow
        shown: root.opened
        shownKeyboardFocus: root.keyboardFocusMode === "none" ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "oscar-gamebar"

        // Opacidad simple del 10 % sobre todo el fondo, sin blur. Un clic fuera
        // de los widgets cierra el overlay.
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(root.cBg.r, root.cBg.g, root.cBg.b, 0.10)
            opacity: root.panelProgress
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: root.dismiss()
        }

        Item {
            id: stage
            anchors.fill: parent
            opacity: root.panelProgress

            // Píldora superior: solo avisos transitorios. La hora ya se ve en
            // la barra de Omarchy a través del velo del 10 %.
            BorderSurface {
                id: brandPill
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.topInset()
                width: Math.min(root.screenW() - 40, pillRow.implicitWidth + 32)
                height: 28
                radius: 14
                color: root.cWidgetBg
                borderSpec: Commons.Border.flat(root.cBorderIdle, 1)
                opacity: root.statusMessage !== "" ? 1 : 0
                visible: opacity > 0
                Behavior on opacity {
                    NumberAnimation { duration: Commons.Style.duration(140); easing.type: Easing.OutQuad }
                }

                Row {
                    id: pillRow
                    anchors.centerIn: parent
                    spacing: 7

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.statusGlyph
                        color: root.statusColor
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.caption
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, root.screenW() - 96)
                        text: root.statusMessage
                        elide: Text.ElideRight
                        color: root.statusColor
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.body
                    }
                }
            }

            CaptureCard {
                id: captureCard
                x: root.widgetX("capture")
                y: root.widgetY("capture")
                width: 456
                height: 316
                bar: root
            }

            SpotifyCard {
                id: spotifyCard
                x: root.widgetX("spotify")
                y: root.widgetY("spotify")
                width: 456
                height: 180
                bar: root
            }

            GamesCard {
                id: gamesCard
                x: root.widgetX("games")
                y: root.widgetY("games")
                width: 456
                height: 326
                bar: root
            }

            SystemCard {
                id: systemCard
                x: root.widgetX("system")
                y: root.widgetY("system")
                width: 456
                height: 504
                bar: root
            }

            AudioCard {
                id: audioCard
                x: root.widgetX("audio")
                y: root.widgetY("audio")
                width: 456
                height: 526
                bar: root
            }

            PerformanceCard {
                id: performanceCard
                x: root.widgetX("performance")
                y: root.widgetY("performance")
                width: 456
                height: 192
                bar: root
            }

            // Cabeceras arrastrables (encima de cada widget)
            WidgetDragArea { bar: root; widgetId: "capture"; target: captureCard; x: captureCard.x; y: captureCard.y; width: captureCard.width; z: 60 }
            WidgetDragArea { bar: root; widgetId: "spotify"; target: spotifyCard; x: spotifyCard.x; y: spotifyCard.y; width: spotifyCard.width; z: 60 }
            WidgetDragArea { bar: root; widgetId: "games"; target: gamesCard; x: gamesCard.x; y: gamesCard.y; width: gamesCard.width; z: 60 }
            WidgetDragArea { bar: root; widgetId: "system"; target: systemCard; x: systemCard.x; y: systemCard.y; width: systemCard.width; z: 60 }
            WidgetDragArea { bar: root; widgetId: "audio"; target: audioCard; x: audioCard.x; y: audioCard.y; width: audioCard.width; z: 60 }
            WidgetDragArea { bar: root; widgetId: "performance"; target: performanceCard; x: performanceCard.x; y: performanceCard.y; width: performanceCard.width; z: 60 }

        }

        Item {
            id: keyCatcher
            anchors.fill: parent
            focus: root.opened
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: function(event) {
                root.handleKey(event)
            }
        }
    }
}
