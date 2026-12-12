#include "lightart.h"
#include <QDebug>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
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
  Q_PROPERTY(int prayerPreference MEMBER preference NOTIFY preferenceChanged)
  Q_PROPERTY(QVariantMap homeLocation MEMBER location NOTIFY homeChanged)
public:
  int preference = -1;
  QVariantMap location;
  QQmlApplicationEngine *engine = nullptr;
  QTranslator translator;
  QString locale = "en";
  int pending = 0;
  QVariantMap command;
  QVariantMap status{{"on", true},
                     {"brightness", 67},
                     {"kelvin", 2700},
                     {"effect", 0},
                     {"speed", 50}};
  void complete(bool ok, const QVariantMap &state = {}) {
    if (!pending)
      qFatal("No pending command");
    const int ticket = pending;
    pending = 0;
    if (ok)
      status.insert(state);
    emit reply(ticket, ok, status,
               ok ? QString() : QStringLiteral("test write rejected"));
  }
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
    else if (op == "control") {
      if (pending)
        qFatal("Concurrent control requests");
      pending = ticket;
      command = request.value("command").toMap();
      return;
    } else if (op == "status")
      result = status;
    else if (op == "districts" || op == "scan")
      result = QVariantList{};
    QTimer::singleShot(0, this, [this, ticket, result] {
      emit reply(ticket, true, result, {});
    });
  }
signals:
  void languageChanged();
  void preferenceChanged();
  void homeChanged();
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
static QQuickItem *item(QQuickItem *parent, const QString &name) {
  if (parent->objectName() == name)
    return parent;
  for (auto *child : parent->childItems())
    if (auto *found = item(child, name))
      return found;
  return nullptr;
}

static void checkColor(QQuickWindow *window, Fixture &fixture,
                       const QString &path) {
  auto get = [window](const QString &name) {
    auto *control = item(window->contentItem(), name);
    if (!control)
      qFatal("Missing control %s", qPrintable(name));
    return control;
  };
  auto expect = [&](const QString &hex) {
    const QColor color(hex);
    for (const QIcon &icon : {QGuiApplication::windowIcon(), window->icon()}) {
      const auto image = icon.pixmap(64, 64).toImage();
      if (image.isNull() ||
          image.pixelColor(image.width() / 2, image.height() / 2) != color)
        qFatal("Expected %s on the window and application icons",
               qPrintable(hex));
    }
    for (const auto &name : {"studioMark", "lampImage"})
      if (!get(name)->property("source").toUrl().path().endsWith(hex.mid(1)))
        qFatal("Stale image on %s", name);
  };
  auto *blue = get("swatch-#77a8df");
  auto *rose = get("swatch-#d974ae");
  auto *white = get("whiteTemperature");

  QMetaObject::invokeMethod(rose, "clicked");
  expect("#d974ae");
  QMetaObject::invokeMethod(blue, "clicked");
  expect("#77a8df");
  fixture.complete(true, {{"tint", QVariantList{255, 137, 204}}});
  expect("#77a8df");
  if (fixture.command.value("color").toList() != QVariantList{119, 168, 223})
    qFatal("Last colour was not sent");
  fixture.complete(true, {{"tint", QVariantList{137, 192, 255}}});
  expect("#77a8df");
  fixture.status.insert("kelvin", QVariant());
  QMetaObject::invokeMethod(window, "refresh");
  QCoreApplication::processEvents();
  if (window->property("syncing").toBool())
    qFatal("Refresh did not finish");
  expect("#77a8df");
  if (!blue->property("selected").toBool() ||
      rose->property("selected").toBool())
    qFatal("Confirmed colour lost its selection");
  if (!path.isEmpty() && !window->grabWindow().save(path + "/blue.png"))
    qFatal("Unable to capture colour preview");

  white->setProperty("value", 2000);
  QMetaObject::invokeMethod(white, "moved");
  expect("#f5bb76");
  white->setProperty("value", 6500);
  QMetaObject::invokeMethod(white, "moved");
  expect("#a1c8f4");
  if (fixture.pending)
    qFatal("Slider preview sent a command");
  QMetaObject::invokeMethod(white, "committed", Q_ARG(double, 6500.0));
  if (fixture.command.value("kelvin").toInt() != 6500)
    qFatal("Temperature was not sent");
  fixture.complete(false);
  expect("#77a8df");
  QMetaObject::invokeMethod(rose, "clicked");
  expect("#d974ae");
  fixture.complete(false);
  expect("#77a8df");
}

