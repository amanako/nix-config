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
      (`hm` for a user without Home Manager), is a warning. See `amanako.lib.checkEntityKinds`.
    '';

    nixos = {
      host,
      lib,
      ...
    }: let
      # Den has no public way to ask what a host includes without its users:
      # `host.aspects` covers both, and `host.hasAspect` is about what landed,
      # which an aspect without effect never does.
      includedBy = entity: lib.attrNames (host.__pathSetByScope.${entity.id_hash} or {});

      describe = kind: entity: {
        inherit (entity) name;
        inherit kind;
        includes = includedBy entity;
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
    in {
      assertions =
        result.misplaced
        |> map ({
          entity,
          kind,
          aspect,
          keys,
        }: let
          other =
            if kind == "host"
            then "user"
            else "host";
        in {
          assertion = false;
          message = ''
            The ${kind} `${entity}` includes `${aspect}`, which is meant for a ${other} (${show keys}).
            Include it on a ${other}, or set `entityKinds` on the aspect if this is intended.
          '';
        });

      warnings =
        (result.ignored
          |> map ({
            entity,
            aspect,
            keys,
            ...
          }: ''
            The user `${entity}` includes `${aspect}`, but its ${show keys} never reaches the host `${host.name}`.
            Include it on the host too, use `provides.to-hosts` for `nixos`, or set `entityKinds` on the aspect if this is intended.
          ''))
        ++ (result.unreceived
          |> map ({
            entity,
            kind,
            aspect,
            keys,
          }: ''
            The ${kind} `${entity}` includes `${aspect}`, but doesn't receive its ${show keys}, so that never applies.
            Add the class to the ${kind}, remove the aspect, or set `entityKinds` on it if this is intended.
          ''));
    };
  };
}
