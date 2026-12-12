#include "languages.h"
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QLibraryInfo>
#include <QLocale>
#include <QQmlEngine>
#include <QSettings>

Languages::Languages(QQmlEngine &engine, QSettings &settings,
                     const QString &directory)
    : QObject(&engine), m_engine(engine), m_settings(settings),
      m_directory(directory) {
  const auto files =
      QDir(directory).entryList({"studio_*.qm"}, QDir::Files, QDir::Name);
  for (const auto &file : files) {
    const auto code = QFileInfo(file).completeBaseName().mid(7);
    if (QLocale(code).language() != QLocale::C && !m_codes.contains(code))
      m_codes.append(code);
  }
  const auto initial =
      QLocale::system().language() == QLocale::Turkish ? "tr" : "en";
  setCurrent(m_settings.value("language", initial).toString());
}

void Languages::setCurrent(const QString &code) {
  if (code == m_current || !m_codes.contains(code))
    return;

  // Load first so a broken catalogue cannot discard a working language.
  std::unique_ptr<QTranslator> next;
  if (code != "en") {
    next = std::make_unique<QTranslator>();
    if (!next->load(m_directory + "/studio_" + code + ".qm"))
      return;
  }
  if (m_catalogue)
    QCoreApplication::removeTranslator(m_catalogue.get());
  QCoreApplication::removeTranslator(&m_controls);
  m_catalogue = std::move(next);
  if (m_catalogue) {
    const auto translations =
        QLibraryInfo::path(QLibraryInfo::TranslationsPath);
    if (m_controls.load("qt_" + code, QCoreApplication::applicationDirPath() +
                                          "/translations") ||
        m_controls.load("qtbase_" + code, translations))
      QCoreApplication::installTranslator(&m_controls);
    QCoreApplication::installTranslator(m_catalogue.get());
  }
  m_current = code;
  m_settings.setValue("language", code);
  m_engine.retranslate();
  emit currentChanged();
}
