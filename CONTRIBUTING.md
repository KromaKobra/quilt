# Contributing to Quilt

## Report a problem

Include the Qt version, operating system, window system, steps to reproduce,
expected result and actual result. A small change to [minimal.qml](examples/minimal.qml)
or a short recording can help reproduce an interaction bug.

## Find the code

| Area | Start here |
| --- | --- |
| Panel layout and dragging | [DockArea.qml](Quilt/DockArea.qml), [DockManager.qml](Quilt/DockManager.qml), [LayoutTree.js](Quilt/LayoutTree.js) |
| Controls and edit transactions | [Controls](Quilt/Controls/), [ValueEdit.qml](Quilt/Controls/ValueEdit.qml) |
| Expressions and dependencies | [ParameterSet.qml](Quilt/Params/ParameterSet.qml) |
| Rendering and themes | [Style](Quilt/Style/), [native engine](Quilt/Style/native/), [themes](themes/) |

## Test a change

Install the [build dependencies](README.md#try-it) and Qt Quick Test. From
the repository root in a POSIX shell, run the full suite or one test file.

```sh
./run-tests.sh
./run-tests.sh -input tests/tst_layout_tree.qml
```

The script builds the modules, runs `qmllint` and starts `qmltestrunner`
offscreen. If it cannot locate Qt, set `QT_BIN` to your Qt bin directory.
Use the closest [test suite](tests/) as a template for a regression test.

For UI changes, run the relevant [example](examples/README.md) after rebuilding.
Check dragging, keyboard focus, cancellation and undo for edits. For docking,
move a panel into another window and restore the layout. Check visual changes
in light and dark modes. [quiltshot](tools/quiltshot/) can capture scripted screenshots.

## Submit a pull request

Keep the change focused. Describe the problem, the fix and how you tested it.
Include before and after screenshots for visible changes when useful.
Update the relevant [guide or API reference](docs/README.md) when public
behaviour changes. For documentation changes, check links and run changed examples.
