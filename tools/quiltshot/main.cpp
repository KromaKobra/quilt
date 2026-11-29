// quiltshot <app.qml> <script.txt>
// quiltshot compare <a.png> <b.png> [diff.png]
//
// Loads a QML file whose root is a Window, then runs the script line by
// line and exits. Coordinates are in the current window's logical pixels.
// The compare form prints how many pixels differ and exits 1 if any do,
// writing the differing pixels in red over a faded `a` to diff.png.
//
//   wait <ms>                       let animations and timers run
//   window <n>                      act on window n (0: the main one; then pop-outs, in order)
//   size <w> <h>                    resize the current window
//   move <x> <y>                    move the pointer (hover)
//   click <x> <y> [right] [ctrl] [shift] [alt]
//   dclick <x> <y>                  double-click
//   press <x> <y> [right] [mods…] / release <x> <y> [right] [mods…]
//   drag <x1> <y1> <x2> <y2> [hold] [mods…]   press, move in steps, release (unless hold)
//   wheel <x> <y> <angleDelta>      one wheel event (120 is one notch up)
//   key <name> [mods…]              Tab Backtab Return Escape Up Down Left Right Space Menu F2 Home End Backspace
//   type <text>                     type characters
//   eval <expression>               evaluate JavaScript in the root object's context, print the result
//   shot <file.png>                 save the current window, popups included
//   windows                         list the open windows
//   frames <ms>                     count the frames the current window renders in <ms>, with
//                                   the mean and longest interval between them (0 at idle is good)
//   mem                             print the process's resident memory (Linux)
//   # …                             a comment
//
// The QML import path is "." plus QUILT_IMPORT (colon-separated): set it to
// build/quilt/qml, where Quilt's modules are built. With QT_SCALE_FACTOR=2
// the screenshots are at twice the size.

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlExpression>
#include <QQuickWindow>
#include <QElapsedTimer>
#include <QFile>
#include <QImage>
#include <QTest>
#include <QTimer>

// The loaded app's main window, its root QML object, and the QML engine.
// `static` here means "visible only in this file".
static QQuickWindow *mainWindow = nullptr;
static QObject *rootObject = nullptr;
static QQmlApplicationEngine *engine = nullptr;

// Window `index`: 0 is the main window, then every other visible Qt Quick
// window (pop-outs) in the order the system lists them.
static QQuickWindow *windowAt(int index)
{
    QList<QQuickWindow *> windows;
    for (QWindow *w : QGuiApplication::topLevelWindows())
        if (auto *q = qobject_cast<QQuickWindow *>(w); q && q->isVisible() && q != mainWindow)
            windows << q;
    windows.prepend(mainWindow);
    return index < windows.size() ? windows[index] : nullptr;
}

// The modifier keys named in a command's arguments ("ctrl", "shift", "alt").
static Qt::KeyboardModifiers modifiers(const QStringList &args)
{
    Qt::KeyboardModifiers m;
    if (args.contains("shift")) m |= Qt::ShiftModifier;
    if (args.contains("ctrl")) m |= Qt::ControlModifier;
    if (args.contains("alt")) m |= Qt::AltModifier;
    return m;
}

