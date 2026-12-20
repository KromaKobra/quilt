// Loads a window that uses every Quilt module and a theme, then quits. Exits 1
// if a module is missing or anything in it fails. The optional argument is an
// import path with Quilt's plugins.
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QTimer>

static const char qml[] = R"(
import QtQuick
import Quilt
import Quilt.Style
import Quilt.Controls
import Quilt.Params
import Quilt.Themes
import Quilt.Themes.Quilt
import Quilt.Themes.Soft
import Quilt.Themes.Bauhaus

ApplicationWindow {
    width: 400; height: 300; visible: true
    QuiltSpec { id: quilt }
    Soft { }
    Bauhaus { }
    ParameterSet { }
    Component.onCompleted: {
        Theme.spec = quilt
        if (!Catalog) throw new Error("no Catalog")
    }
    DockArea {
        anchors.fill: parent
        DockPanel {
            panelId: "one"; title: "One"
            Button { text: "Quilt" }
            Box { width: 40; height: 40 }
        }
    }
}
)";

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QQmlApplicationEngine engine;
    if (argc > 1)
        engine.addImportPath(QString::fromLocal8Bit(argv[1]));

    bool clean = true;
    QObject::connect(&engine, &QQmlEngine::warnings, &app, [&clean] { clean = false; });
    engine.loadData(qml);
    if (engine.rootObjects().isEmpty())
        return 1;
    // Long enough to draw a few frames.
    QTimer::singleShot(500, &app, &QCoreApplication::quit);
    app.exec();
    return clean ? 0 : 1;
}
