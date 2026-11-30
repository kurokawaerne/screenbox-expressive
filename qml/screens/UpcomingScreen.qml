import QtQuick
import Screenbox

// Honest placeholder for a destination whose transcode batch has not
// landed yet (the v0.3.0 parity plan is built in batches B1–B4). The nav
// structure already matches the original; the page itself arrives with
// its batch instead of a fake half-page shipping early.
Item {
    id: screen

    property string iconName: "movie"
    property string title: ""
    property string note: ""

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 72, 440)
        spacing: 12

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: screen.iconName
            size: 56
            iconColor: Theme.onSurfaceVariantColor
        }
        Text {
            width: parent.width
            text: screen.title
            font.pixelSize: 24
            font.weight: Font.DemiBold
            color: Theme.onSurfaceColor
            horizontalAlignment: Text.AlignHCenter
        }
        Text {
            width: parent.width
            text: screen.note
            font.pixelSize: 14
            color: Theme.onSurfaceVariantColor
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
