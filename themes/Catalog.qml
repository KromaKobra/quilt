import QtQuick
import Quilt.Style
import Quilt.Themes.Soft

// Every bundled theme, in the order a theme menu lists them. Theme.available
// reads `themes` (after Quilt's own), so an application's theme menu needs
// no list of its own:
//
//     Instantiator { model: Theme.available; delegate: Action { ... } }
QtObject {
    readonly property list<ThemeSpec> themes: [
        Soft { }
    ]
}
