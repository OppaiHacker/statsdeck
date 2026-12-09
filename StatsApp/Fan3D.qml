import QtQuick
import qs.CustomTheme

// GPU cooler fan seen at an angle: a shroud plate with depth, the rotor in
// the tilted plane spinning at a rate tied to the real fan duty, and a still
// hub. The rotor is painted once; spinning only changes its rotation.
Item {
    id: fan

    property real duty: 0                       // %
    // deg/s. Saturates below 480 deg/s: at 24 fps a 9-blade rotor stepping
    // more than half a blade gap per frame would appear to spin backwards.
    Tween { id: speedTween; to: 450 * (1 - Math.exp(-fan.duty / 30)); duration: 1800 }
    readonly property real speed: speedTween.value

    implicitWidth: 136
    implicitHeight: 136

    Item {
        id: plane
        anchors.fill: parent
        transform: Rotation {
            origin.x: plane.width / 2
            origin.y: plane.height / 2
            axis { x: 1; y: -0.5; z: 0 }
            angle: 52
        }

        // Shroud: stacked plates give it thickness.
        Repeater {
            model: 5
            Rectangle {
                required property int index
                z: -index
                x: 0
                y: index * 1.8
                width: plane.width
                height: plane.height
                radius: 26
                color: index === 0 ? Qt.alpha(Theme.surface_container_high, 0.92)
                                   : Qt.darker(Theme.surface_container_high, 1.6 + index * 0.15)
                border.width: index === 0 ? 1 : 0
                border.color: Qt.alpha(Stats.accent, 0.55)
            }
        }

        // Opening.
        Rectangle {
            anchors.centerIn: parent
            width: parent.width - 16
            height: width
            radius: width / 2
            color: Qt.alpha("#000000", 0.45)
            border.width: 2
            border.color: Qt.alpha(Stats.accent, 0.85)
        }

        Canvas {
            id: rotor
            anchors.centerIn: parent
            width: parent.width - 26
            height: width
            onPaint: {
                const c = getContext("2d")
                c.reset()
                const cx = width / 2, cy = height / 2, r = width / 2
                const blades = 9
                for (let b = 0; b < blades; b++) {
                    c.save()
                    c.translate(cx, cy)
                    c.rotate(b * Math.PI * 2 / blades)
                    const g = c.createLinearGradient(r * 0.2, -r * 0.4, r * 0.8, r * 0.1)
                    g.addColorStop(0, Qt.lighter(Stats.accent, 1.35))
                    g.addColorStop(1, Qt.darker(Stats.accent, 1.8))
                    c.beginPath()
                    c.moveTo(r * 0.24, -r * 0.1)
                    c.quadraticCurveTo(r * 0.62, -r * 0.46, r * 0.98, -r * 0.2)
                    c.quadraticCurveTo(r * 0.78, r * 0.06, r * 0.26, r * 0.13)
                    c.closePath()
                    c.fillStyle = g
                    c.fill()
                    c.restore()
                }
            }
        }

        // Hub (does not spin).
        Rectangle {
            anchors.centerIn: parent
            width: rotor.width * 0.32
            height: width
            radius: width / 2
            color: Theme.surface_container_high
            border.width: 2
            border.color: Stats.accent
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.42
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: Qt.alpha(Stats.accent, 0.5)
            }
        }
    }

    // Spins on the deck clock (24 fps); each step redraws the deck window.
    Connections {
        target: Stats
        enabled: Stats.motion && fan.visible && fan.speed > 1
        function onFrame(dt) { rotor.rotation = (rotor.rotation + fan.speed * dt) % 360 }
    }
}
