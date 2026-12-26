# Gates for KDE — Plasma containment package

`com.github.DoYouKnowMyNamePlz.gates/` is a Plasma 6 **Desktop Containment**
derived from `org.kde.desktopcontainment`. It draws Gates behind real Plasma
desktop icons so desktop files, launching, thumbnails, drag-and-drop, panels,
and desktop widgets remain native Plasma behaviour.

## Package contents

- `metadata.json` — KPackage metadata (`Plasma/Applet`, Desktop containment).
- `contents/config/main.xml` — settings keys:
  - `gatesJson`: gate geometry, title, color, opacity, lock, title visibility
    (`showTitle`), scroll row, icons.
  - `gatesQuickHide`: Quick Hide state.
  - `gatesIconList`: desktop entries used by **Add desktop icon…**.
- `contents/ui/GateLayer.qml` — gate geometry, membership, snapping, menus,
  inline rename, opacity slider, wheel scrolling, corner/edge resizing.
- `contents/ui/main.qml` — containment root, background + chrome layers,
  desktop context actions, Quick Hide.
- `contents/ui/FolderView.qml`, `FolderViewLayer.qml`,
  `FolderItemDelegate.qml` — Folder View integration with the top title-band
  inset, free icon positioning (`sortMode = -1`), Quick Hide and overflow
  delegate hiding.

## Install

From the repository root:

```bash
./install.sh
```

Or manually:

```bash
kpackagetool6 --type Plasma/Applet --install \
  plasma-containment/com.github.DoYouKnowMyNamePlz.gates
./install.sh --activate
```

The package is installed to
`~/.local/share/plasma/plasmoids/com.github.DoYouKnowMyNamePlz.gates/`.

## Geometry notes

- `x/y/w/h` in `gatesJson` describe the grid-aligned **icon area**.
- The 28px title bar is drawn above it at `y - 28`.
- Plasma's desktop grid reserves a 28px top band (`gateTitleBand` /
  `gateTitleHeight`) so row-0 gates can still show their title bar at the top
  of the desktop.
- Gate icons are laid out by Plasma's own `Folder.Positioner`; overflow icons
  are parked in free cells and hidden by `FolderItemDelegate` until scrolled
  into view.
- Resize handles exist on all four corners and all four edges. Corner squares
  fade in only while hovering a gate; resizing snaps back to whole grid
  columns/rows on release.
- `showTitle: false` hides the title bar visuals for a gate; a transparent
  28px title band stays interactive so the gate can still be dragged or
  right-clicked.

## Author

DoYouKnowMyNamePlz (Derp). Derived from KDE Plasma's desktop containment and
Folder View; licensed GPL-2.0-or-later (see root `LICENSE`).
