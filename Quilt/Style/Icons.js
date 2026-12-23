.pragma library

// Shared glyph table used by Icon.qml, and the converter for a theme's own
// glyphs.
//
// Quilt's glyphs: SVG path data on a 12 x 12 grid, drawn as 1.3 px strokes
// with round caps and joins. One shared table, so an Icon costs no more
// than its path.
//
// A theme's glyphs (Typography.icons) are path data too, or SVG markup with
// strokes and fills, on the theme's grid (Typography.iconGrid). Each is
// turned into one stroke path and one fill path the first time an Icon
// draws it, and kept: every Icon that draws it shares the result.

// Glyph name -> SVG path. Coordinates are on a 12 x 12 grid. In SVG path
// data, `M x y` moves the pen, `L x y` draws a line to a point, `H x` / `V y`
// draw horizontal / vertical lines, `A ...` draws an arc, `C ...` a curve and
// `Z` closes the shape. A dot is a line of length 0.01 (e.g. "M 6 6 H 6.01").
const paths = {
    // window and panel chrome
    "close": "M 2.5 2.5 L 9.5 9.5 M 9.5 2.5 L 2.5 9.5",
    "minimize": "M 2 6 H 10",
    "maximize": "M 2.5 2.5 H 9.5 V 9.5 H 2.5 Z",
    "restore": "M 2 4.5 H 7.5 V 10 H 2 Z M 4.5 4.5 V 2 H 10 V 7.5 H 7.5",
    "popout": "M 5 2 H 2 V 10 H 10 V 7 M 7 2 H 10 V 5 M 10 2 L 5.5 6.5",
    "menu": "M 2 3.5 H 10 M 2 6 H 10 M 2 8.5 H 10",
    "more": "M 2.5 6 H 2.51 M 6 6 H 6.01 M 9.5 6 H 9.51",
    "grip": "M 4.2 2.8 H 4.21 M 7.8 2.8 H 7.81 M 4.2 6 H 4.21 M 7.8 6 H 7.81 M 4.2 9.2 H 4.21 M 7.8 9.2 H 7.81",

    // direction
    "chevron-down": "M 2.5 4.5 L 6 8 L 9.5 4.5",
    "chevron-up": "M 2.5 7.5 L 6 4 L 9.5 7.5",
    "chevron-right": "M 4.5 2.5 L 8 6 L 4.5 9.5",
    "chevron-left": "M 7.5 2.5 L 4 6 L 7.5 9.5",
    "arrow-up": "M 6 10 V 2 M 2.5 5.5 L 6 2 L 9.5 5.5",
    "arrow-down": "M 6 2 V 10 M 2.5 6.5 L 6 10 L 9.5 6.5",
    "arrow-left": "M 10 6 H 2 M 5.5 2.5 L 2 6 L 5.5 9.5",
    "arrow-right": "M 2 6 H 10 M 6.5 2.5 L 10 6 L 6.5 9.5",

    // marks
    "check": "M 2.5 6.3 L 5 8.8 L 9.5 3.4",
    "dash": "M 3 6 H 9",
    "plus": "M 6 2.5 V 9.5 M 2.5 6 H 9.5",
    "minus": "M 2.5 6 H 9.5",

    // editing
    "undo": "M 4.3 2.2 L 1.8 4.7 L 4.3 7.2 M 1.8 4.7 H 7.4 A 2.6 2.6 0 0 1 7.4 9.9 H 5",
    "redo": "M 7.7 2.2 L 10.2 4.7 L 7.7 7.2 M 10.2 4.7 H 4.6 A 2.6 2.6 0 0 0 4.6 9.9 H 7",
    "reset": "M 2.6 6.4 A 3.4 3.4 0 1 0 3.6 3.6 M 2.4 1.9 V 3.9 H 4.4",
    "copy": "M 4.5 4.5 H 10 V 10 H 4.5 Z M 2 7.5 V 2 H 7.5",
    "trash": "M 2.2 3.5 H 9.8 M 4.8 3.5 V 2.2 H 7.2 V 3.5 M 3.3 3.5 L 3.8 10 H 8.2 L 8.7 3.5 M 5.2 5.5 V 8 M 6.8 5.5 V 8",
    "link": "M 5 3.6 H 3.9 A 2.4 2.4 0 0 0 3.9 8.4 H 5 M 7 3.6 H 8.1 A 2.4 2.4 0 0 1 8.1 8.4 H 7 M 4.4 6 H 7.6",
    "unlink": "M 4.6 3.6 H 3.9 A 2.4 2.4 0 0 0 3.9 8.4 H 4.6 M 7.4 3.6 H 8.1 A 2.4 2.4 0 0 1 8.1 8.4 H 7.4",
    "search": "M 2 5.2 A 3.2 3.2 0 1 0 8.4 5.2 A 3.2 3.2 0 1 0 2 5.2 M 7.6 7.6 L 10 10",
    "filter": "M 1.8 2.6 H 10.2 L 7.1 6.4 V 9.9 L 4.9 8.9 V 6.4 Z",
    "settings": "M 2 3.6 H 10 M 2 8.4 H 10 M 4.2 2.3 V 4.9 M 7.8 7.1 V 9.7",

    // state
    "eye": "M 1.2 6 C 2.6 3.7 4.2 2.7 6 2.7 C 7.8 2.7 9.4 3.7 10.8 6 C 9.4 8.3 7.8 9.3 6 9.3 C 4.2 9.3 2.6 8.3 1.2 6 Z"
         + " M 4.6 6 A 1.4 1.4 0 1 0 7.4 6 A 1.4 1.4 0 1 0 4.6 6",
    "eye-off": "M 3.4 3.5 C 2.6 4.1 1.9 4.9 1.2 6 C 2.6 8.3 4.2 9.3 6 9.3 C 6.8 9.3 7.6 9.1 8.3 8.7"
             + " M 5.2 2.8 C 5.5 2.7 5.7 2.7 6 2.7 C 7.8 2.7 9.4 3.7 10.8 6 C 10.5 6.5 10.2 6.9 9.9 7.3 M 2.2 2 L 9.8 10",
    "lock": "M 2.8 5.5 H 9.2 V 10.2 H 2.8 Z M 4.2 5.5 V 4 A 1.8 1.8 0 0 1 7.8 4 V 5.5",
    "unlock": "M 2.8 5.5 H 9.2 V 10.2 H 2.8 Z M 4.2 5.5 V 4 A 1.8 1.8 0 0 1 7.6 3.1",
    "info": "M 1.5 6 A 4.5 4.5 0 1 0 10.5 6 A 4.5 4.5 0 1 0 1.5 6 M 6 5.6 V 8.4 M 6 3.7 H 6.01",
    "help": "M 1.5 6 A 4.5 4.5 0 1 0 10.5 6 A 4.5 4.5 0 1 0 1.5 6 M 4.7 4.8 A 1.35 1.35 0 1 1 6 6.2 V 6.9 M 6 8.6 H 6.01",
    "warning": "M 6 1.8 L 10.6 9.8 H 1.4 Z M 6 5 V 7.2 M 6 8.5 H 6.01",

    // things
    "play": "M 3.5 2.2 L 9.8 6 L 3.5 9.8 Z",
    "pause": "M 4 2.5 V 9.5 M 8 2.5 V 9.5",
    "stop": "M 3 3 H 9 V 9 H 3 Z",
    "calendar": "M 2 3.5 H 10 V 10 H 2 Z M 2 5.7 H 10 M 4.2 2 V 4 M 7.8 2 V 4",
    "folder": "M 1.8 3 H 5 L 6 4.2 H 10.2 V 9.6 H 1.8 Z",
    "file": "M 3 1.8 H 7 L 9.5 4.3 V 10.2 H 3 Z M 7 1.8 V 4.3 H 9.5",
    "grid": "M 2 2 H 10 V 10 H 2 Z M 6 2 V 10 M 2 6 H 10",
    "layers": "M 6 1.8 L 10.5 4.2 L 6 6.6 L 1.5 4.2 Z M 1.5 6.8 L 6 9.2 L 10.5 6.8"
};

