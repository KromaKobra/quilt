"""Narration, scene order, and spoken forms of QML identifiers."""

SCENES = (
    ("intro", "Quilt", (
        ("Pull a panel out of an editor. Dock it on another screen. The work inside keeps going.", None),
        ("Meet Quilt, a Qt Quick toolkit for building panel-based desktop tools.", "Meet Quilt, a Cute Quick toolkit for building panel-based desktop tools."),
    )),
    ("docking", "Docking in action", (
        ("Drag a tab to the edge of a panel to split the space. The blue preview shows where it will land.", None),
        ("Drop in the center and it joins the stack as another tab.", None),
        ("Tear it off and you get a second docking area. You can dock more panels inside that window, too.", None),
    )),
    ("tree", "The layout tree", (
        ("Behind every window is a plain JavaScript tree. A split arranges children in a row or column. A leaf holds a stack of tabs.", None),
        ("Sibling weights share the available space. Dragging a divider changes those weights within the panels’ size limits.", None),
        ("One layout pass produces rectangles. One QML Repeater per area places the tab stacks at those rectangles.", "One layout pass produces rectangles. One Q M L repeater per area places the tab stacks at those rectangles."),
        ("Quilt saves the arrangement as readable JSON, including the layout of each pop-out.", "Quilt saves the arrangement as readable Jason, including the layout of each pop-out."),
    )),
    ("move", "How panels keep their state", (
        ("A shared DockManager tracks the panels and windows. Each window checks the drop in its own coordinates.", "A shared dock manager tracks the panels and windows. Each window checks the drop in its own coordinates."),
        ("Qt’s native drag and drop carries the gesture across windows, including on Wayland.", "Cute’s native drag and drop carries the gesture across windows, including on Wayland."),
        ("Once the drag ends, Quilt creates the destination stack if needed, reparents the same panel, then removes any empty source stack.", None),
        ("That’s why typed text, scroll position, and a running viewport can survive a move.", None),
    )),
    ("edit", "Application-owned edits", (
        ("The same separation applies to edits. Bind a NumberField to the app’s width. A drag sends proposed values through the edited signal.", "The same separation applies to edits. Bind a number field to the app’s width. A drag sends proposed values through the edited signal."),
        ("Here the app caps a request for two fifty at two forty. ValueEdit restores the original binding, so the field shows what the app accepted.", "Here the app caps a request for two fifty at two forty. Value Edit restores the original binding, so the field shows what the app accepted."),
        ("Edit started and edit finished bookend the gesture. The app can record one undo step for the whole drag.", None),
    )),
    ("params", "Linked values and selections", (
        ("For richer tools, the inspector can generate its rows from parameter objects.", None),
        ("The optional Quilt Params engine tracks expression dependencies, updates affected values in order, and detects cycles.", None),
        ("Select objects with different widths and their merged field shows a mixed value. Edit it once and both widths change.", None),
    )),
    ("start", "Your first Quilt window", (
        ("To try Quilt, open the minimal example from the repo root with Qt six point eight or newer.", "To try Quilt, open the minimal example from the repo root with Cute six point eight or newer."),
        ("In your own project, copy the Quilt folder and add its parent to the QML import path. Import the docking and controls modules.", "In your own project, copy the Quilt folder and add its parent to the Q M L import path. Import the docking and controls modules."),
        ("Put your existing views in DockPanels with stable IDs. Place them in a DockArea. Bind a field to your data and write back in onEdited.", "Put your existing views in dock panels with stable I Ds. Place them in a dock area. Bind a field to your data and write back in on edited."),
    )),
    ("outro", "Try the sandbox", (
        ("Quilt gives you reusable workspace and editing infrastructure. You bring the views, the data, and the rules.", None),
        ("Open the sandbox to try a second docking window, linked values, and undo in a working editor.", None),
    )),
)
