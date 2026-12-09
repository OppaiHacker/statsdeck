import QtQuick
import QtQuick.Layouts

// Section heading: icon, accent title, detail text and a dim right-side note.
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
    }
    Text {
        text: heading.detail
        color: Stats.text
        font.family: Stats.sans
        font.pixelSize: 13
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
    Text {
        text: heading.aside
        color: Stats.dim
        font.family: Stats.mono
        font.pixelSize: 11
    }
}
