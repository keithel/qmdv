// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QQmlParserStatus>
#include <QQuickTextDocument>

QT_BEGIN_NAMESPACE
class QTextDocument;
QT_END_NAMESPACE

// Base for helpers that work on a text item's backing QTextDocument.
//
// Declaring one inside the item is enough - the document is read from the
// parent's textDocument property at component completion:
//
//     TextArea {
//         DocumentQuery {}
//     }
//
// Set document explicitly to attach to some other item's document; that also
// suppresses the parent lookup. The property is duck-typed, so a misplaced
// declaration is only caught at runtime, with a warning.
class DocumentAttachment : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_ANONYMOUS

    // Bind this to TextEdit::textDocument / TextArea::textDocument.
    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setDocument NOTIFY documentChanged)

public:
    explicit DocumentAttachment(QObject *parent = nullptr);

    QQuickTextDocument *document() const { return m_quickDocument; }
    void setDocument(QQuickTextDocument *document);

    // C++ entry point, for a QTextDocument that no item owns.
    void setTextDocument(QTextDocument *document);
    QTextDocument *textDocument() const { return m_document; }

signals:
    void documentChanged();

protected:
    void classBegin() override { }
    void componentComplete() override;

    // Called after the document changed. The new document may be null, and any
    // connections a subclass made to the old one are already severed.
    virtual void documentReset() { }

private:
    QPointer<QQuickTextDocument> m_quickDocument;
    QPointer<QTextDocument> m_document;
};
