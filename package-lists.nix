{ config, lib, pkgs, modulesPath, inputs, ... }:

{
  environment.systemPackages = with pkgs; [
    git
    gh
    htop
    btop
    distrobox
    usbutils
    vim
    pciutils
    openssl
    xauth
    python3

    stress
  ];
}