#include <LayerShellQt/Window>
#include <QApplication>
#include <QEvent>
#include <QFont>
#include <QFontDatabase>
#include <QQmlApplicationEngine>
#include <QQuickWindow>

// Inter reads well at the island's small sizes. It is built in, so the island looks the same everywhere.
// Some platform themes (qt6ct) set their own font shortly after the start, so it is set again then.
class IslandFont : public QObject
{
public:
    explicit IslandFont(QObject *parent)
        : QObject(parent)
    {
        for (const char *weight : {"Light", "Regular", "Medium", "SemiBold", "Bold"})
            QFontDatabase::addApplicationFont(QStringLiteral(":/data/fonts/Inter-%1.ttf").arg(QLatin1String(weight)));
        apply();
    }

    bool eventFilter(QObject *watched, QEvent *event) override
    {
        if (watched == qApp && event->type() == QEvent::ApplicationFontChange)
            apply();
        return false;
    }

private:
    void apply()
    {
        QFont font = QApplication::font();
        const QString inter = QStringLiteral("Inter");
        if (font.families().value(0) == inter)
            return;
        font.setFamilies({inter, font.family()});
        font.setWeight(QFont::Normal);
        // A style name such as "Regular" would win over the weights the interface asks for.
        font.setStyleName(QString());
        QApplication::setFont(font);
    }
};

int main(int argc, char *argv[])
{
    // Smooth text in greys only: colour fringes show on a see-through island.
    if (!qEnvironmentVariableIsSet("QSG_DISTANCEFIELD_ANTIALIASING"))
        qputenv("QSG_DISTANCEFIELD_ANTIALIASING", "gray");
    // QApplication, not QGuiApplication: the settings window uses the desktop style, which needs QtWidgets.
    QApplication app(argc, argv);
    // KGlobalAccel files the shortcut under this app in System Settings → Shortcuts.
    app.setDesktopFileName(QStringLiteral("dynamic-island"));
    app.setApplicationDisplayName(QStringLiteral("Dynamic Island"));

    app.installEventFilter(new IslandFont(&app));

    // Closing the settings window must not quit the island.
    app.setQuitOnLastWindowClosed(false);

    QQmlApplicationEngine engine;
    engine.loadFromModule("Island", "Main");
    if (engine.rootObjects().isEmpty())
        return 1;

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
    window->show();

    return app.exec();
}
