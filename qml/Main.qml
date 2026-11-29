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
    // Screenbox structure: the player is an overlay owned by the shell,
    // not a tab. It opens whenever media starts and returns to the
    // browsing pages via its back button; playback continues underneath.
    property bool playerOpen: false
    readonly property bool fullscreenActive: visibility === Window.FullScreen

    Binding {
        target: Theme
        property: "scheme"
        value: appController.scheme
    }
    Binding {
        target: Theme
        property: "accent"
        value: appController.accent
    }

    Connections {
        target: mpvPlayer
        function onHasMediaChanged() {
            if (mpvPlayer.hasMedia)
                root.playerOpen = true
        }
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
            visible: !root.fullscreenActive && !root.playerOpen
            currentIndex: root.currentTab
            items: [
                { icon: "home", label: "Home" },
                { icon: "video_library", label: "Library" },
                { icon: "queue_music", label: "Playlists" },
                { icon: "settings", label: "Settings" }
            ]
            onActivated: (index) => root.currentTab = index
        }

        StackLayout {
            width: parent.width - ((root.fullscreenActive || root.playerOpen) ? 0 : 80)
            height: parent.height
            currentIndex: root.currentTab

            HomeScreen {}
            LibraryScreen {}
            PlaylistsScreen {}
            SettingsScreen {}
        }
    }

    // ---- player overlay (above the browsing pages) ----
    PlayerScreen {
        id: playerScreen
        anchors.fill: parent
        z: 10
        visible: root.playerOpen || root.fullscreenActive
        fullscreen: root.fullscreenActive
        onPipRequested: root.openPip()
        onFullscreenToggleRequested: root.toggleFullscreen()
        onCloseRequested: root.playerOpen = false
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

    // ---- hotkeys (Screenbox/YouTube-style + number-row window sizing) ----
    Shortcut {
        sequence: "Space"
        enabled: (root.playerOpen || root.pipOpen) && !playerScreen.dialogOpen
        onActivated: mpvPlayer.togglePaused()
    }
    Shortcut {
        sequence: "K"
        enabled: (root.playerOpen || root.pipOpen) && !playerScreen.dialogOpen
        onActivated: mpvPlayer.togglePaused()
    }
    Shortcut {
        sequence: "J"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekRelative(-10)
    }
    Shortcut {
        sequence: "L"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekRelative(10)
    }
    Shortcut {
        sequence: "Left"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekRelative(-5)
    }
    Shortcut {
        sequence: "Right"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekRelative(5)
    }
    Shortcut {
        sequence: "Up"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: mpvPlayer.volume = Math.min(100, mpvPlayer.volume + 5)
    }
    Shortcut {
        sequence: "Down"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: mpvPlayer.volume = Math.max(0, mpvPlayer.volume - 5)
    }
    Shortcut {
        sequence: "M"
        enabled: (root.playerOpen || root.pipOpen) && !playerScreen.dialogOpen
        onActivated: mpvPlayer.volume = mpvPlayer.volume === 0 ? 100 : 0
    }
    Shortcut {
        sequence: "F"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: root.toggleFullscreen()
    }
    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (root.fullscreenActive)
                root.visibility = Window.Windowed
            else if (root.playerOpen)
                root.playerOpen = false
        }
    }
    Shortcut {
        sequence: "P"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: root.pipOpen ? root.closePip() : root.openPip()
    }
    Shortcut {
        sequence: "S"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: appController.takeScreenshot()
    }
    Shortcut {
        sequence: "0"
        enabled: root.playerOpen && !playerScreen.dialogOpen
        onActivated: mpvPlayer.seekAbsolute(0)
    }
    Shortcut {
        sequence: "1"
        enabled: root.playerOpen && !root.fullscreenActive && !playerScreen.dialogOpen
        onActivated: root.resizeToVideo(0.5)
    }
    Shortcut {
        sequence: "2"
        enabled: root.playerOpen && !root.fullscreenActive && !playerScreen.dialogOpen
        onActivated: root.resizeToVideo(1.0)
    }
    Shortcut {
        sequence: "3"
        enabled: root.playerOpen && !root.fullscreenActive && !playerScreen.dialogOpen
        onActivated: root.resizeToVideo(1.5)
    }
    Shortcut {
        sequence: "4"
        enabled: root.playerOpen && !root.fullscreenActive && !playerScreen.dialogOpen
        onActivated: root.visibility = Window.Maximized
    }
}
