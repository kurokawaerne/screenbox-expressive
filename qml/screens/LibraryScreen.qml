import QtQuick
import QtQuick.Controls as C
import QtQuick.Dialogs
import QtQuick.Layouts
import Screenbox

// Library — media organized the Screenbox way: grouped by the folder it
// lives in (filter chips), sortable, with real video thumbnails
// (extracted by mpv into the cache; icon fallback until they land).
// v0.1.0 showed one flat, icon-only grid — Ernest: "not neatly
// organized", "no thumbnails".
Item {
    id: screen

    property int pendingIndex: -1
    property string pendingPath: ""

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        RowLayout {
            width: parent.width
            spacing: 10

            Text {
                Layout.alignment: Qt.AlignVCenter
                text: "Library"
                font.pixelSize: 24
                font.weight: Font.Medium
                color: Theme.onSurface
            }
            Text {
                Layout.alignment: Qt.AlignVCenter
                text: appController.libraryItems.length + " items"
                font.pixelSize: 13
                color: Theme.onSurfaceVariant
            }
            Item { Layout.fillWidth: true; height: 1 }
            MdIconButton {
                name: "sort"
                onClicked: sortMenu.openBelow(this)
            }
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

        // Folder filter chips: All + one per folder that holds media.
        Flickable {
            width: parent.width
            height: 36
            contentWidth: filterRow.implicitWidth
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: filterRow
                spacing: 8

                MdChip {
                    text: "All"
                    selected: appController.libraryGroup === ""
                    onClicked: appController.libraryGroup = ""
                }
                Repeater {
                    model: appController.libraryGroups
                    delegate: MdChip {
                        required property var modelData
                        text: modelData.name + " · " + modelData.count
                        selected: appController.libraryGroup === modelData.folder
                        onClicked: appController.libraryGroup = modelData.folder
                    }
                }
            }
        }

        // Scanned source folders, removable.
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
            height: parent.height - 176
            clip: true
            cellWidth: 208
            cellHeight: 200
            model: appController.libraryItems

            delegate: MdCard {
                id: card
                required property var modelData
                required property int index
                width: 196
                height: 188
                clickable: true
                onClicked: appController.playLibraryItem(index)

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
                            visible: modelData.thumb === ""
                            Icon {
                                anchors.centerIn: parent
                                name: modelData.isAudio ? "music_note" : "movie"
                                size: 36
                                iconColor: Theme.onSurfaceVariant
                            }
                        }
                        Image {
                            anchors.fill: parent
                            source: modelData.thumb !== "" ? "file://" + modelData.thumb : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: modelData.thumb !== ""
                        }
                        MdIconButton {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 2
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
                        width: parent.width
                        text: modelData.folderName + (modelData.isAudio ? " · Audio" : " · Video")
                        font.pixelSize: 11
                        color: Theme.onSurfaceVariant
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    MdMenu {
        id: sortMenu
        onAboutToShow: {
            model = [
                { text: "Name", checked: appController.librarySort === "name" },
                { text: "Folder", checked: appController.librarySort === "folder" },
                { text: "Newest first", checked: appController.librarySort === "newest" }
            ]
        }
        onItemClicked: (index) => appController.librarySort = ["name", "folder", "newest"][index]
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
