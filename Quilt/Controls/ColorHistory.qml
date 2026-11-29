pragma Singleton
import QtQuick
import "ColorUtil.js" as ColorUtil

// The colours picked most recently, shared by every colour picker.
//
// A singleton, so every ColorField's picker shows the same recent colours.
QtObject {
    property var recent: []   // newest first
    property int limit: 12   // how many to keep

    // Puts `c` first, dropping any near-identical colour already in the list
    // and anything beyond `limit`. A new list is assigned (not changed in
    // place) so bindings on `recent` update.
    function add(c: color) {
        const rest = recent.filter(x => !ColorUtil.near(x, c));
        recent = [c].concat(rest).slice(0, limit);
    }
}