// Glyphs made of dots need a heavier stroke to read at all. (Path data
// only: a glyph in markup says itself what is filled.)
const dotted = { "more": true, "grip": true };

// `hasOwnProperty.call(obj, name)` asks "does obj itself have this key?". A
// plain `obj[name]` would also find built-in names such as "toString".
function has(table, name) {
    return Object.prototype.hasOwnProperty.call(table, name);
}

// What an Icon draws: one path stroked and one filled, on a grid of `grid`
// units. `dots`: path data in which dots need the heavier stroke.
const nothing = { stroke: "", fill: "", grid: 12, dots: false };

// Every glyph converted so far, by grid and source: { stroke, fill, grid,
// dots }, or null for one that was refused.
const converted = {};

// Quilt's own glyphs, by name, as they are drawn.
const quiltGlyphs = {};

function quiltGlyph(name) {
    if (!has(paths, name))
        return nothing;
    if (!has(quiltGlyphs, name))
        quiltGlyphs[name] = convert(paths[name], 12, name);
    return quiltGlyphs[name];
}

// What each theme's Typography (`type`) draws: its icons and grid, its
// glyphs by name as Icons ask for them, and the list of names. Kept until
// its icons or grid change (its revision counts both). Icons re-ask on every
// theme change, so this is what keeps a mode switch cheap.
//
// It is kept in the type itself, as { revision, icons, grid, glyphs, names },
// and goes when the type does. Not in a WeakMap: in Qt 6.12 the garbage
// collector can free what one still holds, and the next lookup crashes.

