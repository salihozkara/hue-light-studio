#include "engineclient.h"
#include <QCoreApplication>
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QTimer>

void EngineClient::request(int ticket, const QVariantMap &input) {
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
  connect(deadline, &QTimer::timeout, child, [child, finish] {
    child->kill();
    finish(false, {}, QStringLiteral("Engine request timed out"));
  });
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
  const auto op = input.value("op").toString();
  const auto local = op == "device" || op == "locations" || op == "districts";
  deadline->start(local ? 5000 : 90000);
}
