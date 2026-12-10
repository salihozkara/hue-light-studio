#include "bridge.h"
#include <QCoreApplication>
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLibraryInfo>
#include <QLocale>
#include <QProcess>
#include <QTimer>

Bridge::Bridge(QQmlEngine *engine) : QObject(engine), m_engine(engine) {
  const auto initial =
      QLocale::system().language() == QLocale::Turkish ? "tr" : "en";
  setLanguage(m_settings.value("language", initial).toString());
}
int Bridge::prayerPreference() const {
  return m_settings.value("routines/showPrayer", -1).toInt();
}
void Bridge::setPrayerPreference(int preference) {
  if ((preference != 0 && preference != 1) || preference == prayerPreference())
    return;
  m_settings.setValue("routines/showPrayer", preference);
  emit prayerPreferenceChanged();
}
QVariantMap Bridge::homeLocation() const {
  return m_settings.value("routines/homeLocation").toMap();
}
void Bridge::setHomeLocation(const QVariantMap &value) {
  QVariantMap location;
  if (!value.isEmpty()) {
    const auto id = value.value("id").toString(),
               label = value.value("label").toString();
    if (id.isEmpty() || id.size() > 128 || label.isEmpty() ||
        label.size() > 512)
      return;
    location = {{"id", id}, {"label", label}};
  }
  if (location == homeLocation())
    return;
  m_settings.setValue("routines/homeLocation", location);
  emit homeLocationChanged();
}
void Bridge::setLanguage(const QString &value) {
  if ((value != "en" && value != "tr") || m_language == value)
    return;
  if (m_language == "tr") {
    QCoreApplication::removeTranslator(&m_translator);
    QCoreApplication::removeTranslator(&m_controls);
  }
  if (value == "tr") {
    if (!m_translator.load(":/translations/studio_tr.qm"))
      return;
    const auto translations =
        QLibraryInfo::path(QLibraryInfo::TranslationsPath);
    if (m_controls.load("qt_tr", translations) ||
        m_controls.load("qt_tr", QCoreApplication::applicationDirPath() +
                                     "/translations"))
      QCoreApplication::installTranslator(&m_controls);
    QCoreApplication::installTranslator(&m_translator);
  }
  m_language = value;
  m_settings.setValue("language", value);
  m_engine->retranslate();
  emit languageChanged();
}
void Bridge::request(int ticket, const QVariantMap &input) {
  auto *child = new QProcess(this);
  auto *deadline = new QTimer(child);
  deadline->setSingleShot(true);
  auto finish = [this, child, ticket](bool ok, const QVariant &result,
                                      const QString &detail) {
    if (child->property("delivered").toBool())
      return;
    child->setProperty("delivered", true);
    emit reply(ticket, ok, result, detail);
    child->deleteLater();
  };
  connect(child, &QProcess::errorOccurred, this,
          [child, finish](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart)
              finish(false, {}, child->errorString());
          });
  connect(child, &QProcess::finished, this,
          [child, finish](int code, QProcess::ExitStatus status) {
            const auto out = child->readAllStandardOutput().trimmed();
            QJsonParseError parse;
            auto doc = QJsonDocument::fromJson("[" + out + "]", &parse);
            if (code == 0 && status == QProcess::NormalExit &&
                parse.error == QJsonParseError::NoError &&
                doc.array().size() == 1)
              finish(true, doc.array().first().toVariant(), {});
            else
              finish(false, {},
                     QString::fromUtf8(child->readAllStandardError())
                         .trimmed()
                         .left(500));
          });
  connect(deadline, &QTimer::timeout, child, [child] { child->kill(); });
  connect(child, &QProcess::started, child, [child, input] {
    child->write(QJsonDocument(QJsonObject::fromVariantMap(input))
                     .toJson(QJsonDocument::Compact));
    child->closeWriteChannel();
  });
  const QString file = QDir(QCoreApplication::applicationDirPath())
                           .filePath(
#ifdef Q_OS_WIN
                               "lumen-engine.exe"
#else
                               "lumen-engine"
#endif
                           );
  child->start(file, {"--rpc"});
  deadline->start(90000);
}
