# `amanako.lib.missingGpuWarning {aspect; manufacturer;}`: an entry for
# `hostConflicts.warnings` of the GPU aspect `aspect`, warning on hosts known to
# have no GPU of that manufacturer. Nothing is known without a facter report
# and with empty `basic.machine.gpus`, so including the aspect is trusted there.
#
# Only a warning, as the aspect still has to work for a GPU the report misses,
# such as an external one.
{lib, ...}: {
  amanako.lib.missingGpuWarning = {
    aspect,
    manufacturer,
  }: {host, ...}: let
    present = host.settings.basic.machine.gpus |> map (gpu: gpu.manufacturer) |> lib.unique;
    report = lib.attrByPath ["core" "hardware" "facter" "report"] {} host.settings;
    isKnown = present != [] || report != {};
  in
    lib.optional (isKnown && !(lib.elem manufacturer present)) {
      subject = [aspect];
      target = ["basic.machine.gpus"];
      message = ''
        ${aspect}: ${host.name} has no ${manufacturer} GPU according to `basic.machine.gpus`, which lists: ${
          if present == []
          then "none"
          else lib.concatStringsSep ", " present
        }.
        Remove the aspect, or add the GPU to the list in the host entry if it does have one.
      '';
    };
}
