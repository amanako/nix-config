{lib, ...}: {
  den.aspects.basic.ports-collector = {
    description = ''
      Fail the build when two aspects claim the same port on a host (the `ports`
      quirk). Ports opened in the firewall count as `any` claims of their own.
    '';

    nixos = {
      ports,
      config,
      ...
    }: let
      firewall = config.networking.firewall;

      keyOf = claim: "${claim.transport}/${toString claim.port}";

      # A port with an explicit `any` claim is opened for that listener.
      explicitAny =
        ports
        |> lib.filter (claim: claim.scope == "any")
        |> map keyOf;

      # Every `openFirewall`-style option and hand-written rule ends up in
      # these lists, so each opened port stands for a listener on every
      # address. Port ranges are left out.
      openedOn = where: rules:
        (rules.allowedTCPPorts
          |> map (port: {
            inherit port where;
            transport = "tcp";
          }))
        ++ (rules.allowedUDPPorts
          |> map (port: {
            inherit port where;
            transport = "udp";
          }));

      firewallClaims = lib.optionals firewall.enable (
        openedOn "all interfaces" firewall
        ++ (firewall.interfaces |> lib.mapAttrsToList openedOn |> lib.concatLists)
        |> builtins.groupBy keyOf
        |> lib.filterAttrs (key: _: !(lib.elem key explicitAny))
        |> lib.mapAttrsToList (_: opened: {
          inherit (lib.head opened) port transport;
          scope = "any";
          owner = "networking.firewall";
          description = "opened on ${opened |> map (o: o.where) |> lib.unique |> lib.concatStringsSep ", "}";
        })
      );

      overlap = a: b: a.scope == b.scope || a.scope == "any" || b.scope == "any";

      # Claims on one port and transport that overlap at least one other claim.
      clashing = claims:
        claims
        |> lib.imap0 (i: a: {inherit i a;})
        |> lib.filter ({
          i,
          a,
        }:
          claims |> lib.imap0 (j: b: i != j && overlap a b) |> lib.any lib.id)
        |> map ({a, ...}: a);

      formatClaim = claim: "${claim.owner} (${claim.scope}: ${claim.description})";
    in {
      assertions =
        ports
        ++ firewallClaims
        |> builtins.groupBy keyOf
        |> lib.mapAttrs (_: clashing)
        |> lib.filterAttrs (_: claims: claims != [])
        |> lib.mapAttrsToList (key: claims: {
          assertion = false;
          message = ''
            Port ${key} is claimed by several aspects: ${claims |> map formatClaim |> lib.concatStringsSep ", "}.
            Give all but one of them another port, or include only one of them.
          '';
        });
    };
  };
}
