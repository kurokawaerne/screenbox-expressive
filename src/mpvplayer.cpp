#include "mpvplayer.h"

#include <QMetaObject>
#include <QVariantMap>
#include <QVector>

#include <cstring>
#include <stdexcept>

#include <mpv/client.h>

namespace {

void wakeupCallback(void *ctx)
{
    auto *player = static_cast<MpvPlayer *>(ctx);
    QMetaObject::invokeMethod(player, "processEvents", Qt::QueuedConnection);
}

[[noreturn]] void throwMpvError(const char *what, int code)
{
    throw std::runtime_error(
        QStringLiteral("%1 failed: %2")
            .arg(QString::fromUtf8(what), QString::fromUtf8(mpv_error_string(code)))
            .toStdString());
}

void checkMpv(int code, const char *what)
{
    if (code < 0)
        throwMpvError(what, code);
}

} // namespace

MpvPlayer::MpvPlayer(const QString &configDir, const QString &hwdec, QObject *parent)
    : QObject(parent)
{
    m_handle = mpv_create();
    if (!m_handle)
        throw std::runtime_error("mpv_create() failed");

    // The config promise: load the user's own mpv configuration directory.
    checkMpv(mpv_set_option_string(m_handle, "config", "yes"), "set config");
    checkMpv(mpv_set_option_string(m_handle, "config-dir",
                                   configDir.toUtf8().constData()),
             "set config-dir");
    // The render API requires the libmpv VO. Set pre-init and re-assert
    // post-init so a vo= line in the user's mpv.conf cannot break rendering.
    mpv_set_option_string(m_handle, "vo", "libmpv");
    // The app provides ALL on-screen UI; mpv's own OSC (the hover
    // controller bar) must never appear. Set via the API before
    // initialize: API-set options outrank the user's mpv.conf, so even
    // an explicit osc=yes there cannot resurrect it. His scripts,
    // shaders, subtitle and decoding settings are untouched.
    mpv_set_option_string(m_handle, "osc", "no");
    mpv_set_option_string(m_handle, "terminal", "no");
    mpv_set_option_string(m_handle, "msg-level", "all=warn");
    if (!hwdec.isEmpty())
        mpv_set_option_string(m_handle, "hwdec", hwdec.toUtf8().constData());

    checkMpv(mpv_initialize(m_handle), "mpv_initialize");
    mpv_set_property_string(m_handle, "vo", "libmpv");

    mpv_observe_property(m_handle, 0, "time-pos", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_handle, 0, "duration", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_handle, 0, "pause", MPV_FORMAT_FLAG);
    mpv_observe_property(m_handle, 0, "volume", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_handle, 0, "speed", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_handle, 0, "media-title", MPV_FORMAT_STRING);
    mpv_observe_property(m_handle, 0, "playlist-pos", MPV_FORMAT_INT64);
    mpv_observe_property(m_handle, 0, "playlist/count", MPV_FORMAT_INT64);
    mpv_observe_property(m_handle, 0, "track-list/count", MPV_FORMAT_INT64);

    mpv_set_wakeup_callback(m_handle, &wakeupCallback, this);
}

MpvPlayer::~MpvPlayer()
{
    if (m_handle) {
        mpv_set_wakeup_callback(m_handle, nullptr, nullptr);
        mpv_terminate_destroy(m_handle);
        m_handle = nullptr;
    }
}

// ---------------------------------------------------------------------------
// Events
// ---------------------------------------------------------------------------

