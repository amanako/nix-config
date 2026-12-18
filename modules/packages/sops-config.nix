# Generates `.sops.yaml` at the repository root, where sops finds it from any
# folder of the repository.
{
  amanako,
  config,
  lib,
  ...
}: {
  perSystem.files.file.".sops.yaml".text =
    config.den.hosts
    |> lib.attrValues
    |> lib.concatMap lib.attrValues
    |> amanako.lib.mkSopsConfig;
}
