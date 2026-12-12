#include "engineclient.h"
#include "languages.h"
#include "lightart.h"
#include "lightcontroller.h"
#include "preferences.h"
#include "tray.h"
#include <QApplication>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QTemporaryDir>
#include <QTimer>
#include <memory>
int main(int argc, char **argv) {
  QApplication app(argc, argv);
  QCoreApplication::setOrganizationName("Hue Light Studio");
  QCoreApplication::setApplicationName("Hue Light Studio");
  const bool check = app.arguments().contains("--smoke-test");
  std::unique_ptr<QTemporaryDir> isolated;
  if (check) {
    isolated = std::make_unique<QTemporaryDir>();
    if (!isolated->isValid())
      return 2;
    qputenv("HUE_STUDIO_SETTINGS_DIR", isolated->path().toUtf8());
    qputenv("HUE_GO_DATA_DIR", isolated->path().toUtf8());
  }
  if (qEnvironmentVariableIsSet("HUE_STUDIO_SETTINGS_DIR")) {
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope,
                       qEnvironmentVariable("HUE_STUDIO_SETTINGS_DIR"));
  }
  QQuickStyle::setStyle("Basic");
  QSettings settings;
  EngineClient bridge;
  Preferences preferences(settings);
  LightController light;
  Tray tray;
  QQmlApplicationEngine engine;
  LightArt::install(engine, QStringLiteral(":/studio"));
  auto *languages =
      new Languages(engine, settings, QStringLiteral(":/translations"));
  engine.rootContext()->setContextProperty("languages", languages);
  engine.rootContext()->setContextProperty("studio", &bridge);
  engine.rootContext()->setContextProperty("preferences", &preferences);
  engine.rootContext()->setContextProperty("lightController", &light);
  engine.rootContext()->setContextProperty("tray", &tray);
  engine.rootContext()->setContextProperty("smokeTest", check);
  engine.load(QUrl("qrc:/studio/Main.qml"));
  if (engine.rootObjects().isEmpty())
    return 1;
  if (check) {
    QObject::connect(
        &bridge, &EngineClient::reply, &app,
        [&app](int, bool ok, const QVariant &value, const QString &) {
          app.exit(ok && value.isNull() ? 0 : 3);
        });
    QTimer::singleShot(0, &app,
                       [&bridge]() { bridge.request(1, {{"op", "device"}}); });
    QTimer::singleShot(8000, &app, [&app]() { app.exit(4); });
  }
  return app.exec();
}
