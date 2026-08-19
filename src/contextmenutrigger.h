// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QQmlParserStatus>

QT_BEGIN_NAMESPACE
class QQuickItem;
QT_END_NAMESPACE

// Opens the context menu of the item this is declared in, as though the context
// menu key had been pressed. QML cannot do it: there is no way to construct the
// QContextMenuEvent, and no handle on the menu that the styles install through
// the ContextMenu attached property.
//
// Needed because a touchscreen long press produces no context menu event on its
// own. Faking a right click would not work either - Qt skips its own synthesis
// while a TapHandler holds a grab on the point (QQuickWindowPrivate::
// maybeSynthesizeContextMenuEvent), and a TapHandler is what detects the press.
class ContextMenuTrigger : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_ELEMENT

public:
    explicit ContextMenuTrigger(QObject *parent = nullptr);

    Q_INVOKABLE void request();

protected:
    void classBegin() override { }
    void componentComplete() override;

private:
    QPointer<QQuickItem> m_item;
};
