#pragma once
#include <QObject>
#include <QVariant>

class LightController final : public QObject {
  Q_OBJECT
  Q_PROPERTY(QVariant state READ state NOTIFY changed)
  Q_PROPERTY(bool syncing READ syncing NOTIFY changed)
  Q_PROPERTY(bool sending READ sending NOTIFY changed)
public:
  using QObject::QObject;
  QVariant state() const;
  bool syncing() const { return m_reading; }
  bool sending() const { return !m_active.isEmpty() || !m_queue.isEmpty(); }
  Q_INVOKABLE void select(const QString &id, const QVariantMap &state);
  Q_INVOKABLE void refresh();
  Q_INVOKABLE void send(const QVariantMap &command);
  Q_INVOKABLE void finish(bool ok, const QVariantMap &state);
signals:
  void changed();
  void dispatch(const QVariantMap &request);

private:
  void pump();
  QString m_id;
  QVariantMap m_reported;
  QVariantMap m_active;
  QList<QVariantMap> m_queue;
  bool m_reading = false;
};
