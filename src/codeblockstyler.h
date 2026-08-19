// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include "documentattachment.h"

#include <QColor>
#include <QQmlEngine>

QT_BEGIN_NAMESPACE
class QTimer;
QT_END_NAMESPACE

// Tints Markdown code blocks in a TextEdit's backing QTextDocument.
//
// QTextDocument's Markdown importer gives code blocks a monospace face but no
// background, which is documented behaviour rather than a bug - see the note on
// Text::textFormat. This walks the block list after every content change and
// paints one in.
class CodeBlockStyler : public DocumentAttachment
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QColor tint READ tint WRITE setTint NOTIFY tintChanged)
    Q_PROPERTY(qreal blockMargin READ blockMargin WRITE setBlockMargin NOTIFY blockMarginChanged)

public:
    explicit CodeBlockStyler(QObject *parent = nullptr);

    QColor tint() const { return m_tint; }
    void setTint(const QColor &tint);

    qreal blockMargin() const { return m_blockMargin; }
    void setBlockMargin(qreal margin);

    Q_INVOKABLE void restyle();

signals:
    void tintChanged();
    void blockMarginChanged();

protected:
    void documentReset() override;

private:
    void scheduleRestyle();

    QTimer *m_restyleTimer = nullptr;
    QColor m_tint;
    qreal m_blockMargin = 10.0;

    // Our own edits emit contentsChanged(). Without this the restyle would
    // retrigger itself forever.
    bool m_applying = false;
};
