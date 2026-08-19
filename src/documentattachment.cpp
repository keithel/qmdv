// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#include "documentattachment.h"

#include <QQmlInfo>
#include <QTextDocument>

DocumentAttachment::DocumentAttachment(QObject *parent)
    : QObject(parent)
{
}

void DocumentAttachment::setDocument(QQuickTextDocument *document)
{
    if (m_quickDocument == document)
        return;

    m_quickDocument = document;
    setTextDocument(document ? document->textDocument() : nullptr);

    emit documentChanged();
}

void DocumentAttachment::setTextDocument(QTextDocument *document)
{
    if (m_document == document)
        return;

    if (m_document)
        disconnect(m_document, nullptr, this, nullptr);

    m_document = document;
    documentReset();
}

void DocumentAttachment::componentComplete()
{
    if (m_quickDocument || m_document)
        return;

    // Duck-typed on purpose: TextEdit and TextArea both have the property, but
    // QQuickTextEdit is only reachable through private headers.
    QQuickTextDocument *inherited =
            parent() ? parent()->property("textDocument").value<QQuickTextDocument *>() : nullptr;

    if (!inherited) {
        qmlWarning(this) << "no document - declare this inside a TextEdit or TextArea, "
                            "or set its document property";
        return;
    }

    setDocument(inherited);
}
