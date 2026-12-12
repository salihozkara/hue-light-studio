#pragma once

#include <QQuickImageProvider>

class QQmlEngine;
class QWindow;

class LightArt final : public QQuickImageProvider {
  Q_OBJECT
public:
  static void install(QQmlEngine &engine, const QString &folder);
  Q_INVOKABLE void updateIcon(QWindow *window, const QColor &color);
  QImage requestImage(const QString &id, QSize *size,
                      const QSize &requested) override;

private:
  explicit LightArt(const QString &folder);
  QImage mark(const QColor &color, int side) const;
  QImage lamp(const QColor &color) const;
  QByteArray m_svg;
  QImage m_lamp;
};
