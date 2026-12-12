#include "preferences.h"
#include <QColor>
#include <QFileDialog>
#include <QJsonDocument>
#include <QSaveFile>
#include <QSet>

int Preferences::prayerPreference() const {
  return m_settings.value("routines/showPrayer", -1).toInt();
}
void Preferences::setPrayerPreference(int preference) {
  if ((preference != 0 && preference != 1) || preference == prayerPreference())
    return;
  m_settings.setValue("routines/showPrayer", preference);
  emit prayerPreferenceChanged();
}
QVariantMap Preferences::homeLocation() const {
  return m_settings.value("routines/homeLocation").toMap();
}
void Preferences::setHomeLocation(const QVariantMap &value) {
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

int Preferences::theme() const {
  return m_settings.value("appearance/theme", 0).toInt();
}
void Preferences::setTheme(int mode) {
  if (mode < 0 || mode > 2 || mode == theme())
    return;
  m_settings.setValue("appearance/theme", mode);
  emit updated();
}
QVariantList Preferences::lights() const {
  return m_settings.value("lights/recent").toList();
}
void Preferences::remember(const QVariantMap &device) {
  auto id = device.value("id").toString();
  auto name = device.value("name").toString().trimmed();
  if (id.isEmpty() || name.isEmpty())
    return;
  auto recent = lights();
  recent.removeIf([&](const QVariant &item) {
    return item.toMap().value("id").toString() == id;
  });
  recent.prepend(QVariantMap{{"id", id}, {"name", name}});
  recent = recent.mid(0, 12);
  if (recent == lights())
    return;
  m_settings.setValue("lights/recent", recent);
  emit updated();
}
void Preferences::forget(const QString &id) {
  auto recent = lights();
  recent.removeIf([&](const QVariant &item) {
    return item.toMap().value("id").toString() == id;
  });
  m_settings.setValue("lights/recent", recent);
  emit updated();
}
static bool number(const QVariant &value) {
  const int type = value.typeId();
  return (type == QMetaType::Int || type == QMetaType::LongLong ||
          type == QMetaType::Double) &&
         value.toDouble() == double(value.toInt());
}
static bool validScenes(const QVariantList &items) {
  if (items.size() > 12)
    return false;
  QSet<QString> names;
  for (const auto &item : items) {
    const auto data = item.toMap();
    const auto name = data.value("name").toString().trimmed();
    const auto color = data.value("color").toString();
    const auto brightness = data.value("brightness").toInt();
    const auto kelvin = data.value("kelvin").toInt();
    const auto effect = data.value("effect").toInt();
    if (data.value("name").typeId() != QMetaType::QString ||
        !number(data.value("brightness")) || !number(data.value("kelvin")) ||
        !number(data.value("effect")))
      return false;
    if (data.size() != 5 || name.isEmpty() || name.size() > 32 ||
        names.contains(name) || color.size() != 7 || !color.startsWith('#') ||
        !QColor(color).isValid() || brightness < 1 || brightness > 100 ||
        (kelvin != 0 && (kelvin < 2000 || kelvin > 6500)) || effect < 0 ||
        effect > 17)
      return false;
    names.insert(name);
  }
  return true;
}
QVariantList Preferences::scenes() const {
  return m_settings.value("lights/scenes").toList();
}
void Preferences::setScenes(const QVariantList &items) {
  if (!validScenes(items))
    return;
  m_settings.setValue("lights/scenes", items);
  emit updated();
}
bool Preferences::writeFile(const QString &file) const {
  const QVariantMap values{{"format", "hue-light-studio/1"},
                           {"theme", theme()},
                           {"prayer", prayerPreference()},
                           {"location", homeLocation()},
                           {"scenes", scenes()}};
  const auto bytes = QJsonDocument::fromVariant(values).toJson();
  QSaveFile out(file);
  return out.open(QIODevice::WriteOnly) && out.write(bytes) == bytes.size() &&
         out.commit();
}
bool Preferences::readFile(const QString &file) {
  QFile input(file);
  if (!input.open(QIODevice::ReadOnly) || input.size() > 65536)
    return false;
  auto data = QJsonDocument::fromJson(input.read(65537)).toVariant().toMap();
  auto value = data.value("theme").toInt();
  auto prayer = data.value("prayer").toInt();
  auto places = data.value("location").toMap();
  auto scenes = data.value("scenes").toList();
  if (data.value("format") != "hue-light-studio/1" || data.size() != 5 ||
      !number(data.value("theme")) || !number(data.value("prayer")) ||
      value < 0 || value > 2 || prayer < -1 || prayer > 1 ||
      data.value("location").typeId() != QMetaType::QVariantMap ||
      data.value("scenes").typeId() != QMetaType::QVariantList ||
      !validScenes(scenes))
    return false;
  const auto id = places.value("id").toString(),
             label = places.value("label").toString();
  if (!places.isEmpty() &&
      (places.size() != 2 ||
       places.value("id").typeId() != QMetaType::QString ||
       places.value("label").typeId() != QMetaType::QString || id.isEmpty() ||
       label.isEmpty() || id.size() > 128 || label.size() > 512))
    return false;
  m_settings.setValue("routines/showPrayer", prayer);
  emit prayerPreferenceChanged();
  setTheme(value);
  setHomeLocation(places);
  setScenes(scenes);
  return true;
}
int Preferences::transfer(bool save, const QString &title) {
  const auto file =
      save ? QFileDialog::getSaveFileName(nullptr, title, "light-studio.json",
                                          "JSON (*.json)")
           : QFileDialog::getOpenFileName(nullptr, title, QString(),
                                          "JSON (*.json)");
  if (file.isEmpty())
    return 0;
  return (save ? writeFile(file) : readFile(file)) ? 1 : -1;
}
