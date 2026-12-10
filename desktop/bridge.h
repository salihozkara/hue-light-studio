#pragma once
#include <QObject>
#include <QQmlEngine>
#include <QSettings>
#include <QTranslator>
#include <QVariant>

class Bridge final : public QObject {
  Q_OBJECT
  Q_PROPERTY(
      QString language READ language WRITE setLanguage NOTIFY languageChanged)
public:
  explicit Bridge(QQmlEngine *engine);
  QString language() const { return m_language; }
  void setLanguage(const QString &value);
  Q_INVOKABLE void request(int ticket, const QVariantMap &request);
signals:
  void languageChanged();
  void reply(int ticket, bool ok, const QVariant &result,
             const QString &detail);

private:
  QQmlEngine *m_engine;
  QSettings m_settings;
  QTranslator m_translator;
  QTranslator m_controls;
  QString m_language;
};
