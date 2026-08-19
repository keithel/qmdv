// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include "documentattachment.h"

#include <QQmlEngine>
#include <QVariantMap>

// Answers questions about the laid-out QTextDocument that QML cannot ask:
// TextEdit exposes cursor positions but not the glyph extents behind them, and
// the Markdown source indices in MarkdownDocument::text do not line up with the
// rendered document at all.
//
// Coordinates are in document space, so subtract the text item's padding before
// calling.
class DocumentQuery : public DocumentAttachment
{
    Q_OBJECT
    QML_ELEMENT

public:
    explicit DocumentQuery(QObject *parent = nullptr);

    // True only with a glyph under the point: false over the padding, past the
    // ragged end of a short line, in the gap between blocks, and below the last
    // one. This is what separates a drag that selects from a drag that pans.
    Q_INVOKABLE bool isTextAt(qreal x, qreal y) const;

    // { start, end } of the block under the point, ready for TextEdit::select().
    // Empty when no glyph is there.
    Q_INVOKABLE QVariantMap blockRangeAt(qreal x, qreal y) const;

private:
    int positionAt(qreal x, qreal y) const;
};
