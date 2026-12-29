{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.core.power-management.tlp = {
    description = "Power management with TLP: full performance on AC, longer battery life off it.";

    hostSettings.powerSavingProfile = mkOption {
      type = types.enum ["low-power" "cool" "quiet" "balanced"];
      default = "low-power";
      example = "quiet";
      description = ''
        Platform profile used on battery and in power saving mode. Which ones
        exist depends on the machine: pick one listed in
        `/sys/firmware/acpi/platform_profile_choices` on it. TLP ignores one that
        isn't there without saying so, leaving the profile as it was. Without
        that file, no loaded driver offers platform profiles and this setting
        does nothing; TLP's other settings still apply.
      '';
    };

    nixos = {host, ...}: let
      cfg = host.settings.core.power-management.tlp;
    in {
      services.tlp = {
        enable = true;
        pd.enable = true;
        settings = {
          CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
          CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
          CPU_ENERGY_PERF_POLICY_ON_SAV = "power";

          PLATFORM_PROFILE_ON_AC = "performance";
          PLATFORM_PROFILE_ON_BAT = cfg.powerSavingProfile;
          PLATFORM_PROFILE_ON_SAV = cfg.powerSavingProfile;

          CPU_BOOST_ON_AC = 1;
          CPU_BOOST_ON_BAT = 0;
          CPU_BOOST_ON_SAV = 0;

          CPU_HWP_DYN_BOOST_ON_AC = 1;
          CPU_HWP_DYN_BOOST_ON_BAT = 0;
          CPU_HWP_DYN_BOOST_ON_SAV = 0;

          AMDGPU_ABM_LEVEL_ON_AC = 0;
          AMDGPU_ABM_LEVEL_ON_BAT = 3;
          AMDGPU_ABM_LEVEL_ON_SAV = 3;

          RUNTIME_PM_DRIVER_DENYLIST = "amdgpu mei_me nouveau nvidia xhci_hcd";
        };
      };
    };
  };
}
