// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QUrl>

QT_BEGIN_NAMESPACE
class QFileSystemWatcher;
class QTimer;
QT_END_NAMESPACE

// Loads Markdown from a local file and re-emits it when the file changes.
//
// TextDocument::source (Qt 6.7) would cover the loading half of this, but it is
// still tech preview, it has no file watching, and it won't re-read the same URL
// twice - which is exactly what a reload needs.
class MarkdownDocument : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QUrl source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QString text READ text NOTIFY textChanged)
    Q_PROPERTY(QString title READ title NOTIFY sourceChanged)
    Q_PROPERTY(QString errorString READ errorString NOTIFY errorStringChanged)
    Q_PROPERTY(bool watching READ watching WRITE setWatching NOTIFY watchingChanged)

public:
    explicit MarkdownDocument(QObject *parent = nullptr);

    QUrl source() const { return m_source; }
    void setSource(const QUrl &source);

    QString text() const { return m_text; }
    QString title() const;
    QString errorString() const { return m_errorString; }

    bool watching() const { return m_watching; }
    void setWatching(bool watching);

    Q_INVOKABLE void reload();

    // Resolve a link from the document against the document's own URL.
    Q_INVOKABLE QUrl resolve(const QUrl &link) const;
    Q_INVOKABLE bool isMarkdown(const QUrl &url) const;

signals:
    void sourceChanged();
    void textChanged();
    void errorStringChanged();
    void watchingChanged();

    // Bracket a reload so the view can preserve its scroll position.
    void aboutToReload();
    void reloaded();

private:
    void load();
    void setText(const QString &text);
    void setErrorString(const QString &error);
    void rearmWatcher();

    QFileSystemWatcher *m_watcher = nullptr;
    QTimer *m_reloadTimer = nullptr;
    QUrl m_source;
    QString m_text;
    QString m_errorString;
    bool m_watching = true;
};