// Runs the script, one command per line. Returns false if any command failed
// (the program then exits with 1). Input is simulated with Qt Test's
// QTest::mouse*/keyClick functions, which deliver events as if from a user.
static bool run(const QStringList &lines)
{
    bool ok = true;
    QQuickWindow *win = mainWindow;
    for (QString line : lines) {
        line = line.trimmed();
        if (line.isEmpty() || line.startsWith('#'))
            continue;
        // The first word is the command; `rest` is the rest of the line, and `a`
        // its words. Most commands start with an x y position, read into `p`.
        const QString cmd = line.section(' ', 0, 0);
        const QString rest = line.section(' ', 1);
        const QStringList a = rest.split(' ', Qt::SkipEmptyParts);
        const QPoint p(a.value(0).toInt(), a.value(1).toInt());
        const Qt::MouseButton button = a.contains("right") ? Qt::RightButton : Qt::LeftButton;

        if (cmd == "wait") {
            QTest::qWait(rest.toInt());
        } else if (cmd == "window") {
            win = windowAt(rest.toInt());
            if (!win) {
                qWarning("quiltshot: no window %d", rest.toInt());
                win = mainWindow;
                ok = false;
            }
        } else if (cmd == "size") {
            win->resize(a.value(0).toInt(), a.value(1).toInt());
            QTest::qWait(150);
        } else if (cmd == "move") {
            QTest::mouseMove(win, p);
        } else if (cmd == "press") {
            QTest::mousePress(win, button, modifiers(a), p);
        } else if (cmd == "release") {
            QTest::mouseRelease(win, button, modifiers(a), p);
        } else if (cmd == "click") {
            QTest::mouseMove(win, p);
            QTest::qWait(30);
            QTest::mouseClick(win, button, modifiers(a), p);
        } else if (cmd == "dclick") {
            QTest::mouseClick(win, Qt::LeftButton, modifiers(a), p);
            QTest::mouseDClick(win, Qt::LeftButton, modifiers(a), p);
        } else if (cmd == "drag") {
            const QPoint from(a.value(0).toInt(), a.value(1).toInt()), to(a.value(2).toInt(), a.value(3).toInt());
            QTest::mouseMove(win, from);
            QTest::qWait(20);
            QTest::mousePress(win, Qt::LeftButton, modifiers(a), from);
            for (int i = 1; i <= 8; ++i) {
                QTest::mouseMove(win, from + (to - from) * i / 8);
                QTest::qWait(10);
            }
            if (!a.contains("hold"))
                QTest::mouseRelease(win, Qt::LeftButton, modifiers(a), to);
        } else if (cmd == "wheel") {
            // A wheel event has no QTest helper, so it is built and sent by hand.
            QWheelEvent event(p, win->mapToGlobal(p), QPoint(), QPoint(0, a.value(2).toInt()), Qt::NoButton,
                              Qt::NoModifier, Qt::NoScrollPhase, false);
            QCoreApplication::sendEvent(win, &event);
        } else if (cmd == "key") {
            static const QHash<QString, Qt::Key> keys{
                {"Tab", Qt::Key_Tab}, {"Backtab", Qt::Key_Backtab}, {"Return", Qt::Key_Return},
                {"Escape", Qt::Key_Escape}, {"Up", Qt::Key_Up}, {"Down", Qt::Key_Down}, {"Left", Qt::Key_Left},
                {"Right", Qt::Key_Right}, {"Space", Qt::Key_Space}, {"Menu", Qt::Key_Menu}, {"F2", Qt::Key_F2},
                {"Home", Qt::Key_Home}, {"End", Qt::Key_End}, {"Backspace", Qt::Key_Backspace}};
            if (!keys.contains(a.value(0))) {
                qWarning().noquote() << "quiltshot: unknown key" << a.value(0);
                ok = false;
            }
            QTest::keyClick(win, keys.value(a.value(0), Qt::Key_unknown), modifiers(a));
        } else if (cmd == "type") {
            for (QChar c : rest)
                QTest::keyClick(win, c.toLatin1());
        } else if (cmd == "eval") {
            // Evaluates JavaScript as if written inside the root QML object.
            QQmlExpression expression(engine->contextForObject(rootObject), rootObject, rest);
            const QVariant v = expression.evaluate();
            if (expression.hasError()) {
                qWarning().noquote() << "quiltshot: eval error:" << expression.error().toString();
                ok = false;
            } else {
                qInfo().noquote() << "eval:" << rest << "=>" << v.toString();
            }
        } else if (cmd == "shot") {
            QTest::qWait(60);
            // grabWindow() captures the whole window, popups included.
            if (!win->grabWindow().save(rest)) {
                qWarning().noquote() << "quiltshot: could not save" << rest;
                ok = false;
            }
        } else if (cmd == "windows") {
            for (int i = 0; windowAt(i); ++i)
                qInfo().noquote() << i << windowAt(i)->title() << windowAt(i)->geometry();
        } else if (cmd == "frames") {
            // Records a timestamp for every frame the window shows, for `rest` ms.
            QList<qint64> stamps;
            QElapsedTimer clock;
            clock.start();
            const auto c = QObject::connect(win, &QQuickWindow::frameSwapped, win,
                                            [&] { stamps << clock.nsecsElapsed(); }, Qt::DirectConnection);
            QTest::qWait(rest.toInt());
            QObject::disconnect(c);
            double longest = 0;
            for (qsizetype i = 1; i < stamps.size(); ++i)
                longest = qMax(longest, (stamps[i] - stamps[i - 1]) / 1e6);
            const double mean = stamps.size() > 1 ? (stamps.last() - stamps.first()) / 1e6 / (stamps.size() - 1) : 0;
            qInfo().noquote() << QStringLiteral("frames: %1 in %2 ms, mean %3 ms, longest %4 ms")
                                     .arg(stamps.size()).arg(rest.toInt()).arg(mean, 0, 'f', 1).arg(longest, 0, 'f', 1);
        } else if (cmd == "mem") {
            QFile status("/proc/self/status");
            if (status.open(QIODevice::ReadOnly)) {
                for (const QByteArray &l : status.readAll().split('\n'))
                    if (l.startsWith("VmRSS:"))
                        qInfo().noquote() << "mem:" << l.mid(6).trimmed();
            }
        } else {
            qWarning().noquote() << "quiltshot: unknown command:" << line;
            ok = false;
        }
        // Let the app handle what the command caused before the next line.
        QCoreApplication::processEvents();
    }
    return ok;
}

