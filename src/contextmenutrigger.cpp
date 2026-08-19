// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#include "contextmenutrigger.h"

#include <QContextMenuEvent>
#include <QCoreApplication>
#include <QQmlInfo>
#include <QQuickItem>

ContextMenuTrigger::ContextMenuTrigger(QObject *parent)
    : QObject(parent)
{
}

void ContextMenuTrigger::componentComplete()
{
    m_item = qobject_cast<QQuickItem *>(parent());
    if (!m_item)
        qmlWarning(this) << "no item - declare this inside the item whose menu it should open";
}

void ContextMenuTrigger::request()
{
    if (!m_item)
        return;

    // QQuickItem::event() turns QEvent::ContextMenu into the item's own
    // handler, which is where the styles' TextEditingContextMenu is opened.
    // TextEdit ignores this position and pops the menu at its cursor rectangle
    // instead, so the centre is only a sane fallback for other items.
    const QPointF local(m_item->width() / 2, m_item->height() / 2);
    QContextMenuEvent event(QContextMenuEvent::Other, local.toPoint(),
                            m_item->mapToGlobal(local).toPoint());
    QCoreApplication::sendEvent(m_item, &event);
}