void MpvPlayer::processEvents()
{
    if (!m_handle)
        return;
    while (true) {
        mpv_event *event = mpv_wait_event(m_handle, 0);
        if (!event || event->event_id == MPV_EVENT_NONE)
            break;

        switch (event->event_id) {
        case MPV_EVENT_PROPERTY_CHANGE: {
            auto *prop = static_cast<mpv_event_property *>(event->data);
            if (!prop || !prop->name || !prop->data)
                break;
            const QString name = QString::fromUtf8(prop->name);
            if (name == QLatin1String("pause") && prop->format == MPV_FORMAT_FLAG) {
                const bool value = *static_cast<int *>(prop->data) != 0;
                if (value != m_paused) {
                    m_paused = value;
                    emit pausedChanged();
                }
            } else if (name == QLatin1String("time-pos") && prop->format == MPV_FORMAT_DOUBLE) {
                m_position = *static_cast<double *>(prop->data);
                emit positionChanged();
            } else if (name == QLatin1String("duration") && prop->format == MPV_FORMAT_DOUBLE) {
                m_duration = *static_cast<double *>(prop->data);
                emit durationChanged();
            } else if (name == QLatin1String("volume") && prop->format == MPV_FORMAT_DOUBLE) {
                m_volume = *static_cast<double *>(prop->data);
                emit volumeChanged();
            } else if (name == QLatin1String("speed") && prop->format == MPV_FORMAT_DOUBLE) {
                m_speed = *static_cast<double *>(prop->data);
                emit speedChanged();
            } else if (name == QLatin1String("media-title") && prop->format == MPV_FORMAT_STRING) {
                const char *title = *static_cast<const char **>(prop->data);
                m_mediaTitle = title ? QString::fromUtf8(title) : QString();
                emit mediaTitleChanged();
            } else if (name == QLatin1String("playlist-pos")
                       || name == QLatin1String("playlist/count")) {
                refreshPlaylist();
            } else if (name == QLatin1String("track-list/count")) {
                refreshTracks();
            }
            break;
        }
        case MPV_EVENT_FILE_LOADED: {
            m_path = getString(QStringLiteral("path"));
            m_videoWidth = static_cast<int>(getInt64(QStringLiteral("width")));
            m_videoHeight = static_cast<int>(getInt64(QStringLiteral("height")));
            emit pathChanged();
            emit videoSizeChanged();
            refreshTracks();
            refreshPlaylist();
            updateHasMedia();
            emit fileLoaded(m_path);
            break;
        }
        case MPV_EVENT_END_FILE: {
            auto *endFileEvent = static_cast<mpv_event_end_file *>(event->data);
            const int reason = endFileEvent ? endFileEvent->reason : MPV_END_FILE_REASON_STOP;
            emit endFile(reason);
            if (getInt64(QStringLiteral("playlist/count")) == 0) {
                m_hasMedia = false;
                emit hasMediaChanged();
            }
            break;
        }
        default:
            break;
        }
    }
}

// ---------------------------------------------------------------------------
// Commands
// ---------------------------------------------------------------------------

void MpvPlayer::command(const QStringList &args)
{
    if (!m_handle || args.isEmpty())
        return;
    QVector<QByteArray> storage;
    storage.reserve(args.size());
    QVector<const char *> argv;
    argv.reserve(args.size() + 1);
    for (const QString &arg : args) {
        storage.append(arg.toUtf8());
        argv.append(storage.last().constData());
    }
    argv.append(nullptr);
    mpv_command(m_handle, argv.data());
}

void MpvPlayer::loadFile(const QString &pathOrUrl, bool append)
{
    command({QStringLiteral("loadfile"), pathOrUrl,
             append ? QStringLiteral("append") : QStringLiteral("replace")});
    m_hasMedia = true;
    emit hasMediaChanged();
}

void MpvPlayer::setPropertyString(const QString &name, const QString &value)
{
    if (m_handle)
        mpv_set_property_string(m_handle, name.toUtf8().constData(),
                                value.toUtf8().constData());
}

void MpvPlayer::togglePaused() { setPaused(!m_paused); }

void MpvPlayer::setPaused(bool paused)
{
    setPropertyString(QStringLiteral("pause"), paused ? "yes" : "no");
}

void MpvPlayer::seekAbsolute(double seconds)
{
    command({QStringLiteral("seek"), QString::number(seconds, 'f', 3),
             QStringLiteral("absolute")});
}

void MpvPlayer::seekRelative(double seconds)
{
    command({QStringLiteral("seek"), QString::number(seconds, 'f', 3),
             QStringLiteral("relative")});
}

void MpvPlayer::setVolume(double value)
{
    setPropertyString(QStringLiteral("volume"),
                      QString::number(qBound(0.0, value, 100.0), 'f', 1));
}

void MpvPlayer::setSpeed(double value)
{
    setPropertyString(QStringLiteral("speed"), QString::number(value, 'f', 2));
}

void MpvPlayer::setAudioTrack(int id)
{
    setPropertyString(QStringLiteral("aid"), QString::number(id));
}

void MpvPlayer::setSubTrack(int id)
{
    setPropertyString(QStringLiteral("sid"),
                      id < 0 ? QStringLiteral("no") : QString::number(id));
}

void MpvPlayer::playlistNext() { command({QStringLiteral("playlist-next")}); }
void MpvPlayer::playlistPrev() { command({QStringLiteral("playlist-prev")}); }

void MpvPlayer::playPlaylistIndex(int index)
{
    setPropertyString(QStringLiteral("playlist-pos"), QString::number(index));
}

void MpvPlayer::removePlaylistIndex(int index)
{
    command({QStringLiteral("playlist-remove"), QString::number(index)});
}

void MpvPlayer::clearPlaylist() { command({QStringLiteral("playlist-clear")}); }

