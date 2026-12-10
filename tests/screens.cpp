#include <QDebug>
#include <QDir>
#include <QGuiApplication>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>
#include <QTranslator>
class Fixture final : public QObject {
  Q_OBJECT
  Q_PROPERTY(
      QString language READ language WRITE setLanguage NOTIFY languageChanged)
public:
  QQmlApplicationEngine *engine = nullptr;
  QTranslator translator;
  QString locale = "en";
  QString language() const { return locale; }
  void setLanguage(const QString &v) {
    if (v == locale)
      return;
    if (v == "tr") {
      if (!translator.load(QStringLiteral(STUDIO_QM)))
        qFatal("Turkish catalogue missing");
      QCoreApplication::installTranslator(&translator);
    } else
      QCoreApplication::removeTranslator(&translator);
    locale = v;
    engine->retranslate();
    emit languageChanged();
  }
  Q_INVOKABLE void request(int ticket, const QVariantMap &request) {
    QVariant result;
    auto op = request.value("op").toString();
    if (op == "device")
      result = QVariantMap{{"id", "sample"}, {"name", "Hue Go"}};
    else if (op == "routines")
      result = QVariantList{QVariantMap{{"id", "sample"},
                                        {"name", "Reading light"},
                                        {"mode", "fixed"},
                                        {"time", "20:30"},
                                        {"days", 127},
                                        {"close", "after:60"},
                                        {"light", "brightness"},
                                        {"value", 65},
                                        {"enabled", true},
                                        {"next", "2030-03-22T20:30"}}};
    else if (op == "status" || op == "control")
      result = QVariantMap{{"on", true},
                           {"brightness", 67},
                           {"kelvin", 2700},
                           {"effect", 0},
                           {"speed", 50}};
    else if (op == "districts" || op == "scan")
      result = QVariantList{};
    QTimer::singleShot(0, this, [this, ticket, result] {
      emit reply(ticket, true, result, {});
    });
  }
signals:
  void languageChanged();
  void reply(int ticket, bool ok, const QVariant &result,
             const QString &detail);
};
static bool label(QObject *root, const QString &value) {
  if (root->property("text").toString() == value)
    return true;
  if (auto *w = qobject_cast<QQuickWindow *>(root))
    return label(w->contentItem(), value);
  if (auto *item = qobject_cast<QQuickItem *>(root))
    for (auto *child : item->childItems())
      if (label(child, value))
        return true;
  return false;
}
int main(int argc, char **argv) {
  QGuiApplication app(argc, argv);
  QQuickStyle::setStyle("Basic");
  QQmlApplicationEngine engine;
  Fixture fixture;
  fixture.engine = &engine;
  engine.rootContext()->setContextProperty("studio", &fixture);
  engine.load(QUrl::fromLocalFile(QStringLiteral(STUDIO_UI "/Main.qml")));
  if (engine.rootObjects().isEmpty())
    return 2;
  auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
  if (!window)
    return 3;
  QTimer::singleShot(700, &app, [&] {
    if (!label(window, "Light overview") || window->property("state").isNull())
      qFatal("Light overview did not initialize");
    auto path = qEnvironmentVariable("HUE_TEST_IMAGE_DIR");
    if (!path.isEmpty()) {
      QDir().mkpath(path);
      auto image = window->grabWindow();
      if (image.isNull() || !image.save(path + "/overview.png"))
        qFatal("Unable to capture the overview");
    }
    fixture.setLanguage("tr");
    if (!label(window, QString::fromUtf8("Lamba kontrolü")))
      qFatal("Live translation failed");
    window->setProperty("page", 1);
    if (!label(window, "Reading light"))
      qFatal("Routine list missing");
    QMetaObject::invokeMethod(window, "openEditor",
                              Q_ARG(QVariant, QVariant()));
    if (!label(window, QString::fromUtf8("Rutini kaydet")))
      qFatal("Routine editor missing");
    window->setProperty("page", 2);
    if (!label(window, QString::fromUtf8("Yakındakileri tara")))
      qFatal("Device setup missing");
    fixture.setLanguage("en");
    if (!label(window, "Scan nearby"))
      qFatal("Return to English failed");
    app.exit(0);
  });
  return app.exec();
}
#include "screens.moc"
