pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.CustomTheme

// Hardware readings and shared style for the stats deck.
//
// Sampling runs only while a deck window holds a reference (users > 0).
// /proc and /sys are read with FileView, so a tick spawns no processes.
// nvidia-smi and top run as long-lived streams wrapped in
// `setpriv --pdeathsig TERM`, so they die together with qs.
Singleton {
    id: root

    // ---------- style ----------
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string sans: Theme.fontFamily
    readonly property color text: Theme.on_surface
    readonly property color dim: Qt.alpha(Theme.on_surface, 0.58)
    readonly property color faint: Qt.alpha(Theme.on_surface, 0.12)
    readonly property color accent: Theme.primary
    readonly property color accent2: Theme.tertiary
    readonly property color hot: "#e5484d"
    // Follows the GNOME "enable animations" switch.
    property bool motion: true

    // Deck animation clock: the fan, every tween and the slide-ins step on
    // this tick instead of the monitor's 144 Hz vsync.
    readonly property int fps: 24
    signal frame(real dt)
    property real _lastFrame: 0
    Timer {
        interval: Math.round(1000 / root.fps)
        repeat: true
        running: root.active && root.motion
        onRunningChanged: root._lastFrame = 0
        onTriggered: {
            const now = Date.now()
            const dt = root._lastFrame ? Math.min(0.1, (now - root._lastFrame) / 1000) : interval / 1000
            root._lastFrame = now
            root.frame(dt)
        }
    }

    // ---------- lifecycle ----------
    property int users: 0
    readonly property bool active: users > 0

    readonly property int interval: 2000
    readonly property int histLen: 60          // 2 min
    readonly property int scapeDepth: 20       // 40 s of per-thread history

    // ---------- readings ----------
    property string host
    property string kernel
    property real uptime: 0
    property var loadAvg: [0, 0, 0]
    property int threads: 0
    property int tasks: 0

    property string cpuModel
    property int cpuCores: 0
    property string cpuDriver
    property string governor
    property string epp
    property real cpuTemp: -1                  // Tctl
    property real ccdTemp: -1                  // Tccd1
    property real cpuLoad: -1                  // %
    property var coreLoads: []                 // 0..1 per thread
    property var coreMHz: []
    property real ctxRate: 0                   // context switches / s

    property real memTotal: 0                  // bytes
    property real memUsed: 0
    property real memCache: 0                  // reclaimable
    property real memFree: 0
    property real swapTotal: 0
    property real swapUsed: 0

    property string gpuName
    property string gpuDriver
    property var gpu: null

    property var drives: []                    // {dev, model, temp, read, write, mount, used, size}
    property string iface
    property string ip
    property real netDown: 0
    property real netUp: 0
    property var vnstat: null                  // {dayRx, dayTx, month, monthRx, monthTx}

    property var procs: []                     // {name, cpu, mem}

    property int hsLevel: -1
    property bool hsCharging: false

    // ---------- history ----------
    property var cpuHist: []
    property var coreHist: []                  // oldest first, each = loads per thread
    property var gpuHist: []
    property var gpuPowHist: []
    property var netDownHist: []
    property var netUpHist: []

    // ---------- helpers ----------
    function push(arr, v, n) { return arr.concat([v]).slice(-n) }
    function avg(a) { return a.length ? a.reduce((x, y) => x + y, 0) / a.length : 0 }

    function rate(b) {
        if (b >= 1073741824) return [(b / 1073741824).toFixed(2), "GB/s"]
        if (b >= 1048576) return [(b / 1048576).toFixed(1), "MB/s"]
        return [Math.round(b / 1024).toString(), "kB/s"]
    }
    function size(b) {
        if (b >= 1099511627776) return [(b / 1099511627776).toFixed(2), "TB"]
        if (b >= 1073741824) return [(b / 1073741824).toFixed(b >= 107374182400 ? 0 : 1), "GB"]
        return [Math.round(b / 1048576).toString(), "MB"]
    }
    function sizeStr(b) { const s = size(b); return s[0] + " " + s[1] }
    function dur(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        return (d ? d + " d " : "") + h + " h " + m + " min"
    }

    // ---------- sampling ----------
    property var _prevCpu: ({})
    property var _prevCtxt: null
    property var _prevNet: null
    property var _prevDisk: ({})
    property var _tempPaths: []                // [{key, path}]
    property var _driveInfo: []                // [{dev, model}]
    property var _mounts: ({})                 // dev -> {mount, used, size}
    property var _topList: []
    property bool _topReading: false
    property int _topFrames: 0

    Timer {
        interval: root.interval
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload(); cpuinfo.reload(); meminfo.reload(); loadavg.reload()
            uptimeFile.reload(); netdev.reload(); diskstats.reload()
            for (let i = 0; i < temps.count; i++) temps.objectAt(i).reload()
        }
    }

    Timer {
        interval: 60000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: { slow.running = true; headset.running = true }
    }

    onActiveChanged: {
        gpuStream.running = active
        topStream.running = active
    }

    Process {
        command: ["gsettings", "get", "org.gnome.desktop.interface", "enable-animations"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.motion = text.trim() !== "false" }
    }

    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const now = Date.now()
            const cores = []
            let total = -1
            for (const line of text().split("\n")) {
                if (line.startsWith("cpu")) {
                    const f = line.split(/\s+/)
                    const v = f.slice(1, 9).map(Number)
                    const idle = v[3] + v[4]
                    const sum = v.reduce((a, b) => a + b, 0)
                    const p = root._prevCpu[f[0]]
                    const load = p ? Math.max(0, Math.min(1, 1 - (idle - p[0]) / Math.max(1, sum - p[1]))) : -1
                    root._prevCpu[f[0]] = [idle, sum]
                    if (f[0] === "cpu") total = load
                    else cores.push(Math.max(0, load))
                } else if (line.startsWith("ctxt ")) {
                    const c = Number(line.slice(5))
                    if (root._prevCtxt)
                        root.ctxRate = (c - root._prevCtxt[0]) / Math.max(0.2, (now - root._prevCtxt[1]) / 1000)
                    root._prevCtxt = [c, now]
                }
            }
            if (total < 0) return
            root.cpuLoad = total * 100
            root.coreLoads = cores
            root.cpuHist = root.push(root.cpuHist, root.cpuLoad, root.histLen)
            root.coreHist = root.push(root.coreHist, cores, root.scapeDepth + 1)
        }
    }

    FileView {
        id: cpuinfo
        path: "/proc/cpuinfo"
        onLoaded: {
            const mhz = []
            for (const line of text().split("\n")) {
                if (line.startsWith("cpu MHz")) mhz.push(Number(line.split(":")[1]))
                else if (!root.cpuModel && line.startsWith("model name"))
                    root.cpuModel = line.split(":")[1].trim().replace(/^AMD\s+|^Intel\(R\)\s+Core\(TM\)\s+/, "").replace(/\s+\d+-Core Processor$/, "")
                else if (!root.cpuCores && line.startsWith("cpu cores"))
                    root.cpuCores = Number(line.split(":")[1])
            }
            root.coreMHz = mhz
        }
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            const m = {}
            for (const line of text().split("\n")) {
                const i = line.indexOf(":")
                if (i > 0) m[line.slice(0, i)] = parseInt(line.slice(i + 1)) * 1024
            }
            root.memTotal = m.MemTotal || 0
            root.memUsed = m.MemTotal - m.MemAvailable
            root.memCache = Math.max(0, m.MemAvailable - m.MemFree)
            root.memFree = m.MemFree
            root.swapTotal = m.SwapTotal || 0
            root.swapUsed = (m.SwapTotal || 0) - (m.SwapFree || 0)
        }
    }

    FileView {
        id: loadavg
        path: "/proc/loadavg"
        onLoaded: {
            const f = text().trim().split(/\s+/)
            root.loadAvg = f.slice(0, 3).map(Number)
            root.threads = parseInt(f[3].split("/")[1])
        }
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: root.uptime = parseFloat(text())
    }

    FileView {
        path: "/proc/sys/kernel/hostname"
        onLoaded: root.host = text().trim()
    }

    FileView {
        path: "/proc/sys/kernel/osrelease"
        onLoaded: root.kernel = text().trim()
    }

    FileView {
        id: netdev
        path: "/proc/net/dev"
        onLoaded: {
            if (!root.iface) return
            const line = text().split("\n").find(l => l.trim().startsWith(root.iface + ":"))
            if (!line) return
            const f = line.split(":")[1].trim().split(/\s+/).map(Number)
            const now = Date.now()
            const p = root._prevNet
            if (p) {
                const dt = Math.max(0.2, (now - p[2]) / 1000)
                root.netDown = Math.max(0, (f[0] - p[0]) / dt)
                root.netUp = Math.max(0, (f[8] - p[1]) / dt)
                root.netDownHist = root.push(root.netDownHist, root.netDown, root.histLen)
                root.netUpHist = root.push(root.netUpHist, root.netUp, root.histLen)
            }
            root._prevNet = [f[0], f[8], now]
        }
    }

    FileView {
        id: diskstats
        path: "/proc/diskstats"
        onLoaded: {
            const now = Date.now()
            const cur = {}
            for (const line of text().split("\n")) {
                const f = line.trim().split(/\s+/)
                if (f.length > 9) cur[f[2]] = [Number(f[5]), Number(f[9]), now]
            }
            root._prevDisk.cur = cur
            root.rebuildDrives()
        }
    }

    // Per-sensor temperature files, discovered by the slow sampler.
    Instantiator {
        id: temps
        model: root._tempPaths
        delegate: FileView {
            required property var modelData
            path: modelData.path
            onLoaded: root.setTemp(modelData.key, parseInt(text()) / 1000)
        }
    }

    property var _driveTemps: ({})
    function setTemp(key, t) {
        if (key === "tctl") cpuTemp = t
        else if (key === "ccd") ccdTemp = t
        else _driveTemps[key] = t
    }

    function rebuildDrives() {
        const cur = _prevDisk.cur || {}
        const prev = _prevDisk.prev || {}
        const out = []
        for (const d of _driveInfo) {
            const c = cur[d.dev], p = prev[d.dev]
            let r = 0, w = 0
            if (c && p) {
                const dt = Math.max(0.2, (c[2] - p[2]) / 1000)
                r = (c[0] - p[0]) * 512 / dt
                w = (c[1] - p[1]) * 512 / dt
            }
            const m = _mounts[d.dev] || {}
            out.push({ dev: d.dev, model: d.model, temp: _driveTemps[d.dev] ?? -1, read: r, write: w,
                       mount: m.mount || "", used: m.used || 0, size: m.size || 0 })
        }
        _prevDisk.prev = cur
        drives = out
    }

    // Once a minute: sensor/drive discovery, mounts, address, vnstat, governor.
    Process {
        id: slow
        command: ["sh", "-c",
            "for h in /sys/class/hwmon/hwmon*; do n=$(cat $h/name); for l in $h/temp*_label; do " +
            "[ -e \"$l\" ] && echo \"hw|$n|$(cat $l)|${l%_label}_input\"; done; done; " +
            "for d in /sys/class/nvme/nvme*; do " +
            "t=$(ls $d/hwmon*/temp1_input $d/device/hwmon/hwmon*/temp1_input 2>/dev/null | head -1); " +
            "echo \"drive|${d##*/}n1|$t|$(cat $d/model | sed 's/ *$//')\"; done; " +
            "df -B1 --output=source,target,used,size -x tmpfs -x devtmpfs -x efivarfs -x overlay 2>/dev/null | tail -n +2 | awk '{print \"df|\"$1\"|\"$2\"|\"$3\"|\"$4}'; " +
            "dev=$(ip route show default | awk '{print $5; exit}'); echo \"dev|$dev\"; " +
            "ip -4 -o addr show dev \"$dev\" | awk '{print \"ip|\"$4; exit}'; " +
            "vnstat -i \"$dev\" --oneline b 2>/dev/null | sed 's/^/vn;/'; " +
            "c=/sys/devices/system/cpu/cpu0/cpufreq; " +
            "echo \"gov|$(cat $c/scaling_governor)|$(cat $c/energy_performance_preference 2>/dev/null)|$(cat $c/scaling_driver)\"; " +
            "nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>/dev/null | sed 's/^/gpu|/; s/, /|/'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const tp = []
                const di = []
                const mounts = {}
                for (const line of text.split("\n")) {
                    if (line.startsWith("vn;")) {
                        const f = line.split(";")
                        root.vnstat = { dayRx: +f[4], dayTx: +f[5], month: f[8], monthRx: +f[9], monthTx: +f[10] }
                        continue
                    }
                    const f = line.split("|")
                    if (f[0] === "hw" && f[1] === "k10temp" && f[2] === "Tctl") tp.push({ key: "tctl", path: f[3] })
                    else if (f[0] === "hw" && f[1] === "k10temp" && f[2] === "Tccd1") tp.push({ key: "ccd", path: f[3] })
                    else if (f[0] === "hw" && f[1] === "coretemp" && f[2] === "Package id 0") tp.push({ key: "tctl", path: f[3] })
                    else if (f[0] === "drive") {
                        di.push({ dev: f[1], model: f[3] })
                        if (f[2]) tp.push({ key: f[1], path: f[2] })
                    }
                    else if (f[0] === "df") {
                        const dev = f[1].replace("/dev/", "").replace(/p\d+$/, "")
                        // First mount wins, but "/" beats everything.
                        if (!mounts[dev] || f[2] === "/")
                            mounts[dev] = { mount: f[2], used: +f[3], size: +f[4] }
                    }
                    else if (f[0] === "dev") root.iface = f[1]
                    else if (f[0] === "ip") root.ip = f[1]
                    else if (f[0] === "gov") { root.governor = f[1]; root.epp = f[2]; root.cpuDriver = f[3] }
                    else if (f[0] === "gpu") { root.gpuName = f[1].replace(/^NVIDIA\s+GeForce\s+/, ""); root.gpuDriver = f[2] }
                }
                if (JSON.stringify(tp) !== JSON.stringify(root._tempPaths)) root._tempPaths = tp
                root._driveInfo = di
                root._mounts = mounts
            }
        }
    }

    Process {
        id: headset
        command: ["headsetcontrol", "-b", "-o", "json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const b = JSON.parse(text).devices[0].battery
                    root.hsCharging = b.status === "BATTERY_CHARGING"
                    root.hsLevel = (b.status === "BATTERY_AVAILABLE" || root.hsCharging) ? b.level : -1
                } catch (e) {
                    root.hsLevel = -1
                }
            }
        }
    }

    // nvidia-smi streaming one CSV line every 2 s.
    Process {
        id: gpuStream
        command: ["setpriv", "--pdeathsig", "TERM", "--", "nvidia-smi",
            "--query-gpu=temperature.gpu,utilization.gpu,utilization.memory,utilization.encoder,utilization.decoder," +
            "power.draw,power.limit,memory.used,memory.total,fan.speed,clocks.gr,clocks.mem,clocks.max.gr,pstate," +
            "pcie.link.gen.current,pcie.link.width.current",
            "--format=csv,noheader,nounits", "-lms", "2000"]
        stdout: SplitParser {
            onRead: data => {
                const g = data.split(",").map(s => s.trim())
                if (g.length < 16) return
                const n = i => { const v = parseFloat(g[i]); return isNaN(v) ? 0 : v }
                root.gpu = {
                    temp: n(0), load: n(1), memLoad: n(2), enc: n(3), dec: n(4),
                    power: n(5), limit: n(6) || 1, vramUsed: n(7) * 1048576, vramTotal: n(8) * 1048576,
                    fan: n(9), clock: n(10), memClock: n(11), maxClock: n(12), pstate: g[13],
                    pcieGen: n(14), pcieWidth: n(15)
                }
                root.gpuHist = root.push(root.gpuHist, root.gpu.load, root.histLen)
                root.gpuPowHist = root.push(root.gpuPowHist, root.gpu.power, root.histLen)
            }
        }
        onExited: if (root.active) gpuRetry.start()
    }
    Timer { id: gpuRetry; interval: 5000; onTriggered: if (root.active) gpuStream.running = true }

    // top in batch mode; the first frame (averages since start) is skipped.
    Process {
        id: topStream
        command: ["setpriv", "--pdeathsig", "TERM", "--", "top", "-b", "-d", "2", "-o", "%CPU", "-e", "m", "-w", "512"]
        environment: ({ LC_ALL: "C" })
        stdout: SplitParser {
            onRead: data => {
                // Blank lines between frames arrive glued to the next line.
                const line = data.replace(/^\n+/, "")
                if (line.startsWith("top -")) {
                    root._topFrames++
                    root._topReading = false
                    root._topList = []
                } else if (line.startsWith("Tasks:")) {
                    root.tasks = parseInt(line.slice(6))
                } else if (/^\s*PID\s/.test(line)) {
                    root._topReading = root._topFrames > 1
                } else if (root._topReading) {
                    const f = line.trim().split(/\s+/)
                    if (f.length < 12) return
                    const name = f.slice(11).join(" ")
                    if (name !== "top") root._topList.push({ name: name, cpu: +f[8] / (root.coreLoads.length || 1), mem: parseFloat(f[5]) * ({ k: 1 / 1048576, m: 1 / 1024, g: 1, t: 1024 }[f[5].slice(-1)] || 1 / 1024) })  // cpu: Irix % / threads, mem: RES in GiB
                    if (root._topList.length >= 6) {
                        root.procs = root._topList
                        root._topReading = false
                    }
                }
            }
        }
        onExited: if (root.active) topRetry.start()
    }
    Timer { id: topRetry; interval: 5000; onTriggered: if (root.active) topStream.running = true }
}
