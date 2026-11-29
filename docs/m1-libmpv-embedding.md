# M1 — Embedding libmpv in a Compose Multiplatform Desktop app

> **SUPERSEDED 2026-11-29 06:19 -04 by Ernest's Qt pivot** — the stack is now
> Qt 6 + QML + C++, and the embedding route is the libmpv **OpenGL render
> API in a QQuickFramebufferObject** (the Haruna pattern; see README.md).
> This doc's Kotlin/JNA/software-backend decision no longer applies. What
> carries over is the verified config mechanism: `config=yes` + `config-dir`
> to the user's real mpv dir, set **before** `mpv_initialize()`.
> Kept as research history only — do not build from this doc.

Research date: 2026-11-29. Scope: Linux only (Arch), X11 and Wayland sessions,
Kotlin + Compose Multiplatform Desktop (Swing/AWT host, Skiko rendering),
libmpv as the playback engine.

## Decision (TL;DR)

**Use the libmpv render API through a thin, hand-written JNA binding against
the system `libmpv.so`, in two stages:**

1. **M1 proof: software render backend** (`MPV_RENDER_API_TYPE_SW`) — mpv
   renders frames into a CPU buffer we own; each frame becomes a Compose
   `ImageBitmap`. This is the only route that gives the real MD3E UI from day
   one: the video is an ordinary composable, so transport controls, gestures
   and overlays compose *on top of it*, and behaviour is bit-identical on X11
   and Wayland.
2. **Performance upgrade (post-M1): OpenGL render backend**
   (`MPV_RENDER_API_TYPE_OPENGL`) behind the same player abstraction, once the
   control plumbing (commands / properties / events) is proven on the SW path.

**Fallback:** `--wid` window embedding into an AWT `Canvas` (X11 / XWayland
only, no Compose overlays over the video). It reuses the exact same JNA
control layer — only the video surface changes — so it is cheap insurance, not
a rewrite.

**Bindings:** hand-rolled JNA over `client.h` / `render.h` / `render_gl.h`
(~40 functions). No maintained Kotlin/JVM binding fits our constraints (see
§3): the candidates are pre-1.0, bundle/pin their own mpv builds, or need a
Meson-built JNI bridge. JNA is one pure-JVM dependency, dlopens the *system*
libmpv, and matches how Arch packages things (`mpv` package provides
`libmpv.so.2`; the app will declare `mpv` as a package dependency).

Upstream mpv agrees with the direction: *"using the render API is currently
recommended over window embedding"* (mpv-examples `libmpv/README.md`).

---

## 1. The environment reality: Compose Desktop on Linux is X11/XWayland today

- Compose Desktop's host window is AWT/Swing; Skiko draws the UI. The JDK has
  **no native Wayland client support yet** (Project Wakefield is not shipped),
  so on a Wayland session (GNOME/KDE/Hyprland) the app runs through
  **XWayland**. Anything that needs a native window handle from the JVM gets
  an **X11 XID**, never a Wayland surface handle.
- Consequence: any approach whose correctness depends on a *native Wayland*
  window handle is dead on arrival from the JVM today. Approaches that only
  need "pixels in a buffer" or "an X11 window" are the viable ones.
- Known Compose-on-XWayland quirk to remember for packaging: HiDPI scaling is
  driven by Skiko's own DPI detection (`skiko.linux.autodpi`, `Xft.dpi`), not
  `GDK_SCALE` — relevant on Ernest's scaled setups, not an embedding blocker.

## 2. The three embedding routes

### (a) Render API — OpenGL backend

How it works: `mpv_render_context_create()` with
`MPV_RENDER_PARAM_API_TYPE = "opengl"` and `MPV_RENDER_PARAM_OPENGL_INIT_PARAMS`
(a `get_proc_address` callback). mpv renders into *our* OpenGL framebuffer:
`mpv_render_context_render()` with `MPV_RENDER_PARAM_OPENGL_FBO`
(`fbo`, `w`, `h`, `internal_format`) + `MPV_RENDER_PARAM_FLIP_Y`. An update
callback (`mpv_render_context_set_update_callback`) tells us when
`mpv_render_context_update()` reports `MPV_RENDER_UPDATE_FRAME`. Requires the
option `vo=libmpv`. Hardware decoding is fully supported, but *direct* hwdec
on Linux/Intel needs EGL plus the native display passed in
(`MPV_RENDER_PARAM_X11_DISPLAY` / `MPV_RENDER_PARAM_WL_DISPLAY`); otherwise
mpv falls back to copy-back hwdec.

In Compose Desktop this is the awkward part: **Skiko owns the app's GL
context and there is no public API to hand mpv an FBO inside Compose's own
rendering, nor to wrap mpv's texture as a composable.** The realistic GL host
is a heavyweight AWT `GLCanvas` (JOGL) inside a `SwingPanel` — which inherits
the AWT "airspace" problem (see wid below): Compose cannot paint over a
heavyweight component, so MD3E controls could not float over the video.
Sharing a texture between mpv's GL context and Skia's is possible in
principle (EGL/GL interop, external textures) but rests on Skiko internals —
not a foundation for M1.