function themeOf(type) {
    // Reading the revision also makes the binding that called follow the
    // type's icons.
    const revision = type._iconsRevision;
    const cache = type._iconCache;
    let theme = cache.theme;
    if (!theme || theme.revision !== revision) {
        theme = { revision: revision, icons: type.icons, grid: type.iconGrid > 0 ? type.iconGrid : 12,
                  glyphs: {}, names: null };
        cache.theme = theme;
    }
    return theme;
}

// The glyph an Icon draws for `name` under a theme's Typography (`type`):
// the theme's own drawing of it (path data or markup on its grid), if it
// has one Quilt can draw; otherwise Quilt's. Converted once and shared.
function glyph(name, type) {
    if (!type)
        return quiltGlyph(name);
    const theme = themeOf(type);
    if (!has(theme.glyphs, name)) {
        const own = has(theme.icons, name) ? theme.icons[name] : "";
        // A refused drawing (warned about once) gives way to Quilt's.
        theme.glyphs[name] = (own && convert(own, theme.grid, name)) || quiltGlyph(name);
    }
    return theme.glyphs[name];
}

// A glyph from an Icon's own `path`: path data on the 12-unit grid, used as
// it is (not kept: an application's paths may be made on the fly).
function custom(path) {
    return { stroke: path, fill: "", grid: 12, dots: false };
}

// The names of every glyph: Quilt's, then those only the theme draws. Made
// once for each theme and shared (frozen: it can't be changed by accident).
const quiltNames = Object.freeze(Object.keys(paths));

function names(type) {
    if (!type)
        return quiltNames;
    const theme = themeOf(type);
    if (!theme.names) {
        const own = Object.keys(theme.icons).filter(name => !has(paths, name));
        theme.names = own.length > 0 ? Object.freeze(quiltNames.concat(own)) : quiltNames;
    }
    return theme.names;
}

// ---- Conversion ---------------------------------------------------------

function convert(source, grid, name) {
    const key = grid + " " + source;
    if (has(converted, key))
        return converted[key];
    let result = null;
    const text = String(source).trim();
    if (text.charAt(0) !== "<") {
        result = { stroke: text, fill: "", grid: grid, dots: has(dotted, name) };
    } else {
        const shapes = fromMarkup(text);
        if (typeof shapes === "string")
            console.warn("Quilt: the icon \"" + name + "\" can't be drawn: " + shapes);
        else
            result = { stroke: shapes.stroke, fill: shapes.fill, grid: grid, dots: false };
    }
    converted[key] = result;
    return result;
}

