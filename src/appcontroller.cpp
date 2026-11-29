#include "appcontroller.h"

#include "mpvplayer.h"

#include <QDateTime>
#include <QDir>
#include <QtMath>

#include <algorithm>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>
#include <QTextStream>
#include <QTimer>
#include <QUrl>

#include <mpv/client.h> // MPV_END_FILE_REASON_EOF

namespace {

const QStringList kVideoExtensions = {
    QStringLiteral("mp4"), QStringLiteral("mkv"), QStringLiteral("webm"),
    QStringLiteral("avi"), QStringLiteral("mov"), QStringLiteral("wmv"),
    QStringLiteral("flv"), QStringLiteral("m4v"), QStringLiteral("mpg"),
    QStringLiteral("mpeg"), QStringLiteral("3gp"), QStringLiteral("ts"),
    QStringLiteral("m2ts"), QStringLiteral("ogv"),
};
const QStringList kAudioExtensions = {
    QStringLiteral("mp3"), QStringLiteral("flac"), QStringLiteral("ogg"),
    QStringLiteral("opus"), QStringLiteral("m4a"), QStringLiteral("wav"),
    QStringLiteral("aac"), QStringLiteral("wma"), QStringLiteral("aiff"),
};

bool isLocalFile(const QString &path)
{
    return !path.contains(QStringLiteral("://"));
}

QString resumeKey(const QString &path)
{
    return QString::fromLatin1(
        path.toUtf8().toBase64(QByteArray::Base64UrlEncoding
                               | QByteArray::OmitTrailingEquals));
}

QString formatClock(double seconds)
{
    if (seconds < 0 || qIsNaN(seconds))
        seconds = 0;
    const qint64 total = static_cast<qint64>(seconds);
    const qint64 h = total / 3600;
    const qint64 m = (total % 3600) / 60;
    const qint64 s = total % 60;
    if (h > 0)
        return QStringLiteral("%1:%2:%3")
            .arg(h)
            .arg(m, 2, 10, QLatin1Char('0'))
            .arg(s, 2, 10, QLatin1Char('0'));
    return QStringLiteral("%1:%2").arg(m).arg(s, 2, 10, QLatin1Char('0'));
}

} // namespace

AppController::AppController(QObject *parent)
    : QObject(parent)
    , m_configDir(resolveMpvConfigDir())
    , m_resumeStore(QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation)
                        + QStringLiteral("/resume.ini"),
                    QSettings::IniFormat)
{
    QDir().mkpath(QFileInfo(m_resumeStore.fileName()).absolutePath());
    refreshLibrary();
    refreshPlaylists();
}

QString AppController::resolveMpvConfigDir()
{
    const QString mpvHome = qEnvironmentVariable("MPV_HOME");
    if (!mpvHome.isEmpty())
        return mpvHome;
    QString configHome = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (configHome.isEmpty())
        configHome = QDir::homePath() + QStringLiteral("/.config");
    return configHome + QStringLiteral("/mpv");
}

void AppController::setPlayer(MpvPlayer *player)
{
    m_player = player;
    if (!m_player)
        return;
    connect(m_player, &MpvPlayer::fileLoaded, this, &AppController::onFileLoaded);
    connect(m_player, &MpvPlayer::positionChanged, this,
            &AppController::onPositionChanged);
    connect(m_player, &MpvPlayer::endFile, this, &AppController::onEndFile);
}

QString AppController::initialHwdec() const
{
    return m_settings.value(QStringLiteral("hwdec"), QStringLiteral("auto-copy"))
        .toString();
}

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

QString AppController::theme() const
{
    return m_settings.value(QStringLiteral("theme"), QStringLiteral("dark"))
        .toString();
}

void AppController::setTheme(const QString &theme)
{
    if (this->theme() == theme)
        return;
    m_settings.setValue(QStringLiteral("theme"), theme);
    emit themeChanged();
}

bool AppController::resumeEnabled() const
{
    return m_settings.value(QStringLiteral("resumeEnabled"), true).toBool();
}

void AppController::setResumeEnabled(bool enabled)
{
    if (resumeEnabled() == enabled)
        return;
    m_settings.setValue(QStringLiteral("resumeEnabled"), enabled);
    emit resumeEnabledChanged();
}

QString AppController::hwdec() const
{
    return m_settings.value(QStringLiteral("hwdec"), QStringLiteral("auto-copy"))
        .toString();
}

void AppController::setHwdec(const QString &value)
{
    if (hwdec() == value)
        return;
    m_settings.setValue(QStringLiteral("hwdec"), value);
    emit hwdecChanged();
    showStatus(QStringLiteral("Hardware decoding applies on next launch"));
}

// ---------------------------------------------------------------------------
// Status pill
// ---------------------------------------------------------------------------

void AppController::showStatus(const QString &message)
{
    m_statusMessage = message;
    emit statusMessageChanged();
    QTimer::singleShot(3000, this, [this, message]() {
        if (m_statusMessage == message) {
            m_statusMessage.clear();
            emit statusMessageChanged();
        }
    });
}

