import QtQuick
import QtQuick.Controls as C
import QtQuick.Dialogs
import QtQuick.Layouts
import Screenbox

// Home, transcoded from the original HomePage: page header with the Open
// split button (Files / Folder / URL), a welcome panel when the library
// is empty, and ONE Recent grid — recently played first (with progress),
// falling back to recently added. v0.2.0's horizontal "Continue
// watching" / "Recently added" rows were a streaming-app pattern, not
// Screenbox's; they are gone.
Item {
    id: screen

    property string pendingPath: ""
    readonly property var recentModel: appController.recentItems.length > 0
                                       ? appController.recentItems
                                       : appController.recentlyAdded
    // recentlyAdded derives from the unfiltered library, unlike the
    // group-filtered hub views — it is the reliable "library exists" test.
    readonly property bool hasLibrary: appController.recentlyAdded.length > 0

    C.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth

        ColumnLayout {
            width: parent.width - 72
            x: 36
            y: 28
            spacing: 0

            // ---- header: title + Open split button ----
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 48

                Text {
                    text: "Home"
                    font.pixelSize: 28
                    font.weight: Font.DemiBold
                    color: Theme.onSurfaceColor
                    Layout.fillWidth: true
                }
                MdButton {
                    text: "Open files"
                    iconName: "folder_open"
                    variant: "filled"
                    onClicked: fileDialog.open()
                }
                MdIconButton {
                    name: "expand_more"
                    variant: "tonal"
                    onClicked: openMenu.openBelow(this)
                }
            }

            // ---- welcome panel (original's empty-library state) ----
            MdCard {
                Layout.fillWidth: true
                Layout.preferredHeight: 236
                Layout.topMargin: 24
                visible: !screen.hasLibrary && screen.recentModel.length === 0

                ColumnLayout {
                    width: parent.width
                    spacing: 10

                    Icon {
                        name: "movie"
                        size: 48
                        iconColor: Theme.onSurfaceVariantColor
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Welcome to Screenbox Expressive"
                        font.pixelSize: 20
                        font.weight: Font.Medium
                        color: Theme.onSurfaceColor
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Open files, or add a folder — your Videos and Music folders are scanned automatically, and everything plays through your own mpv configuration."
                        font.pixelSize: 14
                        color: Theme.onSurfaceVariantColor
                        wrapMode: Text.WordWrap
                    }
                    RowLayout {
                        spacing: 10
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
                }
            }

            // ---- Recent ----
            Text {
                Layout.topMargin: 22
                Layout.bottomMargin: 12
                visible: screen.recentModel.length > 0
                text: "Recent"
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: Theme.onSurfaceColor
            }

            GridView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.ceil(count / Math.max(1, Math.floor(width / cellWidth)))
                                        * cellHeight
                visible: count > 0
                clip: true
                interactive: false
                cellWidth: 212
                cellHeight: 204
                model: screen.recentModel

                delegate: MediaCard {
                    required property var modelData
                    title: modelData.name
                    subtitle: modelData.folderName
                    thumb: modelData.thumb
                    isAudio: modelData.isAudio
                    progress: modelData.progress !== undefined ? modelData.progress : -1
                    showMore: appController.recentItems.length > 0
                    onClicked: appController.playPath(modelData.path)
                    onMoreClicked: {
                        screen.pendingPath = modelData.path
                        historyMenu.openBelow(this)
                    }
                }
            }

            Item { Layout.preferredHeight: 16 }
        }
    }

    MdMenu {
        id: openMenu
        model: [
            { text: "Open files…" },
            { text: "Open folder…" },
            { text: "Open URL…" }
        ]
        onItemClicked: (index) => {
            if (index === 0)
                fileDialog.open()
            else if (index === 1)
                openFolderDialog.open()
            else
                urlDialog.open()
        }
    }

    MdMenu {
        id: historyMenu
        model: [
            { text: "Play" },
            { text: "Remove from history" }
        ]
        onItemClicked: (index) => {
            if (index === 0)
                appController.playPath(screen.pendingPath)
            else
                appController.removeFromHistory(screen.pendingPath)
        }
    }

    MdDialog {
        id: urlDialog
        title: "Open URL"
        confirmText: "Play"
        onAccepted: {
            if (urlField.text.trim() !== "")
                mpvPlayer.loadFile(urlField.text.trim())
            urlField.text = ""
        }

        C.TextField {
            id: urlField
            width: parent.width
            placeholderText: "https://… or a stream address"
            color: Theme.onSurfaceColor
            placeholderTextColor: Theme.onSurfaceVariantColor
            font.pixelSize: 14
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
        id: openFolderDialog
        title: "Open a folder"
        onAccepted: appController.playFiles([selectedFolder])
    }

    FolderDialog {
        id: folderDialog
        title: "Add a library folder"
        onAccepted: appController.addFolder(selectedFolder)
    }
}
