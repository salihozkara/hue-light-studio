#pragma once
#include <QObject>
#include <QSettings>
#include <QVariant>

class Bridge final : public QObject {
  Q_OBJECT
  Q_PROPERTY(int prayerPreference READ prayerPreference WRITE
                 setPrayerPreference NOTIFY prayerPreferenceChanged)
  Q_PROPERTY(QVariantMap homeLocation READ homeLocation WRITE setHomeLocation
                 NOTIFY homeLocationChanged)
public:
  int prayerPreference() const;
  void setPrayerPreference(int preference);
  QVariantMap homeLocation() const;
  void setHomeLocation(const QVariantMap &location);
  Q_INVOKABLE void request(int ticket, const QVariantMap &request);
signals:
  void prayerPreferenceChanged();
  void homeLocationChanged();
  void reply(int ticket, bool ok, const QVariant &result,
             const QString &detail);

private:
  QSettings m_settings;
};
