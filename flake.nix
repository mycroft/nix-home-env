{
  description = "home-manager configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    # https://lazamar.co.uk/nix-versions/?channel=nixpkgs-unstable&package=helmfile
    nixpkgs-helmfile.url = "github:nixos/nixpkgs/3e2cf88148e732abc1d259286123e06a9d8c964a";
    # Toolchain of the packages built from source (otp, devvm, herdr, clipboard-applet,
    # lock-indicator, power-module). Pinned by revision so that `nix flake update`
    # does not rebuild them all; see "Packages built from source" in AGENTS.md.
    nixpkgs-tools.url = "github:nixos/nixpkgs/08188e72276848880a783b2a36619fe3766f3173";
    systems.url = "github:nix-systems/x86_64-linux";
    flake-utils = {
      url = "github:numtide/flake-utils";
      inputs.systems.follows = "systems";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nur = {
      url = "github:nix-community/NUR";
    };
    pre-commit-hooks = {
      url = "github:cachix/pre-commit-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dagger = {
      url = "github:dagger/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    herdr = {
      url = "github:herdrdev/herdr";
      inputs.nixpkgs.follows = "nixpkgs-tools";
    };
    maki = {
      url = "github:tontinton/maki";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Agent skills sources, linked by modules/agent-skills
    mycroft-skills = {
      url = "github:mycroft/skills";
      flake = false;
    };
    gh-stack = {
      url = "github:github/gh-stack";
      flake = false;
    };
    superpowers = {
      url = "github:obra/superpowers";
      flake = false;
    };
    mattpocock-skills = {
      url = "github:mattpocock/skills";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-helmfile,
      nixpkgs-tools,
      flake-utils,
      home-manager,
      nur,
      pre-commit-hooks,
      rust-overlay,
      dagger,
      herdr,
      maki,
      mycroft-skills,
      gh-stack,
      superpowers,
      mattpocock-skills,
      ...
    }:
    flake-utils.lib.eachSystem [ flake-utils.lib.system.x86_64-linux ] (
      system:
      let
        overlays = [
          nur.overlays.default
          (import rust-overlay)
        ];
        pkgs = import nixpkgs {
          config = {
            allowUnfree = true;
          };
          inherit system overlays;
        };

        pkgs-helmfile = import nixpkgs-helmfile { inherit system; };
        pkgsTools = import nixpkgs-tools { inherit system; };

        modules = [
          ./home.nix
        ];

        swayWaybarModules = modules ++ [
          ./modules/clipboard-applet
          ./modules/lock-indicator
          ./modules/power-module
          ./modules/sway-waybar
        ];

        extraSpecialArgs = rec {
          username = "mycroft";
          homeDirectory = "/home/${username}";
          commonVars = { };
          helmfile = pkgs-helmfile.helmfile;
          inherit pkgsTools;
          herdrPackage = herdr.packages.${system}.default;
          makiPackage = maki.packages.${system}.default;
          skillSources = {
            inherit
              mycroft-skills
              gh-stack
              superpowers
              mattpocock-skills
              herdr
              ;
          };
        };

        devvm = {
          inherit pkgs;
          modules = [ ./devvm.nix ];
          extraSpecialArgs = extraSpecialArgs // {
            hostname = "devvm";
          };
        };
      in
      {
        # home-manager is looking into either packages.<system>, legacyPackages.<system> or
        # directly "homeConfigurations".<user>. As eachSystem is overwriting top level key part
        # adding system, only packages & legacyPackages are possible. Using packages makes nix flake
        # unhappy as this is not a derivation... Seems like legacyPackages will do it.
        legacyPackages = {
          homeConfigurations = {
            # default configuration
            "mycroft" = home-manager.lib.homeManagerConfiguration {
              extraSpecialArgs = extraSpecialArgs // {
                hostname = "mycroft";
              };
              inherit modules pkgs;
            };
            # headless node dedicated to AI workloads: no sway/waybar
            "moonstone" = home-manager.lib.homeManagerConfiguration {
              extraSpecialArgs = extraSpecialArgs // {
                hostname = "moonstone";
              };
              inherit modules pkgs;
            };
            "glitter" = home-manager.lib.homeManagerConfiguration {
              extraSpecialArgs = extraSpecialArgs // {
                hostname = "glitter";
              };
              modules = swayWaybarModules;
              inherit pkgs;
            };
            "quantum" = home-manager.lib.homeManagerConfiguration {
              extraSpecialArgs = extraSpecialArgs // {
                hostname = "quantum";
              };
              modules = swayWaybarModules;
              inherit pkgs;
            };
            "relax" = home-manager.lib.homeManagerConfiguration {
              extraSpecialArgs = extraSpecialArgs // {
                hostname = "relax";
              };
              modules = swayWaybarModules ++ [ ./modules/restic ];
              inherit pkgs;
            };
            "nee" = home-manager.lib.homeManagerConfiguration {
              extraSpecialArgs = extraSpecialArgs // {
                hostname = "nee";
                commonVars = {
                  # Somehow required for electron apps to be happy with wayland
                  # without this, I'm getting borders for menus in VScode as it seems
                  # to be using xwayland.
                  # To be used only on my archlinux system; On fedora, x11 is required.
                  ELECTRON_OZONE_PLATFORM_HINT = "auto";
                };
              };
              modules = swayWaybarModules;
              inherit pkgs;
            };
            "coldsleep" = home-manager.lib.homeManagerConfiguration {
              extraSpecialArgs = extraSpecialArgs // {
                hostname = "coldsleep";
              };
              modules = swayWaybarModules;
              inherit pkgs;
            };
            # Not a machine: only here so that the profile is evaluated like the others.
            "devvm" = home-manager.lib.homeManagerConfiguration {
              inherit (devvm) extraSpecialArgs modules pkgs;
            };
          };

          # What the devvm flake needs to put this profile in its NixOS image.
          inherit devvm;
        };
        formatter = nixpkgs.legacyPackages.${system}.nixfmt;

        checks = {
          pre-commit-check = pre-commit-hooks.lib.${system}.run {
            src = ./.;

            hooks = {
              nixfmt = {
                enable = true;
              };
            };
          };
        };

        devShells.default = pkgs.mkShell {
          buildInputs = self.checks.${system}.pre-commit-check.enabledPackages;

          nativeBuildInputs = with pkgs; [ wget ];
          packages = with pkgs; [
            alejandra
            git
            nix
          ];

          inherit (self.checks.${system}.pre-commit-check) shellHook;
        };
      }
    );
}
