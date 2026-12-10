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
  Q_PROPERTY(int prayerPreference READ prayerPreference WRITE
                 setPrayerPreference NOTIFY prayerPreferenceChanged)
  Q_PROPERTY(QVariantMap homeLocation READ homeLocation WRITE setHomeLocation
                 NOTIFY homeLocationChanged)
public:
  int prayerPreference() const;
  void setPrayerPreference(int preference);
  QVariantMap homeLocation() const;
  void setHomeLocation(const QVariantMap &location);
  explicit Bridge(QQmlEngine *engine);
  QString language() const { return m_language; }
  void setLanguage(const QString &value);
  Q_INVOKABLE void request(int ticket, const QVariantMap &request);
signals:
  void languageChanged();
  void prayerPreferenceChanged();
  void homeLocationChanged();
  void reply(int ticket, bool ok, const QVariant &result,
             const QString &detail);

private:
  QQmlEngine *m_engine;
  QSettings m_settings;
  QTranslator m_translator;
  QTranslator m_controls;
  QString m_language;
};
