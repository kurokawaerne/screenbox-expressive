import QtQuick
import QtQuick.Controls as C
import Screenbox

Item {
    id: screen

    C.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth

        Column {
            width: Math.min(parent.width - 40, 760)
            x: 20
            y: 20
            spacing: 16

            Text {
                text: "Settings"
                font.pixelSize: 24
                font.weight: Font.Medium
                color: Theme.onSurfaceColor
            }

            MdCard {
                width: parent.width
                height: configCol.implicitHeight + 24

                Column {
                    id: configCol
                    anchors.fill: parent
                    spacing: 6

                    Text {
                        text: "mpv configuration"
                        font.pixelSize: 16
                        font.weight: Font.Medium
                        color: Theme.onSurfaceColor
                    }
                    Text {
                        text: appController.mpvConfigDir
                        font.pixelSize: 13
                        font.family: "monospace"
                        color: Theme.primary
                    }
                    Text {
                        width: parent.width
                        text: "Screenbox Expressive loads this directory exactly like the mpv CLI: drop in your mpv.conf, input.conf, Lua scripts and shaders and they apply here too. Only the video output is forced to libmpv, which the embedded renderer requires."
                        font.pixelSize: 13
                        color: Theme.onSurfaceVariantColor
                        wrapMode: Text.WordWrap
                    }
                }
            }

            MdCard {
                width: parent.width
                height: appearanceCol.implicitHeight + 24

                Column {
                    id: appearanceCol
                    anchors.fill: parent
                    spacing: 10

                    Text {
                        text: "Appearance"
                        font.pixelSize: 16
                        font.weight: Font.Medium
                        color: Theme.onSurfaceColor
                    }
                    Text {
                        text: "Theme"
                        font.pixelSize: 13
                        color: Theme.onSurfaceVariantColor
                    }
                    Row {
                        spacing: 8
                        MdChip {
                            text: "Dark"
                            selected: appController.scheme === "dark"
                            onClicked: appController.scheme = "dark"
                        }
                        MdChip {
                            text: "Light"
                            selected: appController.scheme === "light"
                            onClicked: appController.scheme = "light"
                        }
                        MdChip {
                            text: "Monochrome"
                            selected: appController.scheme === "mono"
                            onClicked: appController.scheme = "mono"
                        }
                    }
                    Text {
                        visible: appController.scheme !== "mono"
                        text: "Accent"
                        font.pixelSize: 13
                        color: Theme.onSurfaceVariantColor
                    }
                    Row {
                        visible: appController.scheme !== "mono"
                        spacing: 8
                        MdChip {
                            text: "Purple"
                            selected: appController.accent === "purple"
                            onClicked: appController.accent = "purple"
                        }
                        MdChip {
                            text: "Blue"
                            selected: appController.accent === "blue"
                            onClicked: appController.accent = "blue"
                        }
                        MdChip {
                            text: "Green"
                            selected: appController.accent === "green"
                            onClicked: appController.accent = "green"
                        }
                        MdChip {
                            text: "Amber"
                            selected: appController.accent === "amber"
                            onClicked: appController.accent = "amber"
                        }
                    }
                }
            }

            MdCard {
                width: parent.width
                height: playbackCol.implicitHeight + 24

                Column {
                    id: playbackCol
                    anchors.fill: parent
                    spacing: 14

                    Text {
                        text: "Playback"
                        font.pixelSize: 16
                        font.weight: Font.Medium
                        color: Theme.onSurfaceColor
                    }
                    Row {
                        width: parent.width
                        Column {
                            width: parent.width - 70
                            Text {
                                text: "Resume position"
                                font.pixelSize: 14
                                color: Theme.onSurfaceColor
                            }
                            Text {
                                width: parent.width
                                text: "Reopen local files where you left off"
                                font.pixelSize: 12
                                color: Theme.onSurfaceVariantColor
                                wrapMode: Text.WordWrap
                            }
                        }
                        MdSwitch {
                            anchors.verticalCenter: parent.verticalCenter
                            checked: appController.resumeEnabled
                            onToggled: appController.resumeEnabled = checked
                        }
                    }
                    Column {
                        spacing: 8
                        Text {
                            text: "Hardware decoding (applies on next launch)"
                            font.pixelSize: 14
                            color: Theme.onSurfaceColor
                        }
                        Row {
                            spacing: 8
                            MdChip {
                                text: "Auto (copy)"
                                selected: appController.hwdec === "auto-copy"
                                onClicked: appController.hwdec = "auto-copy"
                            }
                            MdChip {
                                text: "Off"
                                selected: appController.hwdec === "no"
                                onClicked: appController.hwdec = "no"
                            }
                        }
                    }
                }
            }

            MdCard {
                width: parent.width
                height: aboutCol.implicitHeight + 24

                Column {
                    id: aboutCol
                    anchors.fill: parent
                    spacing: 6

                    Text {
                        text: "About"
                        font.pixelSize: 16
                        font.weight: Font.Medium
                        color: Theme.onSurfaceColor
                    }
                    Text {
                        width: parent.width
                        text: "Screenbox Expressive 0.2.0 — a Material Design 3 Expressive rebuild of Screenbox on libmpv, for Arch Linux. Qt 6 + QML + C++, video via the libmpv OpenGL render API. GPL-3.0."
                        font.pixelSize: 13
                        color: Theme.onSurfaceVariantColor
                        wrapMode: Text.WordWrap
                    }
                }
            }

            Item { width: 1; height: 8 }
        }
    }
}
