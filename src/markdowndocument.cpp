// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#include "markdowndocument.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QTextStream>
#include <QTimer>

namespace {

// Editors save in bursts (truncate, then write) and some replace the file
// outright. Collapse the resulting event storm into a single reload.
constexpr int kReloadDebounceMs = 150;

const QStringList &markdownSuffixes()
{
    static const QStringList suffixes = {
        QStringLiteral("md"),    QStringLiteral("mkd"),      QStringLiteral("mdwn"),
        QStringLiteral("mdown"), QStringLiteral("markdown"), QStringLiteral("mdx"),
    };
    return suffixes;
}

} // namespace

MarkdownDocument::MarkdownDocument(QObject *parent)
    : QObject(parent)
{
    m_reloadTimer = new QTimer(this);
    m_reloadTimer->setSingleShot(true);
    m_reloadTimer->setInterval(kReloadDebounceMs);
    connect(m_reloadTimer, &QTimer::timeout, this, &MarkdownDocument::reload);
}

QString MarkdownDocument::title() const
{
    if (!m_source.isLocalFile())
        return {};

    return QFileInfo(m_source.toLocalFile()).fileName();
}

void MarkdownDocument::setSource(const QUrl &source)
{
    if (m_source == source)
        return;

    m_source = source;
    emit sourceChanged();
    load();
}

void MarkdownDocument::setWatching(bool watching)
{
    if (m_watching == watching)
        return;

    m_watching = watching;
    emit watchingChanged();

    if (!m_watching && m_watcher) {
        delete m_watcher;
        m_watcher = nullptr;
        return;
    }

    rearmWatcher();
}

void MarkdownDocument::reload()
{
    emit aboutToReload();
    load();
    emit reloaded();
}

QUrl MarkdownDocument::resolve(const QUrl &link) const
{
    if (!link.isRelative())
        return link;

    return m_source.resolved(link);
}

bool MarkdownDocument::isMarkdown(const QUrl &url) const
{
    if (!url.isLocalFile())
        return false;

    return markdownSuffixes().contains(QFileInfo(url.toLocalFile()).suffix().toLower());
}

void MarkdownDocument::load()
{
    if (m_source.isEmpty()) {
        setText({});
        setErrorString({});
        return;
    }

    if (!m_source.isLocalFile()) {
        setErrorString(tr("Not a local file: %1").arg(m_source.toString()));
        return;
    }

    const QString path = m_source.toLocalFile();
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        setErrorString(tr("Cannot read %1: %2").arg(path, file.errorString()));
        return;
    }

    QTextStream stream(&file);
    stream.setEncoding(QStringConverter::Utf8);
    setText(stream.readAll());
    setErrorString({});
    rearmWatcher();
}

void MarkdownDocument::setText(const QString &text)
{
    if (m_text == text)
        return;

    m_text = text;
    emit textChanged();
}

void MarkdownDocument::setErrorString(const QString &error)
{
    if (m_errorString == error)
        return;

    m_errorString = error;
    emit errorStringChanged();
}

// Atomic saves (write temp, rename over) silently drop the watch, so the path
// list is rebuilt after every load. Watching the directory too covers the window
// where the file briefly does not exist.
void MarkdownDocument::rearmWatcher()
{
    if (!m_watching || !m_source.isLocalFile())
        return;

    if (!m_watcher) {
        m_watcher = new QFileSystemWatcher(this);
        connect(m_watcher, &QFileSystemWatcher::fileChanged,
                m_reloadTimer, qOverload<>(&QTimer::start));
        connect(m_watcher, &QFileSystemWatcher::directoryChanged,
                m_reloadTimer, qOverload<>(&QTimer::start));
    }

    const QStringList stale = m_watcher->files() + m_watcher->directories();
    if (!stale.isEmpty())
        m_watcher->removePaths(stale);

    const QFileInfo info(m_source.toLocalFile());
    m_watcher->addPath(info.absoluteFilePath());
    m_watcher->addPath(info.absolutePath());
}
