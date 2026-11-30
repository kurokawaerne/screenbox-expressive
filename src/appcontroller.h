#pragma once

#include <QObject>
#include <QSet>
#include <QSettings>
#include <QStringList>
#include <QUrl>
#include <QVariantList>

class MpvPlayer;
class QTimer;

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
    Q_PROPERTY(QString scheme READ scheme WRITE setScheme NOTIFY schemeChanged)
    Q_PROPERTY(QString accent READ accent WRITE setAccent NOTIFY accentChanged)
    Q_PROPERTY(bool resumeEnabled READ resumeEnabled WRITE setResumeEnabled
                   NOTIFY resumeEnabledChanged)
    Q_PROPERTY(QString hwdec READ hwdec WRITE setHwdec NOTIFY hwdecChanged)
    Q_PROPERTY(QVariantList libraryItems READ libraryItems NOTIFY libraryItemsChanged)
    Q_PROPERTY(QVariantList videoItems READ videoItems NOTIFY libraryItemsChanged)
    Q_PROPERTY(QVariantList audioItems READ audioItems NOTIFY libraryItemsChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery
                   NOTIFY searchQueryChanged)
    Q_PROPERTY(QVariantList searchResults READ searchResults NOTIFY searchResultsChanged)
    Q_PROPERTY(QStringList libraryFolders READ libraryFolders NOTIFY libraryFoldersChanged)
    Q_PROPERTY(QVariantList libraryGroups READ libraryGroups NOTIFY libraryGroupsChanged)
    Q_PROPERTY(QString libraryGroup READ libraryGroup WRITE setLibraryGroup
                   NOTIFY libraryGroupChanged)
    Q_PROPERTY(QString librarySort READ librarySort WRITE setLibrarySort
                   NOTIFY librarySortChanged)
    Q_PROPERTY(QVariantList recentlyAdded READ recentlyAdded NOTIFY libraryItemsChanged)
    Q_PROPERTY(QVariantList recentItems READ recentItems NOTIFY recentItemsChanged)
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
    /** Appearance scheme: "dark", "light" or "mono" (monochrome dark). */
    QString scheme() const;
    void setScheme(const QString &scheme);
    /** Accent seed for dark/light schemes: purple, blue, green, amber. */
    QString accent() const;
    void setAccent(const QString &accent);
    bool resumeEnabled() const;
    void setResumeEnabled(bool enabled);
    QString hwdec() const;
    void setHwdec(const QString &value);

    QVariantList libraryItems() const { return m_libraryItems; }
    QVariantList videoItems() const { return m_videoItems; }
    QVariantList audioItems() const { return m_audioItems; }
    QString searchQuery() const { return m_searchQuery; }
    void setSearchQuery(const QString &query);
    QVariantList searchResults() const { return m_searchResults; }
    QStringList libraryFolders() const;
    QVariantList libraryGroups() const { return m_libraryGroups; }
    QString libraryGroup() const { return m_libraryGroup; }
    void setLibraryGroup(const QString &folder);
    QString librarySort() const { return m_librarySort; }
    void setLibrarySort(const QString &mode);
    QVariantList recentlyAdded() const { return m_recentlyAdded; }
    QVariantList recentItems() const;
    QVariantList playlists() const { return m_playlists; }
    QString currentPath() const { return m_currentPath; }
    QString statusMessage() const { return m_statusMessage; }

    Q_INVOKABLE void refreshLibrary();
    Q_INVOKABLE void addFolder(const QUrl &folderUrl);
    Q_INVOKABLE void removeFolder(const QString &path);
    Q_INVOKABLE void playLibraryItem(int index);
    Q_INVOKABLE void playPath(const QString &path);
    Q_INVOKABLE void removeFromHistory(const QString &path);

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
    void schemeChanged();
    void accentChanged();
    void resumeEnabledChanged();
    void hwdecChanged();
    void libraryItemsChanged();
    void searchQueryChanged();
    void searchResultsChanged();
    void libraryFoldersChanged();
    void libraryGroupsChanged();
    void libraryGroupChanged();
    void librarySortChanged();
    void recentItemsChanged();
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

    // Library views (filter/sort over m_allItems) + thumbnails.
    void applyLibraryView();
    void updateSearchResults();
    void refreshDerivedViews();
    QString thumbCacheFile(const QString &path) const;
    void queueThumbnail(const QString &path);
    void startNextThumbnails();

    // Play history (JSON in QSettings) feeding the Home page.
    void loadHistory();
    void saveHistory();
    void touchHistory(const QString &path, double pos, double dur, bool finished);

    MpvPlayer *m_player = nullptr;
    QString m_configDir;
    QSettings m_settings;
    QSettings m_resumeStore;
    QVariantList m_allItems;
    QVariantList m_libraryItems;
    QVariantList m_videoItems;
    QVariantList m_audioItems;
    QString m_searchQuery;
    QVariantList m_searchResults;
    QVariantList m_libraryGroups;
    QVariantList m_recentlyAdded;
    QString m_libraryGroup;
    QString m_librarySort = QStringLiteral("name");
    QVariantList m_history;
    QVariantList m_playlists;
    QString m_currentPath;
    QString m_statusMessage;
    qint64 m_lastResumeSaveMs = 0;

    QStringList m_thumbPending;
    QSet<QString> m_thumbActive;
    QTimer *m_thumbEmitTimer = nullptr;
};
