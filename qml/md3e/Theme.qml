pragma Singleton

import QtQuick

// Material Design 3 Expressive color roles + metrics.
// Dark scheme is the default (matches Ernest's other Expressive apps);
// the light scheme is the standard MD3 baseline for the purple seed.
QtObject {
    property bool dark: true

    // Color roles
    readonly property color primary: dark ? "#D0BCFF" : "#6750A4"
    readonly property color onPrimary: dark ? "#381E72" : "#FFFFFF"
    readonly property color primaryContainer: dark ? "#4F378B" : "#EADDFF"
    readonly property color onPrimaryContainer: dark ? "#EADDFF" : "#21005D"
    readonly property color secondary: dark ? "#CCC2DC" : "#625B71"
    readonly property color onSecondary: dark ? "#332D41" : "#FFFFFF"
    readonly property color secondaryContainer: dark ? "#4A4458" : "#E8DEF8"
    readonly property color onSecondaryContainer: dark ? "#E8DEF8" : "#1D192B"
    readonly property color tertiary: dark ? "#EFB8C8" : "#7D5260"
    readonly property color tertiaryContainer: dark ? "#633B48" : "#FFD8E4"
    readonly property color surface: dark ? "#141218" : "#FEF7FF"
    readonly property color onSurface: dark ? "#E6E0E9" : "#1D1B20"
    readonly property color surfaceVariant: dark ? "#49454F" : "#E7E0EC"
    readonly property color onSurfaceVariant: dark ? "#CAC4D0" : "#49454F"
    readonly property color surfaceContainerLowest: dark ? "#0F0D13" : "#FFFFFF"
    readonly property color surfaceContainerLow: dark ? "#1D1B20" : "#F7F2FA"
    readonly property color surfaceContainer: dark ? "#211F26" : "#F3EDF7"
    readonly property color surfaceContainerHigh: dark ? "#2B2930" : "#ECE6F0"
    readonly property color surfaceContainerHighest: dark ? "#36343B" : "#E6E0E9"
    readonly property color outline: dark ? "#938F99" : "#79747E"
    readonly property color outlineVariant: dark ? "#49454F" : "#CAC4D0"
    readonly property color error: dark ? "#F2B8B5" : "#B3261E"
    readonly property color scrim: "#000000"

    // Expressive shapes: full-round controls, generous card corners.
    readonly property int radiusSmall: 8
    readonly property int radiusMedium: 12
    readonly property int radiusLarge: 16
    readonly property int radiusXLarge: 28

    // Material Symbols, default (Outlined) style — never Rounded.
    readonly property string iconFont: "Material Symbols Outlined"
}
