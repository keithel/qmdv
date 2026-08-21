// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#include <QCommandLineParser>
#include <QFileInfo>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QUrl>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("qmdv"));
    QCoreApplication::setOrganizationName(QStringLiteral("qmdv"));
    QCoreApplication::setOrganizationDomain(QStringLiteral("kyzivat.com"));
    QCoreApplication::setApplicationVersion(QStringLiteral("0.2.0"));

    // Names the desktop entry that represents this window, so the shell shows
    // our icon and name instead of guessing. Without it QXcbWindow falls back to
    // organizationDomain + the executable basename, which matches no installed
    // entry. The suffix is omitted deliberately: setDesktopFileName() warns and
    // strips a trailing ".desktop".
    QGuiApplication::setDesktopFileName(QStringLiteral(QMDV_DESKTOP_ID));

    // Fusion follows the system palette, including dark mode, on X11/Wayland.
    // Basic does not, and the code-block tint is derived from palette.base.
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(QStringLiteral("Fusion"));

    QCommandLineParser parser;
    parser.setApplicationDescription(
        QStringLiteral("A read-only Markdown viewer. Opens one window per file."));
    parser.addHelpOption();
    parser.addVersionOption();

    const QCommandLineOption noWatch({QStringLiteral("n"), QStringLiteral("no-watch")},
                                     QStringLiteral("Do not reload when the file changes."));
    parser.addOption(noWatch);
    parser.addPositionalArgument(QStringLiteral("file"),
                                 QStringLiteral("Markdown file(s) to view."),
                                 QStringLiteral("[file...]"));
    parser.process(app);

    const QStringList files = parser.positionalArguments();
    if (files.isEmpty())
        parser.showHelp(1);

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     []() { QCoreApplication::exit(-1); }, Qt::QueuedConnection);

    for (const QString &file : files) {
        const QFileInfo info(file);
        if (!info.exists() || !info.isFile()) {
            qWarning("qmdv: no such file: %s", qPrintable(file));
            continue;
        }

        engine.setInitialProperties({
            {QStringLiteral("source"), QUrl::fromLocalFile(info.absoluteFilePath())},
            {QStringLiteral("watchFile"), !parser.isSet(noWatch)},
        });
        engine.loadFromModule("Qmdv", "Main");
    }

    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
