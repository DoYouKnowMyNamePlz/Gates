<img width="449" height="279" alt="Example" src="https://github.com/user-attachments/assets/bae4eb4b-b99e-4ecb-bb85-784a4723e206" />


**Gates for KDE**

Gates adds grouped, titled desktop icon areas to KDE Plasma 6, inside plasmashell, with real Plasma desktop icons and widgets.

Created by DoYouKnowMyNamePlz.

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

From a GitHub checkout:
git clone https://github.com/DoYouKnowMyNamePlz/gates-kde.git
cd gates-kde
./install.sh

From a release archive:
tar -xzf gates-kde-0.2.0.tar.gz
cd gates-kde-0.2.0
./install.sh

./install.sh installs the KPackage, switches your desktop containment to Gates, and restarts plasmashell. Your previous desktop config is backed up first.

Manual / KDE Store package:
kpackagetool6 --type Plasma/Applet --install com.github.DoYouKnowMyNamePlz.gates-0.2.0.kpackage.tar.gz
./install.sh --activate

**How to Use**
1. Right click empty desktop → New Gate.
2. Drag the title bar to move, drag any corner or edge to resize.
3. Drag desktop icons into the gate, or right click the gate → Add desktop icon
4. Right click the gate title bar to rename, change color/opacity, hide/show the title, lock, resize, snap icons, or remove it.
5. Double click empty desktop to Quick Hide; double-click again to show everything.

Optional starter layout:
python3 plasma-containment/configure-gates.py --starter --apply

Revert / uninstall
./install.sh --deactivate   # restore desktop containment backup
./install.sh --uninstall    # deactivate and remove the installed KPackage
./install.sh --status       # show package / activation / backup status

Backups are stored at:
~/.config/gates-kde/plasma-appletsrc.before-activation.backup

Gate data lives in Plasma's own config (~/.config/plasma-org.kde.plasma.desktop-appletsrc).

Build release archives
./package.sh

Creates in dist/:
- gates-kde-0.2.0.tar.gz — full source archive
- com.github.DoYouKnowMyNamePlz.gates-0.2.0.kpackage.tar.gz — KPackage archive
- SHA256SUMS

**Credits & license**
- Author: DoYouKnowMyNamePlz
- License: GPL-2.0-or-later

***Gates is derived from KDE Plasma's desktop containment and Folder View. It is an independent project and is not affiliated with or endorsed by KDE e.V.***

**Notes / limitations**
- Tested with Plasma 6.8.4 on Wayland.
- Moving a gate updates its icon layout via Plasma's own positioner, locked gates reject movement/resizing.
