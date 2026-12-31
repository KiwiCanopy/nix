# Eval-time unit tests for lib/kiwidesk-lua.nix. Each case asserts the
# exact rendered Lua, so escaping, ordering and the call grammar are all
# pinned. The list is forced by the derivation's `results` attribute.
{
  pkgs,
  lua,
}:
let
  lib = pkgs.lib;

  assertEq =
    what: got: want:
    if got == want then
      true
    else
      throw "kiwidesk-lua ${what}: got\n${got}\nwant\n${want}";

  results = [
    (assertEq "atom" (lua.renderSettings { set_gap_global = 8; }) ''
      KiwiDesk.set_gap_global(8)'')

    (assertEq "float" (lua.renderSettings { "bsp.set_ratio_h" = 0.55; }) ''
      bsp.set_ratio_h(0.55)'')

    (assertEq "table arg" (lua.renderSettings {
      set_gap_global = {
        top = 6;
        bottom = 6;
      };
    }) ''
      KiwiDesk.set_gap_global({ ["bottom"] = 6, ["top"] = 6 })'')

    (assertEq "positional args" (lua.renderSettings { set_mode = { _args = [ "mail" "stack" ]; }; }) ''
      KiwiDesk.set_mode("mail", "stack")'')

    (assertEq "repeated calls" (lua.renderSettings {
      set_gap_override = [
        {
          _args = [
            "mail"
            8
          ];
        }
        {
          _args = [
            "chat"
            12
          ];
        }
      ];
    }) ''
      KiwiDesk.set_gap_override("mail", 8)
      KiwiDesk.set_gap_override("chat", 12)'')

    (assertEq "nested namespace" (lua.renderSettings {
      bsp.set_ratio_h = 0.55;
      animations.set_duration = 200;
    }) ''
      animations.set_duration(200)
      bsp.set_ratio_h(0.55)'')

    (assertEq "namespace attrset" (lua.renderSettings {
      bsp = {
        set_strategy = "alternating";
        set_ratio_h = 0.55;
      };
    }) ''
      bsp.set_ratio_h(0.55)
      bsp.set_strategy("alternating")'')

    (assertEq "quoted dotted key" (lua.renderSettings { "scroll.set_anchor" = "center"; }) ''
      scroll.set_anchor("center")'')

    (assertEq "null drops the verb" (lua.renderSettings {
      set_gap_global = null;
      set_resize_step = 30;
    }) ''
      KiwiDesk.set_resize_step(30)'')

    (assertEq "empty namespace renders nothing" (lua.renderSettings {
      bsp = { };
      set_gap_global = 8;
    }) ''
      KiwiDesk.set_gap_global(8)'')

    (assertEq "string escaping" (lua.renderSettings {
      set_space_icon = {
        _args = [
          2
          "he\"llo\\x"
        ];
      };
    }) ''
      KiwiDesk.set_space_icon(2, "he\"llo\\x")'')

    (assertEq "binding" (lua.renderBindings {
      "ctrl+alt+h" = {
        command = "focus";
        args = [ "left" ];
        desc = "Focus left";
        group = null;
        symbol = null;
      };
    }) ''
      KiwiDesk.bind("ctrl+alt+h", function() KiwiDesk.focus("left") end, { ["desc"] = "Focus left" })'')

    (assertEq "binding to a namespace verb" (lua.renderBindings {
      "ctrl+alt+r" = {
        command = "scroll.set_anchor";
        args = [ "center" ];
        desc = null;
        group = null;
        symbol = null;
      };
    }) ''
      KiwiDesk.bind("ctrl+alt+r", function() scroll.set_anchor("center") end)'')

    (assertEq "binding with raw lua" (lua.renderBindings {
      "ctrl+alt+semicolon" = {
        command = null;
        lua = ''KiwiDesk.switch_layer("special")'';
        args = [ ];
        desc = "Enter special layer";
        group = null;
        symbol = null;
      };
    }) ''
      KiwiDesk.bind("ctrl+alt+semicolon", function() KiwiDesk.switch_layer("special") end, { ["desc"] = "Enter special layer" })'')

    (assertEq "layer" (lua.renderLayers {
      special = {
        icon = null;
        binds = {
          h = {
            command = "resize";
            args = [
              "x"
              (-50)
            ];
            lua = null;
            desc = null;
            group = null;
            symbol = null;
          };
          "shift+h" = {
            command = null;
            lua = ''KiwiDesk.move_floating("x", -40)'';
            args = [ ];
            desc = null;
            group = null;
            symbol = null;
          };
        };
      };
    }) ''
      KiwiDesk.define_layer("special", {
      ["h"] = function() KiwiDesk.resize("x", -50) end,
      ["shift+h"] = function() KiwiDesk.move_floating("x", -40) end,
      })'')

    (assertEq "layer with icon sorts after bindings" (lua.renderLayers {
      media = {
        icon = "play.circle";
        binds."space".lua = "KiwiDesk.toggle_play()";
      };
      special = {
        icon = null;
        binds."esc".lua = ''KiwiDesk.switch_layer("default")'';
      };
    }) ''
      KiwiDesk.define_layer("media", {
      ["space"] = function() KiwiDesk.toggle_play() end,
      }, "play.circle")
      KiwiDesk.define_layer("special", {
      ["esc"] = function() KiwiDesk.switch_layer("default") end,
      })'')

    (assertEq "layer bind options throw" (
      builtins.tryEval (lua.renderLayers {
        special.binds.h = {
          command = "focus";
          args = [ "left" ];
          lua = null;
          desc = "no place in a layer";
          group = null;
          symbol = null;
        };
      })
    ).success false)

    (assertEq "binding with both command and lua throws" (
      builtins.tryEval (lua.renderBindings {
        "ctrl+alt+h" = {
          command = "focus";
          args = [ "left" ];
          lua = ''KiwiDesk.focus("left")'';
          desc = null;
          group = null;
          symbol = null;
        };
      })
    ).success false)

    (assertEq "chords sort" (lua.renderBindings {
      "ctrl+alt+z" = {
        command = "focus";
        args = [ "up" ];
        desc = null;
        group = null;
        symbol = null;
      };
      "ctrl+alt+a" = {
        command = "focus";
        args = [ "down" ];
        desc = null;
        group = null;
        symbol = null;
      };
    }) ''
      KiwiDesk.bind("ctrl+alt+a", function() KiwiDesk.focus("down") end)
      KiwiDesk.bind("ctrl+alt+z", function() KiwiDesk.focus("up") end)'')
  ];
in
pkgs.runCommand "kiwidesk-lua" { inherit results; } ''
  touch $out
''
