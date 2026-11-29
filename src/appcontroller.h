#pragma once

#include <QObject>
#include <QSettings>
#include <QStringList>
#include <QUrl>
#include <QVariantList>

class MpvPlayer;

/**
 * Everything that is not playback itself: persisted settings (QSettings),
 * the media library (folder scan), user playlists (.m3u files under the
 * XDG data dir), resume positions (an INI store keyed by base64 of the
 * file path) and one-shot status messages for the UI pill.
 */
class AppController : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString mpvConfigDir READ mpvConfigDir CONSTANT)
    Q_PROPERTY(QString theme READ theme WRITE setTheme NOTIFY themeChanged)
    Q_PROPERTY(bool resumeEnabled READ resumeEnabled WRITE setResumeEnabled
                   NOTIFY resumeEnabledChanged)
    Q_PROPERTY(QString hwdec READ hwdec WRITE setHwdec NOTIFY hwdecChanged)
    Q_PROPERTY(QVariantList libraryItems READ libraryItems NOTIFY libraryItemsChanged)
    Q_PROPERTY(QStringList libraryFolders READ libraryFolders NOTIFY libraryFoldersChanged)
    Q_PROPERTY(QVariantList playlists READ playlists NOTIFY playlistsChanged)
    Q_PROPERTY(QString currentPath READ currentPath NOTIFY currentPathChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged)

public:
    explicit AppController(QObject *parent = nullptr);

    /** Resolves MPV_HOME -> XDG_CONFIG_HOME/mpv -> ~/.config/mpv. */
    static QString resolveMpvConfigDir();

    void setPlayer(MpvPlayer *player);
    MpvPlayer *player() const { return m_player; }

    /** hwdec value to hand to MpvPlayer before initialize. */
    QString initialHwdec() const;

    QString mpvConfigDir() const { return m_configDir; }

    QString theme() const;
    void setTheme(const QString &theme);
    bool resumeEnabled() const;
    void setResumeEnabled(bool enabled);
    QString hwdec() const;
    void setHwdec(const QString &value);

    QVariantList libraryItems() const { return m_libraryItems; }
    QStringList libraryFolders() const;
    QVariantList playlists() const { return m_playlists; }
    QString currentPath() const { return m_currentPath; }
    QString statusMessage() const { return m_statusMessage; }

    Q_INVOKABLE void refreshLibrary();
    Q_INVOKABLE void addFolder(const QUrl &folderUrl);
    Q_INVOKABLE void removeFolder(const QString &path);
    Q_INVOKABLE void playLibraryItem(int index);

    Q_INVOKABLE void refreshPlaylists();
    Q_INVOKABLE void createPlaylist(const QString &name);
    Q_INVOKABLE void deletePlaylist(const QString &name);
    Q_INVOKABLE void addToPlaylist(const QString &name, const QString &path);
    Q_INVOKABLE void removeFromPlaylist(const QString &name, int index);
    Q_INVOKABLE void playPlaylist(const QString &name);
    Q_INVOKABLE void playPlaylistFrom(const QString &name, int index);

    Q_INVOKABLE void playFiles(const QVariantList &urls);
    Q_INVOKABLE void takeScreenshot();
    Q_INVOKABLE void showStatus(const QString &message);

signals:
    void themeChanged();
    void resumeEnabledChanged();
    void hwdecChanged();
    void libraryItemsChanged();
    void libraryFoldersChanged();
    void playlistsChanged();
    void currentPathChanged();
    void statusMessageChanged();

private:
    void onFileLoaded(const QString &path);
    void onPositionChanged();
    void onEndFile(int reason);
    void saveResumePosition();
    void writePlaylistFile(const QString &name, const QStringList &entries);
    QString playlistsDir() const;

    MpvPlayer *m_player = nullptr;
    QString m_configDir;
    QSettings m_settings;
    QSettings m_resumeStore;
    QVariantList m_libraryItems;
    QVariantList m_playlists;
    QString m_currentPath;
    QString m_statusMessage;
    qint64 m_lastResumeSaveMs = 0;
};
