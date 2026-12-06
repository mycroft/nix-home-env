{
  pkgs,
  lib,
  specialArgs,
  ...
}:
let
  ssh-keys = import ../../nix/ssh-keys.nix;

  authorized-keys = pkgs.writeText "authorized_keys" (
    lib.strings.concatMapStrings (key: "${key}\n") ssh-keys
  );

  lan-suffix = "lan.mkz.me";
in
{
  # sshd's StrictModes rejects a key file that resolves into the group-writable
  # /nix/store, so a home.file symlink would be ignored: copy it instead. This
  # replaces the whole file on every switch, so keys added by hand are dropped.
  home.activation.installAuthorizedKeys = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run install -D -m 600 $VERBOSE_ARG ${authorized-keys} "$HOME/.ssh/authorized_keys"
  '';

  programs.ssh = {
    enable = true;

    extraConfig = ''
      HostKeyAlgorithms=+ssh-rsa
      PubkeyAcceptedAlgorithms +ssh-mldsa44-ed25519
      # PreferredAuthentications publickey
    '';

    includes = [
      "${specialArgs.homeDirectory}/.ssh/work/config-*"
    ];

    enableDefaultConfig = false;

    settings = {
      "*" = {
        serverAliveInterval = 30;
        serverAliveCountMax = 2;
      };
      "maki" = {
        hostname = "maki.mkz.me";
        port = 22222;
      };
      "glitter" = {
        user = "mycroft";
        hostname = "glitter.${lan-suffix}";
        forwardX11 = true;
        forwardX11Trusted = true;
      };
      "everyday" = {
        user = "pi";
        hostname = "everyday.${lan-suffix}";
      };
      "nas0" = {
        hostname = "nas0.${lan-suffix}";
        user = "mycroft";
      };
      "moonstone" = {
        hostname = "moonstone.${lan-suffix}";
        user = "mycroft";
        addressFamily = "inet";
      };
      "kali" = {
        hostname = "10.0.0.99";
        user = "kali";
        forwardX11 = true;
        forwardX11Trusted = true;
      };
      "relax" = {
        hostname = "10.0.0.18";
        user = "mycroft";
        forwardX11 = true;
        forwardX11Trusted = true;
      };
    };
  };
}
