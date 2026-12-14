{
  description = "nixos-rice: Multi-profile NixOS + Hyprland + Quickshell Material You configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    ...
  } @ inputs: let
    system = "x86_64-linux";
    lib = nixpkgs.lib;
    pkgs = nixpkgs.legacyPackages.${system};
    riceLib = import ./lib {inherit lib;};
  in {
    lib = riceLib;

    overlays.default = import ./overlays {inherit inputs;};

    formatter.${system} = pkgs.alejandra;

    nixosConfigurations = {
      vm = riceLib.mkHost {
        inherit inputs self system;
        host = "vm";
      };
    };

    checks.${system} = let
      vmCfg = self.nixosConfigurations.vm.config;
      vmToplevelDrv = builtins.unsafeDiscardStringContext vmCfg.system.build.toplevel.drvPath;
      hmUser = vmCfg.home-manager.users.${vmCfg.nixos.user};
      checksPass = assert lib.assertMsg (vmCfg.nixos.host == "vm") "vm host name must be vm";
      assert lib.assertMsg (vmCfg.nixos.user == "ratul") "vm user must be ratul";
      assert lib.assertMsg (vmCfg.nixos.hardware.profile == "vm") "vm hardware profile must be vm";
      assert lib.assertMsg (!vmCfg.boot.plymouth.enable) "boot.plymouth.enable must be false";
      assert lib.assertMsg vmCfg.boot.loader.systemd-boot.enable "systemd-boot must be enabled";
      assert lib.assertMsg vmCfg.services.qemuGuest.enable "qemuGuest must be enabled on vm";
      assert lib.assertMsg vmCfg.services.spice-vdagentd.enable "spice-vdagentd must be enabled on vm";
      assert lib.assertMsg (!vmCfg.services.spice-webdavd.enable) "spice-webdavd must be disabled on vm";
      assert lib.assertMsg (!vmCfg.services.smartd.enable) "smartd must be disabled on vm";
      assert lib.assertMsg vmCfg.hardware.graphics.enable "hardware.graphics.enable must be true";
      assert lib.assertMsg vmCfg.hardware.graphics.enable32Bit "hardware.graphics.enable32Bit must be true";
      assert lib.assertMsg vmCfg.hardware.enableRedistributableFirmware "hardware.enableRedistributableFirmware must be true";
      assert lib.assertMsg vmCfg.home-manager.useGlobalPkgs "home-manager.useGlobalPkgs must be true";
      assert lib.assertMsg vmCfg.home-manager.useUserPackages "home-manager.useUserPackages must be true";
      assert lib.assertMsg (hmUser.home.username == "ratul") "HM username must derive from nixos.user";
      assert lib.assertMsg (hmUser.home.homeDirectory == "/home/ratul") "HM homeDirectory must derive from nixos.user"; true;
    in {
      formatting =
        pkgs.runCommand "formatting" {
          nativeBuildInputs = [pkgs.alejandra];
        } ''
          find ${self} -name '*.nix' \
            ! -path '${self}/example/*' \
            ! -path '${self}/graphify-out/*' \
            -exec alejandra --check {} +
          touch $out
        '';

      eval-vm = assert checksPass;
        pkgs.runCommand "eval-vm" {} ''
          printf '%s\n' ${lib.escapeShellArg vmToplevelDrv} > $out
        '';
    };
  };
}
