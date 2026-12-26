#include "languages.h"
#include "lightart.h"
#include "lightcontroller.h"
#include "preferences.h"
#include "tray.h"
#include <QApplication>
#include <QDebug>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QImage>
#include <QLocale>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSettings>
#include <QTemporaryDir>
#include <QTimer>
class Fixture final : public QObject {
  Q_OBJECT
public:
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
                                        {"health", "other"},
                                        {"next", "2030-03-22T20:30"}}};
    else if (op == "preview") {
      result = QVariantList{};
      QVariantList rows;
      for (int d = 0; d < 7; d++) {
        const auto date = QDate(2030, 3, 22).addDays(d).toString(Qt::ISODate);
        rows.append(QVariantMap{
            {"start", date + "T07:00:00"},
            {"end", date + "T08:00:00"},
            {"conflicts", d == 2 ? QStringList{"Morning"} : QStringList{}}});
      }
      result = rows;
    } else if (op == "control") {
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

static void checkLanguages(QQuickWindow *window, Languages &languages,
                           QSettings &settings, const QString &path) {
  auto *picker = item(window->contentItem(), "languagePicker");
  auto *sidebar = item(window->contentItem(), "sidebar");
  const auto codes = languages.codes();
  if (!picker || !sidebar || picker->property("count").toInt() != codes.size())
    qFatal("Language menu does not match the catalogues");
  const QStringList required{"ar", "de", "en",    "es", "fr",
                             "it", "nl", "pt_BR", "tr"};
  for (const auto &code : required)
    if (!codes.contains(code))
      qFatal("Missing language %s", qPrintable(code));
  for (const auto &code : codes) {
    const int index = codes.indexOf(code);
    if (!QMetaObject::invokeMethod(picker, "activated", Q_ARG(int, index)))
      qFatal("Could not select a language");
    QCoreApplication::processEvents();
    const auto title = QCoreApplication::translate("Main", "Light overview");
    const bool rtl = QLocale(code).textDirection() == Qt::RightToLeft;
    if (languages.current() != code ||
        settings.value("language").toString() != code ||
        picker->property("currentIndex").toInt() != index ||
        picker->property("displayText").toString().isEmpty() ||
        !label(window, title) || (code != "en" && title == "Light overview") ||
        window->property("rightToLeft").toBool() != rtl ||
        (sidebar->x() > window->width() / 2) != rtl)
      qFatal("Language change failed for %s (%s, sidebar %g)", qPrintable(code),
             qPrintable(title), double(sidebar->x()));
    if (!path.isEmpty()) {
      if (!window->grabWindow().save(path + "/" + code + ".png"))
        qFatal("Unable to capture the localized overview");
      for (int page : {1, 2, 3}) {
        window->setProperty("page", page);
        QCoreApplication::processEvents();
        if (!window->grabWindow().save(path + "/" + code + "-" +
                                       QString::number(page) + ".png"))
          qFatal("Unable to capture the localized screen");
      }
      window->setProperty("page", 0);
      if (code == "tr" || code == "ar") {
        auto *popup = picker->property("popup").value<QObject *>();
        if (!popup || !QMetaObject::invokeMethod(popup, "open"))
          qFatal("Could not open the language selector");
        QCoreApplication::processEvents();
        window->grabWindow().save(path + "/" + code + "-menu.png");
        QMetaObject::invokeMethod(popup, "close");
      }
      window->resize(840, 630);
      QCoreApplication::processEvents();
      window->grabWindow().save(path + "/" + code + "-small.png");
      QMetaObject::invokeMethod(window, "openEditor",
                                Q_ARG(QVariant, QVariant()));
      QCoreApplication::processEvents();
      window->grabWindow().save(path + "/" + code + "-editor.png");
      QMetaObject::invokeMethod(window->findChild<QObject *>("routineEditor"),
                                "close");
      window->resize(1140, 790);
      QCoreApplication::processEvents();
    }
  }
  languages.setCurrent("en");
  languages.setCurrent("unknown");
  if (languages.current() != "en" ||
      settings.value("language").toString() != "en" ||
      !label(window, "Light overview"))
    qFatal("Invalid selection changed the language");
}

int main(int argc, char **argv) {
  QApplication app(argc, argv);
  QQuickStyle::setStyle("Basic");
  QTemporaryDir profile;
  if (!profile.isValid())
    qFatal("Could not create the test profile");
  QSettings settings(profile.filePath("language.ini"), QSettings::IniFormat);
  settings.setValue("language", "tr");
  Fixture fixture;
  Preferences preferences(settings);
  LightController controller;
  Tray tray;
  QQmlApplicationEngine engine;
  LightArt::install(engine, QStringLiteral(STUDIO_UI));
  auto *languages =
      new Languages(engine, settings, QStringLiteral(STUDIO_QM_DIR));
  if (languages->current() != "tr")
    qFatal("Saved language was not restored");
  languages->setCurrent("en");
  engine.rootContext()->setContextProperty("languages", languages);
  engine.rootContext()->setContextProperty("studio", &fixture);
  engine.rootContext()->setContextProperty("preferences", &preferences);
  engine.rootContext()->setContextProperty("lightController", &controller);
  engine.rootContext()->setContextProperty("tray", &tray);
  engine.rootContext()->setContextProperty("smokeTest", false);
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
    checkLanguages(window, *languages, settings, path);
    // A read may complete after a slider movement. Only one radio call may run.
    controller.refresh();
    for (int i = 10; i <= 38; i++)
      controller.send({{"level", i}});
    if (fixture.pending || controller.state().toMap().value("brightness") != 38)
      qFatal("A write raced a read, or preview lagged");
    QCoreApplication::processEvents();
    if (!fixture.pending || fixture.command.value("level") != 38)
      qFatal("Last level lost");
    fixture.complete(true, {{"brightness", 38}});
    if (fixture.pending || controller.sending())
      qFatal("Superseded commands survived");
    const auto background = window->color();
    preferences.setTheme(1);
    QCoreApplication::processEvents();
    if (window->color() == background)
      qFatal("Dark mode did not apply");
    auto capture = [&](const QString &name) {
      QCoreApplication::processEvents();
      if (!path.isEmpty() &&
          !window->grabWindow().save(path + "/" + name + ".png"))
        qFatal("Capture failed");
    };
    auto click = [&](const char *name) {
      auto *item = window->findChild<QObject *>(name);
      if (!item || !QMetaObject::invokeMethod(item, "clicked"))
        qFatal("Cannot activate %s", name);
      QCoreApplication::processEvents();
    };
    click("newScene");
    auto *field = window->findChild<QObject *>("sceneName");
    if (!field)
      qFatal("Scene form not found");
    field->setProperty("text", "Evening");
    click("saveScene");
    if (preferences.scenes().size() != 1)
      qFatal("Scene not saved");
    capture("dark");
    languages->setCurrent("tr");
    capture("tr-dark");
    languages->setCurrent("en");
    auto *scene = item(window->contentItem(), "scene-0");
    if (!scene || !QMetaObject::invokeMethod(scene, "clicked") ||
        !fixture.pending || !fixture.command.contains("scene"))
      qFatal("Scene not applied");
    fixture.complete(true);
    window->setProperty("page", 3);
    capture("dark-settings");
    auto file = profile.filePath("preferences.json");
    if (!preferences.writeFile(file))
      qFatal("Could not export");
    preferences.setTheme(0);
    preferences.setScenes({});
    if (!preferences.readFile(file) || preferences.theme() != 1 ||
        preferences.scenes().size() != 1)
      qFatal("Settings failed round trip");
    QFile invalid(file);
    if (!invalid.open(QIODevice::WriteOnly) || invalid.write("{}") < 1)
      qFatal("Fixture failure");
    invalid.close();
    if (preferences.readFile(file) || preferences.theme() != 1)
      qFatal("Invalid settings applied");
    preferences.setTheme(0);
    preferences.setScenes({});
    window->setProperty("page", 0);
    QCoreApplication::processEvents();
    checkColor(window, fixture, path);
    languages->setCurrent("tr");
    if (window->property("problem").toString() !=
        QCoreApplication::translate("Main",
                                    "The light could not confirm the change."))
      qFatal("Existing error did not retranslate");
    if (!label(window, QString::fromUtf8("Lamba kontrolü")))
      qFatal("Live translation failed");
    window->setProperty("problem", QString());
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
    QVariant time;
    if (!QMetaObject::invokeMethod(
            editor, "clockText", Q_RETURN_ARG(QVariant, time),
            Q_ARG(QVariant,
                  QVariant(QString::fromUtf8("\u0660\u0666:\u0664\u0660")))) ||
        time.toString() != "06:40")
      qFatal("Arabic time input did not convert to scheduler format");
    preferences.setProperty("prayerPreference", 1);
    if (groups->property("count").toInt() != 4)
      qFatal("Expected one prayer group");
    editor->setProperty("group", "prayer");
    if (!prayers->property("visible").toBool() ||
        prayers->property("count").toInt() != 7)
      qFatal("Individual prayers must appear under the group");
    preferences.setProperty("prayerPreference", 0);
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
    preferences.setProperty(
        "homeLocation", QVariantMap{{"id", "geo:1850147"}, {"label", "Tokyo"}});
    QMetaObject::invokeMethod(editor, "start", Q_ARG(QVariant, QVariant()));
    if (groups->property("count").toInt() != 3 ||
        !editor->property("world").toBool())
      qFatal("New routine did not pick up the default city and explicit "
             "preference");
    auto *credit = editor->findChild<QObject *>("editorSunsetCredit");
    if (!credit || credit->property("visible").toBool())
      qFatal("Fixed times should not show weather attribution");
    editor->setProperty("group", "sunset");
    if (!credit->property("visible").toBool() || !label(window, "Open-Meteo") ||
        !label(window, "CC BY 4.0"))
      qFatal("Sunset attribution is missing");
    click("previewRoutine");
    auto *week = editor->findChild<QObject *>("weeklyPlan");
    if (!week || !week->property("visible").toBool() || !label(window, "07:00"))
      qFatal("Weekly plan was not shown");
    auto *source = week->findChild<QObject *>("weeklySunsetCredit");
    if (!source || !source->property("visible").toBool())
      qFatal("Weekly sunset preview should credit the data provider");
    capture("tr-week");
    QMetaObject::invokeMethod(week, "close");
    QMetaObject::invokeMethod(editor, "close");
    window->setProperty("page", 3);
    if (!label(window, QString::fromUtf8("Varsayılan konum")))
      qFatal("Settings did not translate");
    window->setProperty("page", 2);
    if (!label(window, QString::fromUtf8("Yakındakileri tara")))
      qFatal("Device setup missing");
    languages->setCurrent("en");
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
