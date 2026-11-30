import QtQuick
import Screenbox

// A Material Symbols glyph, rendered from the bundled font by ligature
// name (e.g. "play_arrow"). Default Outlined style; never Rounded.
Text {
    property string name: ""
    property int size: 24
    property color iconColor: Theme.onSurfaceColor

    text: name
    font.family: Theme.iconFont
    font.pixelSize: size
    color: iconColor
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
