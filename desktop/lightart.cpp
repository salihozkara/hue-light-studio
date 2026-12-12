#include "lightart.h"
#include <QFile>
#include <QGuiApplication>
#include <QIcon>
#include <QPainter>
#include <QQmlContext>
#include <QQmlEngine>
#include <QSvgRenderer>
#include <QWindow>
#include <array>

void LightArt::install(QQmlEngine &engine, const QString &folder) {
  auto *art = new LightArt(folder);
  engine.addImageProvider("light", art);
  engine.rootContext()->setContextProperty("lightArt", art);
}

LightArt::LightArt(const QString &folder) : QQuickImageProvider(Image) {
  QFile file(folder + "/mark.svg");
  if (file.open(QIODevice::ReadOnly))
    m_svg = file.readAll();
  m_lamp = QImage(folder + "/lamp.png")
               .scaledToWidth(600, Qt::SmoothTransformation)
               .convertToFormat(QImage::Format_ARGB32);
}

QImage LightArt::mark(const QColor &color, int side) const {
  QByteArray svg = m_svg;
  svg.replace("#ffd6a5", color.name().toLatin1());
  svg.replace("#c68464", color.darker(145).name().toLatin1());
  QSvgRenderer renderer(svg);
  QImage image(side, side, QImage::Format_ARGB32_Premultiplied);
  image.fill(Qt::transparent);
  QPainter painter(&image);
  renderer.render(&painter);
  return image;
}

void LightArt::updateIcon(QWindow *window, const QColor &color) {
  QIcon icon;
  for (int size : {16, 24, 32, 48, 64, 128})
    icon.addPixmap(QPixmap::fromImage(mark(color, size)));
  QGuiApplication::setWindowIcon(icon);
  window->setIcon(icon);
}

QImage LightArt::lamp(const QColor &color) const {
  // Keep the diffuser's shading and alpha. Map its midtone to the chosen
  // colour and fade the brightest parts towards white.
  std::array<QRgb, 256> shades;
  for (int i = 0; i < 256; ++i) {
    auto shade = [i](int channel) {
      constexpr int mid = 204;
      return i < mid ? channel * i / mid
                     : channel + (255 - channel) * (i - mid) / (255 - mid);
    };
    shades[i] =
        qRgb(shade(color.red()), shade(color.green()), shade(color.blue()));
  }
  QImage image = m_lamp;
  for (int y = 0; y < image.height(); ++y) {
    auto *pixels = reinterpret_cast<QRgb *>(image.scanLine(y));
    for (int x = 0; x < image.width(); ++x) {
      const QRgb pixel = pixels[x];
      pixels[x] = (shades[qGray(pixel)] & RGB_MASK) | (pixel & ~RGB_MASK);
    }
  }
  return image;
}

QImage LightArt::requestImage(const QString &id, QSize *size,
                              const QSize &requested) {
  const QColor color("#" + id.section('/', 1));
  if (!color.isValid())
    return {};
  const auto image = id.startsWith("mark/")
                         ? mark(color, qBound(16, requested.width(), 256))
                         : lamp(color);
  if (size)
    *size = image.size();
  return image;
}
