{
  hydraPort = 3000;

  niks3Port = 5753;

  magpiePort = 3430;

  gatusPort = 8081;

  # Archon serve Web 面板端口（home/base/ai/archon.nix serve.port 的 SSOT；
  # agt Caddy 反代 127.0.0.1）。
  archonServePort = 3090;

  # Dagu server（dev）Web UI 与 coordinator gRPC，仅 tailnet。
  daguWebPort = 8083;

  daguCoordinatorPort = 50055;
}
