{
  config,
  lib,
  ...
}:
let
  cfg = config.modules.os.lazydocker;
in
{
  options.modules.os.lazydocker.enable = lib.mkEnableOption "lazydocker TUI + lzd wrapper";

  config = lib.mkIf cfg.enable {

    programs.lazydocker = {
      enable = true;
      settings = {
        gui = {
          scrollHeight = 2;
          language = "en";
          theme = {
            activeBorderColor = [
              "green"
              "bold"
            ];
            inactiveBorderColor = [ "white" ];
            optionsTextColor = [ "blue" ];
          };
          border = "single";

          returnImmediately = true;
          wrapMainPanel = true;
          sidePanelWidth = 0.2;
          showBottomLine = true;
          expandFocusedSidePanel = false;
        };

        logs = {
          timestamps = false;
          since = "60m";
          tail = "";
        };

        commandTemplates = {
          dockerCompose = "docker compose";
          restartService = "{{ .DockerCompose }} restart {{ .Service.Name }}";
          up = "{{ .DockerCompose }} up -d";
          down = "{{ .DockerCompose }} down";
          downWithVolumes = "{{ .DockerCompose }} down --volumes";
          upService = "{{ .DockerCompose }} up -d {{ .Service.Name }}";
          startService = "{{ .DockerCompose }} start {{ .Service.Name }}";
          stopService = "{{ .DockerCompose }} stop {{ .Service.Name }}";
          serviceLogs = "{{ .DockerCompose }} logs --since=60m --follow {{ .Service.Name }}";
          viewServiceLogs = "{{ .DockerCompose }} logs --follow {{ .Service.Name }}";
          rebuildService = "{{ .DockerCompose }} up -d --build {{ .Service.Name }}";
          recreateService = "{{ .DockerCompose }} up -d --force-recreate --remove-orphans {{ .Service.Name }}";
          allLogs = "{{ .DockerCompose }} logs --tail=300 --follow";
          viewAlLogs = "{{ .DockerCompose }} logs";
          dockerComposeConfig = "{{ .DockerCompose }} config";
          checkDockerComposeConfig = "{{ .DockerCompose }} config --quiet";
          serviceTop = "{{ .DockerCompose }} top {{ .Service.Name }}";
        };

        customCommands = {
          services = [
            {
              name = "safe-upgrade (pull + recreate + remove orphans)";
              attach = true;
              shell = true;
              command = "{{ .DockerCompose }} pull {{ .Service.Name }} && {{ .DockerCompose }} up -d --force-recreate --remove-orphans {{ .Service.Name }}";
              serviceNames = [ ];
            }
          ];

          containers = [
            {
              name = "inspect-ip (all containers)";
              attach = true;
              shell = true;

              command = "docker ps -aq | xargs -r docker inspect | jq -r '.[] | \"\\(.Name) - \\(.NetworkSettings.Networks | to_entries | map(.value.IPAddress) | join(\" \"))\"'";
              serviceNames = [ ];
            }
            {
              name = "exit-code (selected container)";
              attach = true;
              shell = false;
              command = "docker inspect {{ .Container.ID }} | jq -r '.[0].State.ExitCode'";
              serviceNames = [ ];
            }
            {
              name = "ctop";
              attach = true;
              shell = false;
              command = "ctop";
              serviceNames = [ ];
            }
            {
              name = "check-mem (selected container)";
              attach = true;
              shell = false;
              command = "docker stats --no-stream --format 'table {{\"{{\"}}.Name{{\"}}\"}}\\t{{\"{{\"}}.MemUsage{{\"}}\"}}\\t{{\"{{\"}}.MemPerc{{\"}}\"}}' {{ .Container.Name }}";
              serviceNames = [ ];
            }
            {
              name = "check-cpu (selected container)";
              attach = true;
              shell = false;
              command = "docker stats --no-stream --format 'table {{\"{{\"}}.Name{{\"}}\"}}\\t{{\"{{\"}}.CPUPerc{{\"}}\"}}' {{ .Container.Name }}";
              serviceNames = [ ];
            }
          ];

          images = [
            {
              name = "image-history (selected image)";
              attach = true;
              shell = false;
              command = "docker history {{ .Image.ID }}";
              serviceNames = [ ];
            }
            {
              name = "analyze (dive selected image)";
              attach = true;
              shell = false;
              command = "dive {{ .Image.ID }}";
              serviceNames = [ ];
            }
            {
              name = "verify (selected image size)";
              attach = true;
              shell = true;

              command = "docker image inspect {{ .Image.ID }} | jq -r '.[0].Size' | numfmt --to=iec";
              serviceNames = [ ];
            }
          ];
        };

        oS = {
          openCommand = "open {{filename}}";
          openLinkCommand = "open {{link}}";
        };

        stats = {
          graphs = [
            {
              caption = "CPU (%)";
              statPath = "DerivedStats.CPUPercentage";
              color = "blue";
            }
            {
              caption = "Memory (%)";
              statPath = "DerivedStats.MemoryPercentage";
              color = "green";
            }
          ];
        };
      };
    };

    # [Hide project/services panels when not in a docker-compose project · jesseduffield/lazydocker@e3c1c86](https://github.com/jesseduffield/lazydocker/commit/e3c1c8630ae77af0eabca15e00aa270ffbb1d21b) Hide project/services panels when not in a docker-compose project. 按理说应该没问题，但是仍然被识别为应该hide，所以
    programs.zsh.initContent = lib.mkAfter ''
      lzd() {
        local project file

        for file in docker-compose.yml docker-compose.yaml compose.yml compose.yaml; do
          if [[ -f "$file" ]]; then
            project="$(basename "$PWD")"
            lazydocker -p "$project"
            return
          fi
        done

        lazydocker
      }
    '';
  };
}
