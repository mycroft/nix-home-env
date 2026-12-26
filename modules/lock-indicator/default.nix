{ pkgs, pkgsTools, ... }:
{
  nixpkgs.overlays = [
    (self: super: {
      lock-indicator = pkgsTools.callPackage ../../nix/lock-indicator.nix { };
    })
  ];

  home.packages = [ pkgs.lock-indicator ];
}
