import QtQuick

// Horizontal bar. Optional second segment (level2) stacks after the first
// in a paler accent, e.g. RAM used + cache.
Rectangle {
    id: meter
    property real level: 0
    property real level2: 0
    property bool alert: false
    property color fill: alert ? Stats.hot : Stats.accent

    implicitHeight: 6
    radius: height / 2
    color: Stats.faint

    readonly property real a: Math.max(0, Math.min(1, level))
    readonly property real b: Math.max(0, Math.min(1 - a, level2))
    Tween { id: ta; to: meter.a }
    Tween { id: tb; to: meter.b }

    Rectangle {
        x: first.width
        height: meter.height
        radius: meter.radius
        width: meter.width * tb.value
        color: Qt.alpha(meter.fill, 0.38)
    }
    Rectangle {
        id: first
        height: meter.height
        radius: meter.radius
        width: Math.max(ta.value > 0.001 ? meter.height : 0, meter.width * ta.value)
        color: meter.fill
    }
}
