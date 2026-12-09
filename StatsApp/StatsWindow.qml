import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.CustomTheme

Scope {
    id: deck

    readonly property var targetScreen: {
        for (const s of Quickshell.screens)
            if (Config.monitor === "auto" ? s !== Theme.primaryScreen : s.name === Config.monitor)
                return s
        return null
    }

    component Divider: Rectangle {
        Layout.fillHeight: true
        implicitWidth: 1
        color: Stats.faint
    }

    component LegendRow: RowLayout {
        id: lr
        property color swatch
        property string label
        property string value
        spacing: 8
        Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 2; color: lr.swatch }
        Text { text: lr.label; color: Stats.dim; font.family: Stats.sans; font.pixelSize: 12; Layout.fillWidth: true }
        Text { text: lr.value; color: Stats.text; font.family: Stats.mono; font.pixelSize: 12 }
    }

    component Readout: Row {
        id: ro
        property string arrow
        property color arrowColor: Stats.accent
        property var pair: ["0", ""]
        spacing: 4
        Text { text: ro.arrow; color: ro.arrowColor; font.family: Stats.mono; font.pixelSize: 16; font.bold: true }
        Text { text: ro.pair[0]; color: Stats.text; font.family: Stats.mono; font.pixelSize: 18; font.bold: true }
        Text { text: ro.pair[1]; color: Stats.dim; font.family: Stats.mono; font.pixelSize: 11; y: 6 }
    }

    property bool rebuilding: false
    Connections {
        target: Config
        function onLayerChanged() {
            deck.rebuilding = true
            Qt.callLater(() => deck.rebuilding = false)
        }
    }

    LazyLoader {
        active: Config.ready && deck.targetScreen !== null && !deck.rebuilding

        PanelWindow {
            id: win
            screen: deck.targetScreen
            WlrLayershell.layer: ({ background: WlrLayer.Background, bottom: WlrLayer.Bottom, overlay: WlrLayer.Overlay })[Config.layer] ?? WlrLayer.Top
            WlrLayershell.namespace: "quickshell:statsdeck"
            anchors { top: true; left: true; right: true }
            color: "transparent"

            readonly property int m: Config.margin
            readonly property int gap: Config.gap
            readonly property int headerH: Config.headerHeight
            readonly property int rowH: Config.rowHeight
            readonly property int sysH: Config.systemHeight
            readonly property real innerW: width - 2 * m
            readonly property real halfW: (innerW - gap) / 2
            readonly property int rowY: m + headerH + gap
            readonly property int sysY: rowY + rowH + gap
            readonly property int deckBottom: sysY + sysH
            readonly property size backdrop: Qt.size(width, deck.targetScreen ? deck.targetScreen.height : 1)

            implicitHeight: deckBottom + 26
            exclusiveZone: Config.exclusive ? deckBottom + 2 : 0

            Component.onCompleted: Stats.users++
            Component.onDestruction: Stats.users--

            Image {
                id: wall
                width: win.backdrop.width
                height: win.backdrop.height
                source: Theme.wallpaper
                sourceSize.height: Math.round(win.backdrop.height / 3)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            ShaderEffectSource {
                id: wallTex
                sourceItem: wall
                hideSource: true
                live: false
                recursive: false
                width: 0
                height: 0
                Connections {
                    target: wall
                    function onStatusChanged() { if (wall.status === Image.Ready) wallTex.scheduleUpdate() }
                }
            }

            SystemClock { id: clock; precision: SystemClock.Minutes }

            Island {
                order: 0
                x: win.m
                targetY: win.m
                width: win.innerW
                height: win.headerH
                padding: 0
                backdrop: wallTex
                backdropSize: win.backdrop

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 14

                    Text { text: Stats.host; color: Stats.accent; font.family: Stats.sans; font.pixelSize: 16; font.bold: true }
                    Text { text: "Linux " + Stats.kernel; color: Stats.dim; font.family: Stats.mono; font.pixelSize: 12 }
                    AfkSwitch {}
                    Item { Layout.fillWidth: true }
                    Text { text: "up " + Stats.dur(Stats.uptime); color: Stats.dim; font.family: Stats.mono; font.pixelSize: 12 }
                    Rectangle { implicitWidth: 1; implicitHeight: 18; color: Stats.faint; visible: Stats.hsLevel >= 0 }
                    RowLayout {
                        visible: Stats.hsLevel >= 0
                        spacing: 8
                        Icon { name: "headphones"; size: 16 }
                        Meter {
                            Layout.preferredWidth: 56
                            level: Stats.hsLevel / 100
                            alert: Stats.hsLevel <= 15
                        }
                        Text {
                            text: Stats.hsLevel + "%"
                            color: Stats.hsLevel <= 15 ? Stats.hot : Stats.text
                            font.family: Stats.mono
                            font.pixelSize: 13
                            font.bold: true
                        }
                        Text { visible: Stats.hsCharging; text: "charging"; color: Stats.accent; font.family: Stats.sans; font.pixelSize: 11 }
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    Text {
                        id: time
                        text: Qt.formatTime(clock.date, "HH:mm")
                        color: Stats.text
                        font.family: Stats.mono
                        font.pixelSize: 20
                        font.bold: true
                    }
                    Text {
                        anchors.baseline: time.baseline
                        text: clock.date.toLocaleDateString(Qt.locale(Config.locale), "dddd, d MMMM")
                        color: Stats.dim
                        font.family: Stats.sans
                        font.pixelSize: 12
                    }
                }
            }

            Island {
                order: 1
                x: win.m
                targetY: win.rowY
                width: win.halfW
                height: win.rowH
                backdrop: wallTex
                backdropSize: win.backdrop

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 10

                    Heading {
                        Layout.fillWidth: true
                        icon: "cpu"
                        title: "CPU"
                        detail: Stats.cpuModel
                        aside: Stats.cpuDriver ? Stats.cpuDriver + " · " + Stats.governor : ""
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 16

                        ColumnLayout {
                            Layout.preferredWidth: 160
                            Layout.maximumWidth: 160
                            Layout.fillHeight: true
                            spacing: 4

                            Gauge {
                                Layout.alignment: Qt.AlignHCenter
                                value: Stats.cpuTemp
                                warn: 85
                                caption: "Tctl"
                                sub: Math.round(Math.max(0, Stats.cpuLoad)) + "%"
                                subLabel: "load"
                            }
                            Field {
                                Layout.fillWidth: true
                                label: "CCD"
                                value: Stats.ccdTemp < 0 ? "--" : Math.round(Stats.ccdTemp)
                                unit: "°C"
                                alert: Stats.ccdTemp >= 85
                            }
                            Field {
                                Layout.fillWidth: true
                                label: "Average"
                                value: (Stats.avg(Stats.coreMHz) / 1000).toFixed(2)
                                unit: "GHz"
                            }
                            Field {
                                Layout.fillWidth: true
                                label: "Peak"
                                value: (Stats.coreMHz.length ? Math.max(...Stats.coreMHz) / 1000 : 0).toFixed(2)
                                unit: "GHz"
                            }
                            Field {
                                Layout.fillWidth: true
                                label: "Load"
                                value: Stats.loadAvg.map(x => x.toFixed(2)).join(" ")
                            }
                            Item { Layout.fillHeight: true }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6

                            CoreScape {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                rows: Stats.coreHist
                            }
                            ThreadStrip {
                                Layout.fillWidth: true
                                loads: Stats.coreLoads
                                mhz: Stats.coreMHz
                            }
                        }
                    }
                }
            }

            Island {
                order: 2
                x: win.m + win.halfW + win.gap
                targetY: win.rowY
                width: win.halfW
                height: win.rowH
                backdrop: wallTex
                backdropSize: win.backdrop

                ColumnLayout {
                    id: gpuCol
                    readonly property var g: Stats.gpu
                    readonly property real gib: 1073741824
                    anchors.fill: parent
                    spacing: 10

                    Heading {
                        Layout.fillWidth: true
                        icon: "gpu"
                        title: "GPU"
                        detail: Stats.gpuName
                        aside: gpuCol.g ? "PCIe " + gpuCol.g.pcieGen + ".0 x" + gpuCol.g.pcieWidth + " · " + Stats.gpuDriver : ""
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 16

                        ColumnLayout {
                            Layout.preferredWidth: 160
                            Layout.maximumWidth: 160
                            Layout.fillHeight: true
                            spacing: 4

                            Gauge {
                                Layout.alignment: Qt.AlignHCenter
                                value: gpuCol.g ? gpuCol.g.temp : -1
                                warn: 83
                                caption: "core"
                                sub: (gpuCol.g ? gpuCol.g.load : 0) + "%"
                                subLabel: "load"
                            }
                            Field { Layout.fillWidth: true; label: "Core"; value: gpuCol.g ? gpuCol.g.clock : "--"; unit: "MHz" }
                            Field { Layout.fillWidth: true; label: "Memory"; value: gpuCol.g ? gpuCol.g.memClock : "--"; unit: "MHz" }
                            Field { Layout.fillWidth: true; label: "Controller"; value: gpuCol.g ? gpuCol.g.memLoad : "--"; unit: "%" }
                            Field { Layout.fillWidth: true; label: "State"; value: gpuCol.g ? gpuCol.g.pstate : "--" }
                            Item { Layout.fillHeight: true }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                ColumnLayout {
                                    spacing: 2
                                    Fan3D {
                                        Layout.alignment: Qt.AlignHCenter
                                        duty: gpuCol.g ? gpuCol.g.fan : 0
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "fan " + (gpuCol.g ? gpuCol.g.fan : 0) + "%"
                                        color: Stats.dim
                                        font.family: Stats.mono
                                        font.pixelSize: 11
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 5

                                    Field {
                                        Layout.fillWidth: true
                                        label: "Power"
                                        value: gpuCol.g ? Math.round(gpuCol.g.power) + " / " + Math.round(gpuCol.g.limit) : "--"
                                        unit: "W"
                                    }
                                    Meter { Layout.fillWidth: true; level: gpuCol.g ? gpuCol.g.power / gpuCol.g.limit : 0 }
                                    Field {
                                        Layout.fillWidth: true
                                        label: "VRAM"
                                        value: gpuCol.g ? (gpuCol.g.vramUsed / gpuCol.gib).toFixed(1) + " / " + Math.round(gpuCol.g.vramTotal / gpuCol.gib) : "--"
                                        unit: "GB"
                                    }
                                    Meter { Layout.fillWidth: true; level: gpuCol.g ? gpuCol.g.vramUsed / gpuCol.g.vramTotal : 0 }
                                    Field { Layout.fillWidth: true; label: "NVENC"; value: gpuCol.g ? gpuCol.g.enc : "--"; unit: "%" }
                                    Meter { Layout.fillWidth: true; level: gpuCol.g ? gpuCol.g.enc / 100 : 0 }
                                    Field { Layout.fillWidth: true; label: "NVDEC"; value: gpuCol.g ? gpuCol.g.dec : "--"; unit: "%" }
                                    Meter { Layout.fillWidth: true; level: gpuCol.g ? gpuCol.g.dec / 100 : 0 }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                LegendRow { swatch: Stats.accent; label: "load" }
                                LegendRow { swatch: Stats.accent2; label: "power" }
                                Item { Layout.fillWidth: true }
                                Text { text: "2 min"; color: Stats.dim; font.family: Stats.mono; font.pixelSize: 10 }
                            }
                            Spark {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                a: Stats.gpuHist
                                maxA: 100
                                b: Stats.gpuPowHist
                                maxB: gpuCol.g ? gpuCol.g.limit : 0
                                scaleLabel: gpuCol.g ? "100% · " + Math.round(gpuCol.g.limit) + " W" : ""
                            }
                        }
                    }
                }
            }

            Island {
                order: 3
                x: win.m
                targetY: win.sysY
                width: win.innerW
                height: win.sysH
                backdrop: wallTex
                backdropSize: win.backdrop

                RowLayout {
                    anchors.fill: parent
                    spacing: 16

                    ColumnLayout {
                        id: memCol
                        readonly property real total: Math.max(1, Stats.memTotal)
                        readonly property real gib: 1073741824
                        Layout.preferredWidth: 205
                        Layout.maximumWidth: 205
                        Layout.fillHeight: true
                        spacing: 6

                        Heading { Layout.fillWidth: true; icon: "memory"; title: "Memory"; aside: Stats.sizeStr(Stats.memTotal) }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                id: memBig
                                text: Stats.size(Stats.memUsed)[0]
                                color: Stats.text
                                font.family: Stats.mono
                                font.pixelSize: 28
                                font.bold: true
                            }
                            Text {
                                Layout.alignment: Qt.AlignBaseline
                                text: Stats.size(Stats.memUsed)[1] + " used"
                                color: Stats.dim
                                font.family: Stats.sans
                                font.pixelSize: 12
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                Layout.alignment: Qt.AlignBaseline
                                text: Math.round(100 * Stats.memUsed / memCol.total) + "%"
                                color: Stats.memUsed / memCol.total > 0.9 ? Stats.hot : Stats.accent
                                font.family: Stats.mono
                                font.pixelSize: 14
                                font.bold: true
                            }
                        }
                        Meter {
                            Layout.fillWidth: true
                            implicitHeight: 8
                            level: Stats.memUsed / memCol.total
                            level2: Stats.memCache / memCol.total
                            alert: Stats.memUsed / memCol.total > 0.9
                        }
                        LegendRow { Layout.fillWidth: true; swatch: Stats.accent; label: "used"; value: Stats.sizeStr(Stats.memUsed) }
                        LegendRow { Layout.fillWidth: true; swatch: Qt.alpha(Stats.accent, 0.38); label: "cache"; value: Stats.sizeStr(Stats.memCache) }
                        LegendRow { Layout.fillWidth: true; swatch: Stats.faint; label: "free"; value: Stats.sizeStr(Stats.memFree) }
                        Item { Layout.fillHeight: true }
                        Field {
                            Layout.fillWidth: true
                            visible: Stats.swapTotal > 0
                            label: "zram"
                            value: (Stats.swapUsed / memCol.gib).toFixed(1) + " / " + Math.round(Stats.swapTotal / memCol.gib)
                            unit: "GB"
                        }
                        Meter {
                            Layout.fillWidth: true
                            visible: Stats.swapTotal > 0
                            level: Stats.swapTotal > 0 ? Stats.swapUsed / Stats.swapTotal : 0
                        }
                    }

                    Divider {}

                    ColumnLayout {
                        Layout.preferredWidth: 245
                        Layout.maximumWidth: 245
                        Layout.fillHeight: true
                        spacing: 10

                        Heading { Layout.fillWidth: true; icon: "drive"; title: "Drives"; aside: Stats.drives.length + " × NVMe" }
                        Repeater {
                            model: Stats.drives.length
                            ColumnLayout {
                                id: drive
                                required property int index
                                readonly property var modelData: Stats.drives[index] || ({ model: "", temp: -1, mount: "", used: 0, size: 0, read: 0, write: 0 })
                                readonly property real fillLevel: modelData.size > 0 ? modelData.used / modelData.size : 0
                                Layout.fillWidth: true
                                spacing: 3

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: drive.modelData.model
                                        color: Stats.text
                                        font.family: Stats.sans
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: drive.modelData.temp < 0 ? "--" : Math.round(drive.modelData.temp) + "°C"
                                        color: drive.modelData.temp >= 70 ? Stats.hot : Stats.text
                                        font.family: Stats.mono
                                        font.pixelSize: 12
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: drive.modelData.mount === "/" ? "/" : drive.modelData.mount.split("/").pop()
                                        color: Stats.dim
                                        font.family: Stats.mono
                                        font.pixelSize: 11
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: Stats.sizeStr(drive.modelData.used) + " / " + Stats.sizeStr(drive.modelData.size)
                                        color: Stats.dim
                                        font.family: Stats.mono
                                        font.pixelSize: 11
                                    }
                                }
                                Meter {
                                    Layout.fillWidth: true
                                    level: drive.fillLevel
                                    alert: drive.fillLevel > 0.9
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        readonly property var r: Stats.rate(drive.modelData.read)
                                        text: "read " + r[0] + " " + r[1]
                                        color: Stats.dim
                                        font.family: Stats.mono
                                        font.pixelSize: 10
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        readonly property var w: Stats.rate(drive.modelData.write)
                                        text: "write " + w[0] + " " + w[1]
                                        color: Stats.dim
                                        font.family: Stats.mono
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }

                    Divider {}

                    ColumnLayout {
                        Layout.preferredWidth: 240
                        Layout.maximumWidth: 240
                        Layout.fillHeight: true
                        spacing: 6

                        Heading { Layout.fillWidth: true; icon: "network"; title: "Network"; detail: Stats.iface; aside: Stats.ip }
                        RowLayout {
                            Layout.fillWidth: true
                            Readout { arrow: "↓"; pair: Stats.rate(Stats.netDown) }
                            Item { Layout.fillWidth: true }
                            Readout { arrow: "↑"; arrowColor: Stats.accent2; pair: Stats.rate(Stats.netUp) }
                        }
                        Spark {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            a: Stats.netDownHist
                            b: Stats.netUpHist
                            scaleLabel: {
                                const m = Math.max(1, ...Stats.netDownHist, ...Stats.netUpHist) * 1.2
                                const r = Stats.rate(m)
                                return r[0] + " " + r[1]
                            }
                        }
                        Field {
                            Layout.fillWidth: true
                            label: "today"
                            value: Stats.vnstat ? "↓ " + Stats.sizeStr(Stats.vnstat.dayRx) + "  ↑ " + Stats.sizeStr(Stats.vnstat.dayTx) : "--"
                            valueSize: 12
                        }
                        Field {
                            Layout.fillWidth: true
                            label: Stats.vnstat ? Qt.locale(Config.locale).standaloneMonthName(parseInt(Stats.vnstat.month.split("-")[1]) - 1) : "month"
                            value: Stats.vnstat ? "↓ " + Stats.sizeStr(Stats.vnstat.monthRx) + "  ↑ " + Stats.sizeStr(Stats.vnstat.monthTx) : "--"
                            valueSize: 12
                        }
                    }

                    Divider {}

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 4

                        Heading {
                            Layout.fillWidth: true
                            icon: "activity"
                            title: "Processes"
                            aside: Stats.tasks + " · " + Stats.threads + " threads"
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            spacing: 12
                            Item { Layout.fillWidth: true }
                            Text { text: "CPU"; color: Stats.dim; font.family: Stats.mono; font.pixelSize: 10; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
                            Text { text: "RAM"; color: Stats.dim; font.family: Stats.mono; font.pixelSize: 10; Layout.preferredWidth: 64; horizontalAlignment: Text.AlignRight }
                        }
                        Repeater {
                            model: Stats.procs.length
                            Item {
                                id: proc
                                required property int index
                                readonly property var modelData: Stats.procs[index] || ({ name: "", cpu: 0, mem: 0 })
                                readonly property string iconSrc: modelData.name ? Quickshell.iconPath(modelData.name.toLowerCase(), true) : ""
                                Layout.fillWidth: true
                                implicitHeight: 22

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: parent.height - 2
                                    radius: 4
                                    width: parent.width * cpuTween.value
                                    color: Qt.alpha(Stats.accent, 0.14)
                                    Tween { id: cpuTween; to: Math.min(1, proc.modelData.cpu / 100); duration: 300 }
                                }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 4
                                    spacing: 12
                                    Item {
                                        implicitWidth: 16
                                        implicitHeight: 16
                                        Image {
                                            anchors.fill: parent
                                            visible: proc.iconSrc !== ""
                                            source: proc.iconSrc
                                            sourceSize: Qt.size(32, 32)
                                        }
                                        Rectangle {
                                            visible: proc.iconSrc === ""
                                            anchors.centerIn: parent
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: Stats.faint
                                        }
                                    }
                                    Text {
                                        text: proc.modelData.name
                                        color: Stats.text
                                        font.family: Stats.sans
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: proc.modelData.cpu.toFixed(proc.modelData.cpu < 10 ? 1 : 0) + "%"
                                        color: Stats.accent
                                        font.family: Stats.mono
                                        font.pixelSize: 12
                                        Layout.preferredWidth: 44
                                        horizontalAlignment: Text.AlignRight
                                    }
                                    Text {
                                        text: proc.modelData.mem.toFixed(1) + " GB"
                                        color: Stats.dim
                                        font.family: Stats.mono
                                        font.pixelSize: 12
                                        Layout.preferredWidth: 64
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }
    }
}
