let
  svc = import ./svc.nix;
in
{
  models = {
    dsf = "deepseek-v4.1-flash";
    free = "free";
    glm = "glm-5.3-flash";
    gpt = "gpt-6.3-astra";
    gemini = "gemini-neon";
  };

  llmGateway = "https://${svc.services.magpie.domain}";

  publicServices = {
    rsshub = "https://${svc.services.rsshub.domain}";
    openlist = "https://${svc.services.openlist.domain}";
  };

  identity = {
    user = {
      username = "luck";
      mail = "yyzw@live.com";
    };
    time = {
      timeZone = "Asia/Shanghai";
    };
    editor = {
      command = "hx";
      desktopEntry = "Helix.desktop";
      lazygitPreset = "helix (hx)";
    };
  };

  networking.nameservers = [
    "119.29.29.29"
    "223.5.5.5"
    "2400:3200::1"
    "2606:4700:4700::1111"
  ];

  tailnet.knownDevices = [
    {
      name = "nod-am";
      owner = "luck";
      note = "phone";
    }
  ];

  auth = {
    adminKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDth3yFJZ2p5tID2W2AHI3s6t6B8oU3nSVBIJANNxyIG nixos-cntr"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF7x+rABbX8F5M7o3JhuzC3nifn3/ePgLXp5WaW/8FiE nixos-vps"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFbnHbU+syywmhd+ywtJwsc8+IKuuph5Ol+TmxC8pZHH luck@macos-ws"
    ];

    deployKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIzVmb4UevRyQgVJ649u1fc7yghYic3gdK7BF4dryEmn nixos-vps-agt-deploy"
    ];
  };
}
