#pragma once

#include <QQuickFramebufferObject>

class MpvPlayer;

/**
 * QML video surface. Owns no mpv state itself; its renderer creates one
 * libmpv OpenGL render context for the shared MpvPlayer handle and draws
 * each frame into Qt's framebuffer object, so the video is a normal
 * scene-graph item that QML overlays (transport bar, menus, pills)
 * compose on top of — on X11 and Wayland alike.
 *
 * Because there is exactly one VideoItem instance whose renderer owns
 * the render context, picture-in-picture is done by reparenting this
 * item into the PiP window (and back), never by creating a second item.
 */
class VideoItem : public QQuickFramebufferObject
{
    Q_OBJECT
    Q_PROPERTY(MpvPlayer *player READ player WRITE setPlayer NOTIFY playerChanged)

public:
    explicit VideoItem(QQuickItem *parent = nullptr);

    Renderer *createRenderer() const override;

    MpvPlayer *player() const { return m_player; }
    void setPlayer(MpvPlayer *player);

signals:
    void playerChanged();

private:
    MpvPlayer *m_player = nullptr;
};
