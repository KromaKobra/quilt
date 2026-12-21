# Theming

[Documentation](README.md) · [Style API](reference/style.md) · [Available themes](../themes/README.md)

## Select a theme

Choose a theme module and set `Theme.spec` once in your main window.
For example, to switch the [first window](getting-started.md#first-window)
to Soft, link `Quilt::Themes::Soft`, replace the theme import with
`import Quilt.Themes.Soft` and replace the theme setup with these lines.

```qml
Soft { id: soft }
Component.onCompleted: Theme.spec = soft
```

## Customise the application

Set preferences when the window loads or change them from a settings panel.

```qml
Component.onCompleted: {
    Theme.spec = soft
    Theme.dark = false
    Theme.overrides = ({ accent: "#b84600" })
    Theme.reduceMotion = true
}
```

## Style a single panel

Set `background` to give one panel's content another colour. Use a palette
role, so it follows the theme and its light and dark modes; `well` is meant
for an app's own canvas.

```qml
DockPanel {
    panelId: "viewport"
    background: Theme.palette.well
}
```

To restyle the whole panel, tab strip and controls included, use a `ThemeScope`.
Override `surface` to change the panel's colour.

`ThemeScope` applies to a subtree, including its popups. Unspecified values
come from the surrounding scope. Pop-out windows inherit the main area's scope.

```qml
DockPanel {
    panelId: "preview"
    ThemeScope.dark: true
    ThemeScope.overrides: ({ accent: "#2fb67c" })
    Label { text: "Preview" }
}
```

In your own components, read `ThemeScope.instance.palette` and
`ThemeScope.instance.metrics` to respect local settings.

To give your own components a look each theme decides, as Quilt's controls
have, draw them with a `Part` of a [kind of your own](reference/style.md#your-own-kinds-of-part):
`Part { kind: Part.PrimaryButton; name: "playButton" }`, styled by a
`PartStyle { name: "playButton" }` in your theme's Look. Under a theme without
that style, the part draws as its `kind`. Quilt's buttons, fields, menu items
and tooltips take a `styleName` for the same: `Button { styleName: "dangerButton" }`.

For text, give a `Label` a [text style](reference/style.md#text-styles):
`Label { textStyle: "caption" }`. Every theme has `body`, `secondary`,
`caption` and `title`, and can add its own. A theme can also redraw Quilt's
icons and add [its own](reference/style.md#your-own-icons), in SVG markup.

## Create a theme

Start with [try-theme.qml](../examples/try-theme.qml). Edit the `ThemeSpec`
and relaunch the example to preview the result. Define [palette roles](reference/style.md#colours-one-palette-per-mode)
for each mode and use a `Look` to map [parts](reference/style.md#the-parts)
to materials and states. [box-lab.qml](../examples/box-lab.qml) previews
materials interactively.

To package a reusable theme, follow the [theme module instructions](../themes/README.md#adding-a-theme).
