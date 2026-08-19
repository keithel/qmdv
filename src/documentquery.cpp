// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#include "documentquery.h"

#include <QAbstractTextDocumentLayout>
#include <QTextBlock>
#include <QTextDocument>

DocumentQuery::DocumentQuery(QObject *parent)
    : DocumentAttachment(parent)
{
}

int DocumentQuery::positionAt(qreal x, qreal y) const
{
    const QTextDocument *document = textDocument();
    if (!document)
        return -1;

    // Qt::ExactHit is the whole hit test: QTextDocumentLayout only reports an
    // exact hit when the point falls inside a line's naturalTextRect(), which
    // covers the glyphs rather than the line box out to the wrap width.
    return document->documentLayout()->hitTest(QPointF(x, y), Qt::ExactHit);
}

bool DocumentQuery::isTextAt(qreal x, qreal y) const
{
    return positionAt(x, y) >= 0;
}

QVariantMap DocumentQuery::blockRangeAt(qreal x, qreal y) const
{
    const int position = positionAt(x, y);
    if (position < 0)
        return {};

    const QTextBlock block = textDocument()->findBlock(position);
    if (!block.isValid())
        return {};

    // length() counts the block separator, which is not text and must not end up
    // in the selection.
    return {{QStringLiteral("start"), block.position()},
            {QStringLiteral("end"), block.position() + block.length() - 1}};
}
