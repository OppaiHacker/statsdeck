import QtQuick

// Eased value stepped by the deck clock (Stats.frame, 24 fps) instead of a
// vsync-driven Behavior. `value` eases toward `to`; with motion off it jumps.
QtObject {
    id: tween

    property real to: 0
    property real value: 0
    property int duration: 400

    property real _from: 0
    property real _t: 1

    Component.onCompleted: value = to
    onToChanged: start(value)

    // Ease from `from` toward the current `to`.
    function start(from) {
        if (!Stats.motion || duration <= 0) {
            value = to
            _t = 1
            return
        }
        _from = from
        value = from
        _t = 0
    }

    property Connections _clock: Connections {
        target: Stats
        enabled: tween._t < 1
        function onFrame(dt) {
            tween._t = Math.min(1, tween._t + dt * 1000 / tween.duration)
            const e = 1 - Math.pow(1 - tween._t, 4)
            tween.value = tween._from + (tween.to - tween._from) * e
        }
    }
}
