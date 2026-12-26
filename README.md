# Gates for KDE

**Gates** adds grouped, titled desktop icon areas to KDE Plasma 6 —
natively, inside `plasmashell`, with real Plasma desktop icons and widgets.

Created by **DoYouKnowMyNamePlz (Derp)**.

## Features

- **Gate panels** behind real Plasma desktop icons, with a title bar, translucent
  fill, accent border, and color choice.
- **Move and resize freely**
  - Drag a gate by its title bar; it snaps to Plasma's icon grid.
  - Resize from **any corner or edge** — top-left, top-right, bottom-left,
    bottom-right, plus the top, bottom, left, and right edges.
  - Corner resize squares stay hidden until you hover over the gate.
  - Sizes snap to whole columns and rows so icons always line up.
  - Or use the gate menu → **Resize…** for ±1 column/row.
- **Icons belong to their gate**
  - Drag icons from the desktop or between gates.
  - Icons lay out left → right, wrap down, and stay at the top of the gate.
  - Overflowing icons can be scrolled with the mouse wheel or the scroll actions.
  - Right-click a gate → **Add desktop icon…** to assign icons without dragging.
- **Gate menu** (right-click title bar or empty gate area):
  - Rename (inline editor)
  - Color palette
  - **Opacity…** — inline slider from **1% to 100%** with live preview
  - **Hide title / Show title** — clean titleless gate; the transparent title
    band still lets you drag or right-click the gate
  - Lock / unlock (locks gate position, resizing, and icon membership)
  - Resize ± column/row
  - Add desktop icon, Snap icons, Remove gate
- **Desktop menu**
  - New Gate, Snap icons into gates, Quick Hide/Show, Remove Gate
- **Quick Hide**: double-click empty desktop to hide/show all gates and icons;
  double-click again to bring them back.
- **Keeps Plasma native**: desktop widgets, panels, `.desktop` launching, KIO
  drag-and-drop, thumbnails, and existing `~/Desktop` files stay untouched.
- **No scattered icons**: Plasma's "Icons / Sort by" sorting is disabled while
  Gates is active so icons stay where they belong.

## Requirements

- KDE Plasma **6** (developed and tested on Plasma 6.8.4, Wayland, Qt 6.12.1)
- `kpackagetool6` (part of KDE Frameworks / Plasma)
- `python3` (used by the installer to update the Plasma config safely)

Works on Wayland and X11 sessions.

## Install

### From a GitHub checkout

```bash
git clone https://github.com/DoYouKnowMyNamePlz/gates-kde.git
cd gates-kde
./install.sh
```

### From a GitHub release archive

Download `gates-kde-0.2.0.tar.gz` from the Releases page, extract it, then:

```bash
tar -xzf gates-kde-0.2.0.tar.gz
cd gates-kde-0.2.0
./install.sh
```

`./install.sh` installs the KPackage into
`~/.local/share/plasma/plasmoids/com.github.DoYouKnowMyNamePlz.gates/`, switches
your desktop containment to Gates, and restarts `plasmashell`. Your previous
desktop containment config is backed up first.

### Manual / KDE Store package

The release also contains `com.github.DoYouKnowMyNamePlz.gates-0.2.0.kpackage.tar.gz`
(a KPackage archive containing `metadata.json` and `contents/`):

```bash
kpackagetool6 --type Plasma/Applet --install com.github.DoYouKnowMyNamePlz.gates-0.2.0.kpackage.tar.gz
./install.sh --activate
```

## Use

1. Right-click empty desktop → **New Gate** (a new gate appears in the middle).
2. Drag the **title bar** to move the gate; drag **any corner or edge** to resize.
3. Drag desktop icons into the gate, or right-click the gate → **Add desktop icon…**.
4. Right-click the gate title bar to rename, change color/opacity, hide/show the
   title, lock, resize, snap icons, or remove it.
5. Double-click empty desktop to Quick Hide; double-click again to show everything.

Optional: write an example layout with two starter gates:

```bash
python3 plasma-containment/configure-gates.py --starter --apply
```

This replaces the gate layout on your Gates containments with two grid-aligned
sample gates populated from `~/Desktop`.

## Revert / uninstall

```bash
./install.sh --deactivate   # restore the desktop containment backup, keep the package
./install.sh --uninstall    # deactivate if needed and remove the installed KPackage
./install.sh --status       # show package / activation / backup status
```

Other installer options:

```bash
./install.sh --install-only  # install or upgrade the KPackage only
./install.sh --activate      # switch desktop containment to Gates
```

Backups are stored at:

```text
~/.config/gates-kde/plasma-appletsrc.before-activation.backup
```

Gate data lives in Plasma's own config
(`~/.config/plasma-org.kde.plasma.desktop-appletsrc`) as `gatesJson`,
`gatesQuickHide`, and `gatesIconList` on the Gates containment.

## Build release archives

```bash
./package.sh
```

Creates in `dist/`:

- `gates-kde-0.2.0.tar.gz` — full source archive with `install.sh`
- `com.github.DoYouKnowMyNamePlz.gates-0.2.0.kpackage.tar.gz` — KPackage archive
  for `kpackagetool6` / KDE Store
- `SHA256SUMS`

## Project layout

```text
gates-kde/
├── install.sh                              # install / activate / revert / uninstall
├── package.sh                              # build release archives
├── LICENSE                                 # GPL-2.0-or-later
└── plasma-containment/
    ├── configure-gates.py                  # optional sample layout helper
    └── com.github.DoYouKnowMyNamePlz.gates/
        ├── metadata.json
        └── contents/
            ├── config/
            └── ui/                         # GateLayer.qml, main.qml, FolderView*.qml, ...
```

## Credits & license

- **Author:** DoYouKnowMyNamePlz (Derp)
- **License:** GPL-2.0-or-later (see [LICENSE](LICENSE))

Gates is derived from KDE Plasma's desktop containment and Folder View
(`org.kde.desktopcontainment`) and KDE's Plasma components. Upstream credits
include Sebastian Kügler, Marco Martin, Eike Hein, and KDE contributors. Gates
is an independent project and is not affiliated with or endorsed by KDE e.V.

## Notes / limitations

- Tested with Plasma 6.8.4 on Wayland; report issues with your Plasma/Qt version
  and steps to reproduce.
- Gate geometry is stored in Plasma grid cells. The starter helper uses example
  coordinates for a 1920×1080 desktop; gates created from the desktop menu adapt
  to the live grid automatically.
- Moving a gate updates its icon layout via Plasma's own positioner; locked
  gates reject movement/resizing and keep their assigned icons in place.
