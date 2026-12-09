import QtQuick

// One cell per CPU thread: a vertical load bar and the current clock in GHz.
// The fastest thread's clock is highlighted.
Row {
    id: strip

    property var loads: []
    property var mhz: []
    readonly property int n: Math.max(loads.length, mhz.length)
    readonly property real peak: mhz.length ? Math.max(...mhz) : 0

    spacing: 3

    Repeater {
        model: strip.n
        Column {
            required property int index
            width: (strip.width - strip.spacing * (strip.n - 1)) / strip.n
            spacing: 3

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 6
                height: 24
                radius: 2
                color: Stats.faint
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    radius: 2
                    height: Math.max(2, parent.height * loadTween.value)
                    color: Stats.accent
                    Tween { id: loadTween; to: Math.min(1, strip.loads[index] || 0); duration: 300 }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property real v: strip.mhz[index] || 0
                text: (v / 1000).toFixed(1)
                color: v > 0 && v === strip.peak ? Stats.accent : Stats.dim
                font.family: Stats.mono
                font.pixelSize: 9
            }
        }
    }
}
