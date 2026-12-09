import QtQuick

// Isometric 3D landscape of per-thread CPU load: threads run along the front
// edge, time recedes into the back (newest in front). Each sample is painted
// once; the slide-in of the new row only moves the finished picture, so the
// animation itself repaints nothing.
Item {
    id: scape

    property var rows: []              // oldest first, each = loads 0..1 per thread

    readonly property int depth: Stats.scapeDepth
    readonly property int n: rows.length ? rows[rows.length - 1].length : 16
    readonly property real cw: width * 0.6 / n             // step along the thread axis
    readonly property real tw: width * 0.36 / depth        // step along the time axis
    readonly property real th: tw * 0.5
    readonly property real slope: 0.25
    readonly property real ox: 4
    readonly property real oy: height - 18 - n * cw * slope
    readonly property real maxH: oy - depth * th - 4

    function pt(i, t, z) {
        return [ox + i * cw + t * tw, oy + i * cw * slope - t * th - z]
    }

    onWidthChanged: { floor.requestPaint(); bars.requestPaint() }
    onHeightChanged: { floor.requestPaint(); bars.requestPaint() }

    property bool pendingSlide: false
    onRowsChanged: {
        pendingSlide = Stats.motion && rows.length > 1
        bars.requestPaint()
    }

    // Floor grid and axis labels (static).
    Canvas {
        id: floor
        anchors.fill: parent
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const n = scape.n, D = scape.depth
            const P = scape.pt
            const quad = [P(0, 0, 0), P(n, 0, 0), P(n, D, 0), P(0, D, 0)]
            c.beginPath()
            c.moveTo(quad[0][0], quad[0][1])
            quad.forEach(p => c.lineTo(p[0], p[1]))
            c.closePath()
            c.fillStyle = Qt.alpha(Stats.accent, 0.04)
            c.fill()
            c.strokeStyle = Qt.alpha(Stats.text, 0.18)
            c.lineWidth = 1
            c.stroke()
            c.strokeStyle = Qt.alpha(Stats.text, 0.07)
            for (let i = 4; i < n; i += 4) {
                const a = P(i, 0, 0), b = P(i, D, 0)
                c.beginPath(); c.moveTo(a[0], a[1]); c.lineTo(b[0], b[1]); c.stroke()
            }
            for (let t = 5; t < D; t += 5) {
                const a = P(0, t, 0), b = P(n, t, 0)
                c.beginPath(); c.moveTo(a[0], a[1]); c.lineTo(b[0], b[1]); c.stroke()
            }
            c.font = "9px '" + Stats.mono + "'"
            c.fillStyle = Stats.dim
            const l0 = P(0.5, 0, 0), l1 = P(n - 0.5, 0, 0), lb = P(0, D, 0)
            c.textAlign = "center"
            c.fillText("0", l0[0], l0[1] + 14)
            c.fillText(String(n - 1), l1[0], l1[1] + 14)
            c.fillText("wątek", (l0[0] + l1[0]) / 2, (l0[1] + l1[1]) / 2 + 16)
            c.textAlign = "left"
            c.fillText("−" + (D * Stats.interval / 1000) + " s", lb[0] + 4, lb[1] - 4)
        }
    }

    // 1 = picture shifted one row toward the viewer, 0 = in place.
    Tween { id: slide; to: 0; duration: 550 }

    Canvas {
        id: bars
        x: -scape.tw * slide.value
        y: scape.th * slide.value
        width: scape.width
        height: scape.height
        renderTarget: Canvas.FramebufferObject

        onPainted: {
            if (!scape.pendingSlide) return
            scape.pendingSlide = false
            slide.start(1)
        }

        onPaint: {
            const c = getContext("2d")
            c.reset()
            const rows = scape.rows
            const R = rows.length
            if (!R) return
            const n = scape.n, D = scape.depth, P = scape.pt
            const base = Stats.accent
            const front = Qt.darker(base, 1.9)
            const side = Qt.darker(base, 2.7)
            const peak = Qt.lighter(base, 1.45)
            const poly = (pts, fill) => {
                c.beginPath()
                c.moveTo(pts[0][0], pts[0][1])
                for (let k = 1; k < pts.length; k++) c.lineTo(pts[k][0], pts[k][1])
                c.closePath()
                c.fillStyle = fill
                c.fill()
            }
            // Back (old) to front (new); within a row low thread to high,
            // because higher threads sit nearer the viewer.
            for (let k = Math.min(R - 1, D); k >= 0; k--) {
                const row = rows[R - 1 - k]
                const fade = Math.max(0, 1 - k / (D + 0.5))
                const newest = k === 0
                for (let i = 0; i < n; i++) {
                    const v = Math.max(0, Math.min(1, row[i] || 0))
                    const h = Math.max(1.5, v * scape.maxH)
                    const i0 = i + 0.14, i1 = i + 0.86, t0 = k + 0.14, t1 = k + 0.86
                    poly([P(i0, t0, 0), P(i1, t0, 0), P(i1, t0, h), P(i0, t0, h)], Qt.alpha(front, fade))
                    poly([P(i1, t0, 0), P(i1, t1, 0), P(i1, t1, h), P(i1, t0, h)], Qt.alpha(side, fade))
                    const top = [P(i0, t0, h), P(i1, t0, h), P(i1, t1, h), P(i0, t1, h)]
                    poly(top, v > 0.85 ? Qt.alpha(peak, fade) : Qt.alpha(base, fade * (0.3 + 0.7 * v)))
                    if (newest) {
                        c.strokeStyle = Qt.alpha(peak, 0.9)
                        c.lineWidth = 1
                        c.beginPath()
                        c.moveTo(top[0][0], top[0][1])
                        top.forEach(p => c.lineTo(p[0], p[1]))
                        c.closePath()
                        c.stroke()
                    }
                }
            }
        }

    }
}
