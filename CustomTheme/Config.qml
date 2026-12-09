pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// User settings from ~/.config/statsdeck/config.json. Missing keys keep the
// defaults below. The file is watched, so edits apply without a restart.
Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/statsdeck/config.json"

    readonly property var defaults: ({
        monitor: "auto",           // "auto" = every screen but the largest; or a connector name like "DP-2"
        layer: "top",              // background | bottom | top | overlay
        exclusive: true,           // reserve the space so windows do not go under the deck
        margin: 12,
        gap: 10,
        headerHeight: 50,
        rowHeight: 318,            // CPU and GPU slabs
        systemHeight: 240,         // memory, drives, network, processes
        locale: "pl_PL",
        colorsFile: "~/.config/ml4w/colors/colors.json",
        wallpaper: "",             // image behind the glass; empty = ask awww / swww
        palette: {}                // Material color keys pinned over colorsFile, e.g. {"primary": "#39c5bb"}
    })

    property var user: ({})
    readonly property var cfg: Object.assign({}, defaults, user)

    readonly property string monitor: cfg.monitor
    readonly property string layer: cfg.layer
    readonly property bool exclusive: cfg.exclusive
    readonly property int margin: cfg.margin
    readonly property int gap: cfg.gap
    readonly property int headerHeight: cfg.headerHeight
    readonly property int rowHeight: cfg.rowHeight
    readonly property int systemHeight: cfg.systemHeight
    readonly property string locale: cfg.locale
    readonly property string colorsFile: cfg.colorsFile.replace(/^~/, Quickshell.env("HOME"))
    readonly property string wallpaper: cfg.wallpaper.replace(/^~/, Quickshell.env("HOME"))
    readonly property var palette: cfg.palette

    FileView {
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.user = JSON.parse(text())
            } catch (e) {
                console.warn("statsdeck: bad JSON in " + root.path + ": " + e)
            }
        }
        onLoadFailed: root.user = ({})
    }
}
