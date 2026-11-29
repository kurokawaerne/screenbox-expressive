import QtQuick
import QtQuick.Controls as C
import QtQuick.Layouts
import Screenbox

C.ApplicationWindow {
    id: root

    visible: true
    width: 1280
    height: 760
    minimumWidth: 860
    minimumHeight: 520
    title: "Screenbox Expressive"
    color: Theme.surface

    property int currentTab: 0
    property bool pipOpen: false
    readonly property bool fullscreenActive: visibility === Window.FullScreen

    Binding {
        target: Theme
        property: "dark"
        value: appController.theme !== "light"
    }

    function toggleFullscreen() {
        root.visibility = fullscreenActive ? Window.Windowed : Window.FullScreen
    }

    function openPip() {
        if (!mpvPlayer.hasMedia)
            return
        root.pipOpen = true
        playerScreen.videoItem.parent = pipSlot
    }

    function closePip() {
        playerScreen.videoItem.parent = playerScreen.videoHome
        root.pipOpen = false
    }

    function resizeToVideo(factor) {
        if (mpvPlayer.videoWidth <= 0 || mpvPlayer.videoHeight <= 0)
            return
        root.visibility = Window.Windowed
        var w = mpvPlayer.videoWidth * factor + 80
        var h = mpvPlayer.videoHeight * factor + 56 + 116
        root.width = Math.min(w, Screen.width * 0.95)
        root.height = Math.min(h, Screen.height * 0.95)
    }

    Row {
        anchors.fill: parent

        MdRail {
            height: parent.height
            visible: !root.fullscreenActive
            currentIndex: root.currentTab
            items: [
                { icon: "play_circle", label: "Player" },
                { icon: "video_library", label: "Library" },
                { icon: "queue_music", label: "Playlists" },
                { icon: "settings", label: "Settings" }
            ]
            onActivated: (index) => root.currentTab = index
        }

        StackLayout {
            width: parent.width - (root.fullscreenActive ? 0 : 80)
            height: parent.height
            currentIndex: root.currentTab

            PlayerScreen {
                id: playerScreen
                fullscreen: root.fullscreenActive
                onPipRequested: root.openPip()
                onFullscreenToggleRequested: root.toggleFullscreen()
            }
            LibraryScreen {}
            PlaylistsScreen {}
            SettingsScreen {}
        }
    }

    // ---- picture-in-picture: the SAME video item, reparented ----
    // NOTE: Window lives in QtQuick, NOT QtQuick.Controls — "C.Window"
    // failed the whole component load ("C.Window is not a type",
    // caught by the CI smoke test after the SCREENBOX_DIAG instrumentation
    // made the app report it).
    Window {
        id: pipWindow
        visible: root.pipOpen
        width: 384
        height: 216
        minimumWidth: 192
        minimumHeight: 108
        title: "Screenbox Expressive — PiP"
        flags: Qt.Window | Qt.WindowStaysOnTopHint
        color: "#000000"
        onClosing: root.closePip()

        Item {
            id: pipSlot
            anchors.fill: parent
        }

        Row {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 8
            spacing: 6

            MdIconButton {
                name: mpvPlayer.paused ? "play_arrow" : "pause"
                variant: "filled"
                onClicked: mpvPlayer.togglePaused()
            }
            MdIconButton {
                name: "close"
                variant: "tonal"
                onClicked: root.closePip()
            }
        }
    }

    // ---- hotkeys (YouTube-style + number-row window sizing) ----
    Shortcut {
        sequence: "Space"
        enabled: (root.currentTab === 0 || root.pipOpen) && !playerScreen.dialogOpen
        onActivated: mpvPlayer.togglePaused()
    }
    Shortcut {
        sequence: "K"
        enabled: (root.currentTab === 0 || root.pipOpen) && !playerScreen.dialogOpen
        onActivated: mpvPlayer.togglePaused()
    }
    Shortcut {
        sequence: "J"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekRelative(-10)
    }
    Shortcut {
        sequence: "L"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekRelative(10)
    }
    Shortcut {
        sequence: "Left"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekRelative(-5)
    }
    Shortcut {
        sequence: "Right"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekRelative(5)
    }
    Shortcut {
        sequence: "Up"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: mpvPlayer.volume = Math.min(100, mpvPlayer.volume + 5)
    }
    Shortcut {
        sequence: "Down"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: mpvPlayer.volume = Math.max(0, mpvPlayer.volume - 5)
    }
    Shortcut {
        sequence: "M"
        enabled: (root.currentTab === 0 || root.pipOpen) && !playerScreen.dialogOpen
        onActivated: mpvPlayer.volume = mpvPlayer.volume === 0 ? 100 : 0
    }
    Shortcut {
        sequence: "F"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: root.toggleFullscreen()
    }
    Shortcut {
        sequence: "Escape"
        enabled: root.fullscreenActive
        onActivated: root.visibility = Window.Windowed
    }
    Shortcut {
        sequence: "P"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: root.pipOpen ? root.closePip() : root.openPip()
    }
    Shortcut {
        sequence: "S"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: appController.takeScreenshot()
    }
    Shortcut {
        sequence: "0"
        enabled: root.currentTab === 0 && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekAbsolute(0)
    }
    Shortcut {
        sequence: "1"
        enabled: root.currentTab === 0 && !root.fullscreenActive && !playerScreen.dialogOpen
        onActivated: root.resizeToVideo(0.5)
    }
    Shortcut {
        sequence: "2"
        enabled: root.currentTab === 0 && !root.fullscreenActive && !playerScreen.dialogOpen
        onActivated: root.resizeToVideo(1.0)
    }
    Shortcut {
        sequence: "3"
        enabled: root.currentTab === 0 && !root.fullscreenActive && !playerScreen.dialogOpen
        onActivated: root.resizeToVideo(1.5)
    }
    Shortcut {
        sequence: "4"
        enabled: root.currentTab === 0 && !root.fullscreenActive && !playerScreen.dialogOpen
        onActivated: root.visibility = Window.Maximized
    }
}
