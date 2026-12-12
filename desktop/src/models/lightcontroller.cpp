#include "lightcontroller.h"

namespace {
QString group(const QVariantMap &command) {
  const auto key = command.firstKey();
  if (key == "color" || key == "kelvin" || key == "effect")
    return "mode";
  return key;
}

void preview(QVariantMap &light, const QVariantMap &command) {
  if (command.contains("scene")) {
    const auto scene = command.value("scene").toMap();
    light["on"] = true;
    light["brightness"] = scene.value("brightness");
    light["effect"] = scene.value("effect");
    light["kelvin"] =
        scene.value("kelvin").toInt() > 0 ? scene.value("kelvin") : QVariant();
    light["tint"] = scene.value("color");
  }
  if (command.contains("power"))
    light["on"] = command.value("power");
  if (command.contains("level")) {
    auto value = command.value("level").toInt();
    light["on"] = value > 0;
    if (value > 0)
      light["brightness"] = value;
  }
  if (command.contains("color")) {
    light["tint"] = command.value("color");
    light["kelvin"] = QVariant();
    light["effect"] = 0;
  }
  if (command.contains("kelvin")) {
    light["kelvin"] = command.value("kelvin");
    light["effect"] = 0;
  }
  if (command.contains("effect")) {
    auto effect = command.value("effect").toList();
    light["effect"] = effect.value(0);
    if (!effect.value(1).isNull())
      light["speed"] = effect.value(1);
  }
}
} // namespace

QVariant LightController::state() const {
  if (m_reported.isEmpty())
    return {};
  auto value = m_reported;
  preview(value, m_active);
  for (const auto &item : m_queue)
    preview(value, item);
  return value;
}
void LightController::select(const QString &id, const QVariantMap &state) {
  if (sending() || syncing())
    return;
  m_id = id;
  m_reported = state;
  emit changed();
}
void LightController::refresh() {
  if (m_id.isEmpty() || syncing() || sending())
    return;
  m_reading = true;
  emit changed();
  emit dispatch({{"op", "status"}});
}
void LightController::send(const QVariantMap &command) {
  if (m_id.isEmpty() || command.size() != 1)
    return;
  const auto key = group(command);
  if (key == "scene")
    m_queue.clear();
  m_queue.removeIf([&](const auto &item) { return group(item) == key; });
  m_queue.append(command);
  pump();
}
void LightController::pump() {
  if (syncing() || !m_active.isEmpty() || m_queue.isEmpty()) {
    emit changed();
    return;
  }
  m_active = m_queue.takeFirst();
  emit changed();
  emit dispatch({{"op", "control"}, {"deviceId", m_id}, {"command", m_active}});
}
void LightController::finish(bool ok, const QVariantMap &state) {
  if (ok) {
    m_reported = state;
    // Preserve the chosen swatch after verified XY round-tripping.
    if (m_active.contains("color") || m_active.contains("scene"))
      preview(m_reported, m_active);
  }
  m_reading = false;
  m_active.clear();
  pump();
}
