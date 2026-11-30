#include "MpvObject.h"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QOpenGLContext>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QOpenGLFramebufferObject>
#include <QQuickOpenGLUtils>
#include <QQuickWindow>
#include <QtGlobal>
#include <stdexcept>

namespace {

void *getProcAddress(void *, const char *name)
{
    QOpenGLContext *ctx = QOpenGLContext::currentContext();
    return ctx ? reinterpret_cast<void *>(ctx->getProcAddress(QByteArray(name))) : nullptr;
}

QVariant nodeToVariant(const mpv_node *n)
{
    switch (n->format) {
    case MPV_FORMAT_STRING: return QString::fromUtf8(n->u.string);
    case MPV_FORMAT_FLAG: return n->u.flag != 0;
    case MPV_FORMAT_INT64: return static_cast<qlonglong>(n->u.int64);
    case MPV_FORMAT_DOUBLE: return n->u.double_;
    case MPV_FORMAT_NODE_ARRAY: {
        QVariantList list;
        for (int i = 0; i < n->u.list->num; ++i)
            list.append(nodeToVariant(&n->u.list->values[i]));
        return list;
    }
    case MPV_FORMAT_NODE_MAP: {
        QVariantMap map;
        for (int i = 0; i < n->u.list->num; ++i)
            map.insert(QString::fromUtf8(n->u.list->keys[i]), nodeToVariant(&n->u.list->values[i]));
        return map;
    }
    default: return {};
    }
}

void onRenderUpdate(void *ctx)
{
    // Called from an mpv thread: schedule a repaint on the GUI thread.
    QMetaObject::invokeMethod(static_cast<MpvObject *>(ctx), "update", Qt::QueuedConnection);
}

} // namespace

// ---------------------------------------------------------------------------
// Renderer (lives on the Qt Quick render thread)
// ---------------------------------------------------------------------------
class MpvRenderer : public QQuickFramebufferObject::Renderer
{
public:
    explicit MpvRenderer(MpvObject *obj) : m_obj(obj) {}

    QOpenGLFramebufferObject *createFramebufferObject(const QSize &size) override
    {
        if (!m_obj->m_renderCtx) {
            mpv_opengl_init_params glInit{getProcAddress, nullptr};
            int advanced = 1;
            mpv_render_param params[] = {
                {MPV_RENDER_PARAM_API_TYPE, const_cast<char *>(MPV_RENDER_API_TYPE_OPENGL)},
                {MPV_RENDER_PARAM_OPENGL_INIT_PARAMS, &glInit},
                {MPV_RENDER_PARAM_ADVANCED_CONTROL, &advanced},
                {MPV_RENDER_PARAM_INVALID, nullptr},
            };
            if (mpv_render_context_create(&m_obj->m_renderCtx, m_obj->m_mpv, params) < 0)
                qFatal("HML Player: failed to create mpv render context");
            mpv_render_context_set_update_callback(m_obj->m_renderCtx, onRenderUpdate, m_obj);
            QMetaObject::invokeMethod(m_obj, "onRenderContextReady", Qt::QueuedConnection);
        }
        return QQuickFramebufferObject::Renderer::createFramebufferObject(size);
    }

    void render() override
    {
        // Required by the render API: lets mpv run queued render-thread work
        // (e.g. screenshots). Without it a screenshot command never finishes.
        mpv_render_context_update(m_obj->m_renderCtx);

        QOpenGLFramebufferObject *fbo = framebufferObject();
        mpv_opengl_fbo mpvFbo{static_cast<int>(fbo->handle()), fbo->width(), fbo->height(), 0};
        int flipY = 0;
        mpv_render_param params[] = {
            {MPV_RENDER_PARAM_OPENGL_FBO, &mpvFbo},
            {MPV_RENDER_PARAM_FLIP_Y, &flipY},
            {MPV_RENDER_PARAM_INVALID, nullptr},
        };
        // mpv leaves its own GL state behind; tell Qt Quick so it re-applies
        // its state, or the rest of the scene (controls, overlays) won't draw.
        QQuickWindow *win = m_obj->window();
        if (win) win->beginExternalCommands();
        mpv_render_context_render(m_obj->m_renderCtx, params);
        QQuickOpenGLUtils::resetOpenGLState();
        if (win) win->endExternalCommands();
    }

private:
    MpvObject *m_obj;
};

