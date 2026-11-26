{
  description = "Paolo's Nix Flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Granular modules only: do NOT import donq.darwinModules.core here — this
    # machine is not on Determinate Nix (nix-darwin manages nix.settings and
    # linux-builder itself), and core sets nix.enable = false.
    donq.url = "github:donq-io/donq_nix-workstations";

    home-manager.url = "github:nix-community/home-manager/release-26.05";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    cornelis.url = "github:isovector/cornelis";
    cornelis.inputs.nixpkgs.follows = "nixpkgs";

    nix-darwin.url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    # `fh`, la CLI di finance-hub (pacchetto `packages.fh`). NON fa `follows`
    # sul nostro nixpkgs: la derivazione usa `fetchPnpmDeps` con
    # `fetcherVersion = 4`, che né `nixpkgs` né `nixpkgs-unstable` di questo
    # flake supportano ancora (si fermano a 3) — forzarli fallisce in EVAL.
    # Si tiene il nixpkgs pinnato dal suo flake.lock, che è anche quello
    # contro cui l'hash di `pnpmDeps` è stato calcolato.
    donq-finance-hub.url = "git+file:///Users/Brasolin/dq/donq_finance-hub";
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    disko,
    nix-darwin,
    nix-homebrew,
    donq,
    ...
  } @ inputs: let
    inherit (self) outputs;
  in {
    overlays = import ./overlays {inherit inputs;};

    homeConfigurations = {
      "elena@kitsune" = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        extraSpecialArgs = {inherit inputs outputs;};
        modules = [
          {
            nixpkgs.config = {
              allowUnfree = true;
            };
          }
          ({
            inputs,
            outputs,
            ...
          }: {
            nixpkgs.overlays = [
              outputs.overlays.unstable-packages
            ];
          })
          ./users/elena/default.nix
        ];
      };
      "paolo@kitsune" = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        extraSpecialArgs = {inherit inputs outputs;};
        modules = [
          {
            nixpkgs.config = {
              allowUnfree = true;
              permittedInsecurePackages = [
                "electron-25.9.0" # Required by obsidian
              ];
            };
          }
          ({
            inputs,
            outputs,
            ...
          }: {
            nixpkgs.overlays = [
              outputs.overlays.unstable-packages
              inputs.cornelis.overlays.cornelis
            ];
          })
          ./users/paolo/base.nix
          ./users/paolo/interactive.nix
          ./users/paolo/kitsune.nix
          ./users/paolo/lazyvim.nix
          ./users/paolo/dev-server-lite.nix
          ./users/paolo/graphical.nix
          ./users/paolo/vscode-client.nix
          ./users/paolo/ssh-client.nix
          ./users/paolo/gpg-client.nix
          ./users/paolo/git-secret.nix
          ./users/paolo/texlive.nix
        ];
      };
    };

    darwinConfigurations = {
      "ebisu" = nix-darwin.lib.darwinSystem {
        specialArgs = {inherit inputs outputs;};
        modules = [
          {
            nixpkgs.hostPlatform = "aarch64-darwin";
            # Previously supplied by donq's monolithic darwin module; needed
            # for the unfree packages in donq's dev-tools (terraform, ...).
            nixpkgs.config.allowUnfree = true;
          }
          ./hosts/ebisu/configuration.nix
          nix-homebrew.darwinModules.nix-homebrew
          ./hosts/ebisu/nix-homebrew.nix
          ./hosts/ebisu/homebrew.nix
          ({outputs, ...}: {
            nixpkgs.overlays = [
              outputs.overlays.unstable-packages
              # pkgs.donq.*, needed by donq's tool-profiles: the org CLIs
              # arrive pinned by donq's lock, in lockstep with the toolchain.
              donq.overlays.donq-cli-tools
              # No DonQ Meetings: tool-profiles installs it from the locked
              # base profile, which donq.tools.remove can't touch, and its
              # catalog skips a tool whose package pkgs.donq lacks.
              (final: prev: {donq = builtins.removeAttrs prev.donq ["meetings"];})
              # No VS Code: donq's dev-tools installs pkgs.unstable.vscode on
              # every Mac (its apps/packages.nix) with no switch to leave it
              # out, so it gets an empty directory in its place.
              (final: prev: {unstable = prev.unstable // {vscode = final.emptyDirectory;};})
            ];
          })
          home-manager.darwinModules.home-manager
          # DonQ's agent skills, as on the fleet; see the file for the overrides.
          donq.darwinModules.agent-skills
          ./hosts/ebisu/agent-skills.nix
          # The org CLIs (pd, zm, kb, ...) and which skills, by profile,
          # picked from the menu bar's "Tools and profiles…" as on the fleet:
          # it writes ./donq.json in this checkout, then updates.
          donq.darwinModules.tool-profiles
          {
            donq.tools.selectionFile = ./donq.json;
            donq.tools.flake = "~/pb/nix";
          }
          # Reminder to update when donq's main moves ahead, as on the fleet;
          # ebisu's snix only rebuilds, so the button relocks donq first.
          donq.darwinModules.update-reminder
          {programs.donq-update-reminder.command = "nix flake update donq --flake ~/pb/nix && snix";}

          {
            home-manager = {
              extraSpecialArgs = {inherit inputs outputs;};
              useGlobalPkgs = true;
              useUserPackages = true;
              users."Brasolin".imports = [
                # Org toolchain sync only; git/shell/dotfiles stay personal.
                # pkgs.unstable comes from outputs.overlays.unstable-packages above.
                donq.homeManagerModules.dev-tools
                ./hosts/ebisu/home.nix
                ./users/paolo/agda.nix
                ./users/paolo/interactive.nix
                # tmux workspaces for coding agents; overrides interactive.nix's tmux bar and keys
                ./modules/tmux-agent
                {
                  programs.tmux-agent = {
                    enable = true;
                    claudeProfiles = [".dq/.claude" ".ag/.claude"];
                  };
                }
                # A loud alert when Cloudflare WARP turns itself back on after a pause
                ./modules/warp-reconnect-alert
                {programs.warp-reconnect-alert.enable = true;}
                ./users/paolo/ebisu.nix
                ({
                  pkgs,
                  inputs,
                  ...
                }: {
                  home.packages = [
                    inputs.donq-finance-hub.packages.${pkgs.system}.fh
                  ];
                })
                ./users/paolo/lazyvim.nix
                ./users/paolo/dev-server-lite.nix
                ./users/paolo/dev-server-mule.nix
                # {home.packages = [(builtins.getFlake "path:./pkgs/aider-chat?lastModified=1727734726&narHash=sha256-avglUKgZFd4Nb%2BlBUeOcyFGVf%2BIEuDChNlhtQI7uepo%3D' to '/nix/store/1xm1c45x2pl895kjrrbscanjjrh12nfx-source' (hash 'sha256-avglUKgZFd4Nb+lBUeOcyFGVf+IEuDChNlhtQI7uepo=").packages.aarch64-darwin.default];} # NOTE: you can update the lock with `nix flake prefetch path:./pkgs/aider-chat`
              ];
            };
          }
        ];
      };
    };

    nixosConfigurations = {
      "kitsune" = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {inherit inputs outputs;};
        modules = [
          ./hosts/kitsune/configuration.nix
          ./hosts/shared/nix.nix
          ./hosts/shared/locale.nix
          ./hosts/kitsune/swap.nix
          ./hosts/kitsune/printing.nix
          ./hosts/kitsune/ssh-client.nix
          ./hosts/kitsune/nixbuild.nix
        ];
      };

      "inari" = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux"; # "aarch64-linux";
        specialArgs = {inherit inputs outputs;};
        modules = [
          {nix.nixPath = ["nixpkgs=${nixpkgs}"];} # TODO: why did i need this again?
          ({
            inputs,
            outputs,
            ...
          }: {
            nixpkgs.overlays = [
              outputs.overlays.unstable-packages
              inputs.cornelis.overlays.cornelis
            ];
          })
          disko.nixosModules.disko
          ./hosts/inari/configuration.nix
          ./hosts/shared/nix.nix
          ./hosts/shared/locale.nix
          ./hosts/inari/swap.nix
          ./hosts/inari/virtualisation.nix
          ./hosts/inari/ssh-server.nix
          ./hosts/inari/gpg-server.nix
          ./hosts/kitsune/nixbuild.nix # TODO: clean this up
          home-manager.nixosModules.home-manager
          {
            home-manager = {
              extraSpecialArgs = {inherit inputs outputs;};
              useGlobalPkgs = true;
              useUserPackages = true;
              users."paolo".imports = [
                ./users/paolo/base.nix
                ./users/paolo/interactive.nix
                ./users/paolo/inari.nix
                ./users/paolo/agda.nix
                # ./users/paolo/lunarvim.nix
                ./users/paolo/lazyvim.nix
                ./users/paolo/dev-server-lite.nix
                ./users/paolo/dev-server-mule.nix
                ./users/paolo/vscode-server.nix
                ./users/paolo/gpg-server.nix
                ./users/paolo/git-secret.nix
                # {home.packages = [(builtins.getFlake "path:./pkgs/aider-chat?lastModified=1721070396&narHash=sha256-H275mfKiSnk%2BbM/WSpRGR7HYWAtLiydw%2BcCbvKJlRjI%3D' to '/nix/store/4l2pw3hn62xw7klxkph5dpdqqvhabmr6-source' (hash 'sha256-H275mfKiSnk+bM/WSpRGR7HYWAtLiydw+cCbvKJlRjI=").packages.x86_64-linux.default];} # NOTE: you can update the lock with `nix flake prefetch path:./pkgs/aider-chat`
                ({pkgs, ...}: {home.packages = [pkgs.unstable.aider-chat];})
              ];
            };
          }
        ];
      };
    };
  };
}
