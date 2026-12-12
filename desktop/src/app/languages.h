#pragma once
#include <QObject>
#include <QStringList>
#include <QTranslator>
#include <memory>

class QQmlEngine;
class QSettings;

class Languages final : public QObject {
  Q_OBJECT
  Q_PROPERTY(QStringList codes READ codes CONSTANT)
  Q_PROPERTY(
      QString current READ current WRITE setCurrent NOTIFY currentChanged)

public:
  Languages(QQmlEngine &engine, QSettings &settings, const QString &directory);
  QStringList codes() const { return m_codes; }
  QString current() const { return m_current; }
  void setCurrent(const QString &code);

signals:
  void currentChanged();

private:
  QQmlEngine &m_engine;
  QSettings &m_settings;
  const QString m_directory;
  QStringList m_codes{"en"};
  QString m_current = "en";
  std::unique_ptr<QTranslator> m_catalogue;
  QTranslator m_controls;
};