// ---------------------------------------------------------------------------
// MpvObject
// ---------------------------------------------------------------------------
MpvObject::MpvObject(QQuickItem *parent)
    : QQuickFramebufferObject(parent)
{
    m_mpv = mpv_create();
    if (!m_mpv)
        qFatal("HML Player: could not create mpv instance");

    mpv_set_option_string(m_mpv, "vo", "libmpv");
    mpv_set_option_string(m_mpv, "hwdec", "auto-safe");
    mpv_set_option_string(m_mpv, "idle", "yes");
    mpv_set_option_string(m_mpv, "keep-open", "yes");
    mpv_set_option_string(m_mpv, "input-default-bindings", "no");
    mpv_set_option_string(m_mpv, "osc", "no");
    mpv_set_option_string(m_mpv, "screenshot-directory", "~~desktop/");
    // Auto-load "movie.srt" / "movie.en.srt" etc. next to the video.
    mpv_set_option_string(m_mpv, "sub-auto", "fuzzy");
    // Prefer English/Bangla tracks when a file has several.
    mpv_set_option_string(m_mpv, "slang", "en,eng,bn,ben");
    mpv_set_option_string(m_mpv, "alang", "en,eng,bn,ben");
    // Like PotPlayer: if no subtitle matches those languages, still turn on
    // the first one instead of leaving the video's subtitles off.
    mpv_set_option_string(m_mpv, "subs-fallback", "yes");

    // Debug aid: set HML_MPV_LOG=<path> to write a verbose mpv log.
    if (qEnvironmentVariableIsSet("HML_MPV_LOG")) {
        mpv_set_option_string(m_mpv, "log-file", qgetenv("HML_MPV_LOG").constData());
        mpv_set_option_string(m_mpv, "msg-level", "all=v");
    }

    if (mpv_initialize(m_mpv) < 0)
        qFatal("HML Player: could not initialize mpv");

    mpv_observe_property(m_mpv, 0, "time-pos", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "duration", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "pause", MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, 0, "volume", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "mute", MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, 0, "speed", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "media-title", MPV_FORMAT_STRING);
    mpv_observe_property(m_mpv, 0, "idle-active", MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, 0, "track-list", MPV_FORMAT_NODE);
    mpv_observe_property(m_mpv, 0, "aid", MPV_FORMAT_INT64);
    mpv_observe_property(m_mpv, 0, "sid", MPV_FORMAT_INT64);
    mpv_observe_property(m_mpv, 0, "sub-delay", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "sub-scale", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "ab-loop-a", MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, 0, "ab-loop-b", MPV_FORMAT_DOUBLE);

    mpv_set_wakeup_callback(m_mpv, onWakeup, this);
}

MpvObject::~MpvObject()
{
    if (m_renderCtx)
        mpv_render_context_free(m_renderCtx);
    mpv_terminate_destroy(m_mpv);
}

QQuickFramebufferObject::Renderer *MpvObject::createRenderer() const
{
    window()->setPersistentSceneGraph(true);
    return new MpvRenderer(const_cast<MpvObject *>(this));
}

void MpvObject::onWakeup(void *ctx)
{
    QMetaObject::invokeMethod(static_cast<MpvObject *>(ctx), "processEvents", Qt::QueuedConnection);
}

