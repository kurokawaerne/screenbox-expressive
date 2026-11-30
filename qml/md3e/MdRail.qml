import QtQuick
import Screenbox

// MD3 navigation rail: logo mark on top, destinations with the active
// pill indicator + label. Items: [{icon: "movie", label: "Player"}].
Item {
    id: root

    property var items: []
    property int currentIndex: 0

    signal activated(int index)

    implicitWidth: 80

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 12
        spacing: 4

        // App logo — the one place a gradient is allowed.
        Rectangle {
            width: 48
            height: 48
            radius: 14
            anchors.horizontalCenter: parent.horizontalCenter
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#6750A4" }
                GradientStop { position: 1.0; color: "#B0538A" }
            }
            Icon {
                anchors.centerIn: parent
                name: "play_arrow"
                size: 28
                iconColor: "#FFFFFF"
            }
        }

        Item { width: 1; height: 16 }

        Repeater {
            model: root.items
            delegate: Item {
                id: dest
                required property var modelData
                required property int index
                readonly property bool active: root.currentIndex === index

                width: 64
                height: 56
                anchors.horizontalCenter: parent.horizontalCenter

                Column {
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle {
                        width: 56
                        height: 32
                        radius: 16
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: dest.active ? Theme.secondaryContainer : "transparent"

                        Icon {
                            anchors.centerIn: parent
                            name: dest.modelData.icon
                            size: 22
                            iconColor: dest.active ? Theme.onSecondaryContainerColor
                                                   : Theme.onSurfaceVariantColor
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: dest.modelData.label
                        font.pixelSize: 12
                        font.weight: dest.active ? Font.Medium : Font.Normal
                        color: Theme.onSurfaceColor
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.activated(dest.index)
                }
            }
        }
    }
}
