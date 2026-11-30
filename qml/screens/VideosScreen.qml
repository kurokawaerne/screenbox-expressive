import QtQuick
import QtQuick.Controls as C
import QtQuick.Dialogs
import QtQuick.Layouts
import Screenbox

// Videos hub, transcoded from the original VideosPage: an inner nav
// (All videos / Folders) under one page header. All videos is a grid
// over the controller's video-only view; Folders lists the library's
// folders and opens a folder page (back + folder name + its videos).
// Replaces v0.2.0's single flat Library page with its filter chips.
Item {
    id: screen

    property string hubView: "all" // all | folders | folder
    property string openFolderName: ""
    property int pendingIndex: -1
    property string pendingPath: ""

    function showAll() {
        appController.libraryGroup = ""
        hubView = "all"
    }
    function showFolders() {
        appController.libraryGroup = ""
        hubView = "folders"
    }
    function openFolder(folder, name) {
        appController.libraryGroup = folder
        openFolderName = name
        hubView = "folder"
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 36
        anchors.rightMargin: 36
        anchors.topMargin: 28
        spacing: 0

        // ---- header ----
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 48

            MdIconButton {
                name: "arrow_back"
                visible: screen.hubView === "folder"
                onClicked: screen.showFolders()
            }
            Text {
                text: screen.hubView === "folder" ? screen.openFolderName : "Videos"
                font.pixelSize: 28
                font.weight: Font.DemiBold
                color: Theme.onSurfaceColor
            }
            Text {
                Layout.leftMargin: 10
                text: appController.videoItems.length + " items"
                font.pixelSize: 13
                color: Theme.onSurfaceVariantColor
            }
            Item { Layout.fillWidth: true }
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

        // ---- inner nav (hidden inside a folder page) ----
        RowLayout {
            Layout.topMargin: 14
            Layout.bottomMargin: 14
            spacing: 8
            visible: screen.hubView !== "folder"

            MdChip {
                text: "All videos"
                selected: screen.hubView === "all"
                onClicked: screen.showAll()
            }
            MdChip {
                text: "Folders"
                selected: screen.hubView === "folders"
                onClicked: screen.showFolders()
            }
        }

        // ---- All videos / one folder's videos ----
        GridView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: screen.hubView !== "folders"
            clip: true
            cellWidth: 212
            cellHeight: 204
            model: appController.videoItems

            delegate: MediaCard {
                required property var modelData
                required property int index
                title: modelData.name
                subtitle: modelData.folderName + " · Video"
                thumb: modelData.thumb
                isAudio: modelData.isAudio
                showMore: true
                onClicked: appController.playPath(modelData.path)
                onMoreClicked: {
                    screen.pendingIndex = index
                    screen.pendingPath = modelData.path
                    itemMenu.openBelow(this)
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: screen.hubView !== "folders" && appController.videoItems.length === 0
            text: "No videos here yet. Add a folder — your Videos folder is scanned automatically."
            font.pixelSize: 14
            color: Theme.onSurfaceVariantColor
            wrapMode: Text.WordWrap
        }

        // ---- Folders ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: screen.hubView === "folders"
            spacing: 14

            // Scanned source folders, removable.
            Flow {
                Layout.fillWidth: true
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
                                iconColor: Theme.onSurfaceVariantColor
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData
                                font.pixelSize: 12
                                color: Theme.onSurfaceVariantColor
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

            GridView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: 212
                cellHeight: 120
                model: appController.libraryGroups

                delegate: MdCard {
                    required property var modelData
                    width: 196
                    height: 108
                    clickable: true
                    onClicked: screen.openFolder(modelData.folder, modelData.name)

                    Column {
                        anchors.fill: parent
                        spacing: 6

                        Icon {
                            name: "folder"
                            size: 36
                            iconColor: Theme.primary
                        }
                        Text {
                            width: parent.width
                            text: modelData.name
                            font.pixelSize: 14
                            font.weight: Font.Medium
                            color: Theme.onSurfaceColor
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: modelData.count + " items"
                            font.pixelSize: 12
                            color: Theme.onSurfaceVariantColor
                        }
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
                appController.playPath(screen.pendingPath)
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
                            iconColor: Theme.onSurfaceVariantColor
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                            font.pixelSize: 14
                            color: Theme.onSurfaceColor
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
                text: "No playlists yet — create one on the Playlists page."
                font.pixelSize: 13
                color: Theme.onSurfaceVariantColor
            }
        }
    }

    FolderDialog {
        id: folderDialog
        title: "Add a library folder"
        onAccepted: appController.addFolder(selectedFolder)
    }
}
