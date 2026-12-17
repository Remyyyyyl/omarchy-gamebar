.pragma library

// Reads extra semantic roles from the active theme's colors.toml. The shell's
// Color singleton exposes foreground/background/accent/urgent/warning/muted;
// the green used for success states comes from here, with sane fallbacks.
function parse(raw) {
  var out = {
    green: "#9ece6a",
    bright: "#c0caf5",
    magenta: "#bb9af7",
    red: "#f7768e",
    yellow: "#e0af68",
    cyan: "#0db9d7"
  }
  var seenGreen = false
  var seenMagenta = false
  var seenCyan = false
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var m = /^\s*([A-Za-z0-9_-]+)\s*=\s*"?(#[0-9A-Fa-f]{6})"?/.exec(lines[i])
    if (!m) continue
    var key = m[1]
    var value = m[2].toLowerCase()
    if (key === "green" && !seenGreen) { out.green = value; seenGreen = true }
    else if (key === "bright_foreground") out.bright = value
    else if (key === "magenta" && !seenMagenta) { out.magenta = value; seenMagenta = true }
    else if (key === "red") out.red = value
    else if (key === "yellow") out.yellow = value
    else if (key === "cyan" && !seenCyan) { out.cyan = value; seenCyan = true }
  }
  return out
}
