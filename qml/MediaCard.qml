import QtQuick
import Screenbox

// The media grid item, transcoded from the original's CommonGridViewItem:
// 16:9 thumbnail (real frame thumb when the controller has extracted one,
// type icon until then), an optional progress bar for history items, a
// title under it and a folder/type subtitle. Shared by Home's Recent
// grid, the Videos hub and search results.
MdCard {
    id: card

    property string title: ""
    property string subtitle: ""
    property string thumb: ""
    property bool isAudio: false
    property real progress: -1 // < 0 hides the bar (not a history item)
    property bool showMore: false

    signal moreClicked()

    width: 196
    height: 188
    clickable: true

    Column {
        anchors.fill: parent
        spacing: 8

        Item {
            width: parent.width
            height: 108

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusSmall
                color: Theme.surfaceContainerHigh
                visible: card.thumb === ""
                Icon {
                    anchors.centerIn: parent
                    name: card.isAudio ? "music_note" : "movie"
                    size: 36
                    iconColor: Theme.onSurfaceVariantColor
                }
            }
            Image {
                anchors.fill: parent
                source: card.thumb !== "" ? "file://" + card.thumb : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: card.thumb !== ""
            }
            Rectangle {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(1, card.progress))
                height: 4
                color: Theme.primary
                visible: card.progress >= 0
            }
            MdIconButton {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 2
                name: "more_vert"
                iconSize: 18
                width: 32
                height: 32
                visible: card.showMore
                onClicked: card.moreClicked()
            }
        }
        Text {
            width: parent.width
            text: card.title
            font.pixelSize: 13
            color: Theme.onSurfaceColor
            elide: Text.ElideRight
            maximumLineCount: 2
            wrapMode: Text.Wrap
        }
        Text {
            width: parent.width
            text: card.subtitle
            font.pixelSize: 11
            color: Theme.onSurfaceVariantColor
            elide: Text.ElideRight
        }
    }
}
