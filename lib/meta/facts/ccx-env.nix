{ globals, homeDirectory }:
{
  CCX_WIKI_ROOT = "${homeDirectory}/Desktop/docs/wiki";
  CCX_AI_MODEL = globals.models.dsf;
  CCX_AI_BASE_URL = "${globals.llmGateway}/v1";
}
