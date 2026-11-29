import QtQuick
import QtQuick.Templates as T
import Quilt.Style

// Progress of a task. Qt's ProgressBar API. It eases between values, so it
// never jumps, and with indeterminate: true it shows that work is going on
// without saying how much.
//
// Built on T.ProgressBar (Qt's template: value, from, to, visualPosition,
// indeterminate). The bar is a Track (Quilt.Style) with `animated` on, so
// the fill eases to each new value.
T.ProgressBar {
    id: control

    // The theme this control draws in: the ThemeScope it sits in.
    readonly property ThemeInstance theme: ThemeScope.instance

    implicitWidth: 140
    implicitHeight: 4

    background: TrackPart {
        progress: true
        theme: control.theme
        position: control.visualPosition
        fillLength: Math.round(control.visualPosition * width)
        animated: true
        indeterminate: control.indeterminate
    }

    // Nothing else to draw: the Track is the whole bar.
    contentItem: Item { }
}
