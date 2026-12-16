{
  den,
  lib,
  ...
}: let
  mkTailscaleExposure = import ../../../lib/tailscale-exposure.nix lib den;

  mkTailscaleServe = args: mkTailscaleExposure (args // {mode = "serve";});
  mkTailscaleFunnel = args: mkTailscaleExposure (args // {mode = "funnel";});
in {
  _module.args = {
    inherit mkTailscaleExposure mkTailscaleServe mkTailscaleFunnel;
  };
  # Public API for consumers outside this flake; aspects use the module args.
  flake.lib = {
    inherit mkTailscaleExposure mkTailscaleServe mkTailscaleFunnel;
  };
}
