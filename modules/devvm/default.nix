{
  pkgs,
  pkgsTools,
  specialArgs,
  ...
}:
{
  nixpkgs.overlays = [
    (self: super: {
      devvm = pkgsTools.callPackage ../../nix/devvm.nix { };
    })
  ];

  home.packages = [ pkgs.devvm ];

  # Written by devvm: `ssh devvm-NAME`, and Git and VS Code through it. ssh ignores the file
  # when it does not exist.
  programs.ssh.includes = [ "${specialArgs.homeDirectory}/.local/share/devvm/ssh_config" ];
}
