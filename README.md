<div align="center">

<img src="https://kiwicanopy.com/brand/icon-512.png" alt="KiwiCanopy" width="96">

# KiwiCanopy Nix flake

</div>

Nix packages and Home Manager modules for [KiwiCanopy](https://kiwicanopy.com) apps. Each
package repackages the app's signed, notarized release as it ships.
Nothing is built from source, so the code signature, and with it
macOS's Accessibility grant, survives every update.

| App | Package | Home Manager module |
|---|---|---|
| [KiwiDesk](https://kiwidesk.kiwicanopy.com/) | `kiwidesk` | `programs.kiwidesk` |

Apple silicon Macs only (`aarch64-darwin`).

## KiwiDesk with Home Manager

```nix
{
  inputs.kiwicanopy.url = "github:KiwiCanopy/nix";

  # in your Home Manager configuration:
  imports = [ inputs.kiwicanopy.homeModules.kiwidesk ];

  targets.darwin.copyApps.enable = true; # the default from stateVersion 25.11
  programs.kiwidesk = {
    enable = true;
    # initLua = builtins.readFile ./init.lua;  # optional
  };
}
```

The module needs `targets.darwin.copyApps`. A symlinked app moves to
a new `/nix/store` path on every update, which leaves KiwiDesk's
login item pointing at an old copy.

### Declaring settings

`programs.kiwidesk.settings` renders to Lua calls in `init.lua`, so
the [Lua reference](https://kiwidesk.kiwicanopy.com/docs/lua-reference/)
maps one-to-one. Keys are verbs; a dotted key (quoted or nested) calls
a namespace table:

```nix
programs.kiwidesk = {
  enable = true;

  settings = {
    set_gap_global = { top = 6; bottom = 6; left = 10; right = 10; };
    bsp.set_ratio_h = 0.55;
    animations.set_duration = 200;
    set_mode = { _args = [ "mail" "stack" ]; };  # positional arguments
  };

  bindings."ctrl+alt+h" = {
    command = "focus";
    args = [ "left" ];
    desc = "Focus left";
  };

  # A chord that needs raw Lua: functions, conditions, several calls.
  bindings."ctrl+alt+semicolon" = {
    lua = ''
      KiwiDesk.switch_layer("special")
      KiwiDesk.exec("open -g hammerspoon://kw-layer-on")
    '';
  };

  # Alternate keybinding sets, entered with switch_layer.
  layers.special = {
    icon = "wand.and.stars";
    binds = {
      h.lua = '' KiwiDesk.resize("x", -50) '';
      "shift+h".lua = '' KiwiDesk.move_floating("x", -40) '';
    };
  };

  # Custom Lua, appended last - text or a path to a .lua file.
  # initLua = '' KiwiDesk.on(...) ... '';
  # initLua = ./kiwidesk-init.lua;
};
```

A namespace verb nests under its namespace (`bsp.set_ratio_h`), exactly
as the Lua reference groups it. A value's shape sets the call: an atom
or attrset is the single argument, `{ _args = [ ... ]; }` spreads the
list as positional arguments, and a list makes one call per element
(`set_mode` twice for two Spaces). `null` drops a verb, so an empty
`settings` renders nothing and a hooks-only setup stays GUI-managed.
A binding names a `command` with `args`, or carries a `lua` body for
chords a single call cannot express; every binding needs exactly one
of the two. A layer holds `binds` in the same shape plus an optional
menu-bar `icon`, and is entered by a binding that calls
`KiwiDesk.switch_layer` with its name.
For a namespace too new for the module to know, write the verb as one
quoted key: `settings."kiwipad.set_x" = 1;`. Settings apply without a
restart: a switch that changes `init.lua` sends
`kiwidesk reload_config` (turn off with `reloadConfigOnSwitch = false`).

To update:

```sh
nix flake update kiwicanopy && home-manager switch
```

KiwiDesk's own updater stays off for this copy, and Settings says
updates come from Home Manager.

### What the module manages

- The app in `~/Applications/Home Manager Apps` and `kiwidesk` on
  your `PATH`.
- `~/.config/KiwiDesk/init.lua`, when you set `settings`, `bindings`,
  `layers` or `initLua`.
- Two defaults that tell KiwiDesk Home Manager installs its updates.

Profiles, `gui.json` and every other file in `~/.config/KiwiDesk`
stay the app's. KiwiDesk rewrites them itself, so the module never
touches them. Declaring a setting keeps KiwiDesk from seeding
`gui.json` on a fresh desk; declaring a binding makes `init.lua` the
config owner, and Settings offers *Adopt into Visual Editor*.

### Rolling back

Going back to an older Home Manager generation can meet profiles a
newer KiwiDesk has already upgraded. The older version cannot read
them. Before rolling back across a KiwiDesk update, back up the
contents of `~/.config/KiwiDesk`.

### License

The Nix expressions in this repository are [MIT](LICENSE).
KiwiDesk itself is licensed under BSL 1.1, which nixpkgs counts as unfree.
This flake allows exactly its own packages. If you take the package
from the overlay into your own nixpkgs instead, allow it there:

```nix
nixpkgs.config.allowUnfreePredicate = pkg:
  builtins.elem (lib.getName pkg) [ "kiwidesk" ];
```

## Without Home Manager

```sh
nix run github:KiwiCanopy/nix#kiwidesk -- --version
```

## Updates to this repository

Each app's release workflow rewrites its own
`pkgs/<app>/source.json` when a release is published, so two apps'
releases never write the same file.
