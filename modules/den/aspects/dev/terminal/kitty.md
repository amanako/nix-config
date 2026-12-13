# Kitty terminal

`den.aspects.dev.terminal.kitty` configures Kitty via Home Manager, sets the
font from `user.preferences.monofont`, adds Niri's `Mod+W` quick-access
terminal bind (`kitten quick-access-terminal`), and enables git integration
when `den.aspects.dev.tools.git` is included.

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Choosing `fontFeatures` (step-by-step)](#choosing-fontfeatures-step-by-step)
- [Keybindings and quick-access terminal](#keybindings-and-quick-access-terminal)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  den.aspects.dev.terminal.kitty
];
```

Settings under `user.settings.dev.terminal.kitty.fontOptions`:

| Setting | Default | Purpose |
|---|---|---|
| `fontSize` | `14` | Monospace font size in points (`lib.mkForce` over Stylix's default). |
| `fontFeatures` | `null` | HarfBuzz `font_features` string passed to Kitty (e.g. `"JetBrainsMono-Regular +ss01 +zero"`). |

The font package and family name come from `user.preferences.monofont` (see
[preferences.md](../../../../../docs/preferences.md)).

## Choosing `fontFeatures` (step-by-step)

Home Manager's `programs.kitty.font` option carries no OpenType feature flags,
and a bare feature list without a PostScript face name applies to fallback fonts
as well. Prefix features with the font's exact PostScript name:

1. Run Kitty's interactive font picker:

   ```bash
   kitten choose-font
   ```

2. Pick your font family/style and toggle OpenType features to preview them.
3. Note the PostScript face name and feature tags shown (for example
   `VictorMonoNF-Regular +ss08`).
4. Set `fontFeatures` in your user entry:

   ```nix
   # modules/users/<user>/entry/<user>.nix
   settings.dev.terminal.kitty.fontOptions = {
     fontSize = 14;
     fontFeatures = "VictorMonoNF-Regular +ss08";
   };
   ```

## Keybindings and quick-access terminal

- `Ctrl+C` copies when text is selected, otherwise sends interrupt.
- `Ctrl+Shift+T` / `Ctrl+Shift+Enter` open a new tab / window in the current directory.
- `Alt+H` / `Alt+L` switch tabs; `Alt+J` / `Alt+K` switch windows.
- `Mod+W` (via `niriSettings`) toggles `kitten quick-access-terminal`, which
  exports `KITTY_QUICK_ACCESS=1` so `dev.shells.nushell.zellij` skips
  auto-attaching Zellij inside the popup.

## Caveats

- **`monofont.package` must exist in nixpkgs.** `kitty.nix` resolves
  `user.preferences.monofont.package` with `attrByPath` and throws on typos.
