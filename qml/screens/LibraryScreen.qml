import QtQuick
import QtQuick.Controls as C
import QtQuick.Dialogs
import Screenbox

Item {
    id: screen

    property int pendingIndex: -1
    property string pendingPath: ""

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        Row {
            width: parent.width
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Library"
                font.pixelSize: 24
                font.weight: Font.Medium
                color: Theme.onSurface
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: appController.libraryItems.length + " items"
                font.pixelSize: 13
                color: Theme.onSurfaceVariant
            }
            Item { width: Math.max(0, parent.width - 420); height: 1 }
            MdIconButton {
                name: "refresh"
                onClicked: appController.refreshLibrary()
            }
            MdButton {
                text: "Add folder"
                iconName: "add"
                variant: "tonal"
                onClicked: folderDialog.open()
            }
        }

        // Scanned folders as removable chips
        Flow {
            width: parent.width
            spacing: 8

            Repeater {
                model: appController.libraryFolders
                delegate: Rectangle {
                    required property var modelData
                    height: 32
                    width: chipRow.implicitWidth + 20
                    radius: Theme.radiusSmall
                    color: Theme.surfaceContainer

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 6

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "folder"
                            size: 16
                            iconColor: Theme.onSurfaceVariant
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData
                            font.pixelSize: 12
                            color: Theme.onSurfaceVariant
                        }
                        MdIconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "close"
                            iconSize: 14
                            width: 24
                            height: 24
                            onClicked: appController.removeFolder(modelData)
                        }
                    }
                }
            }
        }

        Text {
            width: parent.width
            visible: appController.libraryItems.length === 0
            text: "No media found yet. Add a folder — your Videos and Music folders are scanned automatically."
            font.pixelSize: 14
            color: Theme.onSurfaceVariant
            wrapMode: Text.WordWrap
        }

        GridView {
            width: parent.width
            height: parent.height - 130
            clip: true
            cellWidth: 196
            cellHeight: 122
            model: appController.libraryItems

            delegate: MdCard {
                id: card
                required property var modelData
                required property int index
                width: 184
                height: 110
                clickable: true
                onClicked: appController.playLibraryItem(index)

                Column {
                    anchors.fill: parent
                    spacing: 8

                    Row {
                        width: parent.width
                        spacing: 6
                        Icon {
                            name: modelData.isAudio ? "music_note" : "movie"
                            size: 28
                            iconColor: Theme.primary
                        }
                        Item { width: parent.width - 76; height: 1 }
                        MdIconButton {
                            name: "more_vert"
                            iconSize: 18
                            width: 32
                            height: 32
                            onClicked: {
                                screen.pendingIndex = card.index
                                screen.pendingPath = modelData.path
                                itemMenu.openBelow(this)
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        text: modelData.name
                        font.pixelSize: 13
                        color: Theme.onSurface
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                    }
                    Text {
                        text: modelData.isAudio ? "Audio" : "Video"
                        font.pixelSize: 11
                        color: Theme.onSurfaceVariant
                    }
                }
            }
        }
    }

    MdMenu {
        id: itemMenu
        model: [
            { text: "Play" },
            { text: "Add to queue" },
            { text: "Add to playlist…" }
        ]
        onItemClicked: (index) => {
            if (index === 0)
                appController.playLibraryItem(screen.pendingIndex)
            else if (index === 1) {
                mpvPlayer.loadFile(screen.pendingPath, true)
                appController.showStatus("Queued: " + screen.pendingPath.split("/").pop())
            } else if (index === 2)
                playlistPicker.open()
        }
    }

    MdDialog {
        id: playlistPicker
        title: "Add to playlist"
        confirmText: "Close"
        showDismiss: false

        Column {
            width: parent.width
            spacing: 4

            Repeater {
                model: appController.playlists
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 44
                    radius: Theme.radiusSmall
                    color: pickMouse.containsMouse ? Theme.surfaceContainerHighest
                                                   : "transparent"

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        spacing: 10
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "queue_music"
                            size: 20
                            iconColor: Theme.onSurfaceVariant
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                            font.pixelSize: 14
                            color: Theme.onSurface
                        }
                    }
                    MouseArea {
                        id: pickMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            appController.addToPlaylist(modelData.name, screen.pendingPath)
                            playlistPicker.close()
                        }
                    }
                }
            }
            Text {
                visible: appController.playlists.length === 0
                text: "No playlists yet — create one on the Playlists tab."
                font.pixelSize: 13
                color: Theme.onSurfaceVariant
            }
        }
    }

    FolderDialog {
        id: folderDialog
        title: "Add a library folder"
        onAccepted: appController.addFolder(selectedFolder)
    }
}
