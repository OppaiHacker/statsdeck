import QtQuick
import QtQuick.Layouts

// Label on the left, value with a smaller dim unit on the right.
RowLayout {
    id: field
    property string label
    property string value
    property string unit
    property bool alert: false
    property color valueColor: alert ? Stats.hot : Stats.text
    property int valueSize: 13

    spacing: 4

    Text {
        text: field.label
        color: Stats.dim
        font.family: Stats.sans
        font.pixelSize: 12
        elide: Text.ElideRight
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignBaseline
    }
    Text {
        text: field.value
        color: field.valueColor
        font.family: Stats.mono
        font.pixelSize: field.valueSize
        Layout.alignment: Qt.AlignBaseline
    }
    Text {
        visible: field.unit !== ""
        text: field.unit
        color: Stats.dim
        font.family: Stats.mono
        font.pixelSize: 11
        Layout.alignment: Qt.AlignBaseline
    }
}