// ---------------------------------------------------------------------------
// Library
// ---------------------------------------------------------------------------

QStringList AppController::libraryFolders() const
{
    QStringList folders = m_settings.value(QStringLiteral("library/folders"))
                              .toStringList();
    if (folders.isEmpty()) {
        const QString videos =
            QStandardPaths::writableLocation(QStandardPaths::MoviesLocation);
        const QString music =
            QStandardPaths::writableLocation(QStandardPaths::MusicLocation);
        if (QDir(videos).exists())
            folders.append(videos);
        if (QDir(music).exists())
            folders.append(music);
    }
    return folders;
}

void AppController::refreshLibrary()
{
    QStringList filters;
    for (const QString &ext : kVideoExtensions + kAudioExtensions)
        filters.append(QStringLiteral("*.") + ext);

    QVariantList items;
    for (const QString &folder : libraryFolders()) {
        QDirIterator it(folder, filters, QDir::Files,
                        QDirIterator::Subdirectories);
        int depthGuard = 0;
        while (it.hasNext() && depthGuard++ < 20000) {
            const QString path = it.next();
            const QFileInfo info(path);
            QVariantMap item;
            item[QStringLiteral("path")] = path;
            item[QStringLiteral("name")] = info.fileName();
            item[QStringLiteral("isAudio")] =
                kAudioExtensions.contains(info.suffix().toLower());
            items.append(item);
        }
    }
    std::sort(items.begin(), items.end(),
              [](const QVariant &a, const QVariant &b) {
                  return a.toMap()
                             .value(QStringLiteral("name"))
                             .toString()
                             .localeAwareCompare(
                                 b.toMap().value(QStringLiteral("name")).toString())
                         < 0;
              });
    m_libraryItems = items;
    emit libraryItemsChanged();
}

void AppController::addFolder(const QUrl &folderUrl)
{
    const QString path = folderUrl.toLocalFile();
    if (path.isEmpty())
        return;
    QStringList folders = libraryFolders();
    if (!folders.contains(path)) {
        folders.append(path);
        m_settings.setValue(QStringLiteral("library/folders"), folders);
        emit libraryFoldersChanged();
    }
    refreshLibrary();
}

void AppController::removeFolder(const QString &path)
{
    QStringList folders = libraryFolders();
    if (folders.removeAll(path) > 0) {
        m_settings.setValue(QStringLiteral("library/folders"), folders);
        emit libraryFoldersChanged();
    }
    refreshLibrary();
}

void AppController::playLibraryItem(int index)
{
    if (!m_player || index < 0 || index >= m_libraryItems.size())
        return;
    m_player->clearPlaylist();
    for (int i = index; i < m_libraryItems.size(); ++i) {
        const QString path = m_libraryItems.at(i)
                                 .toMap()
                                 .value(QStringLiteral("path"))
                                 .toString();
        m_player->loadFile(path, i != index);
    }
    m_player->setPaused(false);
}

// ---------------------------------------------------------------------------
// Playlists (.m3u files)
// ---------------------------------------------------------------------------

QString AppController::playlistsDir() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)
        + QStringLiteral("/playlists");
}

void AppController::refreshPlaylists()
{
    QDir().mkpath(playlistsDir());
    QVariantList playlists;
    const QFileInfoList files =
        QDir(playlistsDir()).entryInfoList({QStringLiteral("*.m3u")}, QDir::Files,
                                           QDir::Name);
    for (const QFileInfo &file : files) {
        QStringList entries;
        QFile f(file.absoluteFilePath());
        if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
            QTextStream in(&f);
            while (!in.atEnd()) {
                const QString line = in.readLine().trimmed();
                if (!line.isEmpty() && !line.startsWith(QLatin1Char('#')))
                    entries.append(line);
            }
        }
        QVariantMap playlist;
        playlist[QStringLiteral("name")] = file.completeBaseName();
        QVariantList entryList;
        for (const QString &path : entries) {
            QVariantMap entry;
            entry[QStringLiteral("path")] = path;
            entry[QStringLiteral("displayName")] =
                QFileInfo(path).fileName().isEmpty() ? path
                                                     : QFileInfo(path).fileName();
            entryList.append(entry);
        }
        playlist[QStringLiteral("entries")] = entryList;
        playlists.append(playlist);
    }
    m_playlists = playlists;
    emit playlistsChanged();
}

void AppController::writePlaylistFile(const QString &name,
                                      const QStringList &entries)
{
    QDir().mkpath(playlistsDir());
    QFile f(playlistsDir() + QLatin1Char('/') + name + QStringLiteral(".m3u"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Text)) {
        QTextStream out(&f);
        out << "#EXTM3U\n";
        for (const QString &entry : entries)
            out << entry << '\n';
    }
}

