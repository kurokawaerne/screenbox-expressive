import QtQuick
import QtQuick.Controls as C
import Screenbox

Item {
    id: screen

    property string selectedName: ""

    function selectedPlaylist() {
        for (var i = 0; i < appController.playlists.length; ++i)
            if (appController.playlists[i].name === selectedName)
                return appController.playlists[i]
        return null
    }

    Row {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 16

        // ---- playlist list ----
        Column {
            width: 280
            height: parent.height
            spacing: 12

            Row {
                width: parent.width
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 48
                    text: "Playlists"
                    font.pixelSize: 24
                    font.weight: Font.Medium
                    color: Theme.onSurfaceColor
                }
                MdIconButton {
                    name: "add"
                    variant: "tonal"
                    onClicked: createDialog.open()
                }
            }

            ListView {
                width: parent.width
                height: parent.height - 60
                clip: true
                model: appController.playlists
                spacing: 4

                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 52
                    radius: Theme.radiusMedium
                    color: screen.selectedName === modelData.name
                        ? Theme.secondaryContainer : "transparent"

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        spacing: 10
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "queue_music"
                            size: 22
                            iconColor: Theme.onSurfaceVariantColor
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: modelData.name
                                font.pixelSize: 14
                                color: Theme.onSurfaceColor
                            }
                            Text {
                                text: modelData.entries.length + " items"
                                font.pixelSize: 12
                                color: Theme.onSurfaceVariantColor
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: screen.selectedName = modelData.name
                    }
                }
            }
        }

        Rectangle {
            width: 1
            height: parent.height
            color: Theme.outlineVariant
        }

        // ---- detail pane ----
        Column {
            width: parent.width - 313
            height: parent.height
            spacing: 12

            property var playlist: screen.selectedPlaylist()

            Text {
                visible: parent.playlist === null
                text: "Select a playlist, or create one with +"
                font.pixelSize: 15
                color: Theme.onSurfaceVariantColor
            }

            Row {
                width: parent.width
                visible: parent.playlist !== null
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 300
                    text: parent.playlist ? parent.playlist.name : ""
                    font.pixelSize: 20
                    font.weight: Font.Medium
                    color: Theme.onSurfaceColor
                    elide: Text.ElideRight
                }
                MdButton {
                    text: "Play all"
                    iconName: "play_arrow"
                    variant: "tonal"
                    onClicked: appController.playPlaylist(screen.selectedName)
                }
                MdButton {
                    text: "Add current file"
                    iconName: "add"
                    variant: "text"
                    enabled: appController.currentPath !== ""
                    onClicked: appController.addToPlaylist(screen.selectedName,
                                                            appController.currentPath)
                }
                MdIconButton {
                    name: "delete"
                    onClicked: {
                        appController.deletePlaylist(screen.selectedName)
                        screen.selectedName = ""
                    }
                }
            }

            ListView {
                width: parent.width
                height: parent.height - 56
                clip: true
                visible: parent.playlist !== null
                model: parent.playlist ? parent.playlist.entries : []
                spacing: 4

                delegate: Rectangle {
                    id: entryRow
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 46
                    radius: Theme.radiusSmall
                    color: entryMouse.containsMouse ? Theme.surfaceContainerHigh
                                                    : Theme.surfaceContainer

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 4
                        spacing: 10
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "drag_handle"
                            size: 18
                            iconColor: Theme.onSurfaceVariantColor
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 90
                            text: modelData.displayName
                            font.pixelSize: 13
                            color: Theme.onSurfaceColor
                            elide: Text.ElideRight
                        }
                        MdIconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "close"
                            iconSize: 16
                            width: 32
                            height: 32
                            onClicked: appController.removeFromPlaylist(
                                           screen.selectedName, entryRow.index)
                        }
                    }
                    MouseArea {
                        id: entryMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        z: -1
                        onClicked: appController.playPlaylistFrom(
                                       screen.selectedName, entryRow.index)
                    }
                }
            }
        }
    }

    MdDialog {
        id: createDialog
        title: "New playlist"
        confirmText: "Create"
        onAccepted: {
            appController.createPlaylist(nameField.text)
            nameField.text = ""
        }

        C.TextField {
            id: nameField
            width: parent.width
            placeholderText: "Playlist name"
            color: Theme.onSurfaceColor
            placeholderTextColor: Theme.onSurfaceVariantColor
            font.pixelSize: 14
            padding: 12
            background: Rectangle {
                radius: Theme.radiusMedium
                color: Theme.surfaceContainerHighest
            }
        }
    }
}
