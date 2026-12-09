import QtQuick
import QtQuick.Effects

// Monochrome icon from shared/icons, recolored like the statusbar icons.
Image {
    id: icon
    property string name
    property int size: 16
    property color tint: Stats.accent

    source: name ? Qt.resolvedUrl("../shared/icons/" + name + ".svg") : ""
    sourceSize: Qt.size(size, size)
    width: size
    height: size
    layer.enabled: true
    layer.effect: MultiEffect {
        colorization: 1.0
        colorizationColor: icon.tint
    }
}
