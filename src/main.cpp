#include "appconfig.h"
#include "plasmasettings.h"

#include <LayerShellQt/Window>
#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>

int main(int argc, char *argv[])
{
    // For uninstalling: Plasma's own volume box and popups come back, and nothing starts at login.
    if (argc > 1 && qstrcmp(argv[1], "--restore-plasma") == 0) {
        QCoreApplication app(argc, argv);
        PlasmaSettings plasma;
        plasma.setOsdEnabled(true);
        plasma.setPopupsEnabled(true);
        AppConfig().setAutostart(false);
        return 0;
    }

    // Qt also takes this widget style as the Qt Quick one, and QML fails to load if there is no such
    // Qt Quick style (Darkly, for one).
    const QByteArray style = qgetenv("QT_STYLE_OVERRIDE");
    qunsetenv("QT_STYLE_OVERRIDE");
    // QApplication, not QGuiApplication: the settings window uses the desktop style, which needs QtWidgets.
    QApplication app(argc, argv);
    // KGlobalAccel files the shortcut under this app in System Settings → Shortcuts.
    app.setDesktopFileName(QStringLiteral("dynamic-island"));
    app.setApplicationDisplayName(QStringLiteral("Dynamic Island"));

    // Closing the settings window must not quit the island.
    app.setQuitOnLastWindowClosed(false);

    QQmlApplicationEngine engine;
    engine.loadFromModule("Island", "Main");
    if (engine.rootObjects().isEmpty())
        return 1;
    // The QML has its style now; apps started from the island should still get the user's.
    if (!style.isEmpty())
        qputenv("QT_STYLE_OVERRIDE", style);

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    auto *layer = LayerShellQt::Window::get(window);
    // KWin maps unknown scopes to a normal window, which Show Desktop hides.
    layer->setScope(QStringLiteral("dock"));
    layer->setLayer(LayerShellQt::Window::LayerTop);
    layer->setAnchors(LayerShellQt::Window::AnchorTop);
    // -1 ignores other docks' reserved space, so a top panel doesn't push the island below it.
    layer->setExclusiveZone(-1);
    layer->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
    layer->setMargins({0, 0, 0, 0});
    // Creating the window moves it to the monitor at 0,0, so put it back on the one the QML picked.
    QScreen *screen = window->screen();
    window->create();
    window->setScreen(screen);
    // Hidden at login, or in Plasma's edit mode, it stays unshown until the QML shows it.
    if (!window->property("away").toBool())
        window->show();

    return app.exec();
}
