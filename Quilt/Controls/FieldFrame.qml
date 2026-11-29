import QtQuick
import Quilt.Style

// The background of a field: the theme's field (Part.Field), with a ring for
// focus or an error, and a brief flash (flash()) for when Quilt corrected
// what the user entered.
//
// Used as `background:` by NumberField, TextField, TextArea, ComboBox,
// DateField and ColorField, each passing its own `theme`.
Part {
    kind: Part.Field
    focusRing: true
}
