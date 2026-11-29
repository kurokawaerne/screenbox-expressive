import QtQuick
import Screenbox

// MD3 card: surfaceContainer fill, 16dp expressive corners, optional click.
Rectangle {
    id: root

    property bool clickable: false
    property int padding: 12
    default property alias content: inner.data

    signal clicked()

    radius: Theme.radiusLarge
    color: mouse.pressed && clickable ? Theme.surfaceContainerHigh
         : Theme.surfaceContainer

    // Declared first so it sits UNDER the content: interactive children
    // (buttons inside the card) take their clicks first, clicks anywhere
    // else fall through to the card.
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.clickable
        onClicked: root.clicked()
    }

    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
