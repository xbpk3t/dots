{
  github = {
    url = "https://api.githubcopilot.com/mcp/";
    tokenEnv = "GITHUB_TOKEN";
    claudeHeaders.Authorization = "Bearer \${GITHUB_TOKEN}";
    stdio = {
      env = "GITHUB_PERSONAL_ACCESS_TOKEN";
      secret = "GITHUB_TOKEN";
    };
  };
  context7 = {
    url = "https://mcp.context7.com/mcp";
    tokenEnv = "CONTEXT7_API_KEY";
    claudeHeaders.CONTEXT7_API_KEY = "\${CONTEXT7_API_KEY}";
    stdio = {
      env = "CONTEXT7_API_KEY";
      secret = "API_CONTEXT7";
    };
  };
  linear = {
    url = "https://mcp.linear.app/mcp";
    tokenEnv = "LINEAR_API_KEY";
    claudeHeaders.Authorization = "Bearer \${LINEAR_API_KEY}";
  };
  "magpie-web-search" = {
    path = "/mcp/magpie/web-search";
    tokenEnv = "LLM_GATEWAY";
    claudeHeaders.Authorization = "Bearer \${LLM_GATEWAY}";
  };
}
