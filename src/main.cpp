#include <QFontDatabase>
#include <QGuiApplication>
#include <QTimer>
#include <QWindow>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QUrl>

#include <clocale>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <exception>

#include "appcontroller.h"
#include "mpvplayer.h"
#include "videoitem.h"

// Diagnostic logging (active only when SCREENBOX_DIAG is set in the
// environment; the CI smoke test sets it). The CI container run exited 1
// with ZERO bytes on stderr despite Qt tracing being enabled — as if the
// default message handler's output never landed. This handler writes via
// raw stdio, and the checkpoint prints in main() bisect the startup, so a
// silent death becomes a located one.
static void diagMessageHandler(QtMsgType type, const QMessageLogContext &,
                               const QString &message)
{
    std::fprintf(stderr, "[sbx-qt] %s\n",
                 qPrintable(message));
    std::fflush(stderr);
}

static void diagCheckpoint(const char *what)
{
    if (std::getenv("SCREENBOX_DIAG")) {
        std::fprintf(stderr, "[sbx] checkpoint: %s\n", what);
        std::fflush(stderr);
    }
}

int main(int argc, char *argv[])
{
    if (std::getenv("SCREENBOX_DIAG"))
        qInstallMessageHandler(diagMessageHandler);

    QGuiApplication app(argc, argv);
    diagCheckpoint("QGuiApplication constructed");

    // libmpv refuses to create a handle under a non-C numeric locale
    // (mpv_create() returns NULL: "Non-C locale detected"). The libmpv
    // client contract requires pinning LC_NUMERIC to C — and it must be
    // done AFTER the QGuiApplication exists, because QCoreApplication's
    // constructor re-applies the system locale (setlocale(LC_ALL, "")),
    // silently undoing any earlier call. (v0.1.0-3 shipped the call before
    // the app object and failed exactly this way on Ernest's machine.)
    std::setlocale(LC_NUMERIC, "C");
    QGuiApplication::setOrganizationName(QStringLiteral("kurokawaerne"));
    QGuiApplication::setOrganizationDomain(QStringLiteral("kurokawa.dev"));
    QGuiApplication::setApplicationName(QStringLiteral("Screenbox Expressive"));
    QGuiApplication::setApplicationVersion(QStringLiteral("0.2.0"));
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
    diagCheckpoint("mpv initialized");

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, [](const QUrl &url) {
                         std::fprintf(stderr,
                                      "[sbx] objectCreationFailed: %s\n",
                                      qPrintable(url.toString()));
                         std::fflush(stderr);
                     });
    engine.rootContext()->setContextProperty(QStringLiteral("mpvPlayer"),
                                             player);
    engine.rootContext()->setContextProperty(QStringLiteral("appController"),
                                             &controller);
    // Load through the module registry, NOT a hardcoded qrc path:
    // qt_add_qml_module keeps the files' source-tree layout in the
    // resource (qml/Main.qml -> :/qt/qml/Screenbox/qml/Main.qml), so the
    // guessed URL ":/qt/qml/Screenbox/Main.qml" does not exist and the
    // engine failed with "No such file or directory" (v0.1.0-4 on
    // Ernest's machine). loadFromModule resolves Main via the module's
    // generated qmldir, whatever the resource layout is.
    engine.loadFromModule(QStringLiteral("Screenbox"), QStringLiteral("Main"));
    if (std::getenv("SCREENBOX_DIAG")) {
        std::fprintf(stderr, "[sbx] after loadFromModule: rootObjects=%d\n",
                     int(engine.rootObjects().size()));
        std::fflush(stderr);
    }
    if (engine.rootObjects().isEmpty())
        return 1;

    // CLI: positional args are media files to open (file-manager
    // "Open With", terminal use); --fullscreen starts in fullscreen
    // (also used by the CI orientation test).
    {
        const QStringList args = QCoreApplication::arguments().mid(1);
        QVariantList files;
        for (const QString &arg : args) {
            if (arg == QStringLiteral("--fullscreen")) {
                if (auto *win = qobject_cast<QWindow *>(
                        engine.rootObjects().first()))
                    win->showFullScreen();
            } else if (!arg.startsWith(QLatin1Char('-'))) {
                files.append(arg);
            }
        }
        if (!files.isEmpty()) {
            // Defer playback until the event loop is turning and the
            // window has rendered its first frames: the video item's
            // mpv render context is created on the render thread, and
            // a loadfile issued before that can race it. Real players
            // show the window first, then start playback.
            QTimer::singleShot(800, &controller,
                               [files, &controller]() {
                                   controller.playFiles(files);
                               });
        }
    }

    diagCheckpoint("entering event loop");
    return app.exec();
}
