#pragma once
#include <QObject>
#include <QVariant>
class EngineClient final : public QObject {
  Q_OBJECT
public:
  Q_INVOKABLE void request(int ticket, const QVariantMap &request);
signals:
  void reply(int ticket, bool ok, const QVariant &result,
             const QString &detail);
};
