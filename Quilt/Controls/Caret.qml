import QtQuick
import Quilt.Style

// The text cursor for a theme whose caret isn't Qt's thin line
// (Theme.caretStyle): a bar, a block or an underline. Used as a text
// input's cursorDelegate; the input places it and sets its height. It
// blinks, except with motion reduced.
//
// A theme opts in through Theme.caretStyle; Theme._ownCaret is true then,
// and the text fields set `cursorDelegate: Theme._ownCaret ? caret : null`.
Item {
    id: caret

    // Whether the input wants its cursor shown now (it has focus, say).
    // `(parent as TextInput)?.cursorVisible`: if the parent is a TextInput, its
    // cursorVisible; `?.` gives undefined instead of an error when it isn't, and
    // `??` then tries the next option (a TextEdit), and finally false.
    readonly property bool _on: (parent as TextInput)?.cursorVisible ?? (parent as TextEdit)?.cursorVisible ?? false
    property bool _lit: true   // the blink phase: on or off

    // A bar is 2 px wide; a block or underline about the width of a character.
    width: Theme.caretStyle === ThemeSpec.Bar ? 2 : Math.round(Theme.fontSize * 0.6)
    visible: _on && _lit

    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Theme.caretStyle === ThemeSpec.Underline ? 2 : parent.height
        color: Theme.caretStyle === ThemeSpec.Block ? Theme.alpha(Theme.text, 0.65) : Theme.text
    }

    // Blinks every 530 ms while shown (not at all with motion reduced), and
    // restarts lit, so the cursor is visible straight after typing.
    Timer {
        interval: 530
        repeat: true
        running: caret._on && Theme.duration > 0
        onTriggered: caret._lit = !caret._lit
        onRunningChanged: caret._lit = true
    }
}
