#include "appcontroller.h"

#include "mpvplayer.h"

#include <QDateTime>
#include <QDir>
#include <QtMath>

#include <algorithm>
#include <QCryptographicHash>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QProcess>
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
    QDir().mkpath(QStandardPaths::writableLocation(QStandardPaths::CacheLocation)
                  + QStringLiteral("/thumbs"));
    m_thumbEmitTimer = new QTimer(this);
    m_thumbEmitTimer->setSingleShot(true);
    m_thumbEmitTimer->setInterval(600);
    connect(m_thumbEmitTimer, &QTimer::timeout, this,
            &AppController::refreshDerivedViews);
    loadHistory();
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

QString AppController::scheme() const
{
    const QString saved =
        m_settings.value(QStringLiteral("appearance/scheme")).toString();
    if (!saved.isEmpty())
        return saved;
    // Migrate the pre-0.2.0 dark/light toggle.
    return theme() == QStringLiteral("light") ? QStringLiteral("light")
                                              : QStringLiteral("dark");
}

void AppController::setScheme(const QString &scheme)
{
    if (this->scheme() == scheme)
        return;
    m_settings.setValue(QStringLiteral("appearance/scheme"), scheme);
    emit schemeChanged();
}

QString AppController::accent() const
{
    const QString saved =
        m_settings.value(QStringLiteral("appearance/accent")).toString();
    return saved.isEmpty() ? QStringLiteral("purple") : saved;
}

void AppController::setAccent(const QString &accent)
{
    if (this->accent() == accent)
        return;
    m_settings.setValue(QStringLiteral("appearance/accent"), accent);
    emit accentChanged();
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
            item[QStringLiteral("folder")] = info.absolutePath();
            item[QStringLiteral("folderName")] =
                info.dir().dirName().isEmpty() ? info.absolutePath()
                                               : info.dir().dirName();
            item[QStringLiteral("modified")] =
                info.lastModified().toSecsSinceEpoch();
            const QString thumb = thumbCacheFile(path);
            item[QStringLiteral("thumb")] =
                (!item.value(QStringLiteral("isAudio")).toBool()
                 && QFile::exists(thumb))
                    ? thumb
                    : QString();
            items.append(item);
            if (!item.value(QStringLiteral("isAudio")).toBool()
                && item.value(QStringLiteral("thumb")).toString().isEmpty())
                queueThumbnail(path);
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
    m_allItems = items;

    // Folder groups for the Library filter chips (Screenbox-style:
    // media organized by the folder it lives in).
    QVariantList groups;
    QStringList seen;
    for (const QVariant &v : items) {
        const QVariantMap map = v.toMap();
        const QString folder = map.value(QStringLiteral("folder")).toString();
        const int at = seen.indexOf(folder);
        if (at < 0) {
            seen.append(folder);
            QVariantMap group;
            group[QStringLiteral("folder")] = folder;
            group[QStringLiteral("name")] =
                map.value(QStringLiteral("folderName")).toString();
            group[QStringLiteral("count")] = 1;
            groups.append(group);
        } else {
            QVariantMap group = groups.at(at).toMap();
            group[QStringLiteral("count")] =
                group.value(QStringLiteral("count")).toInt() + 1;
            groups[at] = group;
        }
    }
    std::sort(groups.begin(), groups.end(),
              [](const QVariant &a, const QVariant &b) {
                  return a.toMap()
                             .value(QStringLiteral("name"))
                             .toString()
                             .localeAwareCompare(
                                 b.toMap().value(QStringLiteral("name")).toString())
                         < 0;
              });
    m_libraryGroups = groups;
    emit libraryGroupsChanged();

    refreshDerivedViews();
    startNextThumbnails();
}

void AppController::refreshDerivedViews()
{
    // Recently added (Home page): newest files first.
    QVariantList added = m_allItems;
    std::sort(added.begin(), added.end(),
              [](const QVariant &a, const QVariant &b) {
                  return a.toMap().value(QStringLiteral("modified")).toLongLong()
                      > b.toMap().value(QStringLiteral("modified")).toLongLong();
              });
    m_recentlyAdded = added.mid(0, 24);
    applyLibraryView();
    updateSearchResults();
    emit recentItemsChanged();
}

