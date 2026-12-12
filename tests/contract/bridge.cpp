#include "engineclient.h"
#include <QCoreApplication>
#include <QFile>
#include <QTemporaryDir>
#include <QTimer>

// Use the packaged process path and real JSON transport with an empty profile.
int main(int argc, char **argv) {
  QCoreApplication app(argc, argv);
  QTemporaryDir profile;
  if (!profile.isValid())
    return 1;
  qputenv("HUE_GO_DATA_DIR", profile.path().toUtf8());
  EngineClient client;
  int expected = 0;
  QObject::connect(
      &client, &EngineClient::reply, &app,
      [&](int n, bool ok, const QVariant &value, const QString &detail) {
        if (n != expected++)
          qFatal("Duplicate or unexpected response");
        if (n == 0) {
          if (!ok || !value.isNull())
            qFatal("First selection should be empty");
          client.request(1, {{"op", "locations"}, {"query", "Tokyo"}});
        } else if (n == 1) {
          if (!ok || value.toList().isEmpty())
            qFatal("Expected a city");
#ifdef Q_OS_WIN
          QFile file(profile.filePath("device.txt"));
#else
          QFile file(profile.filePath("device.json"));
#endif
          if (!file.open(QIODevice::WriteOnly) || file.write("broken") < 1)
            qFatal("Cannot create fixture");
          file.close();
          client.request(2, {{"op", "device"}});
        } else {
          if (ok || detail.isEmpty())
            qFatal("Broken profile was ignored");
          app.exit(0);
        }
      });
  QTimer::singleShot(0, &app, [&]() { client.request(0, {{"op", "device"}}); });
  return app.exec();
}