void MpvObject::processEvents()
{
    while (m_mpv) {
        mpv_event *ev = mpv_wait_event(m_mpv, 0);
        if (ev->event_id == MPV_EVENT_NONE)
            break;
        switch (ev->event_id) {
        case MPV_EVENT_PROPERTY_CHANGE:
            handlePropertyChange(static_cast<mpv_event_property *>(ev->data));
            break;
        case MPV_EVENT_END_FILE: {
            const auto *ef = static_cast<mpv_event_end_file *>(ev->data);
            if (ef->reason == MPV_END_FILE_REASON_ERROR)
                emit errorOccurred(QString::fromUtf8(mpv_error_string(ef->error)));
            break;
        }
        case MPV_EVENT_COMMAND_REPLY:
            if (ev->reply_userdata == kScreenshotReply) {
                if (ev->error >= 0)
                    emit screenshotSaved(m_lastShotPath);
                else
                    emit errorOccurred(QStringLiteral("Screenshot failed: ") + QString::fromUtf8(mpv_error_string(ev->error)));
            }
            break;
        default:
            break;
        }
    }
}

void MpvObject::handlePropertyChange(const mpv_event_property *prop)
{
    const QByteArray name(prop->name);
    const bool has = prop->format != MPV_FORMAT_NONE && prop->data;

    auto asDouble = [&](double fallback) { return has ? *static_cast<double *>(prop->data) : fallback; };
    auto asFlag = [&](bool fallback) { return has ? *static_cast<int *>(prop->data) != 0 : fallback; };

    if (name == "time-pos") {
        m_position = asDouble(0);
        emit positionChanged();
    } else if (name == "duration") {
        m_duration = asDouble(0);
        emit durationChanged();
    } else if (name == "pause") {
        m_paused = asFlag(false);
        emit pausedChanged();
    } else if (name == "volume") {
        m_volume = asDouble(100);
        emit volumeChanged();
    } else if (name == "mute") {
        m_muted = asFlag(false);
        emit mutedChanged();
    } else if (name == "speed") {
        m_speed = asDouble(1.0);
        emit speedChanged();
    } else if (name == "media-title") {
        m_title = has ? QString::fromUtf8(*static_cast<char **>(prop->data)) : QString();
        emit titleChanged();
    } else if (name == "idle-active") {
        m_hasMedia = !asFlag(true);
        emit hasMediaChanged();
    } else if (name == "track-list") {
        m_tracks = has ? nodeToVariant(static_cast<mpv_node *>(prop->data)).toList() : QVariantList();
        emit tracksChanged();
    } else if (name == "aid") {
        // "no"/"auto" arrive as MPV_FORMAT_NONE -> treat as no track.
        m_audioId = has ? static_cast<int>(*static_cast<int64_t *>(prop->data)) : 0;
        emit audioIdChanged();
    } else if (name == "sid") {
        m_subId = has ? static_cast<int>(*static_cast<int64_t *>(prop->data)) : 0;
        emit subIdChanged();
    } else if (name == "sub-delay") {
        m_subDelay = asDouble(0);
        emit subDelayChanged();
    } else if (name == "sub-scale") {
        m_subScale = asDouble(1.0);
        emit subScaleChanged();
    } else if (name == "ab-loop-a") {
        m_loopA = asDouble(-1);   // "no" arrives as MPV_FORMAT_NONE
        emit abLoopChanged();
    } else if (name == "ab-loop-b") {
        m_loopB = asDouble(-1);
        emit abLoopChanged();
    }
}

void MpvObject::cycleAbLoop() { command({"ab-loop"}); }

void MpvObject::clearAbLoop()
{
    setMpvProperty("ab-loop-a", "no");
    setMpvProperty("ab-loop-b", "no");
}

void MpvObject::screenshot()
{
    // Desktop by default; HML_SHOT_DIR overrides it (used by tests).
    QString dir = qEnvironmentVariable("HML_SHOT_DIR");
    if (dir.isEmpty())
        dir = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);

    QString base = m_title.isEmpty() ? QStringLiteral("HML") : QFileInfo(m_title).completeBaseName();
    base.replace(QRegularExpression(QStringLiteral(R"([\\/:*?"<>|]+)")), QStringLiteral("_"));
    const QString stamp = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss-zzz"));
    m_lastShotPath = QDir(dir).filePath(QStringLiteral("%1_%2.png").arg(base.left(60), stamp));

    const QByteArray path = m_lastShotPath.toUtf8();
    const char *args[] = {"screenshot-to-file", path.constData(), "subtitles", nullptr};
    mpv_command_async(m_mpv, kScreenshotReply, args);
}

