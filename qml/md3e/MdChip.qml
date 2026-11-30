import QtQuick
import Screenbox

// MD3 filter chip: 8dp corners, outlined when off, secondaryContainer
// with a leading check when selected.
Item {
    id: root

    property string text: ""
    property bool selected: false

    signal clicked()

    implicitWidth: row.implicitWidth + 28
    implicitHeight: 32
    opacity: enabled ? 1.0 : 0.38

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSmall
        color: root.selected ? Theme.secondaryContainer : "transparent"
        border.color: root.selected ? "transparent" : Theme.outlineVariant
        border.width: 1
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: 16
            visible: root.selected
            iconColor: Theme.onSecondaryContainerColor
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font.pixelSize: 13
            color: root.selected ? Theme.onSecondaryContainerColor
                                 : Theme.onSurfaceVariantColor
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        onClicked: root.clicked()
    }
}