static QStringList playlistEntries(const QVariantList &playlists,
                                   const QString &name)
{
    for (const QVariant &p : playlists) {
        const QVariantMap map = p.toMap();
        if (map.value(QStringLiteral("name")).toString() == name) {
            QStringList entries;
            for (const QVariant &e :
                 map.value(QStringLiteral("entries")).toList())
                entries.append(
                    e.toMap().value(QStringLiteral("path")).toString());
            return entries;
        }
    }
    return {};
}

void AppController::createPlaylist(const QString &name)
{
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty())
        return;
    writePlaylistFile(trimmed, {});
    refreshPlaylists();
    showStatus(QStringLiteral("Playlist created: %1").arg(trimmed));
}

void AppController::deletePlaylist(const QString &name)
{
    QFile::remove(playlistsDir() + QLatin1Char('/') + name
                  + QStringLiteral(".m3u"));
    refreshPlaylists();
    showStatus(QStringLiteral("Playlist deleted: %1").arg(name));
}

void AppController::addToPlaylist(const QString &name, const QString &path)
{
    QStringList entries = playlistEntries(m_playlists, name);
    entries.append(path);
    writePlaylistFile(name, entries);
    refreshPlaylists();
    showStatus(QStringLiteral("Added to %1").arg(name));
}

void AppController::removeFromPlaylist(const QString &name, int index)
{
    QStringList entries = playlistEntries(m_playlists, name);
    if (index >= 0 && index < entries.size())
        entries.removeAt(index);
    writePlaylistFile(name, entries);
    refreshPlaylists();
}

void AppController::playPlaylist(const QString &name)
{
    playPlaylistFrom(name, 0);
}

void AppController::playPlaylistFrom(const QString &name, int index)
{
    if (!m_player)
        return;
    const QStringList entries = playlistEntries(m_playlists, name);
    if (index < 0 || index >= entries.size())
        return;
    m_player->clearPlaylist();
    for (int i = index; i < entries.size(); ++i)
        m_player->loadFile(entries.at(i), i != index);
    m_player->setPaused(false);
}

// ---------------------------------------------------------------------------
// Opening files / screenshots
// ---------------------------------------------------------------------------

void AppController::playFiles(const QVariantList &urls)
{
    if (!m_player)
        return;
    bool first = true;
    int queued = 0;
    for (const QVariant &value : urls) {
        QString path = value.toString();
        if (path.startsWith(QStringLiteral("file://")))
            path = QUrl(path).toLocalFile();
        if (path.isEmpty())
            continue;
        m_player->loadFile(path, !first);
        if (!first)
            ++queued;
        first = false;
    }
    if (!first) {
        m_player->setPaused(false);
        if (queued > 0)
            showStatus(QStringLiteral("%1 more queued").arg(queued));
    }
}

void AppController::takeScreenshot()
{
    if (!m_player)
        return;
    const QString dir =
        QStandardPaths::writableLocation(QStandardPaths::PicturesLocation)
        + QStringLiteral("/Screenbox Expressive");
    QDir().mkpath(dir);
    const QString fileName =
        QStringLiteral("screenbox-")
        + QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss"))
        + QStringLiteral(".png");
    const QString path = dir + QLatin1Char('/') + fileName;
    if (m_player->screenshotToFile(path))
        showStatus(QStringLiteral("Frame saved: %1").arg(path));
    else
        showStatus(QStringLiteral("Screenshot failed"));
}

// ---------------------------------------------------------------------------
// Resume positions
// ---------------------------------------------------------------------------

void AppController::onFileLoaded(const QString &path)
{
    m_currentPath = path;
    emit currentPathChanged();
    m_lastResumeSaveMs = 0;
    if (!m_player || !resumeEnabled() || !isLocalFile(path))
        return;
    const double saved = m_resumeStore.value(resumeKey(path), 0.0).toDouble();
    if (saved > 5.0) {
        m_player->seekAbsolute(saved);
        showStatus(QStringLiteral("Resumed at %1").arg(formatClock(saved)));
    }
}

void AppController::onPositionChanged()
{
    if (!m_player || !resumeEnabled() || !isLocalFile(m_currentPath))
        return;
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (now - m_lastResumeSaveMs < 5000)
        return;
    m_lastResumeSaveMs = now;
    saveResumePosition();
}

void AppController::onEndFile(int reason)
{
    if (!m_player || !isLocalFile(m_currentPath))
        return;
    if (reason == MPV_END_FILE_REASON_EOF) {
        m_resumeStore.remove(resumeKey(m_currentPath));
    } else {
        saveResumePosition();
    }
}

void AppController::saveResumePosition()
{
    if (!m_player || m_currentPath.isEmpty())
        return;
    const double pos = m_player->position();
    const double duration = m_player->duration();
    if (pos > 10.0 && duration > 0.0 && pos < duration - 10.0)
        m_resumeStore.setValue(resumeKey(m_currentPath), pos);
}
