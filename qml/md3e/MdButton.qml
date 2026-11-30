import QtQuick
import Screenbox

// MD3 filled / tonal / text button: full-round expressive shape, 40dp.
Item {
    id: root

    property string text: ""
    property string iconName: ""
    property string variant: "filled" // filled | tonal | text

    signal clicked()

    implicitWidth: contentRow.implicitWidth + 40
    implicitHeight: 40
    opacity: enabled ? 1.0 : 0.38
    scale: mouse.pressed ? 0.96 : 1.0
    Behavior on scale { NumberAnimation { duration: 90 } }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: {
            if (root.variant === "filled")
                return mouse.pressed ? Qt.darker(Theme.primary, 1.12) : Theme.primary
            if (root.variant === "tonal")
                return Theme.secondaryContainer
            return mouse.containsMouse ? Theme.surfaceContainerHigh : "transparent"
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 8

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.iconName
                size: 18
                visible: root.iconName !== ""
                iconColor: root.variant === "filled" ? Theme.onPrimaryColor
                         : root.variant === "tonal" ? Theme.onSecondaryContainerColor
                         : Theme.primary
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.text
                font.pixelSize: 14
                font.weight: Font.Medium
                color: root.variant === "filled" ? Theme.onPrimaryColor
                     : root.variant === "tonal" ? Theme.onSecondaryContainerColor
                     : Theme.primary
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        onClicked: root.clicked()
    }
}
