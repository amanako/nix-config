# `amanako.lib`: helpers shared by this flake's modules, defined next to them
# under modules/den/lib/ (e.g. `amanako.lib.strictMerge`).
#
# Not `den.lib`: that option is internal to den, and its `unspecified` type
# would silently combine a helper of ours with a same-named one den adds
# later. `raw` makes a repeated name fail as "defined multiple times".
#
# Modules read it through the `amanako` module arg, so class lambdas that
# take their own `config` (Home Manager, NixOS) don't shadow it. Use it in
# value position only, never in `imports`.
{
  lib,
  config,
  ...
}: {
  options.amanako.lib = lib.mkOption {
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = {};
    description = "Helpers shared by this flake's modules.";
  };

  config._module.args.amanako = config.amanako;
}
