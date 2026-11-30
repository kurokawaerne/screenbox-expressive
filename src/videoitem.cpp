#include "videoitem.h"

#include "mpvplayer.h"

#include <QMetaObject>
#include <QOpenGLContext>

#include <atomic>
#include <cstdio>
#include <QOpenGLFramebufferObject>
#include <QQuickOpenGLUtils>
#include <QQuickWindow>

#include <mpv/render.h>
#include <mpv/render_gl.h>

namespace {

void *getProcAddress(void *, const char *name)
{
    QOpenGLContext *ctx = QOpenGLContext::currentContext();
    if (!ctx)
        return nullptr;
    return reinterpret_cast<void *>(ctx->getProcAddress(QByteArray(name)));
}

void updateCallback(void *cbCtx)
{
    auto *item = static_cast<QQuickItem *>(cbCtx);
    if (item)
        QMetaObject::invokeMethod(item, "update", Qt::QueuedConnection);
}

class VideoRenderer : public QQuickFramebufferObject::Renderer
{
public:
    VideoRenderer() = default;

    ~VideoRenderer() override
    {
        if (m_renderCtx)
            mpv_render_context_free(m_renderCtx);
    }

    void synchronize(QQuickFramebufferObject *item) override
    {
        auto *videoItem = static_cast<VideoItem *>(item);
        m_player = videoItem->player();
        m_item = videoItem;
    }

    QOpenGLFramebufferObject *createFramebufferObject(const QSize &size) override
    {
        // Runs on the render thread with a GL context current — the one
        // safe place to create the mpv render context.
        if (!m_renderCtx && m_player && m_player->handle()) {
            mpv_opengl_init_params glInit{};
            glInit.get_proc_address = &getProcAddress;
            glInit.get_proc_address_ctx = nullptr;

            mpv_render_param params[] = {
                {MPV_RENDER_PARAM_API_TYPE,
                 const_cast<char *>(MPV_RENDER_API_TYPE_OPENGL)},
                {MPV_RENDER_PARAM_OPENGL_INIT_PARAMS, &glInit},
                {MPV_RENDER_PARAM_INVALID, nullptr},
            };
            mpv_render_context *ctx = nullptr;
            const int createRc =
                mpv_render_context_create(&ctx, m_player->handle(), params);
            if (qEnvironmentVariableIsSet("SCREENBOX_DIAG"))
                std::fprintf(stderr,
                             "[sbx] mpv render context create rc=%d ctx=%p\n",
                             createRc, static_cast<void *>(ctx));
            if (createRc == 0 && ctx) {
                m_renderCtx = ctx;
                mpv_render_context_set_update_callback(m_renderCtx,
                                                       &updateCallback, m_item);
            }
        }
        return new QOpenGLFramebufferObject(size);
    }

    void render() override
    {
        if (!m_renderCtx)
            return;
        QOpenGLFramebufferObject *fbo = framebufferObject();
        if (!fbo)
            return;

        mpv_opengl_fbo mpvFbo{};
        mpvFbo.fbo = static_cast<int>(fbo->handle());
        mpvFbo.w = fbo->width();
        mpvFbo.h = fbo->height();
        mpvFbo.internal_format = 0;

        // FLIP_Y must be 0 on this path: QQuickFramebufferObject already
        // presents the FBO texture with the orientation Qt Quick expects,
        // so asking mpv to flip as well double-flips the picture. v0.1.0
        // shipped flipY=1 and Ernest's first screenshot showed the video
        // upside down (subtitles mirrored at the top of the frame). The CI
        // orientation test (red-over-blue test video, captured frame) now
        // guards this value.
        int flipY = 0;
        mpv_render_param params[] = {
            {MPV_RENDER_PARAM_OPENGL_FBO, &mpvFbo},
            {MPV_RENDER_PARAM_FLIP_Y, &flipY},
            {MPV_RENDER_PARAM_INVALID, nullptr},
        };
        const int renderRc = mpv_render_context_render(m_renderCtx, params);
        static std::atomic<bool> firstRenderLogged{false};
        if (qEnvironmentVariableIsSet("SCREENBOX_DIAG")
            && !firstRenderLogged.exchange(true))
            std::fprintf(stderr, "[sbx] first mpv render rc=%d\n", renderRc);

        if (m_item && m_item->window())
            QQuickOpenGLUtils::resetOpenGLState();
    }

private:
    mpv_render_context *m_renderCtx = nullptr;
    MpvPlayer *m_player = nullptr;
    QQuickItem *m_item = nullptr;
};

} // namespace

VideoItem::VideoItem(QQuickItem *parent)
    : QQuickFramebufferObject(parent)
{
}

QQuickFramebufferObject::Renderer *VideoItem::createRenderer() const
{
    return new VideoRenderer();
}

void VideoItem::setPlayer(MpvPlayer *player)
{
    if (m_player == player)
        return;
    m_player = player;
    emit playerChanged();
    update();
}
