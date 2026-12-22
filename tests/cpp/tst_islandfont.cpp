#include "islandfont.h"

#include <QApplication>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>

class TestIslandFont : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void switchesTextOnScreen()
    {
        const QString theirs = QApplication::font().family();
        IslandFont island;
        QCOMPARE(QApplication::font().family(), QStringLiteral("Inter"));

        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData("import QtQuick; Window { property bool big; property alias text: a; property alias mono: b;"
                          "Text { id: a; text: 'a'; font.pixelSize: big ? 20 : 10; font.weight: Font.DemiBold }"
                          "Text { id: b; text: 'b'; font.family: 'Chosen' } }", QUrl());
        QScopedPointer<QObject> window(component.create());
        QVERIFY2(window, qPrintable(component.errorString()));
        const auto font = [&](const char *name) { return window->property(name).value<QQuickItem *>()->property("font").value<QFont>(); };
        QCOMPARE(font("text").family(), QStringLiteral("Inter"));

        island.setSystem(true);
        QCOMPARE(QApplication::font().family(), theirs);
        QCOMPARE(font("text").family(), theirs);
        QCOMPARE(font("text").weight(), QFont::DemiBold);
        QCOMPARE(font("mono").family(), QStringLiteral("Chosen"));
        // Bindings on the rest of the font still work.
        window->setProperty("big", true);
        QCOMPARE(font("text").pixelSize(), 20);

        // The user picks another system font: followed now, and remembered under Inter.
        QApplication::setFont(QFont(QStringLiteral("Another")));
        QTRY_COMPARE(font("text").family(), QStringLiteral("Another"));
        island.setSystem(false);
        QCOMPARE(font("text").family(), QStringLiteral("Inter"));
        QApplication::setFont(QFont(QStringLiteral("Third")));
        QTRY_COMPARE(QApplication::font().family(), QStringLiteral("Inter"));
        island.setSystem(true);
        QCOMPARE(font("text").family(), QStringLiteral("Third"));
    }
};

QTEST_MAIN(TestIslandFont)
#include "tst_islandfont.moc"
