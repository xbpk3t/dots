{ lib, pkgs, ... }:
{
  programs.television = {
    enable = true;

    # fd/bat/ripgrep 供内置 files 等 channel；jq 供 docker-containers preview。
    extraPackages = with pkgs; [
      fd
      bat
      ripgrep
      jq
    ];

    # 0.15.9 内置 cable 只有 files/text/git-* 等 10 个；以下按 0.15.9 上游
    # cable/unix 定义内联，替代 tv update-channels（它写 HM 管的 config 目录）。
    channels = {
      k8s-contexts = {
        metadata = {
          name = "k8s-contexts";
          description = "List and switch kubectl contexts";
          requirements = [ "kubectl" ];
        };

        source.command = "kubectl config get-contexts -o name";

        preview.command = "kubectl config view --minify --context='{}' -o yaml";

        ui.layout = "portrait";

        keybindings = {
          enter = "actions:use";
          ctrl-d = "actions:delete";
        };

        actions = {
          use = {
            description = "Switch to the selected context";
            command = "kubectl config use-context {}";
            mode = "execute";
          };
          delete = {
            description = "Delete the selected context";
            command = "kubectl config delete-context {}";
            mode = "execute";
          };
        };
      };

      k8s-namespaces = {
        metadata = {
          name = "k8s-namespaces";
          description = "List and switch the current context namespace";
          requirements = [ "kubectl" ];
        };

        source.command = "kubectl get namespaces --no-headers -o custom-columns=':metadata.name'";

        preview.command = "kubectl get namespace {} -o yaml";

        ui.layout = "portrait";

        keybindings.enter = "actions:use";

        actions.use = {
          description = "Switch the current context namespace";
          command = "kubectl config set-context --current --namespace={}";
          mode = "execute";
        };
      };

      k8s-pods = {
        metadata = {
          name = "k8s-pods";
          description = "List Pods, exec/follow logs/delete";
          requirements = [ "kubectl" ];
        };

        source = {
          output = "{1}";
          command = [
            {
              name = "Current ns";
              run = "kubectl get pods -o go-template --template '{{range .items}}{{.metadata.namespace}} {{.metadata.name}}{{\"\\n\"}}{{end}}'";
            }
            {
              name = "All namespaces";
              run = "kubectl get pods -o go-template --template '{{range .items}}{{.metadata.namespace}} {{.metadata.name}}{{\"\\n\"}}{{end}}' --all-namespaces";
            }
          ];
        };

        preview.command = "kubectl describe -n {0} pods/{1}";

        ui = {
          layout = "portrait";
          preview_panel.size = 60;
        };

        keybindings = {
          ctrl-d = "actions:delete";
          ctrl-e = "actions:exec";
          ctrl-l = "actions:logs";
        };

        actions = {
          exec = {
            description = "Execute shell inside the selected Pod";
            command = "kubectl exec -i -t -n {0} pods/{1} -- /bin/sh";
            mode = "execute";
          };
          delete = {
            description = "Delete the selected Pod";
            command = "kubectl delete -n {0} pods/{1}";
            mode = "execute";
          };
          logs = {
            description = "Follow logs of the selected Pod";
            command = "kubectl logs -f -n {0} pods/{1}";
            mode = "execute";
          };
        };
      };

      k8s-deployments = {
        metadata = {
          name = "k8s-deployments";
          description = "List and preview Deployments; ctrl-d deletes";
          requirements = [ "kubectl" ];
        };

        source = {
          output = "{1}";
          command = [
            {
              name = "Current ns";
              run = "kubectl get deployments -o go-template --template '{{range .items}}{{.metadata.namespace}} {{.metadata.name}}{{\"\\n\"}}{{end}}'";
            }
            {
              name = "All namespaces";
              run = "kubectl get deployments -o go-template --template '{{range .items}}{{.metadata.namespace}} {{.metadata.name}}{{\"\\n\"}}{{end}}' --all-namespaces";
            }
          ];
        };

        preview.command = "kubectl describe -n {0} deployments/{1}";

        ui = {
          layout = "portrait";
          preview_panel.size = 60;
        };

        keybindings.ctrl-d = "actions:delete";

        actions.delete = {
          description = "Delete the selected Deployment";
          command = "kubectl delete -n {0} deployments/{1}";
          mode = "execute";
        };
      };

      k8s-services = {
        metadata = {
          name = "k8s-services";
          description = "List and preview Services; ctrl-d deletes";
          requirements = [ "kubectl" ];
        };

        source = {
          output = "{1}";
          command = [
            {
              name = "Current ns";
              run = "kubectl get services -o go-template --template '{{range .items}}{{.metadata.namespace}} {{.metadata.name}}{{\"\\n\"}}{{end}}'";
            }
            {
              name = "All namespaces";
              run = "kubectl get services -o go-template --template '{{range .items}}{{.metadata.namespace}} {{.metadata.name}}{{\"\\n\"}}{{end}}' --all-namespaces";
            }
          ];
        };

        preview.command = "kubectl describe -n {0} services/{1}";

        ui = {
          layout = "portrait";
          preview_panel.size = 60;
        };

        keybindings.ctrl-d = "actions:delete";

        actions.delete = {
          description = "Delete the selected Service";
          command = "kubectl delete -n {0} services/{1}";
          mode = "execute";
        };
      };

      ssh-hosts = {
        metadata = {
          name = "ssh-hosts";
          description = "A channel to select hosts from your SSH config";
          requirements = [
            "grep"
            "tr"
            "cut"
            "awk"
          ];
        };

        source.command = "grep -E '^Host(name)? ' $HOME/.ssh/config | tr -s ' ' | cut -d' ' -f2- | tr ' ' '\n' | grep -v '^$'";

        preview.command = "awk '/^Host / { found=0 } /^Host (.*[[:space:]])?'{}'([[:space:]].*)?$/ { found=1 } found' $HOME/.ssh/config";

        keybindings.enter = "actions:connect";

        actions.connect = {
          description = "SSH into the selected host";
          command = "ssh {}";
          mode = "execute";
        };
      };

      docker-containers = {
        metadata = {
          name = "docker-containers";
          description = "List and manage Docker containers";
          requirements = [
            "docker"
            "jq"
          ];
        };

        source = {
          command = [
            {
              name = "Running";
              run = "docker ps --format '{{.Names}}\\t{{.Image}}\\t{{.Status}}'";
            }
            {
              name = "All";
              run = "docker ps -a --format '{{.Names}}\\t{{.Image}}\\t{{.Status}}'";
            }
          ];
          display = "{split:\\t:0} ({split:\\t:2})";
          output = "{split:\\t:0}";
        };

        preview.command = "docker inspect '{split:\\t:0}' | jq -C '.[0] | {Name, State, Config: {Image: .Config.Image, Cmd: .Config.Cmd}, NetworkSettings: {IPAddress: .NetworkSettings.IPAddress}}'";

        ui.layout = "portrait";

        keybindings = {
          ctrl-s = "actions:start";
          f2 = "actions:stop";
          ctrl-r = "actions:restart";
          ctrl-l = "actions:logs";
          ctrl-e = "actions:exec";
          ctrl-d = "actions:remove";
        };

        actions = {
          start = {
            description = "Start the selected container";
            command = "docker start '{split:\\t:0}'";
            mode = "fork";
          };
          stop = {
            description = "Stop the selected container";
            command = "docker stop '{split:\\t:0}'";
            mode = "fork";
          };
          restart = {
            description = "Restart the selected container";
            command = "docker restart '{split:\\t:0}'";
            mode = "fork";
          };
          logs = {
            description = "Follow logs of the selected container";
            command = "docker logs -f '{split:\\t:0}'";
            mode = "execute";
          };
          exec = {
            description = "Execute shell in the selected container";
            command = "docker exec -it '{split:\\t:0}' /bin/sh";
            mode = "execute";
          };
          remove = {
            description = "Remove the selected container";
            command = "docker rm '{split:\\t:0}'";
            mode = "execute";
          };
        };
      };

      docker-images = {
        metadata = {
          name = "docker-images";
          description = "A channel to select from Docker images";
          requirements = [
            "docker"
            "jq"
          ];
        };

        source = {
          command = "docker images --format '{{.Repository}}:{{.Tag}} {{.ID}}'";
          output = "{split: :-1}";
        };

        preview.command = "docker image inspect '{split: :-1}' | jq -C";

        ui.layout = "portrait";

        keybindings = {
          ctrl-r = "actions:run";
          ctrl-d = "actions:remove";
          ctrl-s = "actions:shell";
        };

        actions = {
          run = {
            description = "Run a container from the selected image";
            command = "docker run -it '{split: :-1}'";
            mode = "execute";
          };
          shell = {
            description = "Run a shell in the selected image";
            command = "docker run -it '{split: :-1}' /bin/sh";
            mode = "execute";
          };
          remove = {
            description = "Remove the selected image";
            command = "docker rmi '{split: :-1}'";
            mode = "execute";
          };
        };
      };

      procs = {
        metadata = {
          name = "procs";
          description = "A channel to find and manage running processes";
          requirements = [
            "ps"
            "awk"
          ];
        };

        source = {
          command = "ps -e -o pid=,ucomm= | awk '{print $1, $2}'";
          display = "{split: :1}";
          output = "{split: :0}";
        };

        preview.command = "ps -p '{split: :0}' -o user,pid,ppid,state,%cpu,%mem,command | fold";

        keybindings = {
          ctrl-k = "actions:kill";
          f2 = "actions:term";
          ctrl-s = "actions:stop";
          ctrl-c = "actions:cont";
        };

        actions = {
          kill = {
            description = "Kill the selected process (SIGKILL)";
            command = "kill -9 {split: :0}";
            mode = "execute";
          };
          term = {
            description = "Terminate the selected process (SIGTERM)";
            command = "kill -15 {split: :0}";
            mode = "execute";
          };
          stop = {
            description = "Stop/pause the selected process (SIGSTOP)";
            command = "kill -STOP {split: :0}";
            mode = "fork";
          };
          cont = {
            description = "Continue/resume the selected process (SIGCONT)";
            command = "kill -CONT {split: :0}";
            mode = "fork";
          };
        };
      };
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      journal = {
        metadata = {
          name = "journal";
          description = "Browse systemd journal log identifiers and their logs";
          requirements = [ "journalctl" ];
        };

        source.command = "journalctl --field SYSLOG_IDENTIFIER 2>/dev/null | sort -f";

        preview.command = "journalctl -b --no-pager -o short-iso -n 50 SYSLOG_IDENTIFIER='{}' 2>/dev/null";

        ui = {
          layout = "portrait";
          preview_panel.size = 70;
        };

        actions = {
          logs = {
            description = "Follow live logs for the selected identifier";
            command = "journalctl -f SYSLOG_IDENTIFIER={}";
            mode = "execute";
          };
          full = {
            description = "View all logs for the selected identifier in a pager";
            command = "journalctl -b --no-pager -o short-iso SYSLOG_IDENTIFIER={} | less";
            mode = "fork";
          };
        };
      };

      systemd-units = {
        metadata = {
          name = "systemd-units";
          description = "List and manage systemd services";
          requirements = [ "systemctl" ];
        };

        source = {
          command = [
            {
              name = "Active";
              run = "systemctl list-units --type=service --no-pager --no-legend --plain";
            }
            {
              name = "All";
              run = "systemctl list-units --type=service --all --no-pager --no-legend --plain";
            }
          ];
          display = "{split: :0}";
        };

        preview.command = "systemctl status '{split: :0}' --no-pager";

        ui.layout = "portrait";

        keybindings = {
          ctrl-s = "actions:start";
          f2 = "actions:stop";
          ctrl-r = "actions:restart";
          ctrl-e = "actions:enable";
          ctrl-d = "actions:disable";
        };

        actions = {
          start = {
            description = "Start the selected service";
            command = "sudo systemctl start '{split: :0}'";
            mode = "execute";
          };
          stop = {
            description = "Stop the selected service";
            command = "sudo systemctl stop '{split: :0}'";
            mode = "execute";
          };
          restart = {
            description = "Restart the selected service";
            command = "sudo systemctl restart '{split: :0}'";
            mode = "execute";
          };
          enable = {
            description = "Enable the selected service";
            command = "sudo systemctl enable '{split: :0}'";
            mode = "execute";
          };
          disable = {
            description = "Disable the selected service";
            command = "sudo systemctl disable '{split: :0}'";
            mode = "execute";
          };
        };
      };

      ports = {
        metadata = {
          name = "ports";
          description = "List listening ports and associated processes";
          requirements = [
            "ss"
            "awk"
          ];
        };

        source = {
          command = "ss -tlnp 2>/dev/null | tail -n +2 | awk '{gsub(/.*:/,\"\",$4); print $4, $1, $6}' | sed 's/users:((\"//; s/\".*//'";
          display = "{split: :0} ({split: :2})";
        };

        preview.command = "ss -tlnp 2>/dev/null | grep ':{split: :0} ' | head -20";

        ui.preview_panel.size = 40;

        actions.kill = {
          description = "Kill the process listening on the selected port";
          command = "fuser -k {split: :0}/tcp";
          mode = "execute";
        };
      };
    };
  };
}