Verdict: **right long-term performance path, wrong M1 path.** Keep the
player core written so the render backend is swappable.

### (a′) Render API — software backend

How it works: `mpv_render_context_create()` with
`MPV_RENDER_PARAM_API_TYPE = "sw"`. Each frame:
`mpv_render_context_render()` with `MPV_RENDER_PARAM_SW_SIZE` (`int[2]`),
`MPV_RENDER_PARAM_SW_FORMAT` (we use `"bgr0"`), `MPV_RENDER_PARAM_SW_STRIDE`,
`MPV_RENDER_PARAM_SW_POINTER` pointing at a direct `ByteBuffer` we allocate.
We wrap the buffer as a Skia/Compose `ImageBitmap` and draw it with `Image`
— video becomes a normal composable: overlays, gestures (`pointerInput`),
animations, PiP-style layouts all just work, identically on X11, XWayland
and any future native-Wayland Compose host.

Cost, honestly stated: upstream's `render.h` calls the SW renderer
*"extremely simple (but slow)… everything, including color conversion,
scaling, and OSD rendering, is done on the CPU, single-threaded"* and says
*"you probably don't want to use this."* In practice for this project:

- Decoding can still be hardware-accelerated (hwdec copy-back modes); the
  CPU cost is conversion + scaling + one full-frame copy per frame.
- 1080p on Ernest's i5-10500H / GTX 1650 Max-Q: comfortable.
  4K: borderline — this is the documented reason the GL backend is stage 2.
- No GPU at all is required, so it also works in VMs and on the HP Celeron
  laptop, which the GL/X11 paths may not.

Verdict: **M1 route.** Fastest path to a *correct* proof (plays a file,
config honored, real MD3E window), zero display-server risk.

### (b) `--wid` window embedding

How it works: create a heavyweight AWT `Canvas` in a `SwingPanel`, take its
X11 window id (via JNA `Native.getComponentPointer` → XID), pass it as the
`wid` option (`MPV_FORMAT_INT64`) **before** `mpv_initialize()`. mpv creates
its own child window and renders with its normal GPU VOs (best raw
performance, direct vaapi/vdpau). This is what SMPlayer does (Qt), and
mpv-examples even ships a Java/JNA `wid` sample — it is genuinely the
simplest route to first pixels.

Why it is only the fallback here:

- **Wayland:** upstream's platform table rates native embedding on Wayland
  as *"Limited support"* and recommends the render API. Wayland has no
  global window handles to embed into; from the JVM it only works at all
  because the AWT canvas is an XWayland X11 window. It silently degrades to
  "X11 app" semantics inside a Wayland session.
- **X11 focus quirks:** upstream explicitly warns about X11 focus-policy
  issues with embedding (mitigated partly by `input-vo-keyboard`).
- **Compose airspace problem (decisive):** a heavyweight AWT canvas always
  paints *above* Compose's lightweight rendering in its rectangle. Screenbox
  / MD3E design needs controls, menus and dialogs floating over the video;
  with `wid` they cannot — controls must live outside the video rectangle,
  and popups near the video get clipped. This alone disqualifies it as the
  primary route for a design-led rebuild.
- mpv draws its own OSD inside its window; our UI and mpv's UI fight.

Verdict: **fallback only** — if the render API hits an unforesee
...[truncated 10327 chars]
---

## Addendum (2026-11-29): stack pivot to Qt 6 + QML + C++

Ernest changed the stack the same day: the app is now **Qt 6 + QML + C++**
instead of Kotlin/Compose Multiplatform. That removes the blocker that made
the software render backend the first choice above: Skiko's GL surface was
not shareable with libmpv, but **Qt owns a first-class OpenGL context**
(QOpenGLContext) and hands it to us on the render thread.

Consequences:

- **The OpenGL render API route (`MPV_RENDER_API_TYPE_OPENGL`) is now the
  primary and only backend**, hosted in a `QQuickFramebufferObject`
  (the pattern used by Haruna and mpv's own Qt examples): the renderer
  creates the mpv render context in `createFramebufferObject()` where a GL
  context is current, renders into Qt's FBO with `MPV_RENDER_PARAM_FLIP_Y`,
  and mpv's update callback marshals to `QQuickItem::update()`. No per-frame
  CPU copy, hardware decode paths stay usable — the battery/CPU concern of
  the SW backend is gone.
- The config mechanism is unchanged: `config=yes` + `config-dir` (resolved
  `MPV_HOME` → `XDG_CONFIG_HOME/mpv` → `~/.config/mpv`) before
  `mpv_initialize()`, `vo=libmpv` forced pre- and post-init.
- The software-backend analysis above is kept as the documented fallback:
  if the GL route ever fails on a target system, an SW render context
  drawing into a QImage-backed item is the drop-in alternative, at the
  CPU/battery cost described there.
- Picture-in-picture uses ONE render context: the single VideoItem is
  reparented between the main window and the PiP window rather than
  creating a second render context for the same handle.
