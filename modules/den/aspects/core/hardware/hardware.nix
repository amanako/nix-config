{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;

  # facter's `hardware.system.form_factor`, from the SMBIOS chassis type.
  deviceTypes = {
    laptop = "laptop";
    desktop = "desktop";
    server = "server";
  };

  manufacturers = {
    "10de" = "nvidia";
    "1002" = "amd";
    "8086" = "intel";
  };

  # sysfs "<domain>:<bus>:<device>.<function>" in hex, to NixOS' decimal
  # "PCI:<bus>@<domain>:<device>:<function>". Anything else is a report this
  # can't read: fail with the way out instead of guessing a bus ID.
  toBusId = manufacturer: sysfsBusId: let
    parts = builtins.match "([0-9a-f]+):([0-9a-f]{2}):([0-9a-f]{2})[.]([0-7])" sysfsBusId;
    field = n: parts |> (p: lib.elemAt p n) |> lib.fromHexString |> toString;
  in
    if parts == null
    then
      throw ''
        core.hardware.gpus: the facter report lists a ${manufacturer} GPU at "${sysfsBusId}", which is not a PCI address
        (<domain>:<bus>:<device>.<function>). Set core.hardware.gpus in the host entry instead.''
    else "PCI:${field 1}@${field 0}:${field 2}:${field 3}";

  reportOf = host: lib.attrByPath ["core" "hardware" "facter" "report"] {} host.settings;
in {
  den.aspects.core.hardware = {
    hostSettings = {host, ...}: let
      hardware = (reportOf host).hardware or {};
    in {
      deviceType = mkOption {
        type = types.enum [
          "unspecified"
          "desktop"
          "laptop"
          "server"
        ];
        default = deviceTypes.${hardware.system.form_factor or ""} or "unspecified";
        defaultText = "the facter report's form factor (`core.hardware.facter`), else \"unspecified\"";
        example = "server";
        description = "Device on which host resides.";
      };

      gpus = mkOption {
        type = types.listOf (
          types.submodule {
            options.manufacturer = mkOption {
              type = types.enum [
                "nvidia"
                "amd"
                "intel"
              ];
              example = "nvidia";
              description = ''
                The GPU manufacturer.
              '';
            };

            options.busId = mkOption {
              type = types.strMatching "([[:print:]]+:[0-9]{1,3}(@[0-9]{1,10})?:[0-9]{1,2}:[0-9])?";
              default = "";
              example = "PCI:1:0:0";
              description = ''
                PCI bus ID for the GPU, as `PCI:<bus>@<domain>:<device>:<function>`
                in decimal. Derived from the facter report when there is one;
                otherwise lspci's `<domain>:<bus>:<device>.<function>` (hex) from
                `nix shell nixpkgs#pciutils -c lspci -D -d ::03xx`, reordered.
                Reference: https://nixos.wiki/wiki/Nvidia#Configuring_Optimus_PRIME:_Bus_ID_Values_.28Mandatory.29.
              '';
            };
          }
        );

        default =
          hardware.graphics_card or []
          |> lib.filter (card: manufacturers ? ${card.vendor.hex or ""})
          |> map (card: let
            manufacturer = manufacturers.${card.vendor.hex};
          in {
            inherit manufacturer;
            busId = toBusId manufacturer (card.sysfs_bus_id or "");
          });
        defaultText = "the GPUs in the facter report (`core.hardware.facter`) in bus order, else []";
        example = [
          {
            manufacturer = "intel";
            busId = "PCI:0@0:2:0";
          }
          {
            manufacturer = "nvidia";
            busId = "PCI:1@0:0:0";
          }
        ];

        description = ''
          List of GPUs available on the system.
          Each entry specifies a GPU manufacturer and its PCI bus ID.
          This option is transformed and passed to `services.xserver.videoDrivers` so it should represent order of trial of gpus on boot.
          On laptops it is recommended keeping nvidia last.
          Mainly made for laptops. Desktop users may just include `den.aspects.core.hardware.nvidia` aspect.
        '';
      };
    };
  };
}
