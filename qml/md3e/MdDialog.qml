import QtQuick
import QtQuick.Controls as C
import Screenbox

// MD3 dialog: 28dp corners, surfaceContainerHigh, headline + custom
// content + text/filled action row. Content goes into the default slot.
C.Popup {
    id: dialog

    property string title: ""
    property string confirmText: "OK"
    property string dismissText: "Cancel"
    property bool showDismiss: true
    default property alias content: body.data

    signal accepted()
    signal rejected()

    parent: C.Overlay.overlay
    anchors.centerIn: parent
    modal: true
    focus: true
    closePolicy: C.Popup.CloseOnEscape
    padding: 0
    width: 420

    background: Rectangle {
        radius: Theme.radiusXLarge
        color: Theme.surfaceContainerHigh
    }

    contentItem: Column {
        spacing: 16

        Text {
            text: dialog.title
            font.pixelSize: 22
            color: Theme.onSurfaceColor
            topPadding: 24
            leftPadding: 24
            rightPadding: 24
            visible: dialog.title !== ""
        }

        Item {
            width: parent.width
            height: body.implicitHeight

            Column {
                id: body
                anchors.fill: parent
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                spacing: 12
            }
        }

        Item {
            width: parent.width
            height: actions.implicitHeight + 20

            Row {
                id: actions
                anchors.right: parent.right
                anchors.rightMargin: 24
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                spacing: 8

                MdButton {
                    text: dialog.dismissText
                    variant: "text"
                    visible: dialog.showDismiss
                    onClicked: {
                        dialog.close()
                        dialog.rejected()
                    }
                }
                MdButton {
                    text: dialog.confirmText
                    variant: "filled"
                    onClicked: {
                        dialog.close()
                        dialog.accepted()
                    }
                }
            }
        }
    }
}
