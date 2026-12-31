{amanako, ...}: {
  den.aspects.basic.redundant-includes-checker = {
    description = ''
      Warns about aspects a host or user includes next to another one bringing
      them already, when the path of that one shows it: `masm` next to
      `masm.with-debugger`. See `amanako.lib.redundantIncludes`.
    '';

    nixos = {
      host,
      lib,
      ...
    }: let
      redundantIn = entity: amanako.lib.redundantIncludesOf entity (amanako.lib.ownAspects {inherit host entity;});

      # Every nixvim aspect brings `nixvim.entry`, so don't list them all.
      reason = {
        count,
        through,
        ...
      }:
        lib.optional (count > 1) "listed ${toString count} times"
        ++ lib.optional (through != []) ("comes with `${lib.head through}`"
          + lib.optionalString (lib.length through > 1) " and ${toString (lib.length through - 1)} more")
        |> lib.concatStringsSep ", ";

      warningFor = subject: entity: let
        redundant = redundantIn entity;
      in
        lib.optional (redundant != []) ''
          ${subject} includes aspects more than once. Remove the repeated ones from its `includes`:
          ${redundant |> lib.concatMapStringsSep "\n" (report: "- `${report.aspect}`: ${reason report}")}
        '';
    in {
      warnings =
        warningFor "The host `${host.name}`" host
        ++ (host.users
          |> lib.attrValues
          |> lib.concatMap (user: warningFor "The user `${user.name}` on `${host.name}`" user));
    };
  };
}
