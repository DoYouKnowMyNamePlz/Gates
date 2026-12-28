<p align="center">
  <img src="Icon.png" width="160" alt="Gates for KDE icon">
</p>

<h1 align="center">Gates for KDE</h1>

<p align="center">
  <a href="https://store.kde.org/p/2385456/"><img src="https://img.shields.io/badge/KDE%20Store-Download%20Gates%20for%20KDE-1d99f3?style=for-the-badge" alt="Download Gates for KDE on KDE Store"></a>
  <a href="https://github.com/DoYouKnowMyNamePlz/Gates/releases/latest"><img src="https://img.shields.io/badge/GitHub-Releases-181717?style=for-the-badge&logo=github&logoColor=white" alt="GitHub Releases"></a>
</p>

Gates adds grouped, titled desktop icon areas to KDE Plasma 6, inside plasmashell, with real Plasma desktop icons and widgets.

Created by DoYouKnowMyNamePlz (Derp).

**Demos**

<img width="1142" height="606" alt="Color and opacity demo" src="ColorAndOpacity.gif" />

<img width="1093" height="570" alt="Double click demo" src="DoubleClick.gif" />

<img width="1369" height="948" alt="Gate creation demo" src="Creation.gif" />

**Features**
- Gate panels behind real Plasma desktop icons, with a title bar, translucent fill, accent border, and color choice.
- Move and resize freely
  - Drag a gate by its title bar; it snaps to Plasma's icon grid.
  - Resize from any corner or edge.
  - Sizes snap to whole columns and rows so icons line up.
  - Use the gate menu → Resize… for ±1 column/row.

**Icons belong to their gate**
  - Drag icons from the desktop or between gates.
  - Icons lay out left → right, wrap down, and stay at the top of the gate.
  - Right click a gate → "Add desktop icon" to assign icons without dragging.

**Gate menu (right click title bar or empty gate area)**
  - Rename
  - Color palette
  - Opacity from 1% to 100%
  - Hide title / Show title
  - Lock / unlock
  - Resize ± column/row
  - Add desktop icon, Snap icons, Remove gate

**Desktop menu**
  - New Gate, Snap icons into gates, Quick Hide/Show, Remove Gate
  - Quick Hide: double click empty desktop to hide/show all gates and icons.
  - Keeps Plasma native: widgets, panels, .desktop launching, KIO drag and drop, thumbnails, and existing ~/Desktop files stay untouched.


**Requirements**
- KDE Plasma 6 (tested on Plasma 6.8.4, Wayland, Qt 6.12.1)
- kpackagetool6
- python3

**Works on Wayland and X11.**

**Install**

**KDE Store:** [Get Gates for KDE](https://store.kde.org/p/2385456/)

From a GitHub checkout:
```bash
git clone https://github.com/DoYouKnowMyNamePlz/Gates.git
cd Gates
./install.sh
```

From a release archive:
```bash
tar -xzf gates-kde-0.2.2.tar.gz
cd gates-kde-0.2.2
./install.sh
```

`./install.sh` installs the KPackage, switches your desktop containment to Gates, and restarts plasmashell. Your previous desktop config is backed up first.

Manual KPackage install (run from the extracted source archive):
```bash
kpackagetool6 --type Plasma/Applet --install com.github.DoYouKnowMyNamePlz.gates-0.2.2.kpackage.tar.gz
./install.sh --activate
```

**How to Use**
1. Right click empty desktop → New Gate.
2. Drag the title bar to move, drag any corner or edge to resize.
3. Drag desktop icons into the gate, or right click the gate → Add desktop icon
4. Right click the gate title bar to rename, change color/opacity, hide/show the title, lock, resize, snap icons, or remove it.
5. Double click empty desktop to Quick Hide; double-click again to show everything.

Optional starter layout:
```bash
python3 plasma-containment/configure-gates.py --starter --apply
```

Revert / uninstall:
```bash
./install.sh --deactivate   # restore desktop containment backup
./install.sh --uninstall    # deactivate and remove the installed KPackage
./install.sh --status       # show package / activation / backup status
```

Backups are stored at:
```
~/.config/gates-kde/plasma-appletsrc.before-activation.backup
```

Gate data lives in Plasma's own config (`~/.config/plasma-org.kde.plasma.desktop-appletsrc`).

Build release archives:
```bash
./package.sh
```

Creates in `dist/`:
- `gates-kde-0.2.2.tar.gz` — full source archive
- `com.github.DoYouKnowMyNamePlz.gates-0.2.2.kpackage.tar.gz` — KPackage archive
- `SHA256SUMS`

**Credits & license**
- Author: DoYouKnowMyNamePlz (Derp)
- License: GPL-2.0-or-later

***Gates is derived from KDE Plasma's desktop containment and Folder View. It is an independent project and is not affiliated with or endorsed by KDE e.V.***

**Notes / limitations**
- Tested with Plasma 6.8.4 on Wayland.
- Moving a gate updates its icon layout via Plasma's own positioner, locked gates reject movement/resizing.