void AppController::applyLibraryView()
{
    QVariantList view;
    for (const QVariant &v : m_allItems) {
        if (!m_libraryGroup.isEmpty()
            && v.toMap().value(QStringLiteral("folder")).toString()
                   != m_libraryGroup)
            continue;
        view.append(v);
    }
    if (m_librarySort == QStringLiteral("folder")) {
        std::sort(view.begin(), view.end(),
                  [](const QVariant &a, const QVariant &b) {
                      const QVariantMap ma = a.toMap();
                      const QVariantMap mb = b.toMap();
                      const int byFolder =
                          ma.value(QStringLiteral("folderName"))
                              .toString()
                              .localeAwareCompare(
                                  mb.value(QStringLiteral("folderName")).toString());
                      if (byFolder != 0)
                          return byFolder < 0;
                      return ma.value(QStringLiteral("name"))
                                 .toString()
                                 .localeAwareCompare(
                                     mb.value(QStringLiteral("name")).toString())
                             < 0;
                  });
    } else if (m_librarySort == QStringLiteral("newest")) {
        std::sort(view.begin(), view.end(),
                  [](const QVariant &a, const QVariant &b) {
                      return a.toMap().value(QStringLiteral("modified")).toLongLong()
                          > b.toMap().value(QStringLiteral("modified")).toLongLong();
                  });
    }
    m_libraryItems = view;
    // Kind splits for the Videos / Music hubs (same group + sort view).
    m_videoItems.clear();
    m_audioItems.clear();
    for (const QVariant &v : view) {
        if (v.toMap().value(QStringLiteral("isAudio")).toBool())
            m_audioItems.append(v);
        else
            m_videoItems.append(v);
    }
    emit libraryItemsChanged();
}

void AppController::setSearchQuery(const QString &query)
{
    if (m_searchQuery == query)
        return;
    m_searchQuery = query;
    emit searchQueryChanged();
    updateSearchResults();
}

void AppController::updateSearchResults()
{
    // Pane search (MainPage AutoSuggestBox in the original): substring
    // match over the whole library, videos and audio together.
    QVariantList results;
    const QString needle = m_searchQuery.trimmed();
    if (!needle.isEmpty()) {
        for (const QVariant &v : m_allItems) {
            if (v.toMap().value(QStringLiteral("name")).toString().contains(
                    needle, Qt::CaseInsensitive)) {
                results.append(v);
                if (results.size() >= 60)
                    break;
            }
        }
    }
    if (results != m_searchResults) {
        m_searchResults = results;
        emit searchResultsChanged();
    }
}

void AppController::setLibraryGroup(const QString &folder)
{
    if (m_libraryGroup == folder)
        return;
    m_libraryGroup = folder;
    emit libraryGroupChanged();
    applyLibraryView();
}

void AppController::setLibrarySort(const QString &mode)
{
    if (m_librarySort == mode)
        return;
    m_librarySort = mode;
    emit librarySortChanged();
    applyLibraryView();
}

// ---------------------------------------------------------------------------
// Thumbnails: one frame per video, extracted by the system mpv binary
// (a declared dependency) into the cache; the UI falls back to an icon
// until the frame lands. --no-config keeps the user's scripts/shaders
// out of the extraction.
// ---------------------------------------------------------------------------

QString AppController::thumbCacheFile(const QString &path) const
{
    const QFileInfo info(path);
    const QString key = QString::fromLatin1(
        QCryptographicHash::hash(
            (path + QLatin1Char('|')
             + QString::number(info.lastModified().toSecsSinceEpoch())
             + QLatin1Char('|') + QString::number(info.size()))
                .toUtf8(),
            QCryptographicHash::Sha1)
            .toHex());
    return QStandardPaths::writableLocation(QStandardPaths::CacheLocation)
        + QStringLiteral("/thumbs/") + key + QStringLiteral(".jpg");
}

void AppController::queueThumbnail(const QString &path)
{
    if (m_thumbActive.contains(path) || m_thumbPending.contains(path))
        return;
    m_thumbPending.append(path);
}

void AppController::startNextThumbnails()
{
    while (m_thumbActive.size() < 2 && !m_thumbPending.isEmpty()) {
        const QString path = m_thumbPending.takeFirst();
        const QString cacheFile = thumbCacheFile(path);
        if (QFile::exists(cacheFile))
            continue;
        m_thumbActive.insert(path);
        const QString workDir = cacheFile + QStringLiteral(".work");
        QDir().mkpath(workDir);
        auto *proc = new QProcess(this);
        proc->setProgram(QStringLiteral("mpv"));
        proc->setArguments({QStringLiteral("--no-config"),
                            QStringLiteral("--really-quiet"),
                            QStringLiteral("--no-audio"),
                            QStringLiteral("--no-sub"),
                            QStringLiteral("--hwdec=no"),
                            QStringLiteral("--frames=1"),
                            QStringLiteral("--start=35%"),
                            QStringLiteral("--vo=image"),
                            QStringLiteral("--image-format=jpg"),
                            QStringLiteral("--image-output-directory=")
                                + workDir,
                            path});
        QTimer::singleShot(25000, proc, [proc]() {
            if (proc->state() != QProcess::NotRunning)
                proc->kill();
        });
        connect(proc, &QProcess::finished, this,
                [this, proc, path, cacheFile, workDir](int, QProcess::ExitStatus) {
                    m_thumbActive.remove(path);
                    const QString frame = workDir + QStringLiteral("/00000001.jpg");
                    if (QFile::exists(frame)) {
                        QFile::remove(cacheFile);
                        QFile::rename(frame, cacheFile);
                    }
                    QDir(workDir).removeRecursively();
                    proc->deleteLater();
                    // Reflect the new thumb in the master list, then let
                    // the coalesced timer rebuild the views once.
                    for (int i = 0; i < m_allItems.size(); ++i) {
                        QVariantMap item = m_allItems.at(i).toMap();
                        if (item.value(QStringLiteral("path")).toString() == path) {
                            item[QStringLiteral("thumb")] =
                                QFile::exists(cacheFile) ? cacheFile : QString();
                            m_allItems[i] = item;
                            break;
                        }
                    }
                    if (m_thumbEmitTimer)
                        m_thumbEmitTimer->start();
                    startNextThumbnails();
                });
        proc->start();
    }
}

