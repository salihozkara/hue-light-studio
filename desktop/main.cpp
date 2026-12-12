#include "bridge.h"
#include "languages.h"
#include "lightart.h"
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
int main(int argc, char **argv) {
  QGuiApplication app(argc, argv);
  QCoreApplication::setOrganizationName("Hue Light Studio");
  QCoreApplication::setApplicationName("Hue Light Studio");
  if (qEnvironmentVariableIsSet("HUE_STUDIO_SETTINGS_DIR")) {
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope,
                       qEnvironmentVariable("HUE_STUDIO_SETTINGS_DIR"));
  }
  QQuickStyle::setStyle("Basic");
  QSettings settings;
  Bridge bridge;
  QQmlApplicationEngine engine;
  LightArt::install(engine, QStringLiteral(":/studio"));
  auto *languages =
      new Languages(engine, settings, QStringLiteral(":/translations"));
  engine.rootContext()->setContextProperty("languages", languages);
  engine.rootContext()->setContextProperty("studio", &bridge);
  engine.load(QUrl("qrc:/studio/Main.qml"));
  if (engine.rootObjects().isEmpty())
    return 1;
  return app.exec();
}
