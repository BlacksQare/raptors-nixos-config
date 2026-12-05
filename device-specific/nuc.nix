{ config, lib, pkgs, ... }:

{
  imports = [ ../additional-features/docker-wait-for-network.nix ];

  boot.loader.grub.timeoutStyle = "hidden";

  # Use latest kernel.
  boot.kernelPackages = pkgs.linuxPackages_latest;

  networking.hostName = "nuc";
  systemd.network.wait-online.enable = false;

  systemd.services.ethtool-eno1 = {
    description = "Disable offloading for intel e1000e NIC - workaround for driver bug";
    
    serviceConfig = {
      Type = "oneshot";
      User = "root";
      TimeoutStartSec = 130;
      ExecStart = "${pkgs.ethtool}/bin/ethtool -K eno1 gso off gro off tso off tx off rx off rxvlan off txvlan off";
    };
    
    wantedBy = [ "multi-user.target" ];  
  };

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
    networks."30-eno1" = {
      matchConfig.Name = "eno1";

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
        "192.168.1.30/24"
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

  boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "nvme" "usbhid" "usb_storage" "sd_mod" "sdhci_pci" ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.extraModulePackages = [ ];

  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib
    zlib
    libglvnd
    icu
  ];

  fileSystems."/" =
    { device = "/dev/disk/by-uuid/7133a168-dc13-42ad-a2de-b114c2017fd5";
      fsType = "ext4";
    };

  fileSystems."/boot" =
    { device = "/dev/disk/by-uuid/A162-D65E";
      fsType = "vfat";
      options = [ "fmask=0077" "dmask=0077" ];
    };

  swapDevices =
    [ { device = "/dev/disk/by-uuid/ac7d7fde-7226-425c-99c8-c5356b01bf16"; }
    ];

  hardware.graphics.enable = true;

  hardware.enableRedistributableFirmware = true;

  environment.systemPackages = with pkgs; [
    cowsay
    pkgs.qemu_kvm
    libvirt
    ethtool
  ];

  environment.sessionVariables = {
    QEMU_OPTS = "-nographic";
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

  systemd.network.enable = true;

  systemd.services.NetworkManager-wait-online.enable = false;

  programs.bash = {
    shellAliases = {
      rex-debug = "( cd ~/rex-debug ; ./run.sh )";
    };
  };

  # OAK cam udev rules
  services.udev.extraRules = ''
    SUBSYSTEM=="usb", ATTRS{idVendor}=="03e7", MODE="0666"
  '';

}
