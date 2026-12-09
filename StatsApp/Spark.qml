import QtQuick

// History graph: up to two series as smoothed lines over a soft area fill,
// a faint grid, the newest point marked, and the scale top in the corner.
Canvas {
    id: spark

    property var a: []
    property var b: []
    property real maxA: 0              // 0 = auto
    property real maxB: 0
    property color colA: Stats.accent
    property color colB: Stats.accent2
    property string scaleLabel        // shown top-left, e.g. "100 %"

    onAChanged: requestPaint()
    onBChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    Text {
        visible: spark.scaleLabel !== ""
        text: spark.scaleLabel
        color: Stats.dim
        font.family: Stats.mono
        font.pixelSize: 9
        x: 2
        y: 1
    }

    onPaint: {
        const c = getContext("2d")
        c.reset()
        c.strokeStyle = Stats.faint
        c.lineWidth = 1
        for (let i = 1; i < 4; i++) {
            const y = Math.round(height * i / 4) + 0.5
            c.beginPath(); c.moveTo(0, y); c.lineTo(width, y); c.stroke()
        }
        const draw = (arr, mx, col, fillA) => {
            if (arr.length < 2) return
            const m = mx > 0 ? mx : Math.max(1, ...arr) * 1.2
            const step = width / (Stats.histLen - 1)
            const x0 = width - (arr.length - 1) * step
            const pts = arr.map((v, i) => [x0 + i * step, height - 3 - (height - 8) * Math.min(1, Math.max(0, v) / m)])
            const path = () => {
                c.moveTo(pts[0][0], pts[0][1])
                for (let i = 1; i < pts.length; i++) {
                    const mx2 = (pts[i - 1][0] + pts[i][0]) / 2, my2 = (pts[i - 1][1] + pts[i][1]) / 2
                    c.quadraticCurveTo(pts[i - 1][0], pts[i - 1][1], mx2, my2)
                }
                c.lineTo(pts[pts.length - 1][0], pts[pts.length - 1][1])
            }
            c.beginPath()
            path()
            c.lineTo(width, height)
            c.lineTo(x0, height)
            c.closePath()
            c.fillStyle = Qt.alpha(col, fillA)
            c.fill()
            c.beginPath()
            path()
            c.strokeStyle = col
            c.lineWidth = 1.6
            c.stroke()
            const last = pts[pts.length - 1]
            c.beginPath()
            c.arc(last[0] - 2.5, last[1], 2.5, 0, Math.PI * 2)
            c.fillStyle = col
            c.fill()
        }
        draw(spark.b, spark.maxB, spark.colB, 0.10)
        draw(spark.a, spark.maxA, spark.colA, 0.20)
    }
}
