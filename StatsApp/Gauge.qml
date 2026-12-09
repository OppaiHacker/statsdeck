import QtQuick
import QtQuick.Shapes

// 270° instrument gauge: static tick ring, animated value arc with a tip
// marker, a warning zone, the reading in the middle and a sub value in the
// opening at the bottom.
Item {
    id: gauge

    property real value: -1
    property real max: 100
    property real warn: 80
    property string unit: "°"
    property string caption
    property string sub
    property string subLabel

    readonly property bool hasValue: value >= 0
    readonly property bool isHot: value >= warn
    readonly property color arcColor: isHot ? Stats.hot : Stats.accent
    Tween { id: shownTween; to: Math.max(0, Math.min(1, gauge.value / gauge.max)); duration: 450 }
    Tween { id: valueTween; to: Math.max(0, gauge.value); duration: 450 }
    readonly property real shown: shownTween.value
    readonly property real shownValue: valueTween.value

    implicitWidth: 160
    implicitHeight: 160

    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real r: width / 2 - 18          // value arc radius

    // Tick ring: a major tick every 10 %, minors every 2 %.
    Canvas {
        id: ticks
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const r0 = gauge.r + 9
            for (let i = 0; i <= 50; i++) {
                const a = (135 + 270 * i / 50) * Math.PI / 180
                const major = i % 5 === 0
                const len = major ? 7 : 3.5
                c.strokeStyle = i / 50 >= gauge.warn / gauge.max ? Qt.alpha(Stats.hot, major ? 0.8 : 0.5)
                                                                  : Qt.alpha(Stats.text, major ? 0.55 : 0.25)
                c.lineWidth = major ? 1.6 : 1
                c.beginPath()
                c.moveTo(gauge.cx + Math.cos(a) * r0, gauge.cy + Math.sin(a) * r0)
                c.lineTo(gauge.cx + Math.cos(a) * (r0 + len), gauge.cy + Math.sin(a) * (r0 + len))
                c.stroke()
            }
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Stats.faint
            strokeWidth: 10
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: gauge.cx; centerY: gauge.cy
                radiusX: gauge.r; radiusY: gauge.r
                startAngle: 135; sweepAngle: 270
            }
        }
        ShapePath {
            strokeColor: gauge.arcColor
            strokeWidth: 10
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: gauge.cx; centerY: gauge.cy
                radiusX: gauge.r; radiusY: gauge.r
                startAngle: 135
                sweepAngle: Math.max(0.1, 270 * gauge.shown)
            }
        }
    }

    // Tip marker riding the end of the value arc.
    Item {
        anchors.fill: parent
        rotation: 135 + 270 * gauge.shown
        visible: gauge.hasValue
        Rectangle {
            x: gauge.cx + gauge.r - 3
            y: gauge.cy - 3
            width: 6
            height: 6
            radius: 3
            color: Stats.text
        }
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -4
        spacing: -2
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            Text {
                text: gauge.hasValue ? Math.round(gauge.shownValue) : "--"
                color: gauge.isHot ? Stats.hot : Stats.text
                font.family: Stats.mono
                font.pixelSize: 34
                font.bold: true
            }
            Text {
                text: gauge.unit
                color: Stats.dim
                font.family: Stats.mono
                font.pixelSize: 18
                y: 4
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: gauge.caption
            color: Stats.dim
            font.family: Stats.sans
            font.pixelSize: 11
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        spacing: -2
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: gauge.sub
            color: Stats.accent
            font.family: Stats.mono
            font.pixelSize: 15
            font.bold: true
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: gauge.subLabel
            color: Stats.dim
            font.family: Stats.sans
            font.pixelSize: 10
        }
    }
}
