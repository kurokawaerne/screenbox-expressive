pragma Singleton

import QtQuick

// Material Design 3 Expressive color roles + metrics.
//
// Schemes (Settings > Appearance):
//   "dark"  — MD3 dark scheme from the chosen accent seed
//   "light" — MD3 light scheme from the chosen accent seed
//   "mono"  — monochrome: a fully neutral dark scheme, no hue anywhere
//             (Ernest asked for this explicitly in the -7 verdict)
// Accents (dark/light only): purple (MD3 baseline), blue, green, amber.
// Surfaces stay near-neutral in every accent scheme, as MD3 intends —
// v0.1.0 tinted too many surfaces with container colors, which is part
// of why its dark theme looked wrong.
QtObject {
    property string scheme: "dark" // dark | light | mono
    property string accent: "purple" // purple | blue | green | amber

    readonly property bool dark: scheme !== "light"

    // ---- accent families: [darkPrimary, darkOnPrimary, darkPrimaryContainer,
    //      darkOnPrimaryContainer, darkSecondary, darkSecondaryContainer,
    //      darkOnSecondaryContainer, darkTertiary,
    //      lightPrimary, lightOnPrimary, lightPrimaryContainer,
    //      lightOnPrimaryContainer, lightSecondary, lightSecondaryContainer,
    //      lightOnSecondaryContainer, lightTertiary]
    readonly property var accents: ({
        "purple": ["#D0BCFF", "#381E72", "#4F378B", "#EADDFF", "#CCC2DC", "#4A4458", "#E8DEF8", "#EFB8C8",
                   "#6750A4", "#FFFFFF", "#EADDFF", "#21005D", "#625B71", "#E8DEF8", "#1D192B", "#7D5260"],
        "blue":   ["#A8C7FA", "#002F65", "#00458F", "#D3E3FD", "#BFC6DC", "#3E4759", "#DBE2F9", "#D3BFEA",
                   "#0B57D0", "#FFFFFF", "#D3E3FD", "#001D35", "#535F70", "#D7E3F7", "#101C2B", "#6B5778"],
        "green":  ["#9BD49F", "#0B3812", "#14501F", "#C0F0BB", "#B9CCB3", "#3A4B38", "#D5E8CF", "#A3CDBD",
                   "#146C2E", "#FFFFFF", "#B7F1B5", "#002105", "#51634F", "#D3E8CE", "#1B2B19", "#38675A"],
        "amber":  ["#FFB95C", "#462A00", "#643F00", "#FFDDBA", "#DDC3A0", "#51462F", "#F9E3BC", "#F0BFA8",
                   "#8F4C00", "#FFFFFF", "#FFDDBA", "#2A1800", "#6B5836", "#F5E0BB", "#241A04", "#7A5548"]
    })
    readonly property var fam: accents[accent] !== undefined ? accents[accent] : accents["purple"]
    readonly property int off: scheme === "light" ? 8 : 0

    readonly property color primary: scheme === "mono" ? "#E8E8E8" : fam[off + 0]
    readonly property color onPrimaryColor: scheme === "mono" ? "#161616" : fam[off + 1]
    readonly property color primaryContainer: scheme === "mono" ? "#3F3F3F" : fam[off + 2]
    readonly property color onPrimaryContainerColor: scheme === "mono" ? "#F0F0F0" : fam[off + 3]
    readonly property color secondary: scheme === "mono" ? "#C8C8C8" : fam[off + 4]
    readonly property color onSecondaryColor: scheme === "mono" ? "#1C1C1C"
        : (dark ? "#332D41" : "#FFFFFF")
    readonly property color secondaryContainer: scheme === "mono" ? "#2C2C2C" : fam[off + 5]
    readonly property color onSecondaryContainerColor: scheme === "mono" ? "#E8E8E8" : fam[off + 6]
    readonly property color tertiary: scheme === "mono" ? "#C8C8C8" : fam[off + 7]
    readonly property color tertiaryContainer: scheme === "mono" ? "#2C2C2C"
        : (dark ? "#633B48" : "#FFD8E4")

    // Surfaces: MD3 baseline neutrals (slightly violet-grey for the
    // colored schemes, pure neutral greys for monochrome).
    readonly property color surface: scheme === "mono" ? "#121212"
        : (dark ? "#141218" : "#FEF7FF")
    readonly property color onSurfaceColor: scheme === "mono" ? "#E8E8E8"
        : (dark ? "#E6E0E9" : "#1D1B20")
    readonly property color surfaceVariant: scheme === "mono" ? "#262626"
        : (dark ? "#49454F" : "#E7E0EC")
    readonly property color onSurfaceVariantColor: scheme === "mono" ? "#BDBDBD"
        : (dark ? "#CAC4D0" : "#49454F")
    readonly property color surfaceContainerLowest: scheme === "mono" ? "#0A0A0A"
        : (dark ? "#0F0D13" : "#FFFFFF")
    readonly property color surfaceContainerLow: scheme === "mono" ? "#171717"
        : (dark ? "#1D1B20" : "#F7F2FA")
    readonly property color surfaceContainer: scheme === "mono" ? "#1E1E1E"
        : (dark ? "#211F26" : "#F3EDF7")
    readonly property color surfaceContainerHigh: scheme === "mono" ? "#282828"
        : (dark ? "#2B2930" : "#ECE6F0")
    readonly property color surfaceContainerHighest: scheme === "mono" ? "#333333"
        : (dark ? "#36343B" : "#E6E0E9")
    readonly property color outline: scheme === "mono" ? "#8A8A8A"
        : (dark ? "#938F99" : "#79747E")
    readonly property color outlineVariant: scheme === "mono" ? "#3A3A3A"
        : (dark ? "#49454F" : "#CAC4D0")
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
