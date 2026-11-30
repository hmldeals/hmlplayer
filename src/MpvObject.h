#pragma once

#include <QQuickFramebufferObject>
#include <QUrl>
#include <QVariant>
#include <QtQml/qqmlregistration.h>

#include <mpv/client.h>
#include <mpv/render_gl.h>

// QML item that renders video through libmpv's OpenGL render API
// and exposes playback state to the UI.
class MpvObject : public QQuickFramebufferObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(double position READ position NOTIFY positionChanged)
    Q_PROPERTY(double duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(bool paused READ paused NOTIFY pausedChanged)
    Q_PROPERTY(double volume READ volume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted NOTIFY mutedChanged)
    Q_PROPERTY(double speed READ speed NOTIFY speedChanged)
    Q_PROPERTY(QString title READ title NOTIFY titleChanged)
    Q_PROPERTY(bool hasMedia READ hasMedia NOTIFY hasMediaChanged)
    // Each entry: {id, type ("video"/"audio"/"sub"), title, lang, codec, external, ...}
    Q_PROPERTY(QVariantList tracks READ tracks NOTIFY tracksChanged)
    Q_PROPERTY(int audioId READ audioId NOTIFY audioIdChanged)   // 0 = none
    Q_PROPERTY(int subId READ subId NOTIFY subIdChanged)         // 0 = off
    Q_PROPERTY(double subDelay READ subDelay NOTIFY subDelayChanged)
    Q_PROPERTY(double subScale READ subScale NOTIFY subScaleChanged)
    Q_PROPERTY(double loopA READ loopA NOTIFY abLoopChanged)   // -1 = not set
    Q_PROPERTY(double loopB READ loopB NOTIFY abLoopChanged)   // -1 = not set

    friend class MpvRenderer;

public:
    explicit MpvObject(QQuickItem *parent = nullptr);
    ~MpvObject() override;

    Renderer *createRenderer() const override;

    double position() const { return m_position; }
    double duration() const { return m_duration; }
    bool paused() const { return m_paused; }
    double volume() const { return m_volume; }
    bool muted() const { return m_muted; }
    double speed() const { return m_speed; }
    QString title() const { return m_title; }
    bool hasMedia() const { return m_hasMedia; }
    QVariantList tracks() const { return m_tracks; }
    int audioId() const { return m_audioId; }
    int subId() const { return m_subId; }
    double subDelay() const { return m_subDelay; }
    double subScale() const { return m_subScale; }

    Q_INVOKABLE void setAudioTrack(int id);
    Q_INVOKABLE void setSubtitleTrack(int id);   // 0 turns subtitles off
    Q_INVOKABLE void addSubtitle(const QUrl &url);
    Q_INVOKABLE void setSubDelay(double seconds);
    Q_INVOKABLE void setSubScale(double scale);

    double loopA() const { return m_loopA; }
    double loopB() const { return m_loopB; }
    Q_INVOKABLE void cycleAbLoop();      // set A -> set B -> clear
    Q_INVOKABLE void clearAbLoop();
    Q_INVOKABLE void screenshot();       // saved to the Desktop
    // 10 gains in dB for 31 Hz .. 16 kHz; all zero removes the filter.
    Q_INVOKABLE void setEqualizer(const QVariantList &gains);

    Q_INVOKABLE void open(const QUrl &url);
    Q_INVOKABLE void togglePause();
    Q_INVOKABLE void seek(double seconds);
    Q_INVOKABLE void seekRelative(double seconds);
    Q_INVOKABLE void setVolume(double volume);
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void setSpeed(double speed);
    Q_INVOKABLE void command(const QVariantList &args);
    Q_INVOKABLE void setMpvProperty(const QString &name, const QVariant &value);

signals:
    void positionChanged();
    void durationChanged();
    void pausedChanged();
    void volumeChanged();
    void mutedChanged();
    void speedChanged();
    void titleChanged();
    void hasMediaChanged();
    void tracksChanged();
    void audioIdChanged();
    void subIdChanged();
    void subDelayChanged();
    void subScaleChanged();
    void abLoopChanged();
    void errorOccurred(const QString &message);   // e.g. a file or URL failed to open
    void screenshotSaved(const QString &path);

private slots:
    void processEvents();
    void onRenderContextReady();

private:
    static void onWakeup(void *ctx);
    void handlePropertyChange(const mpv_event_property *prop);

    mpv_handle *m_mpv = nullptr;
    mpv_render_context *m_renderCtx = nullptr;
    bool m_renderReady = false;  // files opened before this are queued
    QUrl m_pendingUrl;

    double m_position = 0;
    double m_duration = 0;
    bool m_paused = false;
    double m_volume = 100;
    bool m_muted = false;
    double m_speed = 1.0;
    QString m_title;
    bool m_hasMedia = false;
    QVariantList m_tracks;
    int m_audioId = 0;
    int m_subId = 0;
    double m_subDelay = 0;
    double m_subScale = 1.0;
    static constexpr uint64_t kScreenshotReply = 1;
    QString m_lastShotPath;
    double m_loopA = -1;
    double m_loopB = -1;
};
