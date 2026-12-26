/*
    SPDX-FileCopyrightText: 2011-2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2011-2019 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2014-2015 Eike Hein <hein@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.kirigami as Kirigami

import org.kde.private.desktopcontainment.folder as Folder

import org.kde.plasma.private.containmentlayoutmanager as ContainmentLayoutManager

import "code/FolderTools.js" as FolderTools

ContainmentItem {
    id: root

    switchWidth: { switchSize(); }
    switchHeight: { switchSize(); }

    // Only exists because the default CompactRepresentation doesn't:
    // - open on drag
    // - allow defining a custom drop handler
    // TODO remove once it gains that feature (perhaps optionally?)
    compactRepresentation: (isFolder && !isContainment) ? compactRepresentation : null

    objectName: isFolder ? "folder" : "desktop"

    width: inPanel ? undefined : preferredFolderSize.width // Initial size when adding to e.g. desktop.
    height: inPanel ? undefined : preferredFolderSize.height // Initial size when adding to e.g. desktop.

    function switchSize() {
        // Support expanding into the full representation on very thick vertical panels.
        if (inPanel && Plasmoid.formFactor === PlasmaCore.Types.Vertical) {
            return Kirigami.Units.gridUnit * 8;
        }

        return 0;
    }

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    property bool isFolder: (Plasmoid.pluginName === "org.kde.plasma.folder"
                             || Plasmoid.pluginName === "com.github.DoYouKnowMyNamePlz.gates")
    property bool isContainment: Plasmoid.isContainment
    property bool inPanel: (Plasmoid.location !== PlasmaCore.Types.Floating)
    property bool useListViewMode: inPanel && Plasmoid.configuration.viewMode === 0

    property Component appletAppearanceComponent

    property int handleDelay: 800
    property real haloOpacity: 0.5

    property bool isUiReady: Plasmoid.containment.corona.isScreenUiReady(root.screen)
    // URLs (canonical/decoded) of overflow icons temporarily hidden by gate scrolling.
    property var gateHiddenUrls: ({})

    // Gates sit on Plasma's icon grid. The grid starts below a title-bar-sized
    // band at the top so the topmost gate row can still have its title bar at
    // the top edge with icons directly underneath it.


    readonly property int hoverActivateDelay: 750 // Magic number that matches Dolphin's auto-expand folders delay.

    readonly property FolderViewLayerLoader folderViewLayer: fullRepresentationItem.folderViewLayer
    readonly property ContainmentLayoutManager.AppletsLayout appletsLayout: fullRepresentationItem.appletsLayout

    // Size hints for the widget on the desktop and for its popup in a panel. None (-1) for the desktop
    // itself, and while the full representation sits in the panel, so the panel doesn't keep switching representations.
    readonly property bool hasSizeHints: !isContainment && folderViewLayer.ready && (!inPanel || (compactRepresentationItem?.visible ?? false))
    readonly property real folderLabelHeight: hasSizeHints && Plasmoid.configuration.labelMode !== 0 ? (folderViewLayer.item as FolderViewLayer).labelHeight : 0

    readonly property size minimumFolderSize: {
        if (!hasSizeHints) {
            return Qt.size(-1, -1);
        } else if (useListViewMode) {
            return Qt.size(folderViewLayer.view.cellHeight * 4,
                           folderViewLayer.view.cellHeight + Kirigami.Units.smallSpacing + folderLabelHeight);
        }

        return Qt.size(folderViewLayer.view.cellWidth + Kirigami.Units.gridUnit * 2,
                       folderViewLayer.view.cellHeight + Kirigami.Units.gridUnit + folderLabelHeight);
    }

    readonly property size preferredFolderSize: {
        if (!hasSizeHints) {
            return Qt.size(-1, -1);
        } else if (useListViewMode) {
            return Qt.size(Kirigami.Units.gridUnit * 16,
                           folderViewLayer.view.cellHeight * 15 + Kirigami.Units.smallSpacing + folderLabelHeight);
        }

        return Qt.size(folderViewLayer.view.cellWidth * 3 + Kirigami.Units.gridUnit * 2,
                       folderViewLayer.view.cellHeight * 2 + Kirigami.Units.gridUnit + folderLabelHeight);
    }

    // Plasmoid.title is set by a Binding {} in FolderViewLayer
    toolTipSubText: ""
    Plasmoid.icon: (!Plasmoid.configuration.useCustomIcon && folderViewLayer.ready) ? symbolicizeIconName(folderViewLayer.view?.model.iconName) : Plasmoid.configuration.icon

    onScreenChanged: isUiReady = Plasmoid.containment.corona.isScreenUiReady(root.screen)

    // We want to do this here rather than in the model because we don't always want
    // symbolic icons everywhere, but we do know that we always want them in this
    // specific representation right here
    function symbolicizeIconName(iconName) {
        const symbolicSuffix = "-symbolic";
        if (iconName?.endsWith(symbolicSuffix)) {
            return iconName;
        }

        return iconName + symbolicSuffix;
    }

    function addLauncher(desktopUrl) {
        if (!isFolder) {
            return;
        }

        folderViewLayer.view.linkHere(desktopUrl);
    }

    function isDrag(fromX, fromY, toX, toY) {
        const length = Math.abs(fromX - toX) + Math.abs(fromY - toY);
        return length >= Application.styleHints.startDragDistance;
    }

    onFocusChanged: {
        if (focus && isFolder) {
            (folderViewLayer.item as Item)?.forceActiveFocus();
        }
    }

    onExternalData: (mimetype, data) => {
        Plasmoid.configuration.url = data
    }

    component ShortDropBehavior : Behavior {
        NumberAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.InOutQuad
        }
    }

    component LongDropBehavior : Behavior {
        NumberAnimation {
            duration: Kirigami.Units.longDuration
            easing.type: Easing.InOutQuad
        }
    }

    KSvg.FrameSvgItem {
        id: highlightItemSvg

        visible: false

        imagePath: root.inPanel ? "widgets/viewitem" : ""
        prefix: "hover"
    }

    KSvg.FrameSvgItem {
        id: listItemSvg

        visible: false

        imagePath: root.inPanel ? "widgets/viewitem" : ""
        prefix: "normal"
    }

    KSvg.Svg {
        id: toolBoxSvg
        imagePath: "widgets/toolbox"
        property int rightBorder: elementSize("right").width
        property int topBorder: elementSize("top").height
        property int bottomBorder: elementSize("bottom").height
        property int leftBorder: elementSize("left").width
    }

    // FIXME: the use and existence of this property is a workaround
    preloadFullRepresentation: true
    fullRepresentation: FolderViewDropArea {
        id: dropArea

        anchors {
            fill: parent
            leftMargin: (root.isContainment && root.availableScreenRect) ? root.availableScreenRect.x : 0
            topMargin: (root.isContainment && root.availableScreenRect) ? root.availableScreenRect.y : 0

            rightMargin: (root.isContainment && root.availableScreenRect && parent)
                ? (parent.width - root.availableScreenRect.x - root.availableScreenRect.width) : 0

            bottomMargin: (root.isContainment && root.availableScreenRect && parent)
                ? (parent.height - root.availableScreenRect.y - root.availableScreenRect.height) : 0
        }

        LongDropBehavior on anchors.topMargin { }
        LongDropBehavior on anchors.leftMargin { }
        LongDropBehavior on anchors.rightMargin { }
        LongDropBehavior on anchors.bottomMargin { }

        property alias folderViewLayer: folderViewLayer
        property alias appletsLayout: appletsLayout
        property alias gateLayer: gateChrome

        // Layer 1: translucent gate panels behind Plasma's real desktop icons.
        GateLayer {
            id: gateBackground
            layerMode: "background"
            anchors.fill: parent
            z: 0
            view: folderViewLayer.view
        }

        Connections {
            target: folderViewLayer
            function onReadyChanged() {
                if (folderViewLayer.ready) {
                    gateBackground.view = folderViewLayer.view;
                    gateChrome.view = folderViewLayer.view;
                    snapDelayTimer.start();
                }
            }
        }

        // Layout size bindings are set in Component.onCompleted

        preventStealing: true

        onDragEnter: event => {
            if (root.isContainment && Plasmoid.immutable && !(root.isFolder && FolderTools.isFileDrag(event))) {
                event.ignore();
            }

            // Don't allow any drops while listing.
            if (root.isFolder && folderViewLayer.view.status === Folder.FolderModel.Listing) {
                event.ignore();
            }

            // Firefox tabs are regular drags. Since all of our drop handling is asynchronous
            // we would accept this drop and have Firefox not spawn a new window. (Bug 337711)
            if (event.mimeData.formats.indexOf("application/x-moz-tabbrowser-tab") !== -1) {
                event.ignore();
            }
        }

        onDragMove: event => {
            // TODO: We should reject drag moves onto file items that don't accept drops
            // (cf. QAbstractItemModel::flags() here, but DeclarativeDropArea currently
            // is currently incapable of rejecting drag events.

            // Trigger autoscroll.
            if (root.isFolder && FolderTools.isFileDrag(event)) {
                handleDragMove(folderViewLayer.view, mapToItem(folderViewLayer.view, event.x, event.y));
            } else if (root.isContainment) {
                appletsLayout.showPlaceHolderAt(
                    Qt.rect(event.x - appletsLayout.minimumItemWidth / 2,
                    event.y - appletsLayout.minimumItemHeight / 2,
                    appletsLayout.minimumItemWidth,
                    appletsLayout.minimumItemHeight)
                );
            }
        }

        onDragLeave: event => {
            // Cancel autoscroll.
            if (root.isFolder) {
                handleDragEnd(folderViewLayer.view);
            }

            if (root.isContainment) {
                appletsLayout.hidePlaceHolder();
            }
        }

        onDrop: event => {
            if (root.isFolder && FolderTools.isFileDrag(event)) {
                handleDragEnd(folderViewLayer.view);
                folderViewLayer.view.drop(root, event, mapToItem(folderViewLayer.view, event.x, event.y));
            } else if (root.isContainment) {
                root.processMimeData(event.mimeData,
                    event.x - appletsLayout.placeHolder.width / 2,
                    event.y - appletsLayout.placeHolder.height / 2);
                event.accept(event.proposedAction);
                appletsLayout.hidePlaceHolder();
            }
        }

        Component {
            id: compactRepresentation
            CompactRepresentation { folderView: folderViewLayer.view }
        }

        Connections {
            target: Plasmoid.containment.corona
            ignoreUnknownSignals: true

            function onEditModeChanged() {
                appletsLayout.editMode = Plasmoid.containment.corona.editMode;
            }

            // When adding panels, sizes change. We want to make sure all panels
            // are loaded, and when they all are loaded, we tell the folderViewLayer loader to start.
            function onScreenUiReadyChanged(screen: int, newLayoutReady: bool) {
                if (root.screen === screen) {
                    root.isUiReady = newLayoutReady;
                }
            }
        }

        ContainmentLayoutManager.AppletsLayout {
            id: appletsLayout
            anchors.fill: parent
            relayoutLock: width !== root.availableScreenRect.width || height !== root.availableScreenRect.height
            // NOTE: use root.availableScreenRect and not own width and height as they are updated not atomically
            configKey: "ItemGeometries-" + Math.round(root.screenGeometry.width) + "x" + Math.round(root.screenGeometry.height)
            fallbackConfigKey: root.availableScreenRect.width > root.availableScreenRect.height ? "ItemGeometriesHorizontal" : "ItemGeometriesVertical"

            focusPolicy: Qt.StrongFocus

            Binding on containment {
                value: Plasmoid
                when: Plasmoid.isContainment
            }
            containmentItem: root
            editModeCondition: Plasmoid.immutable
                    ? ContainmentLayoutManager.AppletsLayout.Locked
                    : ContainmentLayoutManager.AppletsLayout.AfterPressAndHold

            // Sets the containment in edit mode when we go in edit mode as well
            onEditModeChanged: Plasmoid.containment.corona.editMode = editMode;

            minimumItemWidth: Kirigami.Units.gridUnit * 3
            minimumItemHeight: minimumItemWidth

            cellWidth: Kirigami.Units.iconSizes.small
            cellHeight: cellWidth
            defaultItemWidth: cellWidth * 6
            defaultItemHeight: cellHeight * 6

            eventManagerToFilter: (folderViewLayer.item as FolderViewLayer)?.view.view ?? null

            appletContainerComponent: ContainmentLayoutManager.BasicAppletContainer {
                id: appletContainer

                editModeCondition: Plasmoid.immutable
                    ? ContainmentLayoutManager.ItemContainer.Locked
                    : ContainmentLayoutManager.ItemContainer.AfterPressAndHold

                configOverlaySource: "ConfigOverlay.qml"

                Connections {
                    target: appletsLayout
                    function onEditModeChanged(): void {
                        if (!Plasmoid.containment.corona.editMode) {
                            appletContainer.cancelEdit();
                        }
                    }
                }

                onAppletChanged: {
                    applet.visible = true
                }

                Drag.dragType: Drag.Automatic
                Drag.active: false
                Drag.supportedActions: Qt.MoveAction
                Drag.mimeData: {
                    "text/x-plasmoidinstanceid": Plasmoid.containment.id+':'+appletContainer.applet.plasmoid.id
                }
                Drag.onDragFinished: dropEvent => {
                    if (dropEvent == Qt.MoveAction) {
                        appletContainer.visible = true
                        appletContainer.applet.visible = true
                        //currentApplet.applet.plasmoid.internalAction("remove").trigger()
                    } else {
                        appletContainer.visible = true
                        //appletsModel.insert(configurationArea.draggedItemIndex - 1, {applet: appletContainer.applet});
                    }
                    //appletContainer.destroy()
                    //root.dragAndDropping = false
                    //root.layoutManager.save()
                }

                onUserDrag: (newPosition, dragCenter) => {
                    const pos = mapToItem(root.parent, dragCenter.x, dragCenter.y);
                    const newCont = root.containmentItemAt(pos.x, pos.y);
                    // User likely touched screen edges, so ignore that.
                    if (!newCont) {
                        return;
                    }

                    if (newCont.plasmoid !== Plasmoid) {
                        // First go out of applet edit mode, get rid of the config overlay, release mouse grabs in preparation of applet reparenting
                        cancelEdit();
                        appletsLayout.hidePlaceHolder();
                        appletContainer.grabToImage(result => {
                            appletContainer.Drag.imageSource = result.url
                            appletContainer.visible = false
                            appletContainer.Drag.active = true
                        })
                    }
                }

                ShortDropBehavior on x { }
                ShortDropBehavior on y { }
            }

            placeHolder: ContainmentLayoutManager.PlaceHolder {}

            component FolderViewLayerLoader: Loader {
                property bool ready: status === Loader.Ready
                property FolderView view: (item as FolderViewLayer)?.view ?? null
                property Folder.FolderModel model: (item as FolderViewLayer)?.model ?? null

                source: "FolderViewLayer.qml"
            }


            FolderViewLayerLoader {
                id: folderViewLayer

                anchors.fill: parent

                focus: true

                // Do not set this active by default for desktop, and disable it when folderMode is not used
                active: {
                    if (root.isFolder){
                        if (!root.isContainment) {
                            // We are a folder widget
                            return true;
                        } else {
                            // For desktop, test if the screen is ready
                            return root.isUiReady;
                        }
                    }
                    return false;
                }
                asynchronous: false

                onFocusChanged: {
                    if (!focus && model) {
                        model.clearSelection();
                    }
                }

                Binding {
                    target: folderViewLayer.item
                    property: "inPanel"
                    value: root.inPanel
                }

                Binding {
                    target: folderViewLayer.item
                    property: "useListViewMode"
                    value: root.useListViewMode
                }

                Connections {
                    target: folderViewLayer.view

                    // `FolderViewDropArea` is not a FocusScope. We need to forward manually.
                    function onPressed() {
                        folderViewLayer.forceActiveFocus();
                    }
                }
            }
        }

        // Layer 2: interactive gate chrome above the icon view. Only the title
        // bars and resize grips contain MouseAreas; the rest is input-transparent.
        GateLayer {
            id: gateChrome
            layerMode: "chrome"
            anchors.fill: parent
            z: 10
            view: folderViewLayer.view
        }

        Connections {
            target: gateChrome
            function onHiddenUrlsChanged(hidden) {
                root.gateHiddenUrls = hidden;
            }
        }

        Connections {
            target: folderViewLayer.view
            ignoreUnknownSignals: true
            function onDesktopDoubleClicked() {
                gateChrome.toggleQuickHide();
            }
            function onIconsMoved(urls, x, y, moves, targetCells) {
                // Use Plasma's own target cell index for unambiguous coordinates.
                const pos = folderViewLayer.view.positioner;
                const cw = folderViewLayer.view.cellWidth;
                const ch = folderViewLayer.view.cellHeight;
                const cell = (targetCells && targetCells.length) ? targetCells[0] : -1;
                const ptRaw = folderViewLayer.view.view.mapToItem(dropArea, x, y);
                const gridView = folderViewLayer.view.view;
                const ptCell = cell >= 0
                    ? gridView.contentItem.mapToItem(dropArea,
                        (cell % pos.perStripe) * cw + cw / 2,
                        Math.floor(cell / pos.perStripe) * ch + ch / 2)
                    : ptRaw;
                // Plasma adds half a cell to drop coordinates, so the snapped cell
                // can land just outside a gate even when the pointer was inside.
                let target = gateChrome.gateAt(ptRaw.x, ptRaw.y);
                if (target < 0) target = gateChrome.gateAt(ptCell.x, ptCell.y);

                // Locked gates: members may not leave or be reordered, but new
                // icons dropped in from outside are appended at the end.
                const fromLocked = gateChrome.gates.some(f =>
                    f.locked === true && urls.some(u => gateChrome.gateHasIcon(f, u)));
                const reorderLocked = target >= 0 && gateChrome.gates[target].locked === true
                    && urls.some(u => gateChrome.gateHasIcon(gateChrome.gates[target], u));
                console.log("GATES_MOVE urls=" + urls.length + " cell=" + cell
                    + " pt=" + Math.round(ptRaw.x) + "," + Math.round(ptRaw.y)
                    + " target=" + target + " fromLocked=" + fromLocked
                    + " reorderLocked=" + reorderLocked);
                if (fromLocked || reorderLocked) {
                    folderViewLayer.view.revertMoves(moves);
                    return;
                }
                gateChrome.assignDroppedIcons(urls, ptRaw.x, ptRaw.y, target);
            }
        }

        PlasmaCore.Action {
            id: configAction
            text: i18nc("@action:inmenu opens config dialog", "Desktop and Wallpaper")
            icon.name: "preferences-desktop-wallpaper"
            shortcut:"Ctrl+Shift+D"
            onTriggered: Plasmoid.containment.configureRequested(Plasmoid)
        }

        PlasmaCore.Action {
            id: newGateAction
            text: "New Gate"
            icon.name: "list-add"
            onTriggered: {
                const cw = folderViewLayer.view ? folderViewLayer.view.cellWidth : 104;
                const ch = folderViewLayer.view ? folderViewLayer.view.cellHeight : 104;
                const w = cw * 3, h = ch * 4;
                const x = Math.round((dropArea.width - w) / 2 / cw) * cw;
                const topInset = gateChrome.titleH;
                const y = topInset + Math.round(
                    Math.max(0, dropArea.height - h - topInset) / 2 / ch) * ch;
                gateLayer.addGate(x, y, w, h);
            }
        }
        PlasmaCore.Action {
            id: snapIconsAction
            text: "Snap icons into gates"
            icon.name: "view-grid"
            onTriggered: gateLayer.snapIcons()
        }
        PlasmaCore.Action {
            id: quickHideAction
            text: gateLayer.quickHidden ? "Quick Show" : "Quick Hide"
            icon.name: "view-hidden"
            onTriggered: gateLayer.toggleQuickHide()
        }

        component RemoveGateAction : PlasmaCore.Action {
            required property int gateIndex
            text: gateIndex < gateChrome.gates.length
                ? "Remove Gate: " + (gateChrome.gates[gateIndex].title || ("Gate " + (gateIndex + 1)))
                : ""
            icon.name: "list-remove"
            visible: gateIndex < gateChrome.gates.length
            enabled: visible
            onTriggered: gateChrome.removeGate(gateIndex)
        }
        RemoveGateAction { id: rmGate0; gateIndex: 0 }
        RemoveGateAction { id: rmGate1; gateIndex: 1 }
        RemoveGateAction { id: rmGate2; gateIndex: 2 }
        RemoveGateAction { id: rmGate3; gateIndex: 3 }
        RemoveGateAction { id: rmGate4; gateIndex: 4 }
        RemoveGateAction { id: rmGate5; gateIndex: 5 }

        // FolderModel lists asynchronously; snap once icons are present.
        Timer {
            id: snapDelayTimer
            interval: 1500
            repeat: false
            running: false
            onTriggered: gateChrome.snapIcons()
        }

        Component.onCompleted: {
            // Layout bindings need to be set delayed; the intermediate steps as the other bindings happen cause loops
            Qt.callLater( () => {
                dropArea.Layout.minimumWidth = Qt.binding(() => root.minimumFolderSize.width)
                dropArea.Layout.minimumHeight = Qt.binding(() => root.minimumFolderSize.height)

                dropArea.Layout.preferredWidth = Qt.binding(() => root.preferredFolderSize.width)
                dropArea.Layout.preferredHeight = Qt.binding(() => root.preferredFolderSize.height)

                // Maximum size is intentionally unbounded
            })

            if (!Plasmoid.isContainment) {
                return;
            }

            Plasmoid.setInternalAction("configure", configAction)
            Plasmoid.contextualActions.push(newGateAction, snapIconsAction, quickHideAction,
                rmGate0, rmGate1, rmGate2, rmGate3, rmGate4, rmGate5);
        }
    }
}
