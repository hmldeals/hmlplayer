#include <QDir>
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QImage>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLockFile>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QThread>
#include <QTimer>
#include <QUrl>
#include <clocale>

#ifdef Q_OS_WIN
#include <windows.h>
#endif

namespace {

QString instanceKey()
{
    return QStringLiteral("HMLPlayer-") + qEnvironmentVariable("USERNAME", QStringLiteral("user"));
}

// Hands `payload` (a file URL, or empty to just bring the window forward) to
// the already-running HML Player. Retries briefly in case it is still starting.
bool sendToPrimary(const QString &payload)
{
    QElapsedTimer t;
    t.start();
    while (t.elapsed() < 3000) {
        QLocalSocket sock;
        sock.connectToServer(instanceKey());
        if (sock.waitForConnected(200)) {
#ifdef Q_OS_WIN
            // Let the primary instance take the foreground (Windows blocks it otherwise).
            AllowSetForegroundWindow(ASFW_ANY);
#endif
            sock.write(payload.toUtf8() + '\n');
            sock.waitForBytesWritten(1000);
            sock.disconnectFromServer();
            return true;
        }
        QThread::msleep(100);
    }
    return false;
}

} // namespace

int main(int argc, char *argv[])
{
    // mpv's render API needs an OpenGL scene graph.
    QQuickWindow::setGraphicsApi(QSGRendererInterface::OpenGL);

    QGuiApplication app(argc, argv);
    app.setApplicationName("HML Player");
    app.setApplicationVersion(QStringLiteral(PROJECT_VERSION_STR));

    // Test runs (HML_GRAB) keep their own settings and skip single-instance,
    // so they never disturb a player the user has open.
    const bool testRun = qEnvironmentVariableIsSet("HML_GRAB");
    app.setOrganizationName(testRun ? "HML-Test" : "HML");

    // "HMLPlayer.exe movie.mkv" -> open that file.
    const QStringList args = app.arguments();
    const QUrl initialFile = args.size() > 1
        ? QUrl::fromUserInput(args.at(1), QDir::currentPath(), QUrl::AssumeLocalFile)
        : QUrl();

    // ---- single instance: the first process owns the lock; later ones pass
    //      their file to it and exit.
    QLockFile lock(QDir(QStandardPaths::writableLocation(QStandardPaths::TempLocation))
                       .filePath(instanceKey() + QStringLiteral(".lock")));
    if (!testRun && !lock.tryLock(0)) {
        if (sendToPrimary(initialFile.toString()))
            return 0;
        // Primary didn't answer (crashed?): take over as a normal instance.
        lock.removeStaleLockFile();
        lock.tryLock(0);
    }

    // libmpv requires the C numeric locale.
    std::setlocale(LC_NUMERIC, "C");

    QQuickStyle::setStyle("Basic"); // fully customizable controls

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, [] { QCoreApplication::exit(-1); }, Qt::QueuedConnection);

    if (!initialFile.isEmpty())
        engine.setInitialProperties({{"initialFile", initialFile}});

    engine.loadFromModule("HMLPlayer", "Main");
    if (engine.rootObjects().isEmpty())
        return -1;
    QObject *root = engine.rootObjects().first();

    // ---- receive files from later launches
    QLocalServer server;
    if (!testRun) {
        server.setSocketOptions(QLocalServer::UserAccessOption);
        QLocalServer::removeServer(instanceKey());
        server.listen(instanceKey());
        QObject::connect(&server, &QLocalServer::newConnection, &server, [&server, root] {
            while (QLocalSocket *client = server.nextPendingConnection()) {
                QObject::connect(client, &QLocalSocket::disconnected, client, &QObject::deleteLater);
                QObject::connect(client, &QLocalSocket::readyRead, client, [client, root] {
                    while (client->canReadLine()) {
                        const QString line = QString::fromUtf8(client->readLine()).trimmed();
                        QMetaObject::invokeMethod(root, "openFromOtherInstance",
                                                  Q_ARG(QVariant, QVariant(line)));
                    }
                });
            }
        });
    }

    // Debug aid: HML_GRAB=<file.png> saves a frame of the window after 4s and quits.
    if (testRun) {
        auto *win = qobject_cast<QQuickWindow *>(root);
        const QString path = qEnvironmentVariable("HML_GRAB");
        QTimer::singleShot(4000, win, [win, path] {
            win->grabWindow().save(path);
            QCoreApplication::quit();
        });
    }

    return app.exec();
}
