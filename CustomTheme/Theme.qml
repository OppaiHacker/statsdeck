pragma Singleton
import QtQuick
import Quickshell 
import Quickshell.Io 

QtObject { 
    id: root
    
    // Static properties
    readonly property string fontFamily: "Fira Sans Semibold"

    // Screen for the bar, dock and panels: the one with the most pixels.
    // Hyprland monitor ids and Qt's primary follow connector order, which
    // flips when cables are swapped, so pick by size instead.
    readonly property var primaryScreen: {
        let best = null
        for (const s of Quickshell.screens)
            if (!best || s.width * s.height > best.width * best.height)
                best = s
        return best
    }
    
    // Dynamic color properties
    property color background: "#1a1110"
    property color error: "#ffb4ab"
    property color error_container: "#93000a"
    property color inverse_on_surface: "#392e2c"
    property color inverse_primary: "#904b3d"
    property color inverse_surface: "#f1dfdb"
    property color on_background: "#f1dfdb"
    property color on_error: "#690005"
    property color on_error_container: "#ffdad6"
    property color on_primary: "#561f13"
    property color on_primary_container: "#ffdad3"
    property color on_primary_fixed: "#3a0a03"
    property color on_primary_fixed_variant: "#733427"
    property color on_secondary: "#442a24"
    property color on_secondary_container: "#ffdad3"
    property color on_secondary_fixed: "#2c1510"
    property color on_secondary_fixed_variant: "#5d3f39"
    property color on_surface: "#f1dfdb"
    property color on_surface_variant: "#d8c2bd"
    property color on_tertiary: "#3d2f04"
    property color on_tertiary_container: "#f9e0a6"
    property color on_tertiary_fixed: "#241a00"
    property color on_tertiary_fixed_variant: "#554519"
    property color outline: "#a08c88"
    property color outline_variant: "#534340"
    property color primary: "#ffb4a5"
    property color primary_container: "#733427"
    property color primary_fixed: "#ffdad3"
    property color primary_fixed_dim: "#ffb4a5"
    property color scrim: "#000000"
    property color secondary: "#e7bdb4"
    property color secondary_container: "#5d3f39"
    property color secondary_fixed: "#ffdad3"
    property color secondary_fixed_dim: "#e7bdb4"
    property color shadow: "#000000"
    property color source_color: "#fc2f04"
    property color surface: "#1a1110"
    property color surface_bright: "#423734"
    property color surface_container: "#271d1b"
    property color surface_container_high: "#322826"
    property color surface_container_highest: "#3d3230"
    property color surface_container_low: "#231917"
    property color surface_container_lowest: "#140c0a"
    property color surface_dim: "#1a1110"
    property color surface_tint: "#ffb4a5"
    property color surface_variant: "#534340"
    property color tertiary: "#dcc48c"
    property color tertiary_container: "#554519"
    property color tertiary_fixed: "#f9e0a6"
    property color tertiary_fixed_dim: "#dcc48c"

    // Colors file (matugen / pywal style flat JSON of Material keys),
    // watched so a wallpaper change recolors the deck.
    property var themeReader: FileView {
        id: reader
        path: Config.colorsFile
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const colors = JSON.parse(text())
                for (const key in colors)
                    if (root.hasOwnProperty(key) && key !== "objectName" && !(key in Config.palette))
                        root[key] = colors[key]
            } catch (e) {
                console.warn("statsdeck: bad colors file " + path + ": " + e)
            }
        }
    }

    // Colors pinned in config.json ("palette") win over the colors file.
    function applyPalette() {
        for (var key in Config.palette)
            if (root.hasOwnProperty(key))
                root[key] = Config.palette[key]
    }
    property var paletteWatch: Connections {
        target: Config
        function onPaletteChanged() { root.applyPalette() }
    }
    Component.onCompleted: applyPalette()

    // Wallpaper the glass refracts: config "wallpaper", else what awww/swww
    // shows. Converted to JPEG: Qt often has no WebP/AVIF plugin.
    property string wallpaper: ""
    property var wallpaperReader: Process {
        id: wallReader
        command: ["sh", "-c", "p=\"$1\"; [ -n \"$p\" ] || p=$( (awww query || swww query) 2>/dev/null | sed -n 's/.*image: //p' | head -n1); "
            + "out=\"${XDG_CACHE_HOME:-$HOME/.cache}/statsdeck-wallpaper.jpg\"; "
            + "[ -f \"$p\" ] && magick \"$p\" -resize '2560x2560^' -quality 92 \"$out\" && echo \"$out\"", "sh", Config.wallpaper]
        stdout: StdioCollector {
            onStreamFinished: {
                var path = this.text.trim()
                if (path !== "")
                    root.wallpaper = "file://" + path + "?" + Date.now()
            }
        }
    }
    property var wallTimer: Timer {
        // Waits for config.json, then reruns when its wallpaper changes.
        interval: 300
        running: true
        onTriggered: wallReader.running = true
    }
    property var wallWatch: Connections {
        target: Config
        function onWallpaperChanged() { root.reloadTheme() }
    }

    function reloadTheme() {
        wallReader.running = false;
        wallReader.running = true;
        reader.reload();
    }

}