// The shapes markup may hold, and the attributes each may have besides
// `fill` and `stroke`.
const shapeAttributes = {
    "path": ["d"],
    "circle": ["cx", "cy", "r"],
    "ellipse": ["cx", "cy", "rx", "ry"],
    "rect": ["x", "y", "width", "height", "rx", "ry"],
    "line": ["x1", "y1", "x2", "y2"],
    "polyline": ["points"],
    "polygon": ["points"]
};

// Markup -> { stroke, fill }: the path data of the shapes that are
// stroked, and of those that are filled. Or a string: why it was refused.
//
// Each shape is stroked unless it says stroke="none", and filled when it
// says fill="currentColor". Nothing else is accepted (a transform, a
// gradient, a colour of its own, a group): every glyph takes its icon's
// colour and nothing more.
function fromMarkup(text) {
    // A comment, a closing tag (1: its name), or an opening or self-closing
    // tag (2: its name, 3: its attributes, 4: "/" when it closes itself).
    const tags = /<!--[\s\S]*?-->|<\/\s*([A-Za-z][\w:-]*)\s*>|<([A-Za-z][\w:-]*)((?:\s+[^\s=\/>]+\s*=\s*(?:"[^"]*"|'[^']*'))*)\s*(\/?)>/g;
    const stroke = [], fill = [];
    let open = "", at = 0, m;
    while ((m = tags.exec(text)) !== null) {
        const between = text.slice(at, m.index).trim();
        if (between !== "")
            return "unexpected \"" + between + "\"";
        at = tags.lastIndex;
        if (m[1] !== undefined) {
            if (m[1] !== open)
                return "</" + m[1] + "> closes nothing";
            open = "";
        } else if (m[2] !== undefined) {
            if (open !== "")
                return "<" + m[2] + "> inside <" + open + ">";
            const shape = shapeOf(m[2], m[3]);
            if (typeof shape === "string")
                return shape;
            if (shape.path !== "") {
                if (shape.stroked)
                    stroke.push(shape.path);
                if (shape.filled)
                    fill.push(shape.path);
            }
            if (m[4] !== "/")
                open = m[2];
        }
    }
    const rest = text.slice(at).trim();
    if (rest !== "")
        return "unexpected \"" + rest + "\"";
    if (open !== "")
        return "<" + open + "> is never closed";
    return { stroke: stroke.join(" "), fill: fill.join(" ") };
}

// One element -> { path, stroked, filled }, or why it was refused.
function shapeOf(tag, attributeText) {
    if (!has(shapeAttributes, tag))
        return "<" + tag + "> isn't a shape Quilt draws (path, circle, ellipse, rect, line, polyline, polygon)";
    const allowed = shapeAttributes[tag];
    const a = {};
    const pairs = /([^\s=\/>]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g;
    let p;
    while ((p = pairs.exec(attributeText)) !== null) {
        const key = p[1], value = (p[2] !== undefined ? p[2] : p[3]).trim();
        if (key === "fill" || key === "stroke") {
            if (value !== "currentColor" && value !== "none")
                return key + "=\"" + value + "\": a glyph takes its icon's colour (currentColor or none)";
        } else if (allowed.indexOf(key) < 0) {
            return "<" + tag + "> can't have " + key;
        }
        a[key] = value;
    }
    const shape = { path: "", stroked: a.stroke !== "none", filled: a.fill === "currentColor" };

    // A number attribute; a missing one is `fallback`. NaN: not a number.
    const num = (key, fallback) => {
        if (a[key] === undefined)
            return fallback;
        return /^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$/.test(a[key]) ? Number(a[key]) : NaN;
    };
    const bad = values => {
        for (const key of Object.keys(values))
            if (isNaN(values[key]))
                return tag + " " + key + "=\"" + a[key] + "\" isn't a number";
        return "";
    };

    if (tag === "path") {
        const d = (a.d || "").trim();
        if (!/^[MmZzLlHhVvCcSsQqTtAa0-9eE.,+\-\s]*$/.test(d))
            return "path d=\"" + d + "\" isn't path data";
        if (d === "")
            return shape;
        if (d.charAt(0) !== "M" && d.charAt(0) !== "m")
            return "path d=\"" + d + "\" must start with a move (M or m)";
        // Joined to other shapes, a leading relative move would start from where
        // the last one ended; from the origin, it means what it says.
        shape.path = d.charAt(0) === "m" ? "M 0 0 " + d : d;
    } else if (tag === "circle" || tag === "ellipse") {
        const v = { cx: num("cx", 0), cy: num("cy", 0) };
        if (tag === "circle") {
            v.r = num("r", 0);
        } else {
            // One radius given: the other is the same (SVG's "auto").
            v.rx = num("rx", a.ry !== undefined ? num("ry", 0) : 0);
            v.ry = num("ry", a.rx !== undefined ? v.rx : 0);
        }
        const why = bad(v);
        if (why !== "")
            return why;
        const rx = tag === "circle" ? v.r : v.rx, ry = tag === "circle" ? v.r : v.ry;
        if (rx <= 0 || ry <= 0)
            return shape;   // SVG draws nothing
        // Four quarter arcs, clockwise from the right, as SVG draws one.
        const arc = (x, y) => "A " + f(rx) + " " + f(ry) + " 0 0 1 " + f(x) + " " + f(y);
        shape.path = "M " + f(v.cx + rx) + " " + f(v.cy) + " " + arc(v.cx, v.cy + ry) + " "
                   + arc(v.cx - rx, v.cy) + " " + arc(v.cx, v.cy - ry) + " " + arc(v.cx + rx, v.cy) + " Z";
    } else if (tag === "rect") {
        const v = { x: num("x", 0), y: num("y", 0), width: num("width", 0), height: num("height", 0) };
        v.rx = num("rx", a.ry !== undefined ? num("ry", 0) : 0);
        v.ry = num("ry", a.rx !== undefined ? v.rx : 0);
        const why = bad(v);
        if (why !== "")
            return why;
        if (v.width <= 0 || v.height <= 0)
            return shape;
        const rx = Math.min(Math.max(v.rx, 0), v.width / 2), ry = Math.min(Math.max(v.ry, 0), v.height / 2);
        const x0 = v.x, y0 = v.y, x1 = v.x + v.width, y1 = v.y + v.height;
        if (rx <= 0 || ry <= 0) {
            shape.path = "M " + f(x0) + " " + f(y0) + " H " + f(x1) + " V " + f(y1) + " H " + f(x0) + " Z";
        } else {
            const arc = (x, y) => " A " + f(rx) + " " + f(ry) + " 0 0 1 " + f(x) + " " + f(y);
            shape.path = "M " + f(x0 + rx) + " " + f(y0) + " H " + f(x1 - rx) + arc(x1, y0 + ry)
                       + " V " + f(y1 - ry) + arc(x1 - rx, y1) + " H " + f(x0 + rx) + arc(x0, y1 - ry)
                       + " V " + f(y0 + ry) + arc(x0 + rx, y0) + " Z";
        }
    } else if (tag === "line") {
        const v = { x1: num("x1", 0), y1: num("y1", 0), x2: num("x2", 0), y2: num("y2", 0) };
        const why = bad(v);
        if (why !== "")
            return why;
        shape.path = "M " + f(v.x1) + " " + f(v.y1) + " L " + f(v.x2) + " " + f(v.y2);
    } else {
        const list = (a.points || "").trim();
        const numbers = list === "" ? [] : list.split(/[\s,]+/);
        if (numbers.length % 2 !== 0 || numbers.some(n => !/^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$/.test(n)))
            return tag + " points=\"" + list + "\" isn't a list of x, y pairs";
        if (numbers.length < 4)
            return shape;
        let path = "M " + f(Number(numbers[0])) + " " + f(Number(numbers[1]));
        for (let i = 2; i < numbers.length; i += 2)
            path += " L " + f(Number(numbers[i])) + " " + f(Number(numbers[i + 1]));
        shape.path = tag === "polygon" ? path + " Z" : path;
    }
    return shape;
}

// A coordinate as path data, rounded so sums like 0.1 + 0.2 stay short.
function f(n) {
    return String(Math.round(n * 1e4) / 1e4);
}
