# Profile of the disposable NixOS VMs built by devvm (https://git.mkz.me/mycroft/devvm).
#
# A VM holds none of my own secrets and is meant to be thrown away: no pass, gpg-agent,
# atuin sync, desktop, Kubernetes or cloud tools. A project that needs more gets it from
# mise or `nix shell`.
#
# devvm imports this through the NixOS module of Home Manager with useGlobalPkgs, so
# nothing here may set nixpkgs.*.
{ lib, pkgs, ... }:
{
  imports = [
    ./base.nix
    ./modules/agent-skills
    ./modules/claude-code
    ./modules/fish
    ./modules/git
    ./modules/neovim
    ./modules/tmux
  ];

  home = {
    stateVersion = "26.11";

    packages = with pkgs; [
      codex
      pi-coding-agent

      gh

      # Compilers and runtimes that the real hosts get from their distribution.
      gcc
      gnumake
      pkg-config
      nodejs
      python3
      uv
    ];
  };

  # Only the locale in use: all of them take 220 MB.
  i18n.glibcLocales = pkgs.glibcLocales.override {
    allLocales = false;
    locales = [ "en_US.UTF-8/UTF-8" ];
  };

  # The real hosts read the key of the local models from pass; devvm passes it to the VM as
  # a variable.
  home.file.".pi/agent/models.json".text = builtins.toJSON (
    lib.recursiveUpdate (lib.importJSON ./files/pi/models.json) {
      providers.llama-local.apiKey = "$LLAMA_LOCAL_API_KEY";
    }
  );

  # The real hosts run the self-updating native install; a VM is replaced, not updated.
  programs.claude-code.package = lib.mkForce pkgs.claude-code;

  programs.direnv.enable = true;

  programs.git = {
    # There is no signing key in the image.
    signing.signByDefault = lib.mkForce false;
    settings = {
      commit.gpgSign = lib.mkForce false;
      # The VMs authenticate with HTTPS tokens, never with an SSH key: undo the rewrite to
      # SSH of modules/git and do the opposite.
      url = lib.mkForce {
        "https://git.mkz.me/".insteadOf = [
          "ssh://git@git.mkz.me/"
          "git@git.mkz.me:"
        ];
        "https://github.com/".insteadOf = [
          "ssh://git@github.com/"
          "git@github.com:"
        ];
      };
    };
  };
}
