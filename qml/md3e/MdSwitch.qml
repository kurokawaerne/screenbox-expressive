import QtQuick
import QtQuick.Controls as C
import Screenbox

// MD3 switch on the official Controls Switch: outlined track when off,
// primary when on, thumb grows with a springy easing when switched on.
C.Switch {
    id: control

    implicitWidth: 52
    implicitHeight: 32
    padding: 0

    indicator: Rectangle {
        width: 52
        height: 32
        radius: 16
        color: control.checked ? Theme.primary : Theme.surfaceContainerHighest
        border.color: control.checked ? Theme.primary : Theme.outline
        border.width: 2
        opacity: control.enabled ? 1.0 : 0.38

        Rectangle {
            width: control.checked ? 24 : 16
            height: width
            radius: width / 2
            x: control.checked ? parent.width - width - 4 : (32 - width) / 2 - 2
            y: (parent.height - height) / 2
            color: control.checked ? Theme.onPrimaryColor : Theme.outline
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Behavior on width { NumberAnimation { duration: 160 } }
        }
    }

    contentItem: Item {}
}
