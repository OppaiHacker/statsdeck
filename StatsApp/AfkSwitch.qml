import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.CustomTheme

// AFK switch in the deck header: keeps the PC awake (no dimming, lock, screen
// off or suspend) with the same logind lock as ~/.local/bin/afk.
//
// The state lives in the system, not here. Every
// `systemd-inhibit --what=idle:sleep --why=... sleep <time>` counts, so `afk`
// run in a terminal shows up too. The panel starts its locks detached, so they
// outlive a shell reload, and a timed lock ends by itself when its sleep does.
//
//   click             on until turned off / off
//   chevron, right    island with time presets
Item {
    id: afk

    // ---------- state, read from ps ----------
    property bool on: false
    property var pids: []            // systemd-inhibit pids of every AFK lock
    property real since: 0           // start of the longest lock, ms epoch
    property real total: Infinity    // its length in s
    property real now: Date.now()

    readonly property bool timed: on && isFinite(total)
    readonly property real elapsed: Math.max(0, now - since) / 1000
    readonly property real remain: timed ? Math.max(0, total - elapsed) : 0
    readonly property real frac: !on ? 0 : timed ? remain / total : 1

    readonly property var presets: [["30 min", 1800], ["1 h", 3600], ["2 h", 7200], ["4 h", 14400], ["bez limitu", 0]]

    function fmt(s) {
        if (s < 60)
            return Math.floor(s) + " s"
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
        return (h ? h + " h" : "") + (h && m ? " " : "") + (m || !h ? m + " min" : "")
    }
    function hhmm(ms) { return Qt.formatTime(new Date(ms), "HH:mm") }

    // Compact form for the switch track: 59s, 42m, 1h05.
    function short(s) {
        const c = Math.ceil(s)
        if (c < 60)
            return c + "s"
        const m = Math.ceil(c / 60)
        return m < 60 ? m + "m" : Math.floor(m / 60) + "h" + String(m % 60).padStart(2, "0")
    }

    // Time left, rounded up to whole minutes above one minute.
    readonly property string leftText: fmt(remain < 60 ? Math.ceil(remain) : Math.ceil(remain / 60) * 60)
    readonly property string pillText: timed ? short(remain) : "∞"
    readonly property string status: !on ? "wyłączone, usypia jak zwykle"
        : timed ? "do " + hhmm(since + total * 1000) + " · jeszcze " + leftText
        : "bez limitu · od " + fmt(elapsed)

    // Label and outline keep their last value while they fade out.
    property string shownText: ""
    property real shownFrac: 1
    onPillTextChanged: if (on) shownText = pillText
    onFracChanged: if (on) shownFrac = frac
    onOnChanged: if (on) {
        shownText = pillText
        shownFrac = frac
    }

    Tween { id: onTween; to: afk.on ? 1 : 0; duration: 300 }
    readonly property real onT: onTween.value
    Tween { id: openTween; to: afk.open ? 1 : 0; duration: 250 }

    // Steam clock, stepped by the deck's 24 fps tick.
    property real phase: 0
    Connections {
        target: Stats
        enabled: afk.onT > 0.01 && Stats.motion
        function onFrame(dt) { afk.phase += dt }
    }

    // ---------- commands ----------
    readonly property var lockCmd: ["systemd-inhibit", "--what=idle:sleep", "--why=AFK (panel)", "sleep"]
    property real actedAt: 0
    property real pollAt: 0

    // Ends locks by killing their sleep: systemd-inhibit then exits and logind
    // drops the lock. The comm check guards against a reused pid.
    function release(list) {
        if (list.length)
            Quickshell.execDetached(["sh", "-c",
                'for p; do [ "$(ps -o comm= -p "$p")" = systemd-inhibit ] && pkill -P "$p"; done',
                "sh"].concat(list))
    }

    // sec 0 = until turned off. Replaces running locks; the new one starts first.
    function start(sec) {
        const old = pids
        Quickshell.execDetached(lockCmd.concat([sec > 0 ? String(sec) : "infinity"]))
        release(old)
        actedAt = Date.now()
        on = true
        since = now = actedAt
        total = sec > 0 ? sec : Infinity
        repoll.restart()
    }

    function stop() {
        release(pids)
        actedAt = Date.now()
        on = false
        pids = []
        repoll.restart()
    }

    function toggle() {
        if (on)
            stop()
        else
            start(0)
    }

    function read(text) {
        if (pollAt < actedAt)
            return                          // ps ran before the last click
        const unit = { "": 1, s: 1, m: 60, h: 3600, d: 86400 }
        const t = Date.now()
        let found = [], best = -1, bestSince = 0, bestTotal = Infinity
        for (const line of text.split("\n")) {
            const m = line.match(/^\s*(\d+)\s+(\d+)\s+(?:\S*\/)?systemd-inhibit --what=idle:sleep --why=.* sleep (infinity|(\d+(?:\.\d+)?)([smhd]?))$/)
            if (!m)
                continue
            found.push(m[1])
            const start = t - m[2] * 1000
            const len = m[3] === "infinity" ? Infinity : m[4] * unit[m[5]]
            if (start + len * 1000 > best) {
                best = start + len * 1000
                bestSince = start
                bestTotal = len
            }
        }
        pids = found
        // etimes has 1 s steps: keep our own start time unless it is a new lock.
        if (found.length && (!on || bestTotal !== total || Math.abs(bestSince - since) > 2000)) {
            since = bestSince
            total = bestTotal
        }
        on = found.length > 0
        now = t
    }

    Process {
        id: poll
        command: ["ps", "-C", "systemd-inhibit", "-o", "pid=,etimes=,args="]
        onStarted: afk.pollAt = Date.now()
        stdout: StdioCollector { onStreamFinished: afk.read(text) }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: poll.running = true }
    Timer { id: repoll; interval: 600; onTriggered: poll.running = true }
    Timer { interval: 1000; running: afk.on; repeat: true; onTriggered: afk.now = Date.now() }

    // ---------- parts ----------
    // Cup with steam rising while on; still wisps when animations are off.
    component Cup: Item {
        id: cup
        property real size: 18
        property real t: 0
        property real phase: 0
        property color color: Stats.dim
        implicitWidth: size
        implicitHeight: size * 5 / 3
        onPhaseChanged: steam.requestPaint()
        onTChanged: steam.requestPaint()

        Icon {
            id: glyph
            name: "cup"
            size: cup.size
            tint: cup.color
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: cup.size * 0.08
        }
        Canvas {
            id: steam
            anchors.fill: parent
            onPaint: {
                const c = getContext("2d")
                c.reset()
                if (cup.t < 0.01)
                    return
                const s = cup.size
                const rim = glyph.y + s * 8 / 24
                const len = s * 0.26
                const rise = rim - 2 - len
                c.lineWidth = s / 12
                c.lineCap = "round"
                c.strokeStyle = cup.color
                for (let i = 0; i < 3; i++) {
                    const x0 = s * (6 + 4 * i) / 24
                    // Life of this wisp, 0..1, a third apart.
                    const u = Stats.motion ? (cup.phase / 1.8 + i / 3) % 1 : 0.5
                    const yb = rim - 1.5 - u * rise
                    c.globalAlpha = cup.t * (Stats.motion ? Math.sin(Math.PI * u) : 0.8)
                    c.beginPath()
                    for (let k = 0; k <= 6; k++) {
                        const y = yb - len * k / 6
                        const x = x0 + (Stats.motion ? Math.sin(cup.phase * 2.6 + i * 2.1 + y * 0.55) * s * 0.065 : 0)
                        if (k)
                            c.lineTo(x, y)
                        else
                            c.moveTo(x, y)
                    }
                    c.stroke()
                }
            }
        }
    }

    // Switch track; t = 0 off .. 1 on. Optional labels sit in the free side
    // of the track: offText right of the knob, onText left of it.
    component Toggle: Rectangle {
        id: tg
        property real t: 0
        property string offText
        property string onText
        implicitWidth: 28
        implicitHeight: 16
        radius: height / 2
        color: Qt.alpha(Stats.accent, tg.t)
        border.width: 1
        border.color: Qt.tint(Stats.dim, Qt.alpha(Stats.accent, tg.t))
        Text {
            x: tg.height - 2
            width: tg.width - tg.height
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: tg.offText
            opacity: 1 - tg.t
            color: Stats.dim
            font.family: Stats.mono
            font.pixelSize: 10
            font.bold: true
        }
        Text {
            x: 2
            width: tg.width - tg.height
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: tg.onText
            opacity: tg.t
            color: Theme.on_primary
            font.family: Stats.mono
            font.pixelSize: tg.onText === "∞" ? 14 : 10
            font.bold: true
        }
        Rectangle {
            readonly property real pad: 3
            width: tg.height - 2 * pad
            height: width
            radius: width / 2
            x: pad + tg.t * (tg.width - tg.height)
            y: pad
            color: Qt.tint(Stats.dim, Qt.alpha(Theme.on_primary, tg.t))
        }
    }

    component Chip: Rectangle {
        id: chip
        property string text
        property bool selected: false
        signal clicked()
        implicitWidth: chipText.implicitWidth + 20
        implicitHeight: 30
        radius: 6
        color: selected ? Stats.accent
             : chipMouse.containsMouse ? Qt.alpha(Stats.accent, 0.18) : Qt.alpha(Stats.text, 0.05)
        border.width: 1
        border.color: selected ? Stats.accent : Stats.faint
        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.text
            color: chip.selected ? Theme.on_primary : Stats.text
            font.family: Stats.mono
            font.pixelSize: 12
            font.bold: true
        }
        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // ---------- pill ----------
    implicitWidth: pill.width
    implicitHeight: 30

    Rectangle {
        id: pill
        width: row.implicitWidth + 16
        height: afk.height
        radius: 6
        color: Qt.alpha(Stats.accent, 0.13 * afk.onT + (pillHover.hovered ? 0.07 : 0))
        border.width: 1
        border.color: Stats.faint

        HoverHandler { id: pillHover; cursorShape: Qt.PointingHandCursor }

        // Accent outline: whole while on, drains clockwise back to the top
        // center as a timed lock runs out.
        Canvas {
            id: outline
            anchors.fill: parent
            property real f: afk.shownFrac
            property real a: afk.onT
            onFChanged: requestPaint()
            onAChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const c = getContext("2d")
                c.reset()
                if (a < 0.01 || f <= 0)
                    return
                const s = 1.5, o = s / 2
                const w = width - s, h = height - s, r = pill.radius - o
                const q = Math.PI / 2 * r
                // Lines [x0, y0, x1, y1] and corner arcs [cx, cy, start°].
                const segs = [
                    [w / 2, 0, w - r, 0], [w - r, r, -90],
                    [w, r, w, h - r], [w - r, h - r, 0],
                    [w - r, h, r, h], [r, h - r, 90],
                    [0, h - r, 0, r], [r, r, 180],
                    [r, 0, w / 2, 0]
                ]
                let len = f * (2 * (w - 2 * r) + 2 * (h - 2 * r) + 4 * q)
                c.translate(o, o)
                c.beginPath()
                c.moveTo(w / 2, 0)
                for (const g of segs) {
                    if (len <= 0)
                        break
                    if (g.length === 4) {
                        const d = Math.abs(g[2] - g[0]) + Math.abs(g[3] - g[1])
                        const k = Math.min(1, len / d)
                        c.lineTo(g[0] + (g[2] - g[0]) * k, g[1] + (g[3] - g[1]) * k)
                        len -= d
                    } else {
                        const k = Math.min(1, len / q)
                        c.arc(g[0], g[1], r, g[2] * Math.PI / 180, (g[2] + 90 * k) * Math.PI / 180, false)
                        len -= q
                    }
                }
                c.lineWidth = s
                c.lineCap = "round"
                c.strokeStyle = Stats.accent
                c.globalAlpha = a
                c.stroke()
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => {
                if (e.button === Qt.RightButton)
                    afk.open = !afk.open
                else
                    afk.toggle()
            }
        }

        // Fixed width (the header is tight on the portrait screen): the time
        // left lives in the switch track, "afk" while off.
        RowLayout {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            x: 8
            spacing: 6

            Cup {
                size: 18
                t: afk.onT
                phase: afk.phase
                color: Qt.tint(Stats.dim, Qt.alpha(Stats.accent, afk.onT))
            }
            Toggle {
                implicitWidth: 46
                implicitHeight: 20
                t: afk.onT
                offText: "afk"
                onText: afk.shownText
            }
            Rectangle { implicitWidth: 1; implicitHeight: 16; color: Stats.faint }
            Item {
                implicitWidth: 12
                implicitHeight: 12
                Icon {
                    anchors.centerIn: parent
                    name: "chevron-right"
                    size: 12
                    rotation: 90 - 180 * openTween.value
                    tint: chevMouse.containsMouse || afk.open ? Stats.text : Stats.dim
                }
                MouseArea {
                    id: chevMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: afk.open = !afk.open
                }
            }
        }
    }

    // ---------- island ----------
    // Morphs out of the pill's top-left corner like the bar's timer island.
    // Any click outside the island closes it (the island covers the pill).
    property bool open: false
    property point at: Qt.point(0, 0)    // pill's top-left on screen
    onOpenChanged: if (open) {
        at = pill.mapToItem(null, 0, 0)
        poll.running = true
    }

    readonly property int islandW: 340
    readonly property int islandH: body.implicitHeight + 36
    readonly property int shadowPad: 30

    HyprlandFocusGrab {
        windows: [popup]
        active: afk.open
        onCleared: afk.open = false
    }

    PopupWindow {
        id: popup
        anchor.item: pill
        anchor.rect.x: -afk.shadowPad
        anchor.rect.y: 0
        anchor.rect.width: popup.implicitWidth
        anchor.rect.height: 1
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: Edges.Bottom | Edges.Right
        implicitWidth: afk.islandW + 2 * afk.shadowPad
        implicitHeight: afk.islandH + afk.shadowPad
        color: "transparent"
        visible: afk.open || island.height > pill.height + 1
        mask: Region { item: island }

        RectangularShadow {
            anchors.fill: island
            radius: island.radius
            blur: 24
            spread: -4
            offset.y: 6
            color: Qt.rgba(0, 0, 0, 0.5 * island.progress)
        }

        ClippingRectangle {
            id: island
            readonly property bool expanded: afk.open && popup.visible
            readonly property real progress: Math.max(0, Math.min(1,
                (height - pill.height) / (afk.islandH - pill.height)))

            x: afk.shadowPad
            width: expanded ? afk.islandW : pill.width
            height: expanded ? afk.islandH : pill.height
            radius: 6 + 6 * progress
            color: "transparent"

            Behavior on width { enabled: Stats.motion; SpringAnimation { spring: 3.2; damping: 0.28; epsilon: 0.5 } }
            Behavior on height { enabled: Stats.motion; SpringAnimation { spring: 3.2; damping: 0.3; epsilon: 0.5 } }

            LiquidGlass {
                anchors.fill: parent
                radius: island.radius
                origin: afk.at
                backdropSize: Qt.size(afk.QsWindow.window?.screen?.width ?? 1,
                                      afk.QsWindow.window?.screen?.height ?? 1)
                tintAmount: 0.8
                blurRadius: 10
            }

            ColumnLayout {
                id: body
                x: 18
                y: 18
                width: afk.islandW - 36
                spacing: 14
                opacity: Math.max(0, (island.progress - 0.45) / 0.55)
                visible: opacity > 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Cup {
                        size: 26
                        t: afk.onT
                        phase: popup.visible ? afk.phase : 0
                        color: Qt.tint(Stats.dim, Qt.alpha(Stats.accent, afk.onT))
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: "Nie usypiaj"
                            color: Stats.text
                            font.family: Stats.sans
                            font.pixelSize: 15
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: afk.status
                            color: afk.on ? Stats.accent : Stats.dim
                            font.family: Stats.mono
                            font.pixelSize: 12
                        }
                    }
                    Toggle {
                        implicitWidth: 40
                        implicitHeight: 22
                        t: afk.onT
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: afk.toggle()
                        }
                    }
                }

                Meter {
                    Layout.fillWidth: true
                    visible: afk.timed
                    level: afk.frac
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: afk.presets
                        Chip {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData[0]
                            selected: afk.on && (modelData[1] > 0 ? afk.total === modelData[1] : !afk.timed)
                            onClicked: afk.start(modelData[1])
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Bez przyciemniania, blokady, wygaszania i uśpienia. Komenda afk z terminalu też się tu pokazuje."
                    color: Stats.dim
                    font.family: Stats.sans
                    font.pixelSize: 11
                }
            }
        }
    }
}
