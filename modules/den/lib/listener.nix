# Helpers for a service aspect that owns its listener (see docs/design.md,
# "A service owns its listener"):
#
# - `amanako.lib.listenOptions {name; port; ...}`: the `listenAddress` and
#   `listenPort` host settings, defaulting to loopback and to `port`. Pass
#   `prefix = "web"` for `webAddress`/`webPort`.
# - `amanako.lib.listenClaim {listener; owner; name;}`: the `ports` claim for
#   it, `local` on loopback and `any` elsewhere.
# - `amanako.lib.listenFirewall listener`: opens the port in the firewall when
#   the address isn't loopback, since it is then reached directly.
# - `amanako.lib.listenHostPort listener`: `address:port`, bracketing IPv6.
# - `amanako.lib.connectAddress listener`: the address another service on the
#   host connects to: loopback for a wildcard address, the address otherwise.
#   `amanako.lib.connectTo listener` is the listener with that address.
#
# `listener` is `{address; port;}`, read from the settings with
# `amanako.lib.listenerOf cfg` (or `listenerOf' "web" cfg`).
{
  lib,
  config,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  isLoopback = address: lib.hasPrefix "127." address || address == "::1" || address == "localhost";
  isWildcard = address: address == "0.0.0.0" || address == "::";

  optionNames = prefix:
    if prefix == "listen"
    then {
      address = "listenAddress";
      port = "listenPort";
    }
    else {
      address = "${prefix}Address";
      port = "${prefix}Port";
    };
in {
  amanako.lib = {
    listenOptions = {
      name,
      port,
      prefix ? "listen",
    }: let
      names = optionNames prefix;
    in {
      ${names.address} = mkOption {
        type = types.str;
        default = "127.0.0.1";
        example = "0.0.0.0";
        description = ''
          Address ${name} listens on. On loopback, the default, it is reached
          through an exposure on this host (Tailscale, Cloudflare, ...). Any
          other address is reached directly, and its port is opened in the
          firewall.
        '';
      };

      ${names.port} = mkOption {
        type = types.port;
        default = port;
        description = "Port ${name} listens on.";
      };
    };

    listenerOf' = prefix: cfg: let
      names = optionNames prefix;
    in {
      address = cfg.${names.address};
      port = cfg.${names.port};
    };

    listenerOf = config.amanako.lib.listenerOf' "listen";

    listenHostPort = listener:
      if lib.hasInfix ":" listener.address
      then "[${listener.address}]:${toString listener.port}"
      else "${listener.address}:${toString listener.port}";

    connectAddress = listener:
      if listener.address == "::"
      then "::1"
      else if isWildcard listener.address
      then "127.0.0.1"
      else listener.address;

    connectTo = listener: listener // {address = config.amanako.lib.connectAddress listener;};

    listenClaim = {
      listener,
      owner,
      name,
    }: {
      inherit (listener) port;
      scope =
        if isLoopback listener.address
        then "local"
        else "any";
      inherit owner;
      description = "${name} on ${listener.address}";
    };

    listenFirewall = listener:
      lib.mkIf (!isLoopback listener.address) {
        allowedTCPPorts = [listener.port];
      };
  };
}
