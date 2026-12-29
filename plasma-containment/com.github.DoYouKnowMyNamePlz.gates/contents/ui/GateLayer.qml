/*
    Gates for KDE — Plasma 6 Desktop Containment gate layer.

    Used twice by main.qml:
      layerMode: "background"  (below AppletsLayout: draws panels behind icons)
      layerMode: "chrome"      (above AppletsLayout: title bars / resize grips /
                               menus / wheel scrolling; input-transparent elsewhere)

    x/y/w/h in gatesJson describe the grid-aligned ICON AREA; the title bar is
    drawn above it at y - titleH. Icon positions are driven by Plasma's own
    Folder.Positioner::move(). All icon membership/order changes live in
    gates[].icons; snapIcons() compacts them left->right, top->bottom and
    hides overflow icons (delegate visibility) while parking them in free
    cells; WheelHandler scrolls the visible window by one row.
    Prototype: GPL-2.0-or-later.
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.private.desktopcontainment.folder as Folder

Item {
    id: gateLayer

    property string layerMode: "background"
    property var view: null
    property bool quickHidden: Plasmoid.configuration.gatesQuickHide
    property var gates: []
    property bool snapping: false
    property bool snapScheduled: false
    property int renamingGate: -1
    property string renameDraft: ""
    property int opacityGate: -1
    property real opacityDraft: 0.22
    property int titleHeight: 28
    // Live drag reorder state (icons inside a gate shift while dragging).
    property bool liveDragActive: false
    property int liveDragGate: -1
    property var liveDragUrls: []
    property var liveDragOriginalIcons: null
    // Plasma's FolderModel populates asynchronously; bumping this revision
    // re-evaluates delegate overflow/scroll bindings once icons are available.
    property int modelRevision: 0

    function beginRename(index) {
        const f = gates[index];
        if (!f) return;
        closeOpacity();
        renameDraft = f.title || "Gate";
        renamingGate = index;
    }

    function commitRename() {
        const index = renamingGate;
        if (index < 0) return;
        renamingGate = -1;
        if (index >= gates.length) return;
        const text = String(renameDraft || "").trim();
        commitModel(index, { "title": text.length ? text : "Gate" });
    }

    function cancelRename() {
        renamingGate = -1;
    }

    function beginOpacity(index) {
        const f = gates[index];
        if (!f) return;
        renamingGate = -1;
        opacityDraft = Math.max(0.01, Math.min(1.0, Number(f.opacity ?? 0.22)));
        setOpacityPreview(index, opacityDraft);
        opacityGate = index;
    }

    function commitOpacity(index, value) {
        const v = Math.max(0.01, Math.min(1.0, Number(value) || 0.22));
        opacityDraft = v;
        commitModel(index, { "opacity": v });
        clearOpacityPreview(index);
    }

    function closeOpacity() {
        clearOpacityPreview(opacityGate);
        opacityGate = -1;
    }

    function setOpacityPreview(index, value) {
        if (!view) return;
        view.gateOpacityPreviewIndex = index;
        view.gateOpacityPreviewValue = value;
    }

    function clearOpacityPreview(index) {
        if (view && view.gateOpacityPreviewIndex === index) {
            view.gateOpacityPreviewIndex = -1;
        }
    }

    signal hiddenUrlsChanged(var hidden)

    readonly property int titleH: titleHeight
    readonly property int snapGrid: 8
    readonly property var gatePalette: ["#3daee9", "#27ae60", "#e67e22", "#9b59b6", "#e74c3c"]

    // Desktop icons are exposed by Plasma's FolderModel as `desktop:/Name`
    // URLs while drags/config may carry `file:///.../Desktop/Name` URLs.
    // Normalize both forms (and directory trailing slashes) to one identity.
    readonly property string desktopFileRoot: {
        let path = "";
        try {
            path = String(StandardPaths.writableLocation(StandardPaths.DesktopLocation) || "");
        } catch (e) {
            path = "";
        }
        if (!path) return "";
        let root = path.startsWith("file://") ? path : ("file://" + path);
        while (root.length > "file:///".length && root.endsWith("/")) root = root.slice(0, -1);
        return root;
    }

    function canonUrl(u) {
        if (u === undefined || u === null) return "";
        let s = String(u);
        try {
            s = decodeURIComponent(s);
        } catch (e) {}
        if (s.startsWith("desktop:/")) {
            let rel = s.slice("desktop:/".length);
            while (rel.endsWith("/")) rel = rel.slice(0, -1);
            return "desktop:/" + rel;
        }
        const root = desktopFileRoot;
        if (root && (s === root || s.startsWith(root + "/"))) {
            let rel = s.slice(root.length);
            while (rel.startsWith("/")) rel = rel.slice(1);
            while (rel.endsWith("/")) rel = rel.slice(0, -1);
            return "desktop:/" + rel;
        }
        if (s.startsWith("file://") && s.length > "file:///".length) {
            while (s.endsWith("/")) s = s.slice(0, -1);
        }
        return s;
    }

    function sameUrl(a, b) {
        return canonUrl(a) === canonUrl(b);
    }

    function gateHasIcon(f, u) {
        if (!f || !f.icons) return false;
        for (let i = 0; i < f.icons.length; ++i) {
            if (sameUrl(f.icons[i], u)) return true;
        }
        return false;
    }

    function save() {
        Plasmoid.configuration.gatesJson = JSON.stringify(gates);
        Plasmoid.configuration.gatesQuickHide = quickHidden;
    }

    function normalizeGateGeometry(cw, ch) {
        const useCw = cw > 0 ? cw : 112;
        const useCh = ch > 0 ? ch : 123;
        const inset = titleH;
        let changed = false;
        for (let i = 0; i < gates.length; ++i) {
            const f = gates[i];
            if (!f) continue;
            if (Object.prototype.hasOwnProperty.call(f, "collapsed")) {
                // Roll-up was removed; drop legacy keys.
                delete f.collapsed;
                changed = true;
            }
            const x = Number(f.x) || 0;
            const y = Number(f.y) || 0;
            let nx = Math.round(x / useCw) * useCw;
            if (nx < 0) nx = 0;
            // Gate y is the top of the icon area, which starts after the
            // title-bar band; the title bar sits above it at y - titleH.
            let row = Math.round((y - inset) / useCh);
            if (!isFinite(row)) row = 0;
            row = Math.max(0, row);
            if (height > 0 && f.h > 0) {
                const maxRow = Math.max(0, Math.floor((height - Number(f.h) - inset) / useCh));
                if (row > maxRow) row = maxRow;
            }
            const ny = inset + row * useCh;
            if (nx !== x) { f.x = nx; changed = true; }
            if (ny !== y) { f.y = ny; changed = true; }
        }
        if (changed) gates = gates;
        return changed;
    }

    function load() {
        try {
            const parsed = JSON.parse(Plasmoid.configuration.gatesJson || "[]");
            gates = Array.isArray(parsed) ? parsed : [];
        } catch (e) {
            gates = [];
        }
        normalizeGateGeometry(view ? view.cellWidth : 112, view ? view.cellHeight : 123);
    }

    function toggleQuickHide() {
        quickHidden = !quickHidden;
        save();
    }

    function addGate(x, y, w, h, title) {
        const cw = view ? view.cellWidth : 112;
        const ch = view ? view.cellHeight : 123;
        const inset = titleH;
        const row = Math.max(0, Math.round(((Number(y) || 0) - inset) / ch));
        const rect = {
            id: "f" + Date.now(),
            title: title || ("Gate " + (gates.length + 1)),
            x: Math.round(Math.max(0, Number(x) || 0) / cw) * cw,
            y: Math.max(0, row) * ch + inset,
            w: Math.max(cw * 2, Math.round((Number(w) || 0) / cw) * cw),
            h: Math.max(ch * 2, Math.round((Number(h) || 0) / ch) * ch),
            color: gatePalette[gates.length % gatePalette.length],
            opacity: 0.22,
            locked: false,
            showTitle: true,
            scrollRow: 0,
            icons: []
        };
        rect.x = Math.min(rect.x, Math.max(0, width - rect.w));
        const maxRow = Math.max(0, Math.floor((height - rect.h - inset) / ch));
        rect.y = Math.min(Math.max(0, row), maxRow) * ch + inset;
        gates.push(rect);
        save();
        return rect;
    }

    function removeGate(index) {
        if (index >= 0 && index < gates.length) {
            gates.splice(index, 1);
            save();
            scheduleSnap();
        }
    }

    function commitModel(index, changes) {
        const item = gates[index];
        if (!item) return;
        for (const key in changes) item[key] = changes[key];
        gates = gates;
        save();
    }

    function gateAt(x, y) {
        for (let i = gates.length - 1; i >= 0; --i) {
            const f = gates[i];
            const bottom = f.y + f.h;
            if (x >= f.x && x <= f.x + f.w && y >= f.y - titleH && y <= bottom) {
                return i;
            }
        }
        return -1;
    }

    function geomFor(f) {
        const cw = view ? view.cellWidth : 112;
        const ch = view ? view.cellHeight : 123;
        const pos = view ? view.positioner : null;
        const perStripe = (pos && pos.perStripe > 0) ? pos.perStripe : Math.max(1, Math.floor(width / cw));
        const col0 = Math.max(0, Math.ceil(f.x / cw));
        const col1 = Math.min(perStripe - 1, Math.floor((f.x + f.w) / cw) - 1);
        const row0 = Math.max(0, Math.ceil((f.y - titleH) / ch));
        const row1 = Math.floor((f.y + f.h - titleH) / ch) - 1;
        const cols = Math.max(0, col1 - col0 + 1);
        const rows = Math.max(0, row1 - row0 + 1);
        const slots = [];
        if (cols > 0 && rows > 0) {
            for (let r = row0; r <= row1; ++r) {
                for (let c = col0; c <= col1; ++c) {
                    slots.push(r * perStripe + c);
                }
            }
        }
        return { cw: cw, ch: ch, perStripe: perStripe, cols: cols, rows: rows, slots: slots };
    }

    function validIconCount(f) {
        const pos = view ? view.positioner : null;
        const list = f && f.icons ? f.icons : [];
        if (!pos) return list.length;
        let n = 0;
        for (let i = 0; i < list.length; ++i) {
            if (pos.indexForUrl(list[i]) !== -1) n++;
        }
        return n;
    }

    function hasScrollFor(f) {
        const g = geomFor(f);
        if (!g.cols || !g.rows) return false;
        return validIconCount(f) > g.cols * g.rows;
    }

    function maxScrollRowFor(f) {
        const g = geomFor(f);
        if (!g.cols || !g.rows) return 0;
        const n = validIconCount(f);
        return Math.max(0, Math.ceil(n / g.cols) - g.rows);
    }

    function scheduleSnap() {
        if (layerMode !== "chrome" || snapScheduled) return;
        snapScheduled = true;
        Qt.callLater(() => {
            snapScheduled = false;
            snapIcons();
        });
    }

    function scrollGate(index, deltaRows) {
        const f = gates[index];
        if (!f || !deltaRows) return;
        const maxScroll = maxScrollRowFor(f);
        const cur = Math.max(0, Math.min(Number(f.scrollRow) || 0, maxScroll));
        const next = Math.max(0, Math.min(maxScroll, cur + deltaRows));
        if (next === cur) return;
        commitModel(index, { "scrollRow": next });
        scheduleSnap();
    }

    /** Called after Plasma's native DnD moved icons; x/y are dropArea coords.
     *  resolvedTarget is the gate index already resolved by main.qml (which
     *  also considers Plasma's snapped target cell), or -1 for the desktop. */
    function assignDroppedIcons(urls, x, y, resolvedTarget) {
        let target = (resolvedTarget === undefined || resolvedTarget === null)
            ? gateAt(x, y) : Number(resolvedTarget);
        if (target < 0 || target >= gates.length) target = -1;

        const keys = [];
        const seenInput = {};
        for (let i = 0; i < urls.length; ++i) {
            const k = String(urls[i]);
            const id = canonUrl(k);
            if (!seenInput[id]) {
                seenInput[id] = true;
                keys.push(k);
            }
        }
        const keyCanon = {};
        for (let i = 0; i < keys.length; ++i) keyCanon[canonUrl(keys[i])] = true;

        const pos = view ? view.positioner : null;
        const targetGate = target >= 0 ? gates[target] : null;
        const wasInTarget = {};
        if (targetGate) {
            const old = targetGate.icons || [];
            for (let i = 0; i < keys.length; ++i) {
                if (old.some(k => sameUrl(k, keys[i]))) wasInTarget[canonUrl(keys[i])] = true;
            }
        }

        // Remove the dragged icons from every gate first.
        for (let fi = 0; fi < gates.length; ++fi) {
            const list = gates[fi].icons || [];
            gates[fi].icons = list.filter(k => !keyCanon[canonUrl(k)]);
        }

        if (targetGate) {
            const f = targetGate;
            let list = f.icons || [];
            const addKeys = keys.filter(k => !list.some(u => sameUrl(u, k)));

            if (f.locked) {
                // Locked gates keep existing order/positions; new members are
                // appended at the end (ordered by their dropped cells if any).
                let ordered = addKeys.slice();
                if (pos) {
                    ordered.sort((a, b) => {
                        const ca = pos.indexForUrl(a);
                        const cb = pos.indexForUrl(b);
                        if (ca === -1 && cb === -1) return 0;
                        if (ca === -1) return 1;
                        if (cb === -1) return -1;
                        return ca - cb;
                    });
                }
                for (let i = 0; i < ordered.length; ++i) list.push(ordered[i]);
            } else if (pos) {
                const g = geomFor(f);
                const capacity = g.cols * g.rows;
                const all = list.concat(addKeys);
                const validCount = all.filter(k => pos.indexForUrl(k) !== -1).length;

                if (!(validCount > capacity && g.cols > 0 && g.rows > 0)) {
                    // No overflow: order by current spatial cells (row-major),
                    // so dropping at a position is preserved.
                    all.sort((a, b) => {
                        const ca = pos.indexForUrl(a);
                        const cb = pos.indexForUrl(b);
                        if (ca === -1 && cb === -1) return 0;
                        if (ca === -1) return 1;
                        if (cb === -1) return -1;
                        return ca - cb;
                    });
                    list = all;
                } else {
                    // Overflow: keep the logical order and only splice the
                    // currently visible window according to the new cells.
                    const slotIndex = {};
                    for (let si = 0; si < g.slots.length; ++si) slotIndex[g.slots[si]] = si;
                    const cols = Math.max(1, g.cols);
                    const rows = Math.max(1, g.rows);
                    const maxScroll = Math.max(0, Math.ceil(validCount / cols) - rows);
                    const hadNew = keys.some(k => !wasInTarget[canonUrl(k)]);
                    const oldScroll = Math.max(0, Number(f.scrollRow) || 0);
                    const srow = hadNew ? maxScroll : Math.min(oldScroll, maxScroll);
                    const startIdx = Math.min(srow * cols, list.length);

                    const isVisible = u => {
                        const c = pos.indexForUrl(u);
                        return c !== -1 && slotIndex[c] !== undefined;
                    };
                    // `list` (remaining non-dragged icons) is still in logical
                    // order: prefix (rows above the window), visible row(s),
                    // suffix (rows below / hidden). Remove visible ones from
                    // the tail, re-sort the visible window spatially, then
                    // splice it back between prefix and suffix.
                    const prefix = list.slice(0, startIdx);
                    const rest = list.slice(startIdx);
                    const visibleRest = rest.filter(isVisible);
                    const visSet = {};
                    for (let i = 0; i < visibleRest.length; ++i) visSet[canonUrl(visibleRest[i])] = true;
                    const suffix = rest.filter(u => !visSet[canonUrl(u)]);

                    const visibleKeys = addKeys.filter(isVisible);
                    const win = visibleRest.concat(visibleKeys);
                    win.sort((a, b) => {
                        const ia = slotIndex[pos.indexForUrl(a)];
                        const ib = slotIndex[pos.indexForUrl(b)];
                        return (ia === undefined ? 1e9 : ia) - (ib === undefined ? 1e9 : ib);
                    });
                    const hiddenKeys = addKeys.filter(k => !isVisible(k));
                    list = prefix.concat(win, suffix, hiddenKeys);
                    f.scrollRow = srow;
                }
            } else {
                for (let i = 0; i < addKeys.length; ++i) list.push(addKeys[i]);
            }
            f.icons = list;

            // Keep scroll offset valid for the resulting membership.
            const g2 = geomFor(f);
            if (pos && g2.cols > 0 && g2.rows > 0) {
                const vc = list.filter(k => pos.indexForUrl(k) !== -1).length;
                const capacity = g2.cols * g2.rows;
                if (vc > capacity) {
                    const maxScroll = Math.max(0, Math.ceil(vc / g2.cols) - g2.rows);
                    f.scrollRow = Math.max(0, Math.min(Number(f.scrollRow) || 0, maxScroll));
                    if (f.locked && keys.some(k => !wasInTarget[canonUrl(k)])) {
                        f.scrollRow = maxScroll;
                    }
                } else {
                    f.scrollRow = 0;
                }
            }
        }
        save();
        scheduleSnap();
        return target;
    }

    /** Live drag-over reorder: while a gate icon is dragged inside its own
     *  gate, insert it at the hovered cell (left/before vs right/after half)
     *  and shift the other visible icons out of the way. */
    function liveDragOver(x, y, rawUrls) {
        if (!rawUrls || !rawUrls.length || !view) return;
        const pos = view.positioner;
        if (!pos) return;
        const target = gateAt(x, y);
        if (target < 0 || target >= gates.length) return;
        const f = gates[target];
        if (!f || f.locked) return;

        const dragCanon = {};
        const dragIds = [];
        for (let i = 0; i < rawUrls.length; ++i) {
            const id = canonUrl(rawUrls[i]);
            if (!dragCanon[id]) {
                dragCanon[id] = true;
                dragIds.push(id);
            }
        }
        const icons = f.icons || [];
        const isMember = dragIds.every(id => icons.some(k => canonUrl(k) === id));
        if (!isMember) return;

        const g = geomFor(f);
        if (!g.cols || !g.rows || !g.slots.length) return;

        const relX = x - f.x;
        const relY = y - f.y;
        if (relX < 0 || relX >= f.w || relY < 0 || relY >= f.h) return;
        const col = Math.max(0, Math.min(g.cols - 1, Math.floor(relX / g.cw)));
        const row = Math.max(0, Math.min(g.rows - 1, Math.floor(relY / g.ch)));
        const rightHalf = (relX - col * g.cw) >= (g.cw / 2);
        const boundary = row * g.cols + col + (rightHalf ? 1 : 0);

        const slotIndex = {};
        for (let si = 0; si < g.slots.length; ++si) slotIndex[g.slots[si]] = si;

        const capacity = g.cols * g.rows;
        const validCount = validIconCount(f);
        const overflow = validCount > capacity;
        const maxScroll = Math.max(0, Math.ceil(validCount / g.cols) - g.rows);
        const srow = Math.max(0, Math.min(Number(f.scrollRow) || 0, maxScroll));
        const startIdx = overflow ? srow * g.cols : 0;
        const endIdx = overflow ? Math.min(icons.length, startIdx + capacity) : icons.length;
        const prefix = icons.slice(0, startIdx);
        const windowIcons = icons.slice(startIdx, endIdx);
        const suffix = icons.slice(endIdx);

        const draggedRaw = [];
        const windowRest = [];
        for (let i = 0; i < windowIcons.length; ++i) {
            const k = windowIcons[i];
            if (dragCanon[canonUrl(k)]) draggedRaw.push(k);
            else windowRest.push(k);
        }
        if (!draggedRaw.length) return;

        windowRest.sort((a, b) => {
            const sa = slotIndex[pos.indexForUrl(a)];
            const sb = slotIndex[pos.indexForUrl(b)];
            return (sa === undefined ? 1e9 : sa) - (sb === undefined ? 1e9 : sb);
        });

        let insertPos = 0;
        for (let i = 0; i < windowRest.length; ++i) {
            const si = slotIndex[pos.indexForUrl(windowRest[i])];
            if (si !== undefined && si < boundary) insertPos++;
        }
        const newWindow = windowRest.slice(0, insertPos).concat(draggedRaw, windowRest.slice(insertPos));
        const newIcons = prefix.concat(newWindow, suffix);

        let changed = newIcons.length !== icons.length;
        if (!changed) {
            for (let i = 0; i < newIcons.length; ++i) {
                if (newIcons[i] !== icons[i]) { changed = true; break; }
            }
        }
        if (!liveDragActive) liveDragOriginalIcons = icons.slice();
        liveDragActive = true;
        liveDragGate = target;
        liveDragUrls = dragIds;
        if (!changed) return;
        f.icons = newIcons;
        scheduleSnap();
    }

    /** Called from main.qml onIconsMoved when the dragged icon is dropped.
     *  Returns true if the live reorder should be kept as-is. */
    function finishLiveDrag(urls, resolvedTarget) {
        if (!liveDragActive) return false;
        const gateIdx = liveDragGate;
        liveDragActive = false;
        liveDragGate = -1;
        liveDragUrls = [];
        liveDragOriginalIcons = null;
        const target = Number(resolvedTarget);
        if (gateIdx < 0 || gateIdx !== target || target < 0 || target >= gates.length) return false;
        const f = gates[target];
        if (!f) return false;
        for (let i = 0; i < urls.length; ++i) {
            if (!(f.icons || []).some(k => sameUrl(k, urls[i]))) return false;
        }
        save();
        scheduleSnap();
        return true;
    }

    /** Revert an in-progress live reorder (e.g. drag canceled/left the view). */
    function cancelLiveDrag() {
        if (!liveDragActive) return;
        const gateIdx = liveDragGate;
        const original = liveDragOriginalIcons;
        liveDragActive = false;
        liveDragGate = -1;
        liveDragUrls = [];
        liveDragOriginalIcons = null;
        if (gateIdx >= 0 && gateIdx < gates.length && original) {
            gates[gateIdx].icons = original;
            scheduleSnap();
        }
    }

    /** Live drag push/reorder: compact gate members into their visible slots in
     *  the order implied by Plasma's current spatial cell positions. Called on
     *  every FolderModel.onMove so icons shift continuously as the dragged icon
     *  passes the left/right side of existing icons, and scrolls/overflows stay
     *  inside the gate. */
    function reorderFromCells(urls, dropX, dropY, resolvedTarget) {
        const pos = view ? view.positioner : null;
        if (!pos || !urls || !urls.length) return;
        let target = (resolvedTarget === undefined || resolvedTarget === null)
            ? gateAt(dropX, dropY) : Number(resolvedTarget);
        if (target < 0 || target >= gates.length) return;
        const f = gates[target];
        if (!f || f.locked) return;
        const g = geomFor(f);
        if (!g.cols || !g.rows || !g.slots.length) return;
        const slotIndex = {};
        for (let i = 0; i < g.slots.length; ++i) slotIndex[g.slots[i]] = i;

        const dragged = {};
        for (let i = 0; i < urls.length; ++i) dragged[canonUrl(urls[i])] = true;

        const valid = (f.icons || []).filter(u => pos.indexForUrl(u) !== -1);
        const capacity = g.slots.length;
        const cols = g.cols;
        const rows = g.rows;
        const overflow = valid.length > capacity;
        const maxScroll = Math.max(0, Math.ceil(valid.length / cols) - rows);
        const srow = Math.max(0, Math.min(Number(f.scrollRow) || 0, maxScroll));
        const startIdx = overflow ? srow * cols : 0;

        const prefix = valid.slice(0, startIdx);
        const windowIcons = valid.slice(startIdx, startIdx + capacity);
        const suffix = valid.slice(startIdx + capacity);

        // All visible-window icons (including the dragged ones) share the gate's
        // cell range. Sorting by current Positioner cell gives live push/reorder
        // depending on which side of each neighbor the pointer is on.
        windowIcons.sort((a, b) => {
            const ca = pos.indexForUrl(a);
            const cb = pos.indexForUrl(b);
            return (ca === -1 ? 1e9 : ca) - (cb === -1 ? 1e9 : cb);
        });

        f.icons = prefix.concat(windowIcons, suffix);
        f.scrollRow = overflow ? srow : 0;
        save();
        scheduleSnap();
    }

    /**
     * Compact assigned icons into their gate's grid cells left->right,
     * top->bottom. Overflow icons are hidden via root.gateHiddenUrls and
     * parked in free cells; scrolling pages the visible window.
     */
    function snapIcons() {
        if (layerMode !== "chrome") return 0;
        const pos = view ? view.positioner : null;
        if (snapping || !view || !pos || !pos.enabled) return 0;
        const baseCw = view.cellWidth;
        const baseCh = view.cellHeight;
        const perStripe = pos.perStripe;
        if (!baseCw || !baseCh || !perStripe) return 0;

        snapping = true;
        const cw = baseCw;
        const ch = baseCh;
        normalizeGateGeometry(cw, ch);
        const screenRows = Math.max(1, Math.floor((height - titleH) / ch));

        const plans = [];
        const reservedSlots = {};
        for (let fi = 0; fi < gates.length; ++fi) {
            const f = gates[fi];
            const g = geomFor(f);
            for (let i = 0; i < g.slots.length; ++i) reservedSlots[g.slots[i]] = true;
            plans.push({
                f: f,
                fi: fi,
                cw: cw,
                ch: ch,
                slots: g.slots,
                cols: g.cols,
                rows: g.rows,
                icons: [],       // canonical ids in gate order
                current: {},     // canonical id -> current cell
                locked: f.locked === true
            });
        }

        const currentCell = {};  // canonical id -> current cell
        const urlRaw = {};       // canonical id -> raw URL string for Positioner
        const activeCell = {};   // cell -> true if currently holds an icon in a gate
        for (let pi = 0; pi < plans.length; ++pi) {
            const p = plans[pi];
            const rawList = p.f.icons || [];
            for (let i = 0; i < rawList.length; ++i) {
                const raw = String(rawList[i]);
                const id = canonUrl(raw);
                if (currentCell[id] !== undefined) continue; // duplicate across gates
                const cell = pos.indexForUrl(raw);
                if (cell === -1) continue; // stale entry, ignore
                currentCell[id] = cell;
                urlRaw[id] = raw;
                p.icons.push(id);
                p.current[id] = cell;
                activeCell[cell] = true;
            }
        }

        const targetCell = {}; // canonical id -> target cell
        const hidden = {};     // canonical id -> true
        const claims = {};     // cell -> claimed as visible target
        const parking = [];    // canonical ids needing a free hidden cell

        for (let pi = 0; pi < plans.length; ++pi) {
            const p = plans[pi];
            if (!p.icons.length) continue;

            const freeSlots = [];
            for (let si = 0; si < p.slots.length; ++si) {
                const c = p.slots[si];
                if (claims[c] !== undefined) continue;
                if (!pos.isBlank(c) && activeCell[c] !== true) continue; // unassigned icon blocks slot
                freeSlots.push(c);
            }
            const cap = freeSlots.length;
            if (!cap) {
                for (let i = 0; i < p.icons.length; ++i) {
                    hidden[p.icons[i]] = true;
                    parking.push(p.icons[i]);
                }
                continue;
            }
            const cols = Math.max(1, p.cols);
            const rows = Math.max(1, p.rows);
            const overflow = p.icons.length > cap;
            const maxScroll = Math.max(0, Math.ceil(p.icons.length / cols) - rows);
            const srow = Math.max(0, Math.min(Number(p.f.scrollRow) || 0, maxScroll));

            if (p.locked && !overflow) {
                // Keep existing members where they are; append new ones at end.
                const usedTarget = {};
                for (let i = 0; i < p.icons.length; ++i) {
                    const id = p.icons[i];
                    const c = p.current[id];
                    if (p.slots.indexOf(c) !== -1 && claims[c] === undefined && !usedTarget[c]) {
                        targetCell[id] = c;
                        usedTarget[c] = true;
                        claims[c] = true;
                    }
                }
                let startSlot = 0;
                for (let si = p.slots.length - 1; si >= 0; --si) {
                    if (usedTarget[p.slots[si]]) { startSlot = si + 1; break; }
                }
                for (let i = 0; i < p.icons.length; ++i) {
                    const id = p.icons[i];
                    if (targetCell[id] !== undefined) continue;
                    let placed = -1;
                    for (let si = startSlot; si < p.slots.length && placed === -1; ++si) {
                        const c = p.slots[si];
                        if (!usedTarget[c] && claims[c] === undefined
                                && (pos.isBlank(c) || activeCell[c] === true)) {
                            placed = c;
                        }
                    }
                    for (let si = 0; si < startSlot && placed === -1; ++si) {
                        const c = p.slots[si];
                        if (!usedTarget[c] && claims[c] === undefined
                                && (pos.isBlank(c) || activeCell[c] === true)) {
                            placed = c;
                        }
                    }
                    if (placed !== -1) {
                        targetCell[id] = placed;
                        usedTarget[placed] = true;
                        claims[placed] = true;
                    } else {
                        hidden[id] = true;
                        parking.push(id);
                    }
                }
            } else {
                const startIdx = overflow ? srow * cols : 0;
                const visible = p.icons.slice(startIdx, startIdx + cap);
                for (let i = 0; i < visible.length; ++i) {
                    const id = visible[i];
                    const c = freeSlots[i];
                    targetCell[id] = c;
                    claims[c] = true;
                }
                for (let i = 0; i < p.icons.length; ++i) {
                    const id = p.icons[i];
                    if (targetCell[id] === undefined && hidden[id] === undefined) {
                        hidden[id] = true;
                        parking.push(id);
                    }
                }
            }
        }

        // Park hidden icons in free cells outside every gate's slots. Assigned
        // icons are all part of this move plan, so their old cells may be reused
        // as parking spots. Hidden delegates are invisible.
        if (parking.length) {
            const movingSource = {};
            for (const id in targetCell) {
                const from = currentCell[id];
                if (from !== undefined && from !== targetCell[id]) movingSource[from] = true;
            }
            const parkingUsed = {};
            const visibleCellLimit = screenRows * perStripe;
            let fallbackRow = screenRows;
            for (let i = 0; i < parking.length; ++i) {
                const id = parking[i];
                if (hidden[id] !== true) continue;
                const cur = currentCell[id];
                let chosen = -1;
                for (let cell = 0; cell < visibleCellLimit; ++cell) {
                    if (reservedSlots[cell] || claims[cell] !== undefined || parkingUsed[cell]) continue;
                    if (!pos.isBlank(cell) && movingSource[cell] !== true && cell !== cur) continue;
                    chosen = cell;
                    break;
                }
                if (chosen === -1) {
                    for (let tries = 0; tries < 4096 && chosen === -1; ++tries) {
                        const base = fallbackRow * perStripe;
                        fallbackRow++;
                        for (let c = 0; c < perStripe; ++c) {
                            const cell = base + c;
                            if (reservedSlots[cell] || claims[cell] !== undefined || parkingUsed[cell]) continue;
                            if (!pos.isBlank(cell) && movingSource[cell] !== true) continue;
                            chosen = cell;
                            break;
                        }
                    }
                }
                if (chosen !== -1) {
                    targetCell[id] = chosen;
                    parkingUsed[chosen] = true;
                    if (cur !== undefined && chosen !== cur) movingSource[cur] = true;
                } else if (cur !== undefined) {
                    targetCell[id] = cur;
                }
            }
        }

        const moves = [];
        let moveCount = 0;
        for (const id in targetCell) {
            const from = currentCell[id];
            const to = targetCell[id];
            if (from !== undefined && to !== undefined && from !== to) {
                moves.push(from, to);
                moveCount++;
            }
        }

        if (moveCount) {
            pos.move(moves, true);
            view.currentIndex = -1;
            view.view.forceLayout();
        }
        hiddenUrlsChanged(hidden);
        modelRevision++;
        snapping = false;
        return moveCount;
    }

    Timer {
        id: readyBumpTimer
        interval: 600
        repeat: false
        onTriggered: {
            gateLayer.modelRevision++;
            if (gateLayer.layerMode === "chrome") gateLayer.scheduleSnap();
        }
    }
    Connections {
        target: view ? view.positioner : null
        ignoreUnknownSignals: true
        function onModelReset() { readyBumpTimer.restart(); }
    }

    Component.onCompleted: load()
    Connections {
        target: Plasmoid.configuration
        function onGatesJsonChanged() {
            load();
            if (layerMode === "chrome") scheduleSnap();
        }
        function onGatesQuickHideChanged() { quickHidden = Plasmoid.configuration.gatesQuickHide; }
    }
    Connections {
        target: view
        ignoreUnknownSignals: true
        function onStatusChanged() {
            // FolderModel may reach Ready just before the positioner has rows;
            // wait briefly, then refresh overflow/scroll bindings and re-snap.
            if (view && view.status === Folder.FolderModel.Ready) readyBumpTimer.restart();
        }
    }
    Repeater {
        model: gates
        delegate: Item {
            id: gateItem
            objectName: "gateDelegate"
            required property int index
            required property var modelData

            readonly property string title: modelData.title || "Gate"
            readonly property color gateColor: modelData.color || "#3daee9"
            readonly property int fx: modelData.x
            readonly property int fy: modelData.y
            readonly property int fw: modelData.w
            readonly property int fh: modelData.h
            readonly property bool isLocked: modelData.locked === true
            readonly property bool titleVisible: modelData.showTitle !== false
            readonly property bool hovered: Boolean(bodyHover.hovered) || Boolean(titleMouse.hovered)
                || Boolean(resizeLeft.hovered) || Boolean(resizeRight.hovered)
                || Boolean(resizeTop.hovered) || Boolean(resizeBottom.hovered)
                || Boolean(resizeTopLeft.hovered) || Boolean(resizeTopRight.hovered)
                || Boolean(resizeBottomLeft.hovered) || Boolean(resizeCorner.hovered)
            readonly property real liveOpacity:
                (gateLayer.view && gateLayer.view.gateOpacityPreviewIndex === gateItem.index)
                    ? gateLayer.view.gateOpacityPreviewValue
                    : Number(modelData.opacity ?? 0.22)

            readonly property int cols: gateLayer.geomFor(modelData).cols
            readonly property int rows: gateLayer.geomFor(modelData).rows
            readonly property int validCount: {
                const rev = gateLayer.modelRevision;
                return gateLayer.validIconCount(modelData);
            }
            readonly property bool hasScroll: cols > 0 && rows > 0
                && validCount > cols * rows
            readonly property int maxScrollRow: hasScroll ? gateLayer.maxScrollRowFor(modelData) : 0
            readonly property int scrollRow: Math.max(0, Math.min(Number(modelData.scrollRow) || 0, maxScrollRow))
            readonly property real scrollBarH: hasScroll
                ? Math.max(24, height * rows / Math.max(1, Math.ceil(validCount / cols)))
                : 0
            readonly property real scrollBarY: hasScroll && maxScrollRow > 0
                ? (height - scrollBarH) * scrollRow / maxScrollRow
                : 0

            x: fx
            y: fy
            width: fw
            height: fh
            visible: !gateLayer.quickHidden

            // Dummy item gives MouseArea.drag a real pointer grab while we
            // manually adjust width/height instead of moving the gate.
            Item { id: resizeGrabProxy }

            // Non-blocking hover detector for the gate body: reveals the corner
            // resize handles without stealing hover from Plasma icons underneath.
            HoverHandler {
                id: bodyHover
                enabled: gateLayer.layerMode === "chrome" && !gateLayer.quickHidden
            }

            // ---- background layer: visual panels only, NO MouseAreas ----
            Rectangle {
                visible: gateLayer.layerMode === "background"
                x: 0
                y: gateItem.titleVisible ? -gateLayer.titleH : 0
                width: parent.width
                height: parent.height + (gateItem.titleVisible ? gateLayer.titleH : 0)
                radius: 8
                color: Qt.rgba(gateColor.r, gateColor.g, gateColor.b, gateItem.liveOpacity)
                border.color: Qt.rgba(gateColor.r, gateColor.g, gateColor.b, 0.9)
                border.width: 1

                Rectangle {
                    visible: gateItem.titleVisible
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: gateLayer.titleH
                    radius: 8
                    color: Qt.rgba(gateColor.r, gateColor.g, gateColor.b, 0.5)
                    clip: true
                    Text {
                        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        text: gateItem.title + (gateItem.isLocked ? " 🔒" : "")
                        color: "white"
                        font.bold: true
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        width: parent.width - 20
                    }
                }
            }

            // ---- chrome layer: title bar + resize edges, input-transparent elsewhere ----
            Rectangle {
                id: chromeBar
                objectName: "chromeBar"
                visible: gateLayer.layerMode === "chrome"
                anchors { left: parent.left; right: parent.right }
                y: -gateLayer.titleH
                height: gateLayer.titleH
                radius: 8
                color: "transparent"
                border.color: Qt.rgba(gateColor.r, gateColor.g, gateColor.b, 0.85)
                border.width: gateItem.titleVisible ? 1 : 0

                MouseArea {
                    id: titleMouse
                    objectName: "titleMouse"
                    anchors.fill: parent
                    enabled: gateLayer.renamingGate !== gateItem.index
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    drag.target: gateItem.isLocked ? resizeGrabProxy : gateItem
                    drag.axis: Drag.XAndYAxis
                    drag.threshold: 3
                    hoverEnabled: true
                    cursorShape: gateItem.isLocked ? Qt.ForbiddenCursor : Qt.OpenHandCursor
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            const pt = titleMouse.mapToItem(gateItem, mouse.x, mouse.y);
                            gateMenu.popup(gateItem, pt.x, pt.y);
                        }
                    }
                    onReleased: mouse => {
                        if (drag.active) {
                            const cw = gateLayer.view ? gateLayer.view.cellWidth : 112;
                            const ch = gateLayer.view ? gateLayer.view.cellHeight : 123;
                            const inset = gateLayer.titleH;
                            const nx = Math.round(Math.max(0, Math.min(gateLayer.width - gateItem.width, gateItem.x)) / cw) * cw;
                            const maxRow = Math.max(0, Math.floor((gateLayer.height - gateItem.height - inset) / ch));
                            const rawRow = Math.round((gateItem.y - inset) / ch);
                            const ny = inset + Math.max(0, Math.min(maxRow, rawRow)) * ch;
                            gateLayer.commitModel(gateItem.index, {"x": nx, "y": ny});
                            gateItem.x = nx; gateItem.y = ny;
                            gateLayer.scheduleSnap();
                        }
                    }
                }

                // Inline rename field shown when "Rename gate…" is chosen.
                QQC2.TextField {
                    id: renameField
                    objectName: "renameField"
                    visible: gateLayer.layerMode === "chrome"
                        && gateLayer.renamingGate === gateItem.index
                    z: 100
                    anchors {
                        left: parent.left
                        right: parent.right
                        leftMargin: 8
                        rightMargin: 28
                        verticalCenter: parent.verticalCenter
                    }
                    height: 22
                    font.pixelSize: 12
                    color: "white"
                    selectByMouse: true
                    background: Rectangle {
                        radius: 4
                        color: Qt.rgba(0, 0, 0, 0.78)
                        border.color: gateColor
                        border.width: 1
                    }
                    onVisibleChanged: {
                        if (visible) {
                            text = gateLayer.renameDraft;
                            Qt.callLater(() => {
                                if (visible) {
                                    forceActiveFocus();
                                    selectAll();
                                }
                            });
                        }
                    }
                    onTextEdited: gateLayer.renameDraft = text
                    onAccepted: gateLayer.commitRename()
                    onActiveFocusChanged: {
                        if (!activeFocus && visible
                                && gateLayer.renamingGate === gateItem.index) {
                            gateLayer.commitRename();
                        }
                    }
                    Keys.onEscapePressed: event => {
                        gateLayer.cancelRename();
                        event.accepted = true;
                    }
                }
            }

            // Right-clicking empty body area inside gate opens gateMenu
            MouseArea {
                id: bodyMouse
                objectName: "bodyMouse"
                visible: gateLayer.layerMode === "chrome"
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        const pos = gateLayer.view ? gateLayer.view.positioner : null;
                        const cw = gateLayer.view ? gateLayer.view.cellWidth : 112;
                        const ch = gateLayer.view ? gateLayer.view.cellHeight : 123;
                        const pt = bodyMouse.mapToItem(gateLayer, mouse.x, mouse.y);
                        const col = Math.floor(pt.x / cw);
                        const row = Math.floor((pt.y - gateLayer.titleH) / ch);
                        const cell = pos ? (row * pos.perStripe + col) : -1;
                        if (pos && cell >= 0 && !pos.isBlank(cell)) {
                            // Icon is in this cell, let Plasma icon menu handle it
                            mouse.accepted = false;
                            return;
                        }
                        // Popup positions are relative to the menu's parent item
                        // (gateItem), so map the click into gateItem coordinates
                        // instead of passing global screen coordinates.
                        const ptClick = bodyMouse.mapToItem(gateItem, mouse.x, mouse.y);
                        gateMenu.popup(gateItem, ptClick.x, ptClick.y);
                    }
                }
            }

            // Inline opacity slider shown when "Opacity…" is chosen.
            Rectangle {
                id: opacityPanel
                objectName: "opacityPanel"
                property bool syncingValue: false
                function syncSlider() {
                    syncingValue = true;
                    opacitySlider.value = Math.round(gateLayer.opacityDraft * 100);
                    syncingValue = false;
                }
                visible: gateLayer.layerMode === "chrome"
                    && gateLayer.opacityGate === gateItem.index
                z: 300
                x: 8
                y: 6
                width: Math.min(gateItem.width - 16, 300)
                height: 42
                radius: 6
                color: Qt.rgba(0.08, 0.08, 0.08, 0.94)
                border.color: gateColor
                border.width: 1

                onVisibleChanged: {
                    if (visible) {
                        syncSlider();
                        Qt.callLater(() => {
                            if (visible) opacitySlider.forceActiveFocus();
                        });
                    } else {
                        opacityCommitTimer.stop();
                    }
                }
                Component.onCompleted: {
                    if (visible) syncSlider();
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 8

                    QQC2.Label {
                        text: "Opacity"
                        color: "white"
                        font.pixelSize: 12
                    }
                    QQC2.Slider {
                        id: opacitySlider
                        objectName: "opacitySlider"
                        Layout.fillWidth: true
                        from: 1
                        to: 100
                        stepSize: 1
                        snapMode: QQC2.Slider.SnapAlways
                        value: 1
                        onValueChanged: {
                            if (opacityPanel.syncingValue || !opacityPanel.visible) return;
                            gateLayer.opacityDraft = Math.round(value) / 100.0;
                            gateLayer.setOpacityPreview(gateItem.index, gateLayer.opacityDraft);
                            opacityCommitTimer.restart();
                        }
                        onPressedChanged: {
                            if (!pressed && opacityPanel.visible) {
                                opacityCommitTimer.stop();
                                gateLayer.commitOpacity(gateItem.index, gateLayer.opacityDraft);
                            }
                        }
                        Keys.onEscapePressed: event => {
                            opacityCommitTimer.stop();
                            gateLayer.closeOpacity();
                            event.accepted = true;
                        }
                    }
                    QQC2.Label {
                        text: Math.round(gateLayer.opacityDraft * 100) + "%"
                        color: "white"
                        font.pixelSize: 12
                        Layout.minimumWidth: 36
                        horizontalAlignment: Text.AlignRight
                    }
                    QQC2.ToolButton {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                        text: "×"
                        onClicked: {
                            opacityCommitTimer.stop();
                            gateLayer.commitOpacity(gateItem.index, gateLayer.opacityDraft);
                            gateLayer.closeOpacity();
                        }
                    }
                }

                Timer {
                    id: opacityCommitTimer
                    interval: 250
                    repeat: false
                    onTriggered: {
                        if (opacityPanel.visible && gateLayer.opacityGate === gateItem.index
                                && !opacitySlider.pressed) {
                            gateLayer.commitOpacity(gateItem.index, gateLayer.opacityDraft);
                        }
                    }
                }
            }

            // Reusable resize logic for all four corners and edges.
            QtObject {
                id: resizeState
                property bool active: false
                property bool horizontal: false
                property bool vertical: false
                property bool left: false
                property bool top: false
                property real pressX: 0
                property real pressY: 0
                property real startX: 0
                property real startY: 0
                property real startW: 0
                property real startH: 0

                function begin(grip, mouse, horizontal, vertical, left, top) {
                    const gp = grip.mapToGlobal(Qt.point(mouse.x, mouse.y));
                    pressX = gp.x; pressY = gp.y;
                    startX = gateItem.x; startY = gateItem.y;
                    startW = gateItem.width; startH = gateItem.height;
                    this.horizontal = horizontal;
                    this.vertical = vertical;
                    this.left = left === true;
                    this.top = top === true;
                    active = true;
                }
                function update(grip, mouse) {
                    if (!active || gateItem.isLocked) return;
                    const gp = grip.mapToGlobal(Qt.point(mouse.x, mouse.y));
                    const cw = gateLayer.view ? gateLayer.view.cellWidth : 112;
                    const ch = gateLayer.view ? gateLayer.view.cellHeight : 123;
                    const dx = gp.x - pressX;
                    const dy = gp.y - pressY;
                    let nx = startX, ny = startY, nw = startW, nh = startH;

                    if (horizontal) {
                        if (left) {
                            const right = startX + startW;
                            nx = Math.max(0, Math.min(right - cw * 2, startX + dx));
                            nw = right - nx;
                        } else {
                            const maxW = Math.max(cw * 2, gateLayer.width - startX);
                            nw = Math.max(cw * 2, Math.min(maxW, startW + dx));
                        }
                    }
                    if (vertical) {
                        if (top) {
                            const bottom = startY + startH;
                            const minY = gateLayer.titleH;
                            ny = Math.max(minY, Math.min(bottom - ch * 2, startY + dy));
                            nh = bottom - ny;
                        } else {
                            const maxH = Math.max(ch * 2, gateLayer.height - startY);
                            nh = Math.max(ch * 2, Math.min(maxH, startH + dy));
                        }
                    }
                    gateItem.x = nx; gateItem.y = ny;
                    gateItem.width = nw; gateItem.height = nh;
                }
                function finish() {
                    if (!active) return;
                    active = false;
                    const cw = gateLayer.view ? gateLayer.view.cellWidth : 112;
                    const ch = gateLayer.view ? gateLayer.view.cellHeight : 123;
                    const inset = gateLayer.titleH;
                    let nx = gateItem.x, ny = gateItem.y;
                    let nw = gateItem.width, nh = gateItem.height;

                    if (horizontal) {
                        if (left) {
                            const right = startX + startW;
                            nx = Math.max(0, Math.min(right - cw * 2, Math.round(nx / cw) * cw));
                            nw = right - nx;
                        } else {
                            const maxW = Math.max(cw * 2,
                                Math.floor((gateLayer.width - startX) / cw) * cw);
                            nx = startX;
                            nw = Math.max(cw * 2, Math.min(maxW, Math.round(nw / cw) * cw));
                        }
                    }
                    if (vertical) {
                        if (top) {
                            const bottom = startY + startH;
                            const bottomRow = Math.round((bottom - inset) / ch);
                            let topRow = Math.round((ny - inset) / ch);
                            topRow = Math.max(0, Math.min(bottomRow - 2, topRow));
                            ny = inset + topRow * ch;
                            nh = (bottomRow - topRow) * ch;
                        } else {
                            const maxRows = Math.max(2, Math.floor((gateLayer.height - startY) / ch));
                            const rows = Math.max(2, Math.min(maxRows, Math.round(nh / ch)));
                            ny = startY;
                            nh = rows * ch;
                        }
                    }

                    gateLayer.commitModel(gateItem.index,
                        {"x": nx, "y": ny, "w": nw, "h": nh});
                    gateItem.x = nx; gateItem.y = ny;
                    gateItem.width = nw; gateItem.height = nh;
                    gateLayer.scheduleSnap();
                }
            }

            // Edge resize grips
            MouseArea {
                id: resizeLeft
                objectName: "resizeLeft"
                visible: gateLayer.layerMode === "chrome" && !gateItem.isLocked
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: 8
                z: 6
                hoverEnabled: true
                cursorShape: Qt.SizeHorCursor
                drag.target: resizeGrabProxy
                drag.threshold: 1
                onPressed: mouse => resizeState.begin(resizeLeft, mouse, true, false, true, false)
                onPositionChanged: mouse => resizeState.update(resizeLeft, mouse)
                onReleased: resizeState.finish()
            }
            MouseArea {
                id: resizeRight
                objectName: "resizeRight"
                visible: gateLayer.layerMode === "chrome" && !gateItem.isLocked
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 8
                z: 6
                hoverEnabled: true
                cursorShape: Qt.SizeHorCursor
                drag.target: resizeGrabProxy
                drag.threshold: 1
                onPressed: mouse => resizeState.begin(resizeRight, mouse, true, false, false, false)
                onPositionChanged: mouse => resizeState.update(resizeRight, mouse)
                onReleased: resizeState.finish()
            }
            MouseArea {
                id: resizeTop
                objectName: "resizeTop"
                visible: gateLayer.layerMode === "chrome" && !gateItem.isLocked
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 8
                z: 6
                hoverEnabled: true
                cursorShape: Qt.SizeVerCursor
                drag.target: resizeGrabProxy
                drag.threshold: 1
                onPressed: mouse => resizeState.begin(resizeTop, mouse, false, true, false, true)
                onPositionChanged: mouse => resizeState.update(resizeTop, mouse)
                onReleased: resizeState.finish()
            }
            MouseArea {
                id: resizeBottom
                objectName: "resizeBottom"
                visible: gateLayer.layerMode === "chrome" && !gateItem.isLocked
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 8
                z: 6
                hoverEnabled: true
                cursorShape: Qt.SizeVerCursor
                drag.target: resizeGrabProxy
                drag.threshold: 1
                onPressed: mouse => resizeState.begin(resizeBottom, mouse, false, true, false, false)
                onPositionChanged: mouse => resizeState.update(resizeBottom, mouse)
                onReleased: resizeState.finish()
            }

            // Corner resize grips (declared after edges so they win overlap)
            MouseArea {
                id: resizeTopLeft
                objectName: "resizeTopLeft"
                visible: gateLayer.layerMode === "chrome" && !gateItem.isLocked
                hoverEnabled: true
                anchors { left: parent.left; top: parent.top }
                width: 24
                height: 24
                z: 7
                cursorShape: Qt.SizeFDiagCursor
                drag.target: resizeGrabProxy
                drag.threshold: 1
                onPressed: mouse => resizeState.begin(resizeTopLeft, mouse, true, true, true, true)
                onPositionChanged: mouse => resizeState.update(resizeTopLeft, mouse)
                onReleased: resizeState.finish()
                Rectangle {
                    anchors { left: parent.left; top: parent.top; margins: 1 }
                    width: 10; height: 10; radius: 2
                    color: Qt.rgba(gateColor.r, gateColor.g, gateColor.b, 0.9)
                    opacity: gateItem.hovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
            }
            MouseArea {
                id: resizeTopRight
                objectName: "resizeTopRight"
                visible: gateLayer.layerMode === "chrome" && !gateItem.isLocked
                hoverEnabled: true
                anchors { right: parent.right; top: parent.top }
                width: 24
                height: 24
                z: 7
                cursorShape: Qt.SizeBDiagCursor
                drag.target: resizeGrabProxy
                drag.threshold: 1
                onPressed: mouse => resizeState.begin(resizeTopRight, mouse, true, true, false, true)
                onPositionChanged: mouse => resizeState.update(resizeTopRight, mouse)
                onReleased: resizeState.finish()
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 1 }
                    width: 10; height: 10; radius: 2
                    color: Qt.rgba(gateColor.r, gateColor.g, gateColor.b, 0.9)
                    opacity: gateItem.hovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
            }
            MouseArea {
                id: resizeBottomLeft
                objectName: "resizeBottomLeft"
                visible: gateLayer.layerMode === "chrome" && !gateItem.isLocked
                hoverEnabled: true
                anchors { left: parent.left; bottom: parent.bottom }
                width: 24
                height: 24
                z: 7
                cursorShape: Qt.SizeBDiagCursor
                drag.target: resizeGrabProxy
                drag.threshold: 1
                onPressed: mouse => resizeState.begin(resizeBottomLeft, mouse, true, true, true, false)
                onPositionChanged: mouse => resizeState.update(resizeBottomLeft, mouse)
                onReleased: resizeState.finish()
                Rectangle {
                    anchors { left: parent.left; bottom: parent.bottom; margins: 1 }
                    width: 10; height: 10; radius: 2
                    color: Qt.rgba(gateColor.r, gateColor.g, gateColor.b, 0.9)
                    opacity: gateItem.hovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
            }
            MouseArea {
                id: resizeCorner
                objectName: "resizeCorner"
                visible: gateLayer.layerMode === "chrome" && !gateItem.isLocked
                hoverEnabled: true
                anchors { right: parent.right; bottom: parent.bottom }
                width: 24
                height: 24
                z: 7
                cursorShape: Qt.SizeFDiagCursor
                drag.target: resizeGrabProxy
                drag.threshold: 1
                onPressed: mouse => resizeState.begin(resizeCorner, mouse, true, true, false, false)
                onPositionChanged: mouse => resizeState.update(resizeCorner, mouse)
                onReleased: resizeState.finish()
                Rectangle {
                    anchors { right: parent.right; bottom: parent.bottom; margins: 1 }
                    width: 10; height: 10; radius: 2
                    color: Qt.rgba(gateColor.r, gateColor.g, gateColor.b, 0.9)
                    opacity: gateItem.hovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
            }

            QQC2.Menu {
                id: gateMenu
                QQC2.MenuItem {
                    text: "Rename gate…"
                    icon.name: "edit-rename"
                    onTriggered: gateLayer.beginRename(gateItem.index)
                }
                QQC2.MenuSeparator {}
                QQC2.Menu {
                    title: "Color"
                    icon.name: "format-fill-color"
                    QQC2.MenuItem {
                        text: "Blue"
                        onTriggered: gateLayer.commitModel(gateItem.index, {"color": "#3daee9"})
                    }
                    QQC2.MenuItem {
                        text: "Green"
                        onTriggered: gateLayer.commitModel(gateItem.index, {"color": "#27ae60"})
                    }
                    QQC2.MenuItem {
                        text: "Orange"
                        onTriggered: gateLayer.commitModel(gateItem.index, {"color": "#e67e22"})
                    }
                    QQC2.MenuItem {
                        text: "Purple"
                        onTriggered: gateLayer.commitModel(gateItem.index, {"color": "#9b59b6"})
                    }
                    QQC2.MenuItem {
                        text: "Red"
                        onTriggered: gateLayer.commitModel(gateItem.index, {"color": "#e74c3c"})
                    }
                    QQC2.MenuItem {
                        text: "Dark Gray"
                        onTriggered: gateLayer.commitModel(gateItem.index, {"color": "#31363b"})
                    }
                    QQC2.MenuItem {
                        text: "Teal"
                        onTriggered: gateLayer.commitModel(gateItem.index, {"color": "#1abc9c"})
                    }
                    QQC2.MenuItem {
                        text: "Amber"
                        onTriggered: gateLayer.commitModel(gateItem.index, {"color": "#f39c12"})
                    }
                }
                QQC2.MenuItem {
                    text: "Opacity…"
                    icon.name: "object-opacity"
                    onTriggered: gateLayer.beginOpacity(gateItem.index)
                }
                QQC2.MenuItem {
                    text: gateItem.titleVisible ? "Hide title" : "Show title"
                    icon.name: gateItem.titleVisible ? "view-hidden" : "view-visible"
                    onTriggered: gateLayer.commitModel(gateItem.index, {"showTitle": !gateItem.titleVisible})
                }
                QQC2.MenuSeparator {}
                QQC2.MenuItem {
                    visible: gateItem.hasScroll
                    enabled: gateItem.scrollRow > 0
                    text: "Scroll up"
                    onTriggered: gateLayer.scrollGate(gateItem.index, -1)
                }
                QQC2.MenuItem {
                    visible: gateItem.hasScroll
                    enabled: gateItem.scrollRow < gateItem.maxScrollRow
                    text: "Scroll down"
                    onTriggered: gateLayer.scrollGate(gateItem.index, 1)
                }
                QQC2.MenuSeparator {}
                QQC2.MenuItem {
                    text: gateItem.isLocked ? "Unlock gate" : "Lock gate"
                    onTriggered: gateLayer.commitModel(gateItem.index, {"locked": !gateItem.isLocked})
                }
                QQC2.MenuItem {
                    text: gateLayer.quickHidden ? "Show all gates" : "Hide all gates (Quick Hide)"
                    onTriggered: gateLayer.toggleQuickHide()
                }
                QQC2.MenuSeparator {}
                QQC2.MenuItem {
                    text: "Remove gate"
                    onTriggered: gateLayer.removeGate(gateItem.index)
                }
            }

            // Gate scrolling lives at the very top of the chrome layer so
            // bodyMouse and resize grips never swallow wheel/button input.
            // Overflow icons stay hidden inside the gate and are paged in here.
            MouseArea {
                id: scrollOverlay
                objectName: "scrollOverlay"
                visible: gateLayer.layerMode === "chrome" && gateItem.hasScroll
                acceptedButtons: Qt.NoButton
                hoverEnabled: true
                anchors.fill: parent
                z: 100
                enabled: visible

                onWheel: wheel => {
                    const dy = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.pixelDelta.y;
                    if (dy === 0) return;
                    gateLayer.scrollGate(gateItem.index, dy > 0 ? -1 : 1);
                    wheel.accepted = true;
                }

                Rectangle {
                    id: scrollTrack
                    objectName: "scrollTrack"
                    anchors { right: parent.right; rightMargin: 2; top: parent.top; bottom: parent.bottom }
                    width: 14
                    color: Qt.rgba(0, 0, 0, 0.32)
                    radius: 3

                    MouseArea {
                        id: scrollTrackMouse
                        anchors.fill: parent
                        z: 2
                        property bool thumbDrag: false
                        property real grabOffset: 0

                        function applyThumbY(thumbTop) {
                            const topH = 16;
                            const botH = 16;
                            const travel = Math.max(1, parent.height - topH - botH - scrollThumb.height);
                            const frac = Math.max(0, Math.min(1, (thumbTop - topH) / travel));
                            const row = Math.round(frac * gateItem.maxScrollRow);
                            if (row !== gateItem.scrollRow) {
                                gateLayer.commitModel(gateItem.index, {"scrollRow": row});
                                gateLayer.scheduleSnap();
                            }
                        }

                        onWheel: wheel => {
                            const dy = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.pixelDelta.y;
                            if (dy !== 0) {
                                gateLayer.scrollGate(gateItem.index, dy > 0 ? -1 : 1);
                                wheel.accepted = true;
                            }
                        }
                        onPressed: mouse => {
                            mouse.accepted = true;
                            const topH = 16;
                            const botH = 16;
                            if (mouse.y < topH) {
                                gateLayer.scrollGate(gateItem.index, -1);
                            } else if (mouse.y > parent.height - botH) {
                                gateLayer.scrollGate(gateItem.index, 1);
                            } else if (mouse.y >= scrollThumb.y && mouse.y <= scrollThumb.y + scrollThumb.height) {
                                thumbDrag = true;
                                grabOffset = mouse.y - scrollThumb.y;
                            } else {
                                applyThumbY(mouse.y - scrollThumb.height / 2);
                            }
                        }
                        onPositionChanged: mouse => {
                            if (pressed && thumbDrag) applyThumbY(mouse.y - grabOffset);
                        }
                        onReleased: thumbDrag = false
                        onCanceled: thumbDrag = false
                    }

                    Text {
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top }
                        y: 1
                        text: "▲"
                        font.pixelSize: 8
                        color: gateItem.scrollRow > 0 ? "white" : Qt.rgba(1, 1, 1, 0.35)
                    }
                    Text {
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                        y: -1
                        text: "▼"
                        font.pixelSize: 8
                        color: gateItem.scrollRow < gateItem.maxScrollRow ? "white" : Qt.rgba(1, 1, 1, 0.35)
                    }
                    Rectangle {
                        id: scrollThumb
                        anchors.right: parent.right
                        anchors.rightMargin: 2
                        y: 16 + (parent.height - 32 - height) * (gateItem.maxScrollRow > 0
                            ? gateItem.scrollRow / gateItem.maxScrollRow : 0)
                        width: 5
                        height: Math.max(16, Math.min(parent.height - 32,
                            (parent.height - 32) * gateItem.rows / Math.max(1, Math.ceil(gateItem.validCount / Math.max(1, gateItem.cols)))))
                        radius: 2
                        color: Qt.rgba(1, 1, 1, 0.8)
                    }
                }
            }
        }
    }
}
