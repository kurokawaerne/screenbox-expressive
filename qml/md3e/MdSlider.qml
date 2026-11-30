import QtQuick
import QtQuick.Controls as C
import Screenbox

// MD3 Expressive slider: thick rounded track, active segment in primary
// with a gap before the slim pill handle, stop indicator at the end.
// Built on the official Controls Slider (keyboard + accessibility free).
C.Slider {
    id: control

    implicitWidth: 200
    implicitHeight: 32
    padding: 0

    background: Item {
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2
        width: control.availableWidth
        height: 8

        Rectangle {
            anchors.fill: parent
            radius: 4
            color: Theme.surfaceContainerHighest
        }
        Rectangle {
            height: parent.height
            width: Math.max(0, control.visualPosition * parent.width - 6)
            radius: 4
            color: control.enabled ? Theme.primary : Theme.onSurfaceVariantColor
        }
        Rectangle {
            width: 4
            height: 4
            radius: 2
            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.onSurfaceVariantColor
            opacity: 0.8
        }
    }

    handle: Rectangle {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2
        width: control.pressed ? 2 : 4
        height: 24
        radius: 2
        color: control.enabled ? Theme.primary : Theme.onSurfaceVariantColor
        Behavior on width { NumberAnimation { duration: 80 } }
    }
}