void MpvPlayer::setAspectOverride(const QString &value)
{
    setPropertyString(QStringLiteral("video-aspect-override"), value);
}

void MpvPlayer::setPanscan(double value)
{
    setPropertyString(QStringLiteral("panscan"), QString::number(value, 'f', 2));
}

bool MpvPlayer::screenshotToFile(const QString &filePath)
{
    if (!m_handle)
        return false;
    const QByteArray commandName = QByteArrayLiteral("screenshot-to-file");
    const QByteArray pathUtf8 = filePath.toUtf8();
    const char *argv[] = {commandName.constData(), pathUtf8.constData(), nullptr};
    return mpv_command(m_handle, argv) == 0;
}

// ---------------------------------------------------------------------------
// Property reads
// ---------------------------------------------------------------------------

QString MpvPlayer::getString(const QString &name) const
{
    if (!m_handle)
        return QString();
    char *value = nullptr;
    if (mpv_get_property(m_handle, name.toUtf8().constData(),
                         MPV_FORMAT_STRING, &value) < 0
        || !value) {
        return QString();
    }
    const QString result = QString::fromUtf8(value);
    mpv_free(value);
    return result;
}

double MpvPlayer::getDouble(const QString &name) const
{
    if (!m_handle)
        return 0.0;
    double value = 0.0;
    if (mpv_get_property(m_handle, name.toUtf8().constData(),
                         MPV_FORMAT_DOUBLE, &value) < 0)
        return 0.0;
    return value;
}

qint64 MpvPlayer::getInt64(const QString &name) const
{
    if (!m_handle)
        return 0;
    qint64 value = 0;
    if (mpv_get_property(m_handle, name.toUtf8().constData(),
                         MPV_FORMAT_INT64, &value) < 0)
        return 0;
    return value;
}

// ---------------------------------------------------------------------------
// Track / playlist models
// ---------------------------------------------------------------------------

void MpvPlayer::refreshTracks()
{
    const qint64 count = getInt64(QStringLiteral("track-list/count"));
    QVariantList audio;
    QVariantList subs;
    for (qint64 i = 0; i < count; ++i) {
        const QString base = QStringLiteral("track-list/%1/").arg(i);
        const QString type = getString(base + QStringLiteral("type"));
        if (type != QLatin1String("audio") && type != QLatin1String("sub"))
            continue;
        const QString title = getString(base + QStringLiteral("title"));
        const QString lang = getString(base + QStringLiteral("lang"));
        const qint64 id = getInt64(base + QStringLiteral("id"));
        QVariantMap entry;
        entry[QStringLiteral("id")] = id;
        entry[QStringLiteral("type")] = type;
        entry[QStringLiteral("title")] = title;
        entry[QStringLiteral("lang")] = lang;
        entry[QStringLiteral("selected")] =
            getString(base + QStringLiteral("selected")) == QLatin1String("yes");
        entry[QStringLiteral("displayName")] =
            !title.isEmpty() ? title
            : !lang.isEmpty()
                ? lang
                : QStringLiteral("Track %1").arg(id);
        if (type == QLatin1String("audio"))
            audio.append(entry);
        else
            subs.append(entry);
    }
    m_audioTracks = audio;
    m_subTracks = subs;
    emit tracksChanged();
}

void MpvPlayer::refreshPlaylist()
{
    const qint64 count = getInt64(QStringLiteral("playlist/count"));
    QVariantList entries;
    entries.reserve(static_cast<int>(count));
    for (qint64 i = 0; i < count; ++i) {
        const QString base = QStringLiteral("playlist/%1/").arg(i);
        const QString filename = getString(base + QStringLiteral("filename"));
        const QString title = getString(base + QStringLiteral("title"));
        QVariantMap entry;
        entry[QStringLiteral("index")] = i;
        entry[QStringLiteral("filename")] = filename;
        entry[QStringLiteral("title")] = title;
        entry[QStringLiteral("displayName")] =
            !title.isEmpty() ? title : filename.section(QLatin1Char('/'), -1);
        entry[QStringLiteral("current")] =
            getString(base + QStringLiteral("current")) == QLatin1String("yes");
        entry[QStringLiteral("playing")] =
            getString(base + QStringLiteral("playing")) == QLatin1String("yes");
        entries.append(entry);
    }
    m_playlist = entries;
    emit playlistChanged();
    updateHasMedia();
}

void MpvPlayer::updateHasMedia()
{
    const bool has = getInt64(QStringLiteral("playlist/count")) > 0;
    if (has != m_hasMedia) {
        m_hasMedia = has;
        emit hasMediaChanged();
    }
}
