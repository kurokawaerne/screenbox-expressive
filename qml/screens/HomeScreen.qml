import QtQuick
import QtQuick.Controls as C
import QtQuick.Dialogs
import Screenbox

// Home — the start screen, like real Screenbox: continue watching when
// there is history, recently added media, and the open actions. With no
// library and no history it is a welcome screen guiding the first open.
Item {
    id: screen

    C.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth

        Column {
            width: parent.width - 40
            x: 20
            y: 20
            spacing: 18

            Row {
                width: parent.width
                spacing: 10

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Home"
                    font.pixelSize: 24
                    font.weight: Font.Medium
                    color: Theme.onSurface
                }
                Item { width: parent.width - 330; height: 1 }
                MdButton {
                    text: "Open files"
                    iconName: "folder_open"
                    variant: "filled"
                    onClicked: fileDialog.open()
                }
                MdButton {
                    text: "Add folder"
                    iconName: "add"
                    variant: "tonal"
                    onClicked: folderDialog.open()
                }
            }

            // ---- welcome / empty state ----
            Column {
                width: parent.width
                spacing: 8
                visible: appController.libraryItems.length === 0
                         && appController.recentItems.length === 0

                Icon {
                    name: "movie"
                    size: 56
                    iconColor: Theme.onSurfaceVariant
                }
                Text {
                    width: parent.width
                    text: "Welcome to Screenbox Expressive"
                    font.pixelSize: 20
                    font.weight: Font.Medium
                    color: Theme.onSurface
                }
                Text {
                    width: parent.width
                    text: "Open files, or add a folder — your Videos and Music folders are scanned automatically, and everything plays through your own mpv configuration."
                    font.pixelSize: 14
                    color: Theme.onSurfaceVariant
                    wrapMode: Text.WordWrap
                }
            }

            // ---- continue watching ----
            Text {
                visible: appController.recentItems.length > 0
                text: "Continue watching"
                font.pixelSize: 18
                font.weight: Font.Medium
                color: Theme.onSurface
            }

            ListView {
                width: parent.width
                height: 208
                visible: appController.recentItems.length > 0
                orientation: ListView.Horizontal
                spacing: 12
                clip: true
                model: appController.recentItems

                delegate: MdCard {
                    id: continueCard
                    required property var modelData
                    width: 248
                    height: 196
                    clickable: true
                    onClicked: appController.playPath(modelData.path)

                    Column {
                        anchors.fill: parent
                        spacing: 8

                        Item {
                            width: parent.width
                            height: 112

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
                            Rectangle {
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                width: parent.width * modelData.progress
                                height: 4
                                color: Theme.primary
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
                        Row {
                            width: parent.width
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 40
                                text: "Resume at " + modelData.posText
                                font.pixelSize: 11
                                color: Theme.onSurfaceVariant
                            }
                            MdIconButton {
                                name: "close"
                                iconSize: 16
                                width: 32
                                height: 32
                                onClicked: appController.removeFromHistory(continueCard.modelData.path)
                            }
                        }
                    }
                }
            }

            // ---- recently added ----
            Text {
                visible: appController.recentlyAdded.length > 0
                text: "Recently added"
                font.pixelSize: 18
                font.weight: Font.Medium
                color: Theme.onSurface
            }

            Flow {
                width: parent.width
                spacing: 12
                visible: appController.recentlyAdded.length > 0

                Repeater {
                    model: appController.recentlyAdded

                    delegate: MdCard {
                        required property var modelData
                        width: 200
                        height: 168
                        clickable: true
                        onClicked: appController.playPath(modelData.path)

                        Column {
                            anchors.fill: parent
                            spacing: 8

                            Item {
                                width: parent.width
                                height: 96

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusSmall
                                    color: Theme.surfaceContainerHigh
                                    visible: modelData.thumb === ""
                                    Icon {
                                        anchors.centerIn: parent
                                        name: modelData.isAudio ? "music_note" : "movie"
                                        size: 32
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
                            }
                            Text {
                                width: parent.width
                                text: modelData.name
                                font.pixelSize: 12
                                color: Theme.onSurface
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.Wrap
                            }
                            Text {
                                width: parent.width
                                text: modelData.folderName
                                font.pixelSize: 11
                                color: Theme.onSurfaceVariant
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            Item { width: 1; height: 8 }
        }
    }

    FileDialog {
        id: fileDialog
        title: "Open media files"
        fileMode: FileDialog.OpenFiles
        nameFilters: [
            "Media files (*.mp4 *.mkv *.webm *.avi *.mov *.mp3 *.flac *.ogg *.opus *.m4a *.wav)",
            "All files (*)"
        ]
        onAccepted: appController.playFiles(selectedFiles)
    }

    FolderDialog {
        id: folderDialog
        title: "Add a library folder"
        onAccepted: appController.addFolder(selectedFolder)
    }
}
