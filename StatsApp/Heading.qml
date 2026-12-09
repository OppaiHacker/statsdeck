import QtQuick
import QtQuick.Layouts

RowLayout {
    id: heading
    property string icon
    property string title
    property string detail
    property string aside

    spacing: 8

    Icon {
        visible: heading.icon !== ""
        name: heading.icon
        size: 16
        Layout.alignment: Qt.AlignVCenter
    }
    Text {
        text: heading.title
        color: Stats.accent
        font.family: Stats.sans
        font.pixelSize: 15
        font.bold: true
        Layout.minimumWidth: implicitWidth
    }
    Text {
        text: heading.detail
        color: Stats.text
        font.family: Stats.sans
        font.pixelSize: 13
        Layout.minimumWidth: implicitWidth
    }
    Text {
        text: heading.aside
        color: Stats.dim
        font.family: Stats.mono
        font.pixelSize: 11
        elide: Text.ElideLeft
        horizontalAlignment: Text.AlignRight
        Layout.fillWidth: true
        Layout.minimumWidth: 0
    }
}
