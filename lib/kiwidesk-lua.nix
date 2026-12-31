# Renders Nix values to the KiwiDesk Lua calls that init.lua is made of.
# Follows the Home Manager Hyprland module's Lua conventions:
# - literals go through lib.generators.toLua
# - { _args = [ ... ]; } renders as a multi-argument call, not a table
# - a list value renders one call per element
#
# Verb keys map one-to-one to the Lua reference:
# - settings.set_gap_global renders KiwiDesk.set_gap_global(...)
# - settings."bsp.set_ratio_h" and settings.bsp.set_ratio_h both render
#   bsp.set_ratio_h(...)
{ lib }:
let
  inherit (lib)
    attrNames
    concatMapStringsSep
    concatStringsSep
    elem
    filter
    hasInfix
    isAttrs
    isList
    sort
    ;

  toLua = lib.generators.toLua { multiline = false; };

  # The namespace tables KiwiDesk exposes as bare Lua globals, as
  # `kiwidesk list_commands --json` groups them. Drives the nested
  # spelling only; a quoted dotted key needs no list entry, so a new
  # namespace upstream keeps working the day it ships.
  namespaces = [
    "animations"
    "app_bar"
    "app_rule"
    "border"
    "bsp"
    "drag"
    "floating"
    "gesture"
    "grid"
    "kiwihub"
    "kiwishelf"
    "kiwivision"
    "look"
    "maximize"
    "monocle"
    "mouse"
    "pocket"
    "quit"
    "scroll"
    "scroll_gesture"
    "shortcut"
    "space_bar"
    "stack"
    "sticky"
    "tiling"
    "track"
  ];

  # A verb on the KiwiDesk table needs the prefix; a dotted key names a
  # namespace table, which Lua exposes as a bare global.
  qualified = name: if hasInfix "." name then name else "KiwiDesk.${name}";

  # An attrset carrying _args renders as positional arguments instead of a
  # table, so every KiwiDesk verb signature is expressible.
  renderLuaArgs =
    value:
    if isAttrs value && value ? _args then
      concatMapStringsSep ", " toLua value._args
    else
      toLua value;

  renderCall = name: value: "${qualified name}(${renderLuaArgs value})";

  renderVerb =
    name: value:
    if isList value then
      concatStringsSep "\n" (map (renderCall name) (filter (v: v != null) value))
    else
      renderCall name value;

  # A namespace attrset holds one verb per key, rendered as that
  # namespace's calls; anything else is the verb's own value.
  renderEntry =
    name: value:
    if elem name namespaces && isAttrs value && !value ? _args then
      let
        verbs = lib.filterAttrs (_: v: v != null) value;
        renderInner = verb: renderVerb "${name}.${verb}" verbs.${verb};
      in
      concatStringsSep "\n" (map renderInner (sort (a: b: a < b) (attrNames verbs)))
    else
      renderVerb name value;

  renderSettings =
    settings:
    concatStringsSep "\n" (
      filter (l: l != "") (
        map (name: renderEntry name settings.${name}) (
          sort (a: b: a < b) (attrNames (lib.filterAttrs (_: v: v != null) settings))
        )
      )
    );

  # A binding body is either a raw Lua string (lua) or a call the
  # renderer builds (command + args); exactly one of the two. The `?`
  # guards keep hand-built attrsets without either key working.
  bindingBody =
    chord: binding:
    if binding ? lua && binding.lua != null then
      if binding ? command && binding.command != null then
        throw "programs.kiwidesk: binding '${chord}' sets both command and lua; pick one"
      else
        binding.lua
    else if binding ? command && binding.command != null then
      "${qualified binding.command}(${concatMapStringsSep ", " toLua binding.args})"
    else
      throw "programs.kiwidesk: binding '${chord}' needs exactly one of command or lua";

  renderBinding =
    chord: binding:
    let
      opts = lib.filterAttrs (_: v: v != null) {
        inherit (binding) desc group symbol;
      };
      optText = lib.optionalString (opts != { }) ", ${toLua opts}";
    in
    "KiwiDesk.bind(${toLua chord}, function() ${bindingBody chord binding} end${optText})";

  renderBindings =
    bindings:
    concatStringsSep "\n" (
      map (chord: renderBinding chord bindings.${chord}) (
        sort (a: b: a < b) (attrNames bindings)
      )
    );

  renderLayer =
    name: layer:
    let
      # define_layer takes plain functions: a desc, group or symbol on a
      # layer bind would be dropped silently, so refuse it here.
      checkOpts =
        key:
        let
          b = layer.binds.${key};
        in
        if (b ? desc && b.desc != null) || (b ? group && b.group != null) || (b ? symbol && b.symbol != null) then
          throw "programs.kiwidesk: layer '${name}' bind '${key}' sets desc, group or symbol; define_layer takes plain functions"
        else
          true;
      keys = map (key: builtins.seq (checkOpts key) key) (sort (a: b: a < b) (attrNames layer.binds));
      entries = map (key: "[${toLua key}] = function() ${bindingBody key layer.binds.${key}} end,") keys;
      iconText = lib.optionalString (layer ? icon && layer.icon != null) ", ${toLua layer.icon}";
    in
    "KiwiDesk.define_layer(${toLua name}, {\n${concatStringsSep "\n" entries}\n}${iconText})";

  renderLayers =
    layers:
    concatStringsSep "\n" (
      map (name: renderLayer name layers.${name}) (
        sort (a: b: a < b) (attrNames layers)
      )
    );
in
{
  inherit namespaces renderLuaArgs renderSettings renderBindings renderLayers;
}
