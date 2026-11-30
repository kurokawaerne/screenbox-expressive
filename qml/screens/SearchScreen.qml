import QtQuick
import QtQuick.Controls as C
import Screenbox

// Search results for the pane search box. The original opens dedicated
// search pages per library; this is the B1 form — one results grid over
// the whole library, straight from AppController.searchResults. The
// per-library search pages land in batch B4.
Item {
    id: screen

    property string query: ""
    signal activated()

    Column {
        anchors.fill: parent
        anchors.leftMargin: 36
        anchors.rightMargin: 36
        anchors.topMargin: 28
        spacing: 16

        Text {
            text: "Search"
            font.pixelSize: 28
            font.weight: Font.DemiBold
            color: Theme.onSurfaceColor
        }
        Text {
            text: appController.searchResults.length + " results for “"
                  + screen.query.trim() + "”"
            font.pixelSize: 13
            color: Theme.onSurfaceVariantColor
        }
        Text {
            width: parent.width
            visible: appController.searchResults.length === 0
            text: "Nothing in your library matches that yet."
            font.pixelSize: 14
            color: Theme.onSurfaceVariantColor
            wrapMode: Text.WordWrap
        }

        GridView {
            width: parent.width
            height: parent.height - 130
            clip: true
            cellWidth: 212
            cellHeight: 204
            model: appController.searchResults

            delegate: MediaCard {
                required property var modelData
                title: modelData.name
                subtitle: modelData.folderName + (modelData.isAudio ? " · Audio" : " · Video")
                thumb: modelData.thumb
                isAudio: modelData.isAudio
                onClicked: {
                    appController.playPath(modelData.path)
                    screen.activated()
                }
            }
        }
    }
}
