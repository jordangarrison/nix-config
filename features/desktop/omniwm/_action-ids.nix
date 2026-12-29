# Every hotkey action id in OmniWM 0.7.4 (ActionCatalog). Version 4 of the
# schema needs each id exactly once. The ".9" workspace ids are optional
# and exist because workspace 10 is defined in ./layout.nix. Update this list when
# nixpkgs moves OmniWM to a release that adds or removes actions.
{ lib }:
let
  range = from: to: map toString (lib.range from to);
in
lib.concatLists [
  (lib.concatMap (n: [
    "toggleScratchpad.${n}"
    "assignFocusedWindowToScratchpad.${n}"
  ]) (range 1 10))
  (lib.concatMap (n: [
    "switchWorkspace.${n}"
    "moveToWorkspace.${n}"
  ]) (range 0 9))
  (lib.concatMap (n: [
    "switchWorkspaceSlot.${n}"
    "moveToWorkspaceSlot.${n}"
  ]) (range 1 9))
  [
    "workspaceBackAndForth"
    "switchWorkspace.next"
    "switchWorkspace.previous"
    "focus.left"
    "focus.down"
    "focus.up"
    "focus.right"
    "focusPrevious"
    "focusDownOrLeft"
    "focusUpOrRight"
    "focusWindowTop"
    "focusWindowBottom"
    "focusWindowDownOrTop"
    "focusWindowUpOrBottom"
    "focusWindowOrWorkspaceDown"
    "focusWindowOrWorkspaceUp"
    "centerColumn"
    "centerVisibleColumns"
    "moveWindowToWorkspaceUp"
    "moveWindowToWorkspaceDown"
    "moveColumnToWorkspaceUp"
    "moveColumnToWorkspaceDown"
  ]
  (map (n: "moveColumnToWorkspace.${n}") (range 0 9))
  [
    "move.left"
    "move.down"
    "move.up"
    "move.right"
    "moveWindowDown"
    "moveWindowUp"
    "moveWindowDownOrToWorkspaceDown"
    "moveWindowUpOrToWorkspaceUp"
    "consumeWindowIntoColumn"
    "expelWindowFromColumn"
    "focusMonitorNext"
    "focusMonitorPrevious"
    "focusMonitorLast"
    "moveWorkspaceToMonitor.left"
    "moveWorkspaceToMonitor.right"
    "moveWorkspaceToMonitor.up"
    "moveWorkspaceToMonitor.down"
    "moveWindowToMonitor.left"
    "moveWindowToMonitor.right"
    "moveWindowToMonitor.up"
    "moveWindowToMonitor.down"
    "toggleFullscreen"
    "toggleNativeFullscreen"
    "moveColumn.left"
    "moveColumn.right"
    "moveColumn.up"
    "moveColumn.down"
    "moveColumnToFirst"
    "moveColumnToLast"
    "toggleColumnTabbed"
    "focusColumnFirst"
    "focusColumnLast"
  ]
  (map (n: "focusColumn.${n}") (range 0 8))
  (map (n: "focusWindowInColumn.${n}") (range 1 9))
  (map (n: "moveColumnToIndex.${n}") (range 1 9))
  [
    "cycleSizeForward"
    "cycleSizeBackward"
    "cycleWindowPrimarySpanForward"
    "cycleWindowPrimarySpanBackward"
    "cycleWindowSecondarySpanForward"
    "cycleWindowSecondarySpanBackward"
    "toggleContainerFullPrimarySpan"
    "expandContainerToAvailablePrimarySpan"
    "resetWindowSecondarySpan"
    "setContainerPrimarySpan.decrease10Percent"
    "setContainerPrimarySpan.increase10Percent"
    "setWindowPrimarySpan.decrease10Percent"
    "setWindowPrimarySpan.increase10Percent"
    "setWindowSecondarySpan.decrease10Percent"
    "setWindowSecondarySpan.increase10Percent"
    "balanceSizes"
    "moveToRoot"
    "toggleSplit"
    "swapSplit"
    "resizeGrow.horizontal"
    "resizeGrow.vertical"
    "resizeShrink.horizontal"
    "resizeShrink.vertical"
    "resizeFocusedWindow.grow"
    "resizeFocusedWindow.shrink"
    "preselect.left"
    "preselect.right"
    "preselect.up"
    "preselect.down"
    "preselectClear"
    "openCommandPalette"
    "raiseAllFloatingWindows"
    "rescueOffscreenWindows"
    "toggleFocusedWindowFloating"
    "closeFocusedWindow"
    "openMenuAnywhere"
    "setWindowMark"
    "removeWindowMark"
    "toggleWorkspaceBarVisibility"
    "toggleHiddenBarPanel"
    "toggleQuakeTerminal"
    "toggleWorkspaceLayout"
    "toggleOverview"
    "toggleSystemStats"
  ]
]
