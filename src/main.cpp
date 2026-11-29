#include <QFontDatabase>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QUrl>

#include <clocale>
#include <cstdio>
#include <exception>

#include "appcontroller.h"
#include "mpvplayer.h"
#include "videoitem.h"

int main(int argc, char *argv[])
{
    // libmpv refuses to create a handle under a non-C numeric locale
    // (mpv_create() returns NULL: "Non-C locale detected"). The libmpv
    // client contract requires the embedding app to pin LC_NUMERIC to C
    // before mpv_create(); do it before anything else touches mpv or Qt.
    std::setlocale(LC_NUMERIC, "C");

    QGuiApplication app(argc, argv);
    QGuiApplication::setOrganizationName(QStringLiteral("kurokawaerne"));
    QGuiApplication::setOrganizationDomain(QStringLiteral("kurokawa.dev"));
    QGuiApplication::setApplicationName(QStringLiteral("Screenbox Expressive"));
    QGuiApplication::setApplicationVersion(QStringLiteral("0.1.0"));
    QGuiApplication::setDesktopFileName(QStringLiteral("screenbox-expressive"));

    // The MD3E kit styles every control itself; pin the Basic style so the
    // platform theme cannot leak foreign visuals into the custom chrome.
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    // Material Symbols (default = Outlined style; never Rounded).
    QFontDatabase::addApplicationFont(
        QStringLiteral(":/fonts/MaterialSymbolsOutlined.ttf"));

    qmlRegisterType<VideoItem>("Screenbox", 1, 0, "VideoItem");

    AppController controller;

    MpvPlayer *player = nullptr;
    try {
        player = new MpvPlayer(controller.mpvConfigDir(),
                               controller.initialHwdec(), &app);
    } catch (const std::exception &e) {
        std::fprintf(stderr,
                     "Screenbox Expressive could not start mpv: %s\n"
                     "It needs the system mpv (libmpv) installed.\n",
                     e.what());
        return 1;
    }
    controller.setPlayer(player);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("mpvPlayer"),
                                             player);
    engine.rootContext()->setContextProperty(QStringLiteral("appController"),
                                             &controller);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/Screenbox/Main.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