// ---------------------------------------------------------------------------
// Play history (Home page: continue watching)
// ---------------------------------------------------------------------------

void AppController::loadHistory()
{
    const QString json =
        m_settings.value(QStringLiteral("history/json")).toString();
    if (json.isEmpty())
        return;
    const QJsonDocument doc = QJsonDocument::fromJson(json.toUtf8());
    if (doc.isArray())
        m_history = doc.array().toVariantList();
}

void AppController::saveHistory()
{
    const QJsonDocument doc(QJsonArray::fromVariantList(m_history));
    m_settings.setValue(QStringLiteral("history/json"),
                        QString::fromUtf8(doc.toJson(QJsonDocument::Compact)));
}

void AppController::touchHistory(const QString &path, double pos, double dur,
                                 bool finished)
{
    QVariantMap entry;
    int found = -1;
    for (int i = 0; i < m_history.size(); ++i) {
        if (m_history.at(i).toMap().value(QStringLiteral("path")).toString()
            == path) {
            entry = m_history.at(i).toMap();
            found = i;
            break;
        }
    }
    if (found < 0) {
        const QFileInfo info(path);
        entry[QStringLiteral("path")] = path;
        entry[QStringLiteral("name")] =
            info.fileName().isEmpty() ? path : info.fileName();
        entry[QStringLiteral("isAudio")] =
            kAudioExtensions.contains(info.suffix().toLower());
        entry[QStringLiteral("pos")] = 0.0;
        entry[QStringLiteral("dur")] = 0.0;
    }
    if (finished)
        entry[QStringLiteral("pos")] = 0.0;
    else if (pos > 0)
        entry[QStringLiteral("pos")] = pos;
    if (dur > 0)
        entry[QStringLiteral("dur")] = dur;
    entry[QStringLiteral("ts")] = QDateTime::currentSecsSinceEpoch();
    if (found >= 0)
        m_history.removeAt(found);
    m_history.prepend(entry);
    while (m_history.size() > 40)
        m_history.removeLast();
    saveHistory();
    emit recentItemsChanged();
}

QVariantList AppController::recentItems() const
{
    QVariantList out;
    for (const QVariant &v : m_history) {
        QVariantMap entry = v.toMap();
        const double pos = entry.value(QStringLiteral("pos")).toDouble();
        const double dur = entry.value(QStringLiteral("dur")).toDouble();
        if (pos <= 5.0 || (dur > 0 && pos >= dur - 10.0))
            continue; // not started, or finished
        const QString path = entry.value(QStringLiteral("path")).toString();
        if (!entry.contains(QStringLiteral("folderName"))) {
            // History entries predate the folderName field; derive it the
            // same way the library scan does so Home's Recent grid can
            // show it as the subtitle.
            const QFileInfo info(path);
            entry[QStringLiteral("folderName")] =
                info.dir().dirName().isEmpty() ? info.absolutePath()
                                               : info.dir().dirName();
        }
        const QString thumb = thumbCacheFile(path);
        entry[QStringLiteral("thumb")] = QFile::exists(thumb) ? thumb : QString();
        entry[QStringLiteral("progress")] = dur > 0 ? pos / dur : 0.0;
        entry[QStringLiteral("posText")] = formatClock(pos);
        out.append(entry);
        if (out.size() >= 12)
            break;
    }
    return out;
}

void AppController::removeFromHistory(const QString &path)
{
    for (int i = 0; i < m_history.size(); ++i) {
        if (m_history.at(i).toMap().value(QStringLiteral("path")).toString()
            == path) {
            m_history.removeAt(i);
            saveHistory();
            emit recentItemsChanged();
            return;
        }
    }
}

void AppController::playPath(const QString &path)
{
    if (!m_player || path.isEmpty())
        return;
    m_player->clearPlaylist();
    m_player->loadFile(path, false);
    m_player->setPaused(false);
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
    touchHistory(path, saved, 0.0, false);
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
    touchHistory(m_currentPath, m_player->position(), m_player->duration(),
                 false);
}

void AppController::onEndFile(int reason)
{
    if (!m_player || !isLocalFile(m_currentPath))
        return;
    if (reason == MPV_END_FILE_REASON_EOF) {
        m_resumeStore.remove(resumeKey(m_currentPath));
        touchHistory(m_currentPath, 0.0, 0.0, true);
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
