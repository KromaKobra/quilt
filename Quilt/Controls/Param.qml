import QtQml

// The states a value can be in, e.g. `paramState: Param.Driven`.
// See "Parameter states" in docs/controls.md.
//
// Like Dock.qml, an otherwise empty object that exists to hold an enum.
// Controls compare `state === Param.Driven` etc.
QtObject {
    enum State {
        Normal,     // an ordinary, editable value
        Driven,     // computed by something else: an expression, a link, an animation
        Mixed,      // several objects are selected and they differ
        Invalid     // the last entry or expression failed
    }
}
