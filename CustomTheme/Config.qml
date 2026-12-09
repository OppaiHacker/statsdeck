pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/statsdeck/config.json"

    readonly property var defaults: ({
        monitor: "auto",
        layer: "top",
        exclusive: true,
        margin: 12,
        gap: 10,
        headerHeight: 50,
        rowHeight: 318,
        systemHeight: 240,
        locale: "en_US",
        colorsFile: "~/.config/ml4w/colors/colors.json",
        wallpaper: "",
        palette: {}
    })

    property bool ready: false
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
            root.ready = true
        }
        onLoadFailed: {
            root.user = ({})
            root.ready = true
        }
    }
}
