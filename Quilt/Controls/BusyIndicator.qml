import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// The waiting wheel, for short waits of unknown length. Qt's BusyIndicator
// API. It waits `delay` before appearing, so quick tasks show nothing, and
// then stays at least 300 ms, so it never flickers.
//
// Built on T.BusyIndicator (Qt's template: `running`). Two timers make the
// "not too soon, not too briefly" rule: showTimer waits `delay` before
// showing; hideTimer keeps it up until 300 ms have passed since it appeared.
T.BusyIndicator {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    property int delay: 400   // ms of `running` before it appears
    property color color: wheel.ink     // the wheel's colour: the theme's (Part.Spinner) unless set
    readonly property bool showing: _shown   // whether it is visible now (after the delay)

    property bool _shown: false
    property double _since: 0   // when it appeared (ms since 1970, from Date.now())

    implicitWidth: 16
    implicitHeight: 16

    onRunningChanged: {
        if (running) {
            hideTimer.stop();
            if (!_shown)
                showTimer.restart();
        } else {
            showTimer.stop();
            if (_shown) {
                // Stay until 300 ms after appearing (at least 1 ms from now).
                hideTimer.interval = Math.max(1, 300 - (Date.now() - _since));
                hideTimer.restart();
            }
        }
    }
    Component.onCompleted: if (running) showTimer.restart()

    Timer {
        id: showTimer
        interval: Math.max(1, control.delay)
        onTriggered: {
            control._shown = true;
            control._since = Date.now();
        }
    }
    Timer {
        id: hideTimer
        onTriggered: control._shown = false
    }

    contentItem: Item {
        opacity: control._shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: control.theme.motion.durationFast } }

        // The turning wheel (see Quilt/Style/Spinner.qml).
        Spinner {
            id: wheel
            theme: control.theme
            anchors.fill: parent
            running: control._shown && control.visible
            strokeColor: control.color
        }
    }
}
