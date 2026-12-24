{
  hydraPort = 3000;

  niks3Port = 5753;

  magpiePort = 3430;

  gatusPort = 8081;

  # Archon 共享 install 的独立 PostgreSQL（dev 上监听；agt 等 worker 经 tailnet ACL 访问）。
  archonPgPort = 5433;
}
