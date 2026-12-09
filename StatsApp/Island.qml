import QtQuick
import QtQuick.Effects
import qs.CustomTheme

// One floating slab of the deck: the same liquid glass and shadow as the
// statusbar pill. It drops in from above with a short flap-open on creation.
Item {
    id: island

    default property alias content: body.data
    property int order: 0
    property real targetY: 0
    property real padding: 16
    // Shared wallpaper texture and its on-screen size (see StatsWindow).
    property var backdrop
    property size backdropSize: Qt.size(1, 1)

    // 1 = not yet shown, 0 = settled.
    readonly property real enter: enterTween.value
    Tween { id: enterTween; to: 1; duration: 900 }
    Timer { interval: 60 + island.order * 110; running: true; onTriggered: enterTween.to = 0 }

    y: targetY - enter * 26
    opacity: 1 - enter
    transform: Rotation {
        origin.x: island.width / 2
        origin.y: 0
        axis { x: 1; y: 0; z: 0 }
        angle: island.enter * -32
    }

    RectangularShadow {
        anchors.fill: glass
        radius: glass.radius
        blur: 18
        offset.y: 4
        color: Qt.rgba(Theme.shadow.r, Theme.shadow.g, Theme.shadow.b, 0.3)
    }

    LiquidGlass {
        id: glass
        anchors.fill: parent
        radius: 12
        tintAmount: 0.74
        blurRadius: 10
        source: island.backdrop
        backdropSize: island.backdropSize
        origin: Qt.point(island.x, island.y)
        // The glass never changes once settled: cache it so the per-frame
        // redraw caused by the fan does not rerun the refraction shader.
        layer.enabled: true
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: island.padding
    }
}