int main(int argc, char **argv) {
  QGuiApplication app(argc, argv);
  QQuickStyle::setStyle("Basic");
  Fixture fixture;
  QQmlApplicationEngine engine;
  LightArt::install(engine, QStringLiteral(STUDIO_UI));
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
    checkColor(window, fixture, path);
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
    auto *editor = window->findChild<QObject *>("routineEditor");
    auto *groups = window->findChild<QObject *>("triggerGroup");
    auto *prayers = window->findChild<QObject *>("prayerTime");
    if (!editor || !groups || !prayers ||
        groups->property("count").toInt() != 3)
      qFatal("New installations should show three trigger choices");
    fixture.setProperty("prayerPreference", 1);
    if (groups->property("count").toInt() != 4)
      qFatal("Expected one prayer group");
    editor->setProperty("group", "prayer");
    if (!prayers->property("visible").toBool() ||
        prayers->property("count").toInt() != 7)
      qFatal("Individual prayers must appear under the group");
    fixture.setProperty("prayerPreference", 0);
    QVariantMap existing{{"id", "existing"},
                         {"name", "Prayer routine"},
                         {"mode", "asr"},
                         {"days", 127},
                         {"place", "aladhan:2643743:2:1"},
                         {"district", "geo:2643743"},
                         {"hint", "London"},
                         {"close", "manual"},
                         {"light", "last"},
                         {"value", 0},
                         {"time", "07:00"}};
    QMetaObject::invokeMethod(editor, "start",
                              Q_ARG(QVariant, QVariant(existing)));
    if (groups->property("count").toInt() != 4 ||
        editor->property("prayer").toString() != "asr" ||
        editor->property("methodId").toInt() != 2 ||
        editor->property("asrSchool").toInt() != 1)
      qFatal("An existing prayer and calculation settings must survive "
             "disabling the option");
    fixture.setProperty("homeLocation",
                        QVariantMap{{"id", "geo:1850147"}, {"label", "Tokyo"}});
    QMetaObject::invokeMethod(editor, "start", Q_ARG(QVariant, QVariant()));
    if (groups->property("count").toInt() != 3 ||
        !editor->property("world").toBool())
      qFatal("New routine did not pick up the default city and explicit "
             "preference");
    QMetaObject::invokeMethod(editor, "close");
    window->setProperty("page", 3);
    if (!label(window, QString::fromUtf8("Varsayılan konum")))
      qFatal("Settings did not translate");
    window->setProperty("page", 2);
    if (!label(window, QString::fromUtf8("Yakındakileri tara")))
      qFatal("Device setup missing");
    fixture.setLanguage("en");
    if (!label(window, "Scan nearby"))
      qFatal("Return to English failed");
    // The visible control changes immediately, then reverts on a rejected GATT
    // write.
    window->setProperty("page", 0);
    QMetaObject::invokeMethod(
        window, "send",
        Q_ARG(QVariant, QVariant(QVariantMap{{"power", false}})));
    if (!label(window, "Turn on"))
      qFatal("Power preview is not immediate");
    fixture.complete(false);
    if (!label(window, "Turn off") ||
        window->property("problem").toString().isEmpty())
      qFatal("Rejected write did not restore confirmed power");
    app.exit(0);
  });
  return app.exec();
}
#include "screens.moc"
