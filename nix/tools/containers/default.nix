{ config, lib, pkgs, ... }:
let
  compose = config.dotfiles.containers.compose.enable;
in
{
  options.dotfiles.containers.compose.enable = lib.mkEnableOption "Docker Compose and its Podman API socket" // {
    default = true;
  };

  config = {
    home.packages = [ pkgs.podman ]
      ++ lib.optional compose pkgs.docker-compose
      ++ lib.optional pkgs.stdenv.isLinux pkgs.passt
      ++ lib.optional pkgs.stdenv.isDarwin pkgs.lima;
    home.file = lib.optionalAttrs pkgs.stdenv.isLinux {
      # 非NixOSのArchではNixのpodmanが/etc/containers/policy.jsonを持たない。
      ".config/containers/policy.json".text = ''
        { "default": [ { "type": "insecureAcceptAnything" } ] }
      '';
      ".config/containers/registries.conf".text = ''
        unqualified-search-registries = ["docker.io"]
      '';
    };
    systemd.user = lib.mkIf (pkgs.stdenv.isLinux && compose) {
      # 非NixOSのArchではNixのpodmanが同梱するuser unitがsystemd探索パスに入らないため、
      # docker-compose（Docker APIクライアント）が繋ぐ podman.sock を宣言的に有効化する。
      # podman compose はこのソケットを DOCKER_HOST に自動設定して provider を呼ぶ。
      sockets.podman = {
        Unit = {
          Description = "Podman API Socket";
          Documentation = [ "man:podman-system-service(1)" ];
        };
        Socket = {
          ListenStream = "%t/podman/podman.sock";
          SocketMode = "0660";
        };
        Install.WantedBy = [ "sockets.target" ];
      };
      services.podman = {
        Unit = {
          Description = "Podman API Service";
          Requires = [ "podman.socket" ];
          After = [ "podman.socket" ];
          Documentation = [ "man:podman-system-service(1)" ];
          StartLimitIntervalSec = 0;
        };
        Service = {
          Delegate = true;
          Type = "exec";
          KillMode = "process";
          Environment = ''LOGGING="--log-level=info"'';
          # socket activation でリッスンFDを継承（アドレス指定なし）。
          ExecStart = "${pkgs.podman}/bin/podman $LOGGING system service";
        };
        Install.WantedBy = [ "default.target" ];
      };
    };
  };
}
