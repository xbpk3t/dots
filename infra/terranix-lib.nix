{
  mkTerraform =
    {
      stateKey,
      r2Endpoint,
      providers,
      requiredVersion ? ">= 1.10.0",
      bucket ? "luck-dotfiles-opentofu-state",
    }:
    {
      required_version = requiredVersion;

      required_providers = providers;

      backend.s3 = {
        inherit bucket;
        key = stateKey;
        region = "auto";

        endpoints.s3 = r2Endpoint;

        skip_credentials_validation = true;
        skip_metadata_api_check = true;
        skip_region_validation = true;
        skip_requesting_account_id = true;
        skip_s3_checksum = true;
        use_path_style = true;

        use_lockfile = true;
      };
    };
}
