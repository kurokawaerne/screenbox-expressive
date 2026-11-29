cmake_minimum_required(VERSION 3.21)

project(screenbox-expressive VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2)
find_package(PkgConfig REQUIRED)
# System libmpv (Arch: `mpv` package; Debian/Ubuntu: `libmpv-dev`).
pkg_check_modules(MPV REQUIRED IMPORTED_TARGET mpv)

qt_standard_project_setup()

qt_add_executable(screenbox-expressive
    src/main.cpp
    src/mpvplayer.cpp
    src/mpvplayer.h
    src/videoitem.cpp
    src/videoitem.h
    src/appcontroller.cpp
    src/appcontroller.h
)

# The Material Symbols font ships as a plain resource so the path is
# deterministic: :/fonts/MaterialSymbolsOutlined.ttf
qt_add_resources(screenbox-expressive "fonts"
    PREFIX "/fonts"
    BASE "qml/fonts"
    FILES qml/fonts/MaterialSymbolsOutlined.ttf
)

set_source_files_properties(qml/md3e/Theme.qml
    PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

# Pin every QML file's resource alias to its module-relative path WITHOUT
# the source-tree "qml/" prefix. Without this, qt_add_qml_module keeps the
# qml/ segment in the resource layout (:/qt/qml/Screenbox/qml/Main.qml)
# and the module's type registration does not line up with the URI layout
# the QML engine expects — loadFromModule reported
# 'Module "Screenbox" contains no type named "Main"' (v0.1.0-5).
set_source_files_properties(
    qml/Main.qml PROPERTIES QT_RESOURCE_ALIAS "Main.qml")
set_source_files_properties(
    qml/screens/PlayerScreen.qml PROPERTIES QT_RESOURCE_ALIAS "screens/PlayerScreen.qml"
    qml/screens/LibraryScreen.qml PROPERTIES QT_RESOURCE_ALIAS "screens/LibraryScreen.qml"
    qml/screens/PlaylistsScreen.qml PROPERTIES QT_RESOURCE_ALIAS "screens/PlaylistsScreen.qml"
    qml/screens/SettingsScreen.qml PROPERTIES QT_RESOURCE_ALIAS "screens/SettingsScreen.qml")
set_source_files_properties(
    qml/md3e/Theme.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/Theme.qml"
    qml/md3e/Icon.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/Icon.qml"
    qml/md3e/MdButton.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdButton.qml"
    qml/md3e/MdIconButton.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdIconButton.qml"
    qml/md3e/MdSlider.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdSlider.qml"
    qml/md3e/MdSwitch.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdSwitch.qml"
    qml/md3e/MdCard.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdCard.qml"
    qml/md3e/MdRail.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdRail.qml"
    qml/md3e/MdMenu.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdMenu.qml"
    qml/md3e/MdDialog.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdDialog.qml"
    qml/md3e/MdChip.qml PROPERTIES QT_RESOURCE_ALIAS "md3e/MdChip.qml")

qt_add_qml_module(screenbox-expressive
    URI Screenbox
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/screens/PlayerScreen.qml
        qml/screens/LibraryScreen.qml
        qml/screens/PlaylistsScreen.qml
        qml/screens/SettingsScreen.qml
        qml/md3e/Theme.qml
        qml/md3e/Icon.qml
        qml/md3e/MdButton.qml
        qml/md3e/MdIconButton.qml
        qml/md3e/MdSlider.qml
        qml/md3e/MdSwitch.qml
        qml/md3e/MdCard.qml
        qml/md3e/MdRail.qml
        qml/md3e/MdMenu.qml
        qml/md3e/MdDialog.qml
        qml/md3e/MdChip.qml
)

target_link_libraries(screenbox-expressive PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    PkgConfig::MPV
)

install(TARGETS screenbox-expressive DESTINATION bin)