void MpvObject::setEqualizer(const QVariantList &gains)
{
    static const int bands[] = {31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000};
    QStringList parts;
    for (int i = 0; i < gains.size() && i < 10; ++i) {
        const double g = gains.at(i).toDouble();
        if (qAbs(g) < 0.05)
            continue;
        parts << QStringLiteral("equalizer=f=%1:t=o:w=1:g=%2").arg(bands[i]).arg(g, 0, 'f', 1);
    }
    // The EQ is HML's only audio filter, so the whole chain is replaced each time.
    setMpvProperty("af", parts.isEmpty() ? QString() : QStringLiteral("@hmleq:lavfi=[%1]").arg(parts.join(',')));
}

void MpvObject::setAudioTrack(int id) { setMpvProperty("aid", id > 0 ? QVariant(id) : QVariant("no")); }
void MpvObject::setSubtitleTrack(int id) { setMpvProperty("sid", id > 0 ? QVariant(id) : QVariant("no")); }

void MpvObject::addSubtitle(const QUrl &url)
{
    // "select" makes the newly added file the active subtitle.
    command({"sub-add", url.isLocalFile() ? url.toLocalFile() : url.toString(), "select"});
}

void MpvObject::setSubDelay(double seconds) { setMpvProperty("sub-delay", seconds); }
void MpvObject::setSubScale(double scale) { setMpvProperty("sub-scale", qBound(0.3, scale, 3.0)); }

void MpvObject::command(const QVariantList &args)
{
    QList<QByteArray> storage;
    storage.reserve(args.size());
    for (const QVariant &a : args)
        storage.append(a.toString().toUtf8());

    QList<const char *> argv;
    for (const QByteArray &s : storage)
        argv.append(s.constData());
    argv.append(nullptr);

    mpv_command_async(m_mpv, 0, argv.data());
}

void MpvObject::setMpvProperty(const QString &name, const QVariant &value)
{
    QByteArray v;
    if (value.typeId() == QMetaType::Bool)
        v = value.toBool() ? "yes" : "no";
    else
        v = value.toString().toUtf8();
    // Async on purpose: a blocking call here can deadlock with the Qt render
    // thread while mpv waits on it (e.g. during a screenshot).
    const char *str = v.constData();
    mpv_set_property_async(m_mpv, 0, name.toUtf8().constData(), MPV_FORMAT_STRING, &str);
}

void MpvObject::onRenderContextReady()
{
    m_renderReady = true;
    if (!m_pendingUrl.isEmpty()) {
        const QUrl url = m_pendingUrl;
        m_pendingUrl.clear();
        open(url);
    }
}

void MpvObject::open(const QUrl &url)
{
    // mpv can't start video output until the GL render context exists.
    if (!m_renderReady) {
        m_pendingUrl = url;
        return;
    }
    const QString target = url.isLocalFile() ? url.toLocalFile() : url.toString();
    command({"loadfile", target});
    setMpvProperty("pause", false);
}

void MpvObject::togglePause() { command({"cycle", "pause"}); }
void MpvObject::seek(double seconds) { command({"seek", seconds, "absolute"}); }
void MpvObject::seekRelative(double seconds) { command({"seek", seconds, "relative"}); }
void MpvObject::setVolume(double volume) { setMpvProperty("volume", qBound(0.0, volume, 130.0)); }
void MpvObject::toggleMute() { command({"cycle", "mute"}); }
void MpvObject::setSpeed(double speed) { setMpvProperty("speed", qBound(0.1, speed, 4.0)); }
