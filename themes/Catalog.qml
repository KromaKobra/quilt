pragma Singleton
import QtQuick
import Quilt.Style
import Quilt.Themes.Quilt
import Quilt.Themes.Soft
import Quilt.Themes.Bauhaus

// Every theme, in the order a theme menu lists them. For pickers that offer
// them all (Quilt's examples, tests and benchmarks); importing it brings
// every theme along, so an application that uses one imports only that one.
//
//     import Quilt.Themes
//     Instantiator { model: Catalog.themes; delegate: Action { ... } }
QtObject {
    readonly property list<ThemeSpec> themes: [
        QuiltSpec { },
        Soft { },
        Bauhaus { }
    ]
}
