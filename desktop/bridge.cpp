#include "bridge.h"
#include <QCoreApplication>
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QTimer>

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
