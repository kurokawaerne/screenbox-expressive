import QtQuick
import QtQuick.Controls as C
import QtQuick.Dialogs
import QtQuick.Layouts
import Screenbox

Item {
    id: screen

    property bool fullscreen: false
    readonly property bool dialogOpen: urlDialog.opened
    property bool controlsVisible: true
    property bool queueVisible: false
    property string aspectMode: "" // "", "16:9", "4:3"
    property bool panscanOn: false

    // Exposed so Main can move the single video item into the PiP window
    // (and back) — one item, one libmpv render context.
    property alias videoItem: video
    property alias videoHome: videoSlot

    signal pipRequested()
    signal fullscreenToggleRequested()
    signal closeRequested()

    function formatTime(seconds) {
        if (!seconds || seconds < 0 || !isFinite(seconds))
            seconds = 0
        var total = Math.floor(seconds)
        var h = Math.floor(total / 3600)
        var m = Math.floor((total % 3600) / 60)
        var s = total % 60
        function pad(v) { return v < 10 ? "0" + v : "" + v }
        return h > 0 ? h + ":" + pad(m) + ":" + pad(s)
                     : m + ":" + pad(s)
    }

    function pokeControls() {
        controlsVisible = true
        hideTimer.restart()
    }

    // (Re)start the auto-hide clock whenever playback state changes —
    // v0.1.0 only poked it from the video MouseArea, so the controls
    // stayed up forever once the pointer rested on the overlay itself.
    Connections {
        target: mpvPlayer
        function onPausedChanged() { screen.pokeControls() }
        function onHasMediaChanged() { screen.pokeControls() }
    }

    Timer {
        id: hideTimer
        interval: 3500
        onTriggered: {
            if (mpvPlayer.hasMedia && !mpvPlayer.paused)
                screen.controlsVisible = false
        }
    }

    Column {
        anchors.fill: parent

        // ---- top bar (hidden in fullscreen) ----
        Item {
            width: parent.width
            height: 56
            visible: !screen.fullscreen

            Row {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 4

                MdIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "arrow_back"
                    onClicked: screen.closeRequested()
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 160
                    text: mpvPlayer.mediaTitle !== "" ? mpvPlayer.mediaTitle
                        : "Screenbox Expressive"
                    font.pixelSize: 17
                    font.weight: Font.Medium
                    color: Theme.onSurfaceColor
                    elide: Text.ElideRight
                }
                MdIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "folder_open"
                    onClicked: fileDialog.open()
                }
                MdIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "link"
                    onClicked: urlDialog.open()
                }
            }
        }

        // ---- video + queue row ----
        Row {
            width: parent.width
            height: parent.height - (screen.fullscreen ? 0 : 56)

            Item {
                id: videoArea
                width: parent.width - (screen.queueVisible ? 320 : 0)
                height: parent.height

                Rectangle {
                    anchors.fill: parent
                    color: "#000000"
                }

                Item {
                    id: videoSlot
                    anchors.fill: parent

                    VideoItem {
                        id: video
                        anchors.fill: parent
                        player: mpvPlayer
                    }
                }

                // Empty state
                Column {
                    anchors.centerIn: parent
                    spacing: 12
                    visible: !mpvPlayer.hasMedia

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "movie"
                        size: 64
                        iconColor: Theme.onSurfaceVariantColor
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Open a file or drop one in from the Library"
                        font.pixelSize: 15
                        color: Theme.onSurfaceVariantColor
                    }
                }

                // Gesture layer: tap = controls, double-tap = seek/play,
                // horizontal drag = seek, vertical drag = volume, wheel = volume.
                MouseArea {
                    id: gestures
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: screen.controlsVisible ? Qt.ArrowCursor
                                                        : Qt.BlankCursor

                    property real pressX: 0
                    property real pressY: 0
                    property real startPos: 0
                    property real startVol: 0
                    property int dragAxis: 0 // 0 undecided, 1 seek, 2 volume
                    property bool wasDrag: false

                    onPressed: (mouse) => {
                        pressX = mouse.x
                        pressY = mouse.y
                        startPos = mpvPlayer.position
                        startVol = mpvPlayer.volume
                        dragAxis = 0
                        wasDrag = false
                        pokeControls()
                    }
                    onPositionChanged: (mouse) => {
                        if (!pressed) {
                            pokeControls()
                            return
                        }
                        var dx = mouse.x - pressX
                        var dy = mouse.y - pressY
                        if (dragAxis === 0 && (Math.abs(dx) > 14 || Math.abs(dy) > 14))
                            dragAxis = Math.abs(dx) >= Math.abs(dy) ? 1 : 2
                        if (dragAxis === 1 && mpvPlayer.duration > 0) {
                            var delta = dx / width * mpvPlayer.duration * 0.5
                            appController.showStatus("Seek to "
                                + screen.formatTime(Math.max(0, Math.min(mpvPlayer.duration, startPos + delta))))
                        } else if (dragAxis === 2) {
                            mpvPlayer.volume = Math.max(0, Math.min(100, startVol - dy / 150 * 100))
                        }
                    }
                    onReleased: (mouse) => {
                        wasDrag = dragAxis !== 0
                        if (dragAxis === 1 && mpvPlayer.duration > 0) {
                            var dx = mouse.x - pressX
                            var delta = dx / width * mpvPlayer.duration * 0.5
                            mpvPlayer.seekAbsolute(Math.max(0, Math.min(mpvPlayer.duration, startPos + delta)))
                        }
                        dragAxis = 0
                    }
                    onClicked: singleTapTimer.restart()
                    onDoubleClicked: (mouse) => {
                        // Screenbox/YouTube convention (and Ernest's
                        // explicit ask): double-click toggles fullscreen,
                        // single click toggles play/pause. The v0.1.0
                        // seek-thirds double-click is gone.
                        singleTapTimer.stop()
                        screen.fullscreenToggleRequested()
                    }
                    onWheel: (wheel) => {
                        mpvPlayer.volume = Math.max(0, Math.min(100,
                            mpvPlayer.volume + wheel.angleDelta.y / 120 * 2))
                        pokeControls()
                    }

                    Timer {
                        id: singleTapTimer
                        interval: 260
                        onTriggered: {
                            if (!gestures.wasDrag && mpvPlayer.hasMedia)
                                mpvPlayer.togglePaused()
                        }
                    }
                }

                // Status pill
                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 14
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: statusText.implicitWidth + 28
                    height: 34
                    radius: 17
                    color: Theme.surfaceContainerHigh
                    opacity: 0.95
                    visible: appController.statusMessage !== ""

                    Text {
                        id: statusText
                        anchors.centerIn: parent
                        text: appController.statusMessage
                        font.pixelSize: 13
                        color: Theme.onSurfaceColor
                    }
                }

                // ---- transport overlay ----
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 116
                    color: Theme.surface
                    opacity: 0.94
                    visible: screen.controlsVisible || !mpvPlayer.hasMedia

                    Column {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 6

                        RowLayout {
                            width: parent.width
                            spacing: 10

                            Text {
                                Layout.alignment: Qt.AlignVCenter
                                text: screen.formatTime(mpvPlayer.position)
                                font.pixelSize: 13
                                color: Theme.onSurfaceVariantColor
                            }
                            MdSlider {
                                id: seekBar
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                from: 0
                                to: Math.max(1, mpvPlayer.duration)
                                value: seekBar.pressed ? seekBar.value : mpvPlayer.position
                                enabled: mpvPlayer.hasMedia
                                onPressedChanged: {
                                    if (!pressed && mpvPlayer.hasMedia)
                                        mpvPlayer.seekAbsolute(value)
                                }
                            }
                            Text {
                                Layout.alignment: Qt.AlignVCenter
                                text: screen.formatTime(mpvPlayer.duration)
                                font.pixelSize: 13
                                color: Theme.onSurfaceVariantColor
                            }
                        }

                        RowLayout {
                            width: parent.width
                            spacing: 2

                            MdIconButton {
                                name: "skip_previous"
                                onClicked: mpvPlayer.playlistPrev()
                            }
                            MdIconButton {
                                name: "replay_10"
                                onClicked: mpvPlayer.seekRelative(-10)
                            }
                            MdIconButton {
                                name: mpvPlayer.paused ? "play_arrow" : "pause"
                                variant: "filled"
                                width: 52
                                height: 52
                                iconSize: 28
                                onClicked: mpvPlayer.togglePaused()
                            }
                            MdIconButton {
                                name: "forward_10"
                                onClicked: mpvPlayer.seekRelative(10)
                            }
                            MdIconButton {
                                name: "skip_next"
                                onClicked: mpvPlayer.playlistNext()
                            }

                            Item { width: 14; height: 1 }

                            MdIconButton {
                                name: mpvPlayer.volume === 0 ? "volume_off"
                                    : mpvPlayer.volume < 50 ? "volume_down"
                                    : "volume_up"
                                onClicked: mpvPlayer.volume = mpvPlayer.volume === 0 ? 100 : 0
                            }
                            MdSlider {
                                width: 104
                                Layout.alignment: Qt.AlignVCenter
                                from: 0
                                to: 100
                                value: mpvPlayer.volume
                                onMoved: mpvPlayer.volume = value
                            }

                            // Real layout spacer (v0.1.0 used a magic
                            // "parent.width - 700" item that collapsed or
                            // overflowed at narrow widths — one of the
                            // visible misalignments Ernest reported).
                            Item { Layout.fillWidth: true; height: 1 }

                            MdButton {
                                Layout.alignment: Qt.AlignVCenter
                                text: mpvPlayer.speed.toFixed(2).replace(/0$/, "") + "×"
                                variant: "text"
                                onClicked: speedMenu.openBelow(this)
                            }
                            MdIconButton {
                                name: "audiotrack"
                                enabled: mpvPlayer.audioTracks.length > 0
                                onClicked: audioMenu.openBelow(this)
                            }
                            MdIconButton {
                                name: "subtitles"
                                enabled: mpvPlayer.subTracks.length > 0
                                onClicked: subMenu.openBelow(this)
                            }
                            MdIconButton {
                                name: "queue_music"
                                variant: screen.queueVisible ? "tonal" : "standard"
                                onClicked: screen.queueVisible = !screen.queueVisible
                            }
                            MdIconButton {
                                name: "photo_camera"
                                enabled: mpvPlayer.hasMedia
                                onClicked: appController.takeScreenshot()
                            }
                            MdIconButton {
                                name: "picture_in_picture_alt"
                                enabled: mpvPlayer.hasMedia
                                onClicked: screen.pipRequested()
                            }
                            MdIconButton {
                                name: screen.fullscreen ? "fullscreen_exit" : "fullscreen"
                                onClicked: screen.fullscreenToggleRequested()
                            }
                            MdIconButton {
                                name: "more_vert"
                                onClicked: moreMenu.openBelow(this)
                            }
                        }
                    }
                }

                // Hover catcher: sits above the video AND the transport
                // overlay, accepts no buttons (clicks fall through to the
                // controls below), and pokes the auto-hide timer on ANY
                // pointer movement over the player. This is the fix for
                // v0.1.0's never-hiding controls: movement over the
                // overlay never reached the video MouseArea underneath.
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    cursorShape: screen.controlsVisible ? Qt.ArrowCursor
                                                        : Qt.BlankCursor
                    onPositionChanged: screen.pokeControls()
                }
            }

            // ---- queue panel ----
            Item {
                width: 320
                height: parent.height
                visible: screen.queueVisible

                Rectangle {
                    anchors.fill: parent
                    color: Theme.surfaceContainerLow

                    Column {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Row {
                            width: parent.width
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 96
                                text: "Up next"
                                font.pixelSize: 16
                                font.weight: Font.Medium
                                color: Theme.onSurfaceColor
                            }
                            MdIconButton {
                                name: "delete_sweep"
                                onClicked: mpvPlayer.clearPlaylist()
                            }
                            MdIconButton {
                                name: "close"
                                onClicked: screen.queueVisible = false
                            }
                        }

                        ListView {
                            width: parent.width
                            height: parent.height - 52
                            clip: true
                            model: mpvPlayer.playlist
                            spacing: 4

                            delegate: Rectangle {
                                id: qrow
                                required property var modelData
                                required property int index
                                width: ListView.view.width
                                height: 46
                                radius: Theme.radiusSmall
                                color: modelData.current ? Theme.secondaryContainer
                                       : qMouse.containsMouse ? Theme.surfaceContainerHigh
                                       : "transparent"

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 2
                                    spacing: 8

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "play_arrow"
                                        size: 18
                                        visible: modelData.current
                                        iconColor: Theme.onSecondaryContainerColor
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 62
                                        text: modelData.displayName
                                        font.pixelSize: 13
                                        color: modelData.current ? Theme.onSecondaryContainerColor
                                                                 : Theme.onSurfaceColor
                                        elide: Text.ElideRight
                                    }
                                    MdIconButton {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "close"
                                        iconSize: 16
                                        width: 32
                                        height: 32
                                        onClicked: mpvPlayer.removePlaylistIndex(qrow.index)
                                    }
                                }
                                MouseArea {
                                    id: qMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    z: -1
                                    onClicked: mpvPlayer.playPlaylistIndex(qrow.index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- menus ----
    MdMenu {
        id: speedMenu
        onAboutToShow: {
            var speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
            var items = []
            for (var i = 0; i < speeds.length; ++i)
                items.push({ text: speeds[i] + "×",
                             checked: Math.abs(mpvPlayer.speed - speeds[i]) < 0.01 })
            model = items
        }
        onItemClicked: (index) => mpvPlayer.speed = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0][index]
    }

    MdMenu {
        id: audioMenu
        onAboutToShow: {
            var items = []
            for (var i = 0; i < mpvPlayer.audioTracks.length; ++i)
                items.push({ text: mpvPlayer.audioTracks[i].displayName,
                             checked: mpvPlayer.audioTracks[i].selected })
            model = items
        }
        onItemClicked: (index) => mpvPlayer.setAudioTrack(mpvPlayer.audioTracks[index].id)
    }

    MdMenu {
        id: subMenu
        onAboutToShow: {
            var anySelected = false
            var items = []
            for (var i = 0; i < mpvPlayer.subTracks.length; ++i) {
                if (mpvPlayer.subTracks[i].selected)
                    anySelected = true
                items.push({ text: mpvPlayer.subTracks[i].displayName,
                             checked: mpvPlayer.subTracks[i].selected })
            }
            model = [{ text: "Off", checked: !anySelected }].concat(items)
        }
        onItemClicked: (index) => {
            if (index === 0)
                mpvPlayer.setSubTrack(-1)
            else
                mpvPlayer.setSubTrack(mpvPlayer.subTracks[index - 1].id)
        }
    }

    MdMenu {
        id: moreMenu
        onAboutToShow: {
            model = [
                { text: "Aspect: Default", checked: screen.aspectMode === "" },
                { text: "Aspect: 16:9", checked: screen.aspectMode === "16:9" },
                { text: "Aspect: 4:3", checked: screen.aspectMode === "4:3" },
                { text: "Crop to fill (panscan)", checked: screen.panscanOn }
            ]
        }
        onItemClicked: (index) => {
            if (index === 0) { screen.aspectMode = ""; mpvPlayer.setAspectOverride("-1") }
            else if (index === 1) { screen.aspectMode = "16:9"; mpvPlayer.setAspectOverride("16:9") }
            else if (index === 2) { screen.aspectMode = "4:3"; mpvPlayer.setAspectOverride("4:3") }
            else if (index === 3) {
                screen.panscanOn = !screen.panscanOn
                mpvPlayer.setPanscan(screen.panscanOn ? 1.0 : 0.0)
            }
        }
    }

    // ---- dialogs ----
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

    MdDialog {
        id: urlDialog
        title: "Open URL / stream"
        confirmText: "Open"
        onAccepted: {
            var u = urlField.text.trim()
            if (u !== "") {
                mpvPlayer.loadFile(u)
                mpvPlayer.setPaused(false)
            }
        }

        C.TextField {
            id: urlField
            width: parent.width
            placeholderText: "https://…, rtsp://…, smb://…"
            color: Theme.onSurfaceColor
            placeholderTextColor: Theme.onSurfaceVariantColor
            font.pixelSize: 14
            padding: 12
            background: Rectangle {
                radius: Theme.radiusMedium
                color: Theme.surfaceContainerHighest
            }
            onAccepted: {
                urlDialog.close()
                urlDialog.accepted()
            }
        }
    }
}
