# This file was auto-generated using flake-file.
# Run `just fw` if just is installed or `nix run .#write-flake` to revalidate it.
# It should NOT be edited manually, unless you have mistyped an input(branch name for example).
# If that is the case edit that typo here to point to valid link, then run the command above.
{
  description = "Adorable flake.";

  outputs = inputs: inputs.flake-parts.lib.mkFlake {inherit inputs;} (inputs.import-tree ./modules);

  nixConfig = {
    abort-on-warn = false;
    accept-flake-config = true;
    auto-optimise-store = true;
    extra-deprecated-features = ["or-as-identifier"];
    extra-experimental-features = ["pipe-operators" "pipe-operator"];
    extra-substituters = ["https://amanako.cachix.org" "https://nix-community.cachix.org" "https://fzakaria.cachix.org" "https://vic.cachix.org" "https://niri-epireyn.cachix.org" "https://vicinae.cachix.org" "https://noctalia.cachix.org" "https://noctalia.cachix.org" "https://cache.lantian.pub/lantian" "https://nix-gaming.cachix.org" "https://nyx-cache.chaotic.cx" "https://yazi.cachix.org" "https://cache.numtide.com" "https://nixos-raspberrypi.cachix.org"];
    extra-trusted-public-keys = ["amanako.cachix.org-1:sYWzosQAXLkVVLsWjl/36EJy5UqYHyvs5ztnKX2mmmY=" "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=" "fzakaria.cachix.org-1:qWCiyGu0EmmRlo65Ro7b+L/QB0clhdeEofPxTOkRNng=" "vic.cachix.org-1:1fQNG1DxLTGd47MBAtr/IrUYIk+TTXDojOItpqFoxII=" "niri-epireyn.cachix.org-1:tlVyFN7CtsDT+ZcLPS+ekFWeT1X6X4OqvWqbBMyIzFA=" "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc=" "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4=" "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4=" "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4=" "nyx-cache.chaotic.cx:dJxTrgMC3V3cFfyIiBQDQorG6k1LsqurH/srpMSq7qk=" "yazi.cachix.org-1:Dcdz63NZKfvUCbDGngQDAZq6kOroIrFoyO064uvLh8k=" "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="];
  };

  inputs = {
    ascii-art = {
      url = "gitlab:ntgn/ascii-art";
      flake = false;
    };
    chaotic.url = "github:chaotic-cx/nyx/main";
    cmp-dbee = {
      url = "github:MattiasMTS/cmp-dbee";
      flake = false;
    };
    den.url = "github:denful/den";
    direnv-instant.url = "github:Mic92/direnv-instant";
    disko.url = "github:nix-community/disko";
    dms.url = "github:AvengeMedia/DankMaterialShell/43255a46ea01e9d0de1fe8ce9897c0d71566b2a8";
    dms-plugin-registry.url = "github:AvengeMedia/dms-plugin-registry/a0ce41b66b4f5ae7790bd48aa506f74465684232";
    files = {
      url = "github:mightyiam/files";
      flake = false;
    };
    firefox-addons.url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
    flake-file.url = "github:denful/flake-file";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    flatpaks.url = "github:in-a-dil-emma/declarative-flatpak/latest";
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager-stable = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };
    impermanence.url = "github:nix-community/impermanence";
    import-tree.url = "github:denful/import-tree";
    llm-agents.url = "github:numtide/llm-agents.nix";
    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";
    niri.url = "github:epireyn/niri-flake";
    nix-auto-follow = {
      url = "github:fzakaria/nix-auto-follow";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
    nix-gaming.url = "github:fufexan/nix-gaming";
    nix-index-database.url = "github:nix-community/nix-index-database";
    nix-monitor.url = "github:antonjah/nix-monitor/ef3db9d5a525ddf41355e8c456b40d56480a6626";
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixvim.url = "github:nix-community/nixvim";
    noctalia.url = "github:noctalia-dev/noctalia/3de8094d7c4f661f37e621e64280766887f91d39";
    noctalia-shell.url = "github:noctalia-dev/noctalia/f816591afc2f2f606d1f0cf70b51e95c04a7a8aa";
    node-exporter-full = {
      url = "github:rfmoz/grafana-dashboards";
      flake = false;
    };
    oravim-nvim = {
      url = "github:KaravellasYiannis/oravim.nvim";
      flake = false;
    };
    passenger.url = "github:IRefactoredThat/passenger";
    sip-crawler.url = "git+https://git.karatabi.org/amanako/sip-crawler";
    sops-nix.url = "github:Mic92/sops-nix";
    stylix.url = "github:nix-community/stylix";
    systems.url = "github:nix-systems/default-linux";
    vicinae.url = "github:vicinaehq/vicinae";
    vicinae-extensions = {
      url = "github:vicinaehq/extensions";
      inputs.vicinae.follows = "vicinae";
    };
    wallpapers = {
      url = "git+https://codeberg.org/voidptrx/wallpapers";
      flake = false;
    };
    yazi.url = "github:sxyazi/yazi";
    zen-browser.url = "github:0xc000022070/zen-browser-flake";
  };
}
