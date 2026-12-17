import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property var shell: null
    property var manifest: null
    property string omarchyPath: ""

    property bool overlayVisible: false
    property bool padConnected: false
    property string padName: ""
    property string lastError: ""
    property bool shuttingDown: false

    signal inputEvent(var ev)

    readonly property string pluginId: manifest && manifest.id ? String(manifest.id) : "oscar.gamebar"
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

    function writeCmd(obj) {
        if (!daemon.running) return false
        try {
            return daemon.write(JSON.stringify(obj) + "\n")
        } catch (e) {
            console.warn("gamebar-pad write:", e)
            return false
        }
    }

    function setVisible(visible) {
        root.overlayVisible = !!visible
        if (root.overlayVisible) root.writeCmd({ cmd: "grab", ttl: 5000 })
        else root.writeCmd({ cmd: "release" })
    }

    function handleGuide() {
        if (!root.shell) return
        var id = root.pluginId
        if (typeof root.shell.isPluginOpen === "function" && root.shell.isPluginOpen(id)) {
            root.shell.hide(id)
        } else if (typeof root.shell.toggle === "function") {
            root.shell.toggle(id, "{}")
        }
    }

    function handleLine(line) {
        var obj
        try { obj = JSON.parse(line) } catch (e) { return }
        if (!obj || obj.v !== 1) return
        if (obj.t === "hello") {
            root.padConnected = true
            root.padName = String(obj.pad || "")
            root.lastError = ""
            if (root.overlayVisible) root.writeCmd({ cmd: "grab", ttl: 5000 })
        } else if (obj.t === "pad") {
            root.padConnected = !!obj.connected
            if (obj.pad) root.padName = String(obj.pad)
        } else if (obj.t === "input") {
            if (obj.a === "guide") root.handleGuide()
            else root.inputEvent(obj)
        } else if (obj.t === "error") {
            root.lastError = String(obj.msg || "")
            console.warn("gamebar-pad error:", root.lastError)
        }
    }

    Process {
        id: daemon
        command: ["python3", root.pluginPath("bin/gamebar-pad"), "--exit-with-stdin"]
        stdinEnabled: true
        running: false
        stdout: SplitParser {
            onRead: function(line) { root.handleLine(line) }
        }
        stderr: SplitParser {
            onRead: function(line) { console.warn("gamebar-pad:", line) }
        }
        onExited: function(exitCode, exitStatus) {
            root.padConnected = false
            if (exitCode !== 0 && exitCode !== 143 && exitCode !== 130)
                root.lastError = "daemon terminó con código " + exitCode
            if (!root.shuttingDown) restartTimer.restart()
        }
    }

    Timer {
        id: restartTimer
        interval: 1000
        repeat: false
        onTriggered: if (!root.shuttingDown) daemon.running = true
    }

    Timer {
        id: heartbeat
        interval: 2000
        repeat: true
        running: root.overlayVisible
        onTriggered: root.writeCmd({ cmd: "grab", ttl: 5000 })
    }

    Component.onCompleted: {
        root.shuttingDown = false
        daemon.running = true
    }

    Component.onDestruction: {
        root.shuttingDown = true
        root.writeCmd({ cmd: "quit" })
        heartbeat.stop()
        daemon.running = false
    }
}
