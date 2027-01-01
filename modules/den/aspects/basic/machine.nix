{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;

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
    field = n: lib.elemAt parts n |> lib.fromHexString |> toString;
  in
    if parts == null
    then
      throw ''
        basic.machine.gpus: the facter report lists a ${manufacturer} GPU at "${sysfsBusId}", which is not a PCI address
        (<domain>:<bus>:<device>.<function>). Set basic.machine.gpus in the host entry instead.''
    else "PCI:${field 1}@${field 0}:${field 2}:${field 3}";

  reportOf = host: lib.attrByPath ["core" "hardware" "facter" "report"] {} host.settings;
in {
  den.aspects.basic.machine = {
    description = ''
      What kind of device the host is and which GPUs it has, for other aspects to
      read. Every host has it. On hosts including `core.hardware.facter`, the
      GPUs come from the hardware report, and so does the type of a laptop. Any
      other host has to set its type.
    '';

    hostSettings = {host, ...}: let
      hardware = (reportOf host).hardware or {};
    in {
      type = mkOption {
        type = types.enum [
          "desktop"
          "laptop"
          "server"
        ];
        # The scanner behind facter only tells laptops from the rest: a server
        # is a "desktop" to it too, and a Raspberry Pi has no form factor at all.
        default =
          if hardware.system.form_factor or "" == "laptop"
          then "laptop"
          else
            throw ''
              basic.machine.type isn't set for `${host.name}`. Set it to "desktop", "laptop" or "server" in the host entry.
              Only laptops are recognised, by the report of `core.hardware.facter`.'';
        defaultText = "\"laptop\" if the facter report (`core.hardware.facter`) says so, else it has to be set";
        example = "server";
        description = ''
          What kind of device the host is. Has to be set, except on a laptop with
          a facter report. Other aspects go by it:

          - `server`: Tailscale offers SSH, an exit node and `advertiseRoutes`,
            users don't get the programs from their preferences, and primary
            users of other hosts can opt in to its secrets (`sops.managesServers`).
          - `laptop`: `core.hardware.nvidia` turns the GPU off while unused, with
            `open` and `primeMode = "offload"`, and `core.display-managers.ly`
            warns about a missing `batteryID`.
        '';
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
          Only needed for `core.hardware.nvidia.primeMode`. Other hosts may just include the aspect of their GPU.
        '';
      };
    };

    # Fails without a type even if nothing else on the host reads it.
    nixos = {host, ...}: builtins.seq host.settings.basic.machine.type {};
  };
}
