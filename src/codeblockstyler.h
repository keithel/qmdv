// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QColor>
#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QQuickTextDocument>

QT_BEGIN_NAMESPACE
class QTextDocument;
class QTimer;
QT_END_NAMESPACE

// Tints Markdown code blocks in a TextEdit's backing QTextDocument.
//
// QTextDocument's Markdown importer gives code blocks a monospace face but no
// background, which is documented behaviour rather than a bug - see the note on
// Text::textFormat. This walks the block list after every content change and
// paints one in.
class CodeBlockStyler : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    // Bind this to TextEdit::textDocument / TextArea::textDocument.
    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(QColor tint READ tint WRITE setTint NOTIFY tintChanged)
    Q_PROPERTY(qreal blockMargin READ blockMargin WRITE setBlockMargin NOTIFY blockMarginChanged)

public:
    explicit CodeBlockStyler(QObject *parent = nullptr);

    QQuickTextDocument *document() const { return m_quickDocument; }
    void setDocument(QQuickTextDocument *document);

    QColor tint() const { return m_tint; }
    void setTint(const QColor &tint);

    qreal blockMargin() const { return m_blockMargin; }
    void setBlockMargin(qreal margin);

    Q_INVOKABLE void restyle();

signals:
    void documentChanged();
    void tintChanged();
    void blockMarginChanged();

private:
    void scheduleRestyle();

    QPointer<QQuickTextDocument> m_quickDocument;
    QPointer<QTextDocument> m_document;
    QTimer *m_restyleTimer = nullptr;
    QColor m_tint;
    qreal m_blockMargin = 10.0;

    // Our own edits emit contentsChanged(). Without this the restyle would
    // retrigger itself forever.
    bool m_applying = false;
};
