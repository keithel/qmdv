// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#include "codeblockstyler.h"

#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <QTimer>

namespace {

// Fenced code blocks carry nonBreakableLines(); indented ones do not, and are
// only identifiable by the monospace family the importer puts on the block char
// format. Check both, or four-space-indented blocks go untinted.
bool isCodeBlock(const QTextBlock &block)
{
    if (block.blockFormat().nonBreakableLines())
        return true;

    const QVariant families = block.charFormat().property(QTextFormat::FontFamilies);
    return families.toStringList().contains(QStringLiteral("monospace"), Qt::CaseInsensitive);
}

} // namespace

CodeBlockStyler::CodeBlockStyler(QObject *parent)
    : DocumentAttachment(parent)
{
    m_restyleTimer = new QTimer(this);
    m_restyleTimer->setSingleShot(true);
    m_restyleTimer->setInterval(0);
    connect(m_restyleTimer, &QTimer::timeout, this, &CodeBlockStyler::restyle);
}

void CodeBlockStyler::documentReset()
{
    if (QTextDocument *document = textDocument()) {
        // This is a viewer; nobody is undoing anything, and the format edits
        // below would otherwise pile up on the undo stack.
        document->setUndoRedoEnabled(false);
        connect(document, &QTextDocument::contentsChanged,
                this, &CodeBlockStyler::scheduleRestyle);
    }

    scheduleRestyle();
}

void CodeBlockStyler::setTint(const QColor &tint)
{
    if (m_tint == tint)
        return;

    m_tint = tint;
    emit tintChanged();
    scheduleRestyle();
}

void CodeBlockStyler::setBlockMargin(qreal margin)
{
    if (qFuzzyCompare(m_blockMargin, margin))
        return;

    m_blockMargin = margin;
    emit blockMarginChanged();
    scheduleRestyle();
}

void CodeBlockStyler::scheduleRestyle()
{
    if (m_applying)
        return;

    m_restyleTimer->start();
}

void CodeBlockStyler::restyle()
{
    QTextDocument *document = textDocument();
    if (!document || !m_tint.isValid() || m_applying)
        return;

    m_applying = true;

    QTextCursor cursor(document);
    cursor.beginEditBlock();
    for (QTextBlock block = document->begin(); block.isValid(); block = block.next()) {
        if (!isCodeBlock(block))
            continue;

        QTextBlockFormat format = block.blockFormat();
        format.setBackground(m_tint);
        format.setLeftMargin(m_blockMargin);
        format.setRightMargin(m_blockMargin);
        format.setTopMargin(m_blockMargin / 2.0);
        format.setBottomMargin(m_blockMargin / 2.0);

        cursor.setPosition(block.position());
        cursor.setBlockFormat(format);
    }
    cursor.endEditBlock(); // emits contentsChanged() while m_applying is true

    m_applying = false;
}
