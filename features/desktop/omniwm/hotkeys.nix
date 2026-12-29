# Mod key and keys, the same flow as features/desktop/niri/keybindings.nix.
{
  features.omniwm.homeDarwin = { lib, ... }:
    let
      # Mod key. OmniWM's "Hyper" is a modifier set that one physical key
      # produces while held. Right Command acts as Option+Command here. Control
      # and Shift stay out of the set, so Mod+Ctrl and Mod+Shift are distinct
      # chords, the same as on niri.
      hyperTrigger = "Right Command";
      modMods = [
        "Option"
        "Command"
      ];

      # OmniWM writes modifiers in this order.
      modifierOrder = [
        "Control"
        "Option"
        "Shift"
        "Command"
      ];
      modsWith =
        extraMods:
        let
          mods = modMods ++ extraMods;
        in
        lib.concatStringsSep "+" (lib.filter (m: lib.elem m mods) modifierOrder);
      chord = extraMods: key: "${modsWith extraMods}+${key}";

      mod = modsWith [ ];
      modShift = modsWith [ "Shift" ];
      modCtrl = modsWith [ "Control" ];

      hotkeyIds = import ./_action-ids.nix { inherit lib; };

      # Niri binds (../niri/keybindings.nix) mapped to OmniWM actions.
      # Every other action is Unassigned, so OmniWM's Option defaults do not
      # take keys from Emacs and other apps. OmniWM has no spawn action, so the
      # app launchers (Mod+Return, Mod+B, Mod+E, ...) are not here.
      niriFlow =
        let
          digit = n: if n == 10 then "0" else toString n;
          workspaceBinds = lib.listToAttrs (
            lib.concatMap (n: [
              (lib.nameValuePair "switchWorkspace.${toString (n - 1)}" (chord [ ] (digit n)))
              (lib.nameValuePair "moveToWorkspace.${toString (n - 1)}" (chord [ "Shift" ] (digit n)))
            ]) (lib.range 1 10)
          );
        in
        workspaceBinds
        // {
          # Window controls
          "closeFocusedWindow" = "${mod}+Q";
          "toggleFocusedWindowFloating" = "${mod}+V";
          "toggleContainerFullPrimarySpan" = "${mod}+M"; # maximize-column
          "toggleFullscreen" = "${modShift}+M";

          # Focus (vim keys). OmniWM gives each action one binding, so the
          # niri arrow-key duplicates are dropped.
          "focus.left" = "${mod}+H";
          "focus.right" = "${mod}+L";
          "focus.down" = "${mod}+J";
          "focus.up" = "${mod}+K";

          # Move. OmniWM's "move.left/right" consumes or expels across columns;
          # niri's Mod+Shift+H/L moves the whole column, which is moveColumn.
          "moveColumn.left" = "${modShift}+H";
          "moveColumn.right" = "${modShift}+L";
          "moveWindowDown" = "${modShift}+J";
          "moveWindowUp" = "${modShift}+K";

          # Column membership and display
          "consumeWindowIntoColumn" = "${modCtrl}+H";
          "expelWindowFromColumn" = "${modCtrl}+L";
          "toggleColumnTabbed" = "${mod}+T";
          "centerColumn" = "${mod}+G";

          # Sizing (step is niri.resizeStepPercent in ./layout.nix)
          "setContainerPrimarySpan.decrease10Percent" = "${mod}+Minus";
          "setContainerPrimarySpan.increase10Percent" = "${mod}+Equal";
          "setWindowSecondarySpan.decrease10Percent" = "${modShift}+Minus";
          "setWindowSecondarySpan.increase10Percent" = "${modShift}+Equal";
          "cycleSizeForward" = "${mod}+R"; # switch-preset-column-width

          # Workspaces up and down
          "switchWorkspace.next" = "${mod}+Page Down";
          "switchWorkspace.previous" = "${mod}+Page Up";
          "moveWindowToWorkspaceDown" = "${modShift}+Page Down";
          "moveWindowToWorkspaceUp" = "${modShift}+Page Up";

          # Monitors
          "focusMonitorPrevious" = "${mod}+Comma";
          "focusMonitorNext" = "${mod}+Period";
          "moveWindowToMonitor.left" = "${modShift}+Comma";
          "moveWindowToMonitor.right" = "${modShift}+Period";

          # Overview, command menu, terminal
          "toggleOverview" = "${mod}+Tab";
          "openCommandPalette" = "${mod}+D"; # stands in for the which-key menu
          "toggleQuakeTerminal" = "${mod}+Grave";
        };

      unknownBinds = lib.subtractLists hotkeyIds (lib.attrNames niriFlow);
      duplicateIds = lib.subtractLists (lib.unique hotkeyIds) hotkeyIds;
    in
    {
      assertions = [
        {
          assertion = unknownBinds == [ ];
          message = "omniwm: niriFlow binds unknown action ids: ${toString unknownBinds}";
        }
        {
          assertion = duplicateIds == [ ];
          message = "omniwm: hotkeyIds has duplicates: ${toString duplicateIds}";
        }
        {
          assertion =
            let
              bound = lib.attrValues niriFlow;
            in
            lib.length bound == lib.length (lib.unique bound);
          message = "omniwm: two actions in niriFlow share one key chord";
        }
      ];

      programs.omniwm.settings = {
        general = {
          hotkeysEnabled = true;
          systemHyperTrigger = hyperTrigger;
          hyperKeyModifiers = lib.concatStringsSep "+" modMods;
        };

        hotkeys = map (id: {
          inherit id;
          binding = niriFlow.${id} or "Unassigned";
        }) hotkeyIds;
      };
    };
}
