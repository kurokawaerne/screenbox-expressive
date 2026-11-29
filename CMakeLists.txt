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
