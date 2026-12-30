{
  amanako,
  config,
  ...
}: let
  inherit (config.amanako) entityKinds;
in {
  den.aspects.basic.entity-kinds-checker = {
    description = ''
      Reports aspects that do nothing where they are included: a user aspect on a
      host (or the reverse) fails the build, and the host half of an aspect that
      only a user includes, or content of a class the entity doesn't receive
      (`hm` for a user without Home Manager), is a warning. Including an internal
      part of an aspect (`partOf`) without that aspect fails too. See
      `amanako.lib.checkEntityKinds`.
    '';

    nixos = {
      host,
      lib,
      ...
    }: let
      describe = kind: entity: {
        inherit (entity) name;
        inherit kind;
        includes = amanako.lib.ownAspects {inherit host entity;};
        receives = entityKinds.${kind}.receives entity;
      };

      hostEntity = describe "host" host;

      result = amanako.lib.checkEntityKinds {
        entities =
          [hostEntity]
          ++ (host.users
            |> lib.attrValues
            |> map (user: describe "user" user // {parent = hostEntity;}));
      };

      show = lib.concatStringsSep ", ";

      # Message like: "The user `ana` on `box` includes `a.b` (through `a`)".
      subject = {
        entity,
        kind,
        parent,
        aspect,
        through,
        ...
      }:
        "The ${kind} `${entity}`"
        + lib.optionalString (parent != null) " on `${parent}`"
        + " includes `${aspect}`"
        + lib.optionalString (through != []) " (through `${lib.concatStringsSep "`, `" through}`)";

      marker = {
        aspect,
        kinds,
        ...
      }: "set `entityKinds = [${kinds |> lib.concatMapStringsSep " " (kind: ''"${kind}"'')}];` on `den.aspects.${aspect}`";
    in {
      # Thrown and not an assertion: such a part sets options which only the
      # missing aspect declares, and that error would come first.
      imports =
        lib.optional (result.orphaned != [])
        (throw (result.orphaned
          |> lib.concatMapStringsSep "\n" (report: ''
            ${subject report}, which is an internal part of `${report.partOf}`.
            Include `${report.partOf}` instead.
          '')));

      assertions =
        result.misplaced
        |> map (report: let
          other =
            if report.kind == "host"
            then "user"
            else "host";
        in {
          assertion = false;
          message = ''
            ${subject report}, which is meant for a ${other} (${show report.keys}).
            Include it on a ${other}, or, if this is intended, ${marker report}.
          '';
        });

      warnings =
        (result.ignored
          |> map (report: ''
            ${subject report}, but its ${show report.keys} never reaches the host.
            Include it on the host too, use `provides.to-hosts` for `nixos`, or, if this is intended, ${marker report}.
          ''))
        ++ (result.unreceived
          |> map (report: ''
            ${subject report}, but doesn't receive its ${show report.keys}, so that never applies.
            Add the class to the ${report.kind}, remove the aspect, or, if this is intended, ${marker report}.
          ''));
    };
  };
}
