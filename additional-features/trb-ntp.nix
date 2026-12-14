{ ... }:

{
  services.timesyncd = {
    enable = true;
    servers = [
      "192.168.1.1"
    ];
    fallbackServers = [
      "time.google.com"
      "time.cloudflare.com"
    ];
  };
}
