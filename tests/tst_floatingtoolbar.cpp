// SPDX-FileCopyrightText: 2026 Keith Kyzivat <kamaji@gmail.com>
// SPDX-License-Identifier: GPL-3.0-or-later

#include <QQuickStyle>
#include <QtQuickTest>

// Fusion is what the app runs under, and the toolbar's look and hover behaviour
// come from the style's controls.
class Setup : public QObject
{
    Q_OBJECT

public slots:
    void applicationAvailable() { QQuickStyle::setStyle(QStringLiteral("Fusion")); }
};

QUICK_TEST_MAIN_WITH_SETUP(tst_floatingtoolbar, Setup)

#include "tst_floatingtoolbar.moc"
