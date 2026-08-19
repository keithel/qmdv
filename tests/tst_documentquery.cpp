// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#include "documentquery.h"

#include <QAbstractTextDocumentLayout>
#include <QQmlParserStatus>
#include <QRegularExpression>
#include <QTest>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <QTextLayout>

// Probe points are derived from the layout rather than hard-coded, so these
// tests do not depend on which font the platform hands us.
namespace {

QTextBlock blockContaining(const QTextDocument &document, const QString &needle)
{
    for (QTextBlock block = document.begin(); block.isValid(); block = block.next()) {
        if (block.text().contains(needle))
            return block;
    }
    return {};
}

// A line's glyph extent, in document coordinates.
QRectF lineRect(const QTextBlock &block, int line = 0)
{
    Q_ASSERT(block.isValid());
    return block.layout()->lineAt(line).naturalTextRect().translated(block.layout()->position());
}

} // namespace

class tst_DocumentQuery : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase();

    void isTextAt_data();
    void isTextAt();

    void blockRangeAt_data();
    void blockRangeAt();

    void blockRangeAtMissIsEmpty();
    void withoutDocument();
    void warnsWhenParentHasNoDocument();

private:
    QTextDocument m_document;
    DocumentQuery m_query;
};

void tst_DocumentQuery::initTestCase()
{
    m_document.setMarkdown(QStringLiteral(R"(# A heading

Short line.

A paragraph long enough that it has to wrap onto at least one further line once
the document is given a narrow text width to lay out in.

    indented code

- a list item
)"));

    // Narrow enough to force the long paragraph to wrap.
    m_document.setTextWidth(300);
    m_document.documentLayout()->documentSize(); // force layout

    m_query.setTextDocument(&m_document);

    QVERIFY(blockContaining(m_document, QStringLiteral("Short line.")).isValid());
    QVERIFY(blockContaining(m_document, QStringLiteral("indented code")).isValid());
    QVERIFY(blockContaining(m_document, QStringLiteral("wrap")).layout()->lineCount() > 1);
}

void tst_DocumentQuery::isTextAt_data()
{
    QTest::addColumn<QPointF>("point");
    QTest::addColumn<bool>("expected");

    const QTextBlock heading = blockContaining(m_document, QStringLiteral("A heading"));
    const QTextBlock shortLine = blockContaining(m_document, QStringLiteral("Short line."));
    const QTextBlock paragraph = blockContaining(m_document, QStringLiteral("wrap"));
    const QTextBlock code = blockContaining(m_document, QStringLiteral("indented code"));
    const QTextBlock item = blockContaining(m_document, QStringLiteral("a list item"));

    const QRectF headingRect = lineRect(heading);
    const QRectF shortRect = lineRect(shortLine);
    const QRectF firstWrappedRect = lineRect(paragraph, 0);
    const QRectF lastWrappedRect = lineRect(paragraph, paragraph.layout()->lineCount() - 1);
    const QRectF codeRect = lineRect(code);
    const QRectF itemRect = lineRect(item);

    // On the glyphs.
    QTest::newRow("heading") << headingRect.center() << true;
    QTest::newRow("paragraph") << shortRect.center() << true;
    QTest::newRow("wrapped line") << firstWrappedRect.center() << true;
    QTest::newRow("code block") << codeRect.center() << true;
    QTest::newRow("list item") << itemRect.center() << true;
    QTest::newRow("first glyph")
        << QPointF(shortRect.left() + 1, shortRect.center().y()) << true;

    // Off the glyphs, but still inside the item.
    QTest::newRow("past end of short line")
        << QPointF(shortRect.right() + 8, shortRect.center().y()) << false;
    QTest::newRow("past end of last wrapped line")
        << QPointF(lastWrappedRect.right() + 8, lastWrappedRect.center().y()) << false;
    QTest::newRow("left of code block indent")
        << QPointF(qMax(qreal(0), codeRect.left() - 8), codeRect.center().y()) << false;
    QTest::newRow("gap between blocks")
        << QPointF(shortRect.center().x(), (shortRect.bottom() + firstWrappedRect.top()) / 2)
        << false;
    QTest::newRow("above the first block")
        << QPointF(headingRect.center().x(), -8.0) << false;
    QTest::newRow("below the last block")
        << QPointF(itemRect.center().x(), m_document.size().height() + 8) << false;
    QTest::newRow("right of the wrap width")
        << QPointF(m_document.textWidth() + 8, shortRect.center().y()) << false;
}

void tst_DocumentQuery::isTextAt()
{
    QFETCH(QPointF, point);
    QFETCH(bool, expected);

    QCOMPARE(m_query.isTextAt(point.x(), point.y()), expected);
}

void tst_DocumentQuery::blockRangeAt_data()
{
    QTest::addColumn<QPointF>("point");
    QTest::addColumn<QString>("text");

    for (const QString &needle : {QStringLiteral("A heading"), QStringLiteral("Short line."),
                                  QStringLiteral("wrap"), QStringLiteral("indented code"),
                                  QStringLiteral("a list item")}) {
        const QTextBlock block = blockContaining(m_document, needle);
        QTest::newRow(qPrintable(needle)) << lineRect(block).center() << block.text();
    }
}

// The range has to cover the whole block, and nothing but the block - the
// Markdown source indices QML sees do not match these rendered positions.
void tst_DocumentQuery::blockRangeAt()
{
    QFETCH(QPointF, point);
    QFETCH(QString, text);

    const QVariantMap range = m_query.blockRangeAt(point.x(), point.y());
    QVERIFY(range.contains(QStringLiteral("start")));

    const int start = range.value(QStringLiteral("start")).toInt();
    const int end = range.value(QStringLiteral("end")).toInt();

    QTextCursor cursor(&m_document);
    cursor.setPosition(start);
    cursor.setPosition(end, QTextCursor::KeepAnchor);
    QCOMPARE(cursor.selectedText(), text);
}

void tst_DocumentQuery::blockRangeAtMissIsEmpty()
{
    const QRectF rect = lineRect(blockContaining(m_document, QStringLiteral("Short line.")));

    QVERIFY(m_query.blockRangeAt(rect.right() + 8, rect.center().y()).isEmpty());
    QVERIFY(m_query.blockRangeAt(rect.center().x(), m_document.size().height() + 8).isEmpty());
}

void tst_DocumentQuery::withoutDocument()
{
    DocumentQuery detached;

    QVERIFY(!detached.isTextAt(0, 0));
    QVERIFY(detached.blockRangeAt(0, 0).isEmpty());
}

// The document is picked up from the parent item's textDocument property, which
// QML tooling cannot check. Declared in the wrong place, it has to complain and
// stay inert - not half work. This lives in DocumentAttachment, so it covers
// CodeBlockStyler too.
void tst_DocumentQuery::warnsWhenParentHasNoDocument()
{
    QObject parentWithoutDocument;
    DocumentQuery query(&parentWithoutDocument);

    // qmlWarning() prefixes the type and the declaration site, so match loosely.
    QTest::ignoreMessage(QtWarningMsg,
                         QRegularExpression(QStringLiteral("DocumentQuery: no document")));
    static_cast<QQmlParserStatus *>(&query)->componentComplete();

    QVERIFY(!query.textDocument());
    QVERIFY(!query.isTextAt(0, 0));
}

QTEST_MAIN(tst_DocumentQuery)

#include "tst_documentquery.moc"
