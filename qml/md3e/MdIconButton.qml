import QtQuick
import Screenbox

// MD3 icon button: "standard" (plain), "tonal" (secondary container) or
// "filled" (primary). Full-round, 40dp touch target.
Item {
    id: root

    property string name: ""
    property string variant: "standard" // standard | tonal | filled
    property int iconSize: 22
    property bool toggled: false

    signal clicked()

    implicitWidth: 40
    implicitHeight: 40
    opacity: enabled ? 1.0 : 0.38

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: {
            if (root.variant === "filled")
                return root.toggled ? Theme.primary : Theme.surfaceContainerHighest
            if (root.variant === "tonal")
                return Theme.secondaryContainer
            return mouse.pressed ? Theme.surfaceContainerHighest
                 : mouse.containsMouse ? Theme.surfaceContainerHigh
                 : "transparent"
        }

        Icon {
            anchors.centerIn: parent
            name: root.name
            size: root.iconSize
            iconColor: root.variant === "filled"
                ? (root.toggled ? Theme.onPrimaryColor : Theme.onSurfaceVariantColor)
                : root.variant === "tonal" ? Theme.onSecondaryContainerColor
                : Theme.onSurfaceVariantColor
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
