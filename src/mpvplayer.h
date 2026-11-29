#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

typedef struct mpv_handle mpv_handle;

/**
 * QObject wrapper around one libmpv handle.
 *
 * Created with config=yes + config-dir=<user's mpv config dir> BEFORE
 * mpv_initialize(), so the user's own mpv.conf / input.conf / scripts /
 * shaders apply inside the app (the project's non-negotiable promise).
 * Playback itself is rendered by VideoItem through the libmpv OpenGL
 * render API; this class is the control plane: commands, properties,
 * events (via mpv's wakeup callback marshalled to the GUI thread).
 */
class MpvPlayer : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool paused READ paused NOTIFY pausedChanged)
    Q_PROPERTY(double position READ position NOTIFY positionChanged)
    Q_PROPERTY(double duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(double speed READ speed WRITE setSpeed NOTIFY speedChanged)
    Q_PROPERTY(QString mediaTitle READ mediaTitle NOTIFY mediaTitleChanged)
    Q_PROPERTY(QString path READ path NOTIFY pathChanged)
    Q_PROPERTY(int videoWidth READ videoWidth NOTIFY videoSizeChanged)
    Q_PROPERTY(int videoHeight READ videoHeight NOTIFY videoSizeChanged)
    Q_PROPERTY(bool hasMedia READ hasMedia NOTIFY hasMediaChanged)
    Q_PROPERTY(QVariantList audioTracks READ audioTracks NOTIFY tracksChanged)
    Q_PROPERTY(QVariantList subTracks READ subTracks NOTIFY tracksChanged)
    Q_PROPERTY(QVariantList playlist READ playlist NOTIFY playlistChanged)

public:
    MpvPlayer(const QString &configDir, const QString &hwdec, QObject *parent = nullptr);
    ~MpvPlayer() override;

    mpv_handle *handle() const { return m_handle; }

    bool paused() const { return m_paused; }
    double position() const { return m_position; }
    double duration() const { return m_duration; }
    double volume() const { return m_volume; }
    double speed() const { return m_speed; }
    QString mediaTitle() const { return m_mediaTitle; }
    QString path() const { return m_path; }
    int videoWidth() const { return m_videoWidth; }
    int videoHeight() const { return m_videoHeight; }
    bool hasMedia() const { return m_hasMedia; }
    QVariantList audioTracks() const { return m_audioTracks; }
    QVariantList subTracks() const { return m_subTracks; }
    QVariantList playlist() const { return m_playlist; }

    Q_INVOKABLE void loadFile(const QString &pathOrUrl, bool append = false);
    Q_INVOKABLE void command(const QStringList &args);
    Q_INVOKABLE void togglePaused();
    Q_INVOKABLE void setPaused(bool paused);
    Q_INVOKABLE void seekAbsolute(double seconds);
    Q_INVOKABLE void seekRelative(double seconds);
    Q_INVOKABLE void setVolume(double value);
    Q_INVOKABLE void setSpeed(double value);
    Q_INVOKABLE void setAudioTrack(int id);
    Q_INVOKABLE void setSubTrack(int id); // -1 disables subtitles
    Q_INVOKABLE void playlistNext();
    Q_INVOKABLE void playlistPrev();
    Q_INVOKABLE void playPlaylistIndex(int index);
    Q_INVOKABLE void removePlaylistIndex(int index);
    Q_INVOKABLE void clearPlaylist();
    Q_INVOKABLE void setAspectOverride(const QString &value);
    Q_INVOKABLE void setPanscan(double value);

    /** Saves the current frame to filePath (PNG by extension). */
    bool screenshotToFile(const QString &filePath);

    // Property helpers (also used by AppController).
    QString getString(const QString &name) const;
    double getDouble(const QString &name) const;
    qint64 getInt64(const QString &name) const;

public slots:
    void processEvents();

signals:
    void pausedChanged();
    void positionChanged();
    void durationChanged();
    void volumeChanged();
    void speedChanged();
    void mediaTitleChanged();
    void pathChanged();
    void videoSizeChanged();
    void hasMediaChanged();
    void tracksChanged();
    void playlistChanged();
    void fileLoaded(const QString &path);
    void endFile(int reason);

private:
    void setPropertyString(const QString &name, const QString &value);
    void refreshTracks();
    void refreshPlaylist();
    void updateHasMedia();

    mpv_handle *m_handle = nullptr;

    bool m_paused = true;
    double m_position = 0.0;
    double m_duration = 0.0;
    double m_volume = 100.0;
    double m_speed = 1.0;
    QString m_mediaTitle;
    QString m_path;
    int m_videoWidth = 0;
    int m_videoHeight = 0;
    bool m_hasMedia = false;
    QVariantList m_audioTracks;
    QVariantList m_subTracks;
    QVariantList m_playlist;
};
