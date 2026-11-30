import QtQuick
import QtQuick.Controls as C
import Screenbox

// MD3 menu as a Popup: rounded surfaceContainer sheet, rows with an
// optional leading check mark. Model: [{text, checked?, enabled?}].
// Open it with openBelow(someItem) so it anchors under its button.
C.Popup {
    id: menu

    property var model: []

    signal itemClicked(int index)

    parent: C.Overlay.overlay
    modal: false
    focus: true
    closePolicy: C.Popup.CloseOnEscape | C.Popup.CloseOnPressOutside
    padding: 8
    width: 236

    function openBelow(item) {
        var p = item.mapToItem(C.Overlay.overlay, 0, item.height)
        x = Math.max(8, p.x)
        y = p.y + 6
        open()
    }

    background: Rectangle {
        radius: Theme.radiusLarge
        color: Theme.surfaceContainer
        border.color: Theme.outlineVariant
        border.width: 1
    }

    contentItem: Column {
        spacing: 2

        Repeater {
            model: menu.model
            delegate: Item {
                id: row
                required property var modelData
                required property int index

                width: menu.width - 16
                height: 40
                opacity: modelData.enabled === false ? 0.38 : 1.0

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusSmall
                    color: rowMouse.containsMouse ? Theme.surfaceContainerHighest
                                                  : "transparent"
                }
                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    spacing: 10

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "check"
                        size: 18
                        visible: modelData.checked === true
                        iconColor: Theme.primary
                    }
                    Item {
                        width: 18
                        visible: modelData.checked !== true
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.text !== undefined ? modelData.text : ""
                        font.pixelSize: 14
                        color: Theme.onSurfaceColor
                        elide: Text.ElideRight
                    }
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: modelData.enabled !== false
                    onClicked: {
                        menu.close()
                        menu.itemClicked(row.index)
                    }
                }
            }
        }
    }
}
