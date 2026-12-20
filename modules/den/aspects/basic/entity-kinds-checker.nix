{amanako, ...}: {
  den.aspects.basic.entity-kinds-checker = {
    description = ''
      Reports aspects that do nothing where they are included: a user aspect on a
      host (or the reverse) fails the build, and the host half of an aspect that
      only a user includes, or Home Manager content for a user without Home
      Manager, is a warning. See `amanako.lib.checkEntityKinds`.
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

      result = amanako.lib.checkEntityKinds {
        included = {
          host.${host.name} = includedBy host;
          user = host.users |> lib.mapAttrs (_: includedBy);
        };

        usersWithoutHomeManager =
          host.users
          |> lib.filterAttrs (_: user: !(lib.elem "homeManager" user.classes))
          |> lib.attrNames;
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
        ++ (result.withoutHomeManager
          |> map ({
            entity,
            aspect,
            keys,
            ...
          }: ''
            The user `${entity}` includes `${aspect}`, but its ${show keys} never applies, since the user has no Home Manager.
            Add "homeManager" to the user's `classes`, remove the aspect, or set `entityKinds` on it if this is intended.
          ''));
    };
  };
}
