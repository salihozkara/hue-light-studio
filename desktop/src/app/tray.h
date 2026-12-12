#pragma once
#include <QMenu>
#include <QSystemTrayIcon>
#include <QWindow>

class Tray final : public QObject {
  Q_OBJECT
  Q_PROPERTY(bool available READ available CONSTANT)
public:
  Tray() {
    m_tray.setToolTip("Hue Light Studio");
    m_tray.setContextMenu(&m_menu);
    connect(&m_tray, &QSystemTrayIcon::activated, this,
            [this](QSystemTrayIcon::ActivationReason reason) {
              if (reason == QSystemTrayIcon::Trigger ||
                  reason == QSystemTrayIcon::DoubleClick)
                emit restore();
            });
  }
  bool available() const { return QSystemTrayIcon::isSystemTrayAvailable(); }
  Q_INVOKABLE void updateIcon(QWindow *window) {
    m_tray.setIcon(window->icon());
  }
  Q_INVOKABLE void hideWindow(QWindow *window, const QString &on,
                              const QString &off, const QString &quit,
                              bool selected) {
    if (!available())
      return;
    m_menu.clear();
    m_menu.addAction(QStringLiteral("Hue Light Studio"), this, &Tray::restore);
    m_menu.addSeparator();
    m_menu.addAction(on, this, [this]() { emit power(true); })
        ->setEnabled(selected);
    m_menu.addAction(off, this, [this]() { emit power(false); })
        ->setEnabled(selected);
    m_menu.addSeparator();
    m_menu.addAction(quit, this, &Tray::exitRequested);
    updateIcon(window);
    m_tray.show();
    window->hide();
  }
  Q_INVOKABLE void showWindow(QWindow *window) {
    window->showNormal();
    window->raise();
    window->requestActivate();
    m_tray.hide();
  }
signals:
  void restore();
  void power(bool on);
  void exitRequested();

private:
  QMenu m_menu;
  QSystemTrayIcon m_tray;
};