// Pixel-exact comparison of two images. Returns the number of pixels that
// differ, or -1 when the images can't be compared at all.
static qsizetype compareImages(const QString &pathA, const QString &pathB, const QString &diffPath)
{
    const QImage a = QImage(pathA).convertToFormat(QImage::Format_ARGB32);
    const QImage b = QImage(pathB).convertToFormat(QImage::Format_ARGB32);
    if (a.isNull() || b.isNull()) {
        qWarning().noquote() << "quiltshot: can't read" << (a.isNull() ? pathA : pathB);
        return -1;
    }
    if (a.size() != b.size()) {
        qWarning().noquote() << "quiltshot: sizes differ:" << a.size() << b.size();
        return -1;
    }
    // The diff image: changed pixels red, unchanged ones a faded grey.
    QImage diff = a;
    qsizetype count = 0;
    for (int y = 0; y < a.height(); ++y) {
        const QRgb *la = reinterpret_cast<const QRgb *>(a.constScanLine(y));
        const QRgb *lb = reinterpret_cast<const QRgb *>(b.constScanLine(y));
        QRgb *ld = reinterpret_cast<QRgb *>(diff.scanLine(y));
        for (int x = 0; x < a.width(); ++x) {
            if (la[x] != lb[x]) {
                ++count;
                ld[x] = qRgb(255, 0, 0);
            } else {
                const int g = qGray(la[x]) / 4 + 192;   // faded, so the red reads
                ld[x] = qRgb(g, g, g);
            }
        }
    }
    if (count > 0 && !diffPath.isEmpty())
        diff.save(diffPath);
    return count;
}

// Two modes: `quiltshot compare a.png b.png [diff.png]`, or
// `quiltshot app.qml script.txt`.
int main(int argc, char *argv[])
{
    if (argc >= 4 && qstrcmp(argv[1], "compare") == 0) {
        QGuiApplication app(argc, argv);
        const qsizetype n = compareImages(app.arguments().at(2), app.arguments().at(3),
                                          app.arguments().value(4));
        if (n < 0)
            return 2;
        qInfo().noquote() << QStringLiteral("compare: %1 pixels differ").arg(n);
        return n == 0 ? 0 : 1;
    }

    QGuiApplication app(argc, argv);
    app.setOrganizationName("QuiltShot");
    app.setApplicationName("quiltshot");
    if (app.arguments().size() < 3) {
        qWarning("usage: quiltshot <app.qml> <script.txt>");
        return 2;
    }

    // Load the QML file, with "." (and QUILT_IMPORT) on the import path so
    // `import Quilt` finds the Quilt/ folder.
    QQmlApplicationEngine qml;
    engine = &qml;
    qml.addImportPath(".");
    for (const QString &path : qEnvironmentVariable("QUILT_IMPORT").split(':', Qt::SkipEmptyParts))
        qml.addImportPath(path);
    qml.load(QUrl::fromLocalFile(app.arguments().at(1)));
    if (qml.rootObjects().isEmpty())
        return 1;
    rootObject = qml.rootObjects().first();
    mainWindow = qobject_cast<QQuickWindow *>(rootObject);
    if (!mainWindow) {
        qWarning("quiltshot: the root object must be a Window");
        return 2;
    }

    QFile file(app.arguments().at(2));
    if (!file.open(QIODevice::ReadOnly)) {
        qWarning().noquote() << "quiltshot: can't read" << file.fileName();
        return 2;
    }
    const QStringList lines = QString::fromUtf8(file.readAll()).split('\n');
    // Give the window 400 ms to appear and settle, then run the script and exit
    // with its result.
    QTimer::singleShot(400, [&] { QCoreApplication::exit(run(lines) ? 0 : 1); });
    return app.exec();
}
