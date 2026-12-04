{ config, lib, pkgs, modulesPath, ... }:

{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot.loader.grub.timeoutStyle = "hidden";

  # Use latest kernel.
  boot.kernelPackages = pkgs.linuxPackages_latest;

  networking.hostName = "rex-vm";
  systemd.network.wait-online.enable = false;

  networking.useDHCP = false;
  networking.nameservers = [ "192.168.1.1" ];
  systemd.network = {
    # 1. VLAN-aware bridge
    netdevs."10-br-trunk" = {
      netdevConfig = {
        Name = "br-trunk";
        Kind = "bridge";
      };

      bridgeConfig = {
        VLANFiltering = true;
        DefaultPVID = "none";
      };
    };

    # 2. Host-facing bridge VLAN membership
    networks."20-br-trunk" = {
      matchConfig.Name = "br-trunk";

      vlan = [
        "br-trunk.2"
      ];

      networkConfig = {
        LinkLocalAddressing = "no";
        IPv6AcceptRA = false;
      };

      bridgeVLANs = [
        { VLAN = "2"; }
      ];
    };

    # 3. Physical NIC: tagged VLANs 4 (WAN), 3 (Rocket) and 2 (LAN)
    networks."30-ens3" = {
      matchConfig.Name = "ens3";

      bridge = [
        "br-trunk"
      ];

      networkConfig = {
        LinkLocalAddressing = "no";
        IPv6AcceptRA = false;
      };

      bridgeVLANs = [
        { VLAN = "4"; }
        { VLAN = "3"; }
        { VLAN = "2"; }
      ];
    };

    # 4. Host VLAN 2 interface
    netdevs."10-br-trunk.2" = {
      netdevConfig = {
        Name = "br-trunk.2";
        Kind = "vlan";
      };

      vlanConfig.Id = 2;
    };

    networks."40-br-trunk.2" = {
      matchConfig.Name = "br-trunk.2";

      address = [
        "192.168.1.20/24"
      ];

      gateway = [
        "192.168.1.1"
      ];

      networkConfig = {
        LinkLocalAddressing = "no";
        IPv6AcceptRA = false;
      };
    };

    # 5. Persistent TAP interface for OpenWrt
    netdevs."20-tap-openwrt" = {
      netdevConfig = {
        Name = "tap-openwrt";
        Kind = "tap";
      };
    };

    networks."40-tap-openwrt" = {
      matchConfig.Name = "tap-openwrt";

      bridge = [
        "br-trunk"
      ];

      networkConfig = {
        LinkLocalAddressing = "no";
        IPv6AcceptRA = false;
      };

      bridgeVLANs = [
        { VLAN = "4"; }
        { VLAN = "3"; }
        { VLAN = "2"; }
      ];
    };
  };

  boot.initrd.kernelModules = [ "can" "can_raw" "vcan" "can_dev"];
  boot.initrd.availableKernelModules = [ "ahci" "xhci_pci" "virtio_pci" "sr_mod" "virtio_blk" ];
  boot.extraModulePackages = [ ];

  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib
    zlib
    libglvnd
    icu
  ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    autoResize = true;
    fsType = "ext4";
  };

  boot.kernelParams = ["console=ttyS0"];

  # Disable EFI - otherwise will not build
  boot.loader.grub = {
    enable = true;
    efiSupport = lib.mkForce false;
    device = lib.mkForce "/dev/vda";
    useOSProber = true; 
  };
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  system.build.qcow2 = import "${modulesPath}/../lib/make-disk-image.nix" {
    inherit lib config pkgs;
    diskSize = 16384;
    format = "qcow2";
    partitionTableType = "legacy";
  };

  swapDevices = [ ];

  hardware.graphics.enable = true;

  hardware.enableRedistributableFirmware = true;

  environment.systemPackages = with pkgs; [
    can-utils
    cowsay
    pkgs.qemu
    libvirt
  ];

  environment.sessionVariables = {
    QEMU_OPTS = "-nographic";
  };

  systemd.network.enable = true;

  systemd.services.NetworkManager-wait-online.enable = false;

  systemd.network.netdevs."10-can0" = {
    netdevConfig = {
        Name = "can0";
        Kind = "vcan";
    };
  };

  systemd.network.networks."10-can0" = {
    matchConfig.Name = "can0";
  };

  # OAK cam udev rules
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTRS{idVendor}=="03e7", MODE="0666"
  '';

  users.mutableUsers = false;

  users.users.root.password = "vm";
  users.users.raptors.password = "vm";
}
