#pragma once
#include <QObject>
#include <QSettings>
#include <QVariant>

class Preferences final : public QObject {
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
  explicit Preferences(QSettings &settings) : m_settings(settings) {}
  Q_PROPERTY(int theme READ theme WRITE setTheme NOTIFY updated)
  Q_PROPERTY(QVariantList scenes READ scenes WRITE setScenes NOTIFY updated)
  Q_PROPERTY(QVariantList lights READ lights NOTIFY updated)
  int theme() const;
  void setTheme(int mode);
  QVariantList scenes() const;
  void setScenes(const QVariantList &items);
  QVariantList lights() const;
  Q_INVOKABLE void remember(const QVariantMap &device);
  Q_INVOKABLE void forget(const QString &id);
  Q_INVOKABLE int transfer(bool save, const QString &title);
  bool writeFile(const QString &file) const;
  bool readFile(const QString &file);
signals:
  void prayerPreferenceChanged();
  void homeLocationChanged();
  void updated();

private:
  QSettings &m_settings;
};
