# Kitty terminal

`den.aspects.dev.terminal.kitty` configures Kitty via Home Manager, sets the
font from `user.preferences.monofont` (see
[preferences.md](../../../../../docs/preferences.md)), adds Niri's `Mod+W` quick-access
terminal bind (`kitten quick-access-terminal`), and enables git integration
when `den.aspects.dev.tools.git` is included.

<!-- toc -->

- [Choosing `fontFeatures` (step-by-step)](#choosing-fontfeatures-step-by-step)
- [Quick-access terminal](#quick-access-terminal)

<!-- tocstop -->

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

## Quick-access terminal

`Mod+W` toggles it on Niri. It exports `KITTY_QUICK_ACCESS=1`, by which
`dev.shells.nushell.zellij` skips attaching Zellij inside the popup.
