{ config, lib, ... }:
{
  imports = [
    (import ../common/darwin.nix {
      username = "uvu1";
      profile = "macos";
      homeModules = [
        ../tools/wakatime
        ../tools/ssh
        ../tools/discord
        { programs.herdrDevPorts.enable = true; }
      ];
    })
  ];

  networking = {
    hostName = "fy-mbp";
    localHostName = config.networking.hostName;
    computerName = config.networking.hostName;
  };

  system.defaults = {
    # AeroSpace 公式ガイドの推奨値。spans-displays は「ディスプレイごとに個別の
    # 操作スペース」を無効化する（反映には再ログインが必要）。
    spaces.spans-displays = true;
    dock.expose-group-apps = true;
    # Scroll Reverser: マウスのみ反転。GUI での変更は次回 switch で宣言値に戻る。
    CustomUserPreferences."com.pilotmoon.scroll-reverser" = {
      InvertScrollingOn = true;
      ReverseTrackpad = false;
    };
  };

  # 設定はモジュールが settings から TOML を生成して --config-path で渡すため、
  # 個人用 macOS で有効にする。起動は launchd が担う。
  services.aerospace =
    let
      # ワークスペース名 → 自動で送るアプリの Bundle ID。
      # ctrl+opt+<小文字> で移動、ctrl+opt+shift+<小文字> でフォーカス中のウィンドウを送る。
      workspaces = {
        T = [ "com.github.wez.wezterm" ];
        B = [ "app.zen-browser.zen" ];
        C = [
          "com.tinyspeck.slackmacgap"
          "com.hnc.DiscordCanary"
        ];
        M = [ "md.obsidian" ];
      };
      # 上のどれにも当てはまらないウィンドウの受け皿。タイル分割せず floating で置く。
      fallback = "O";
      # 受け皿へ送ると表示中でないワークスペースに隠れてしまう認証ダイアログ等の Bundle ID。
      # ワークスペースを移さず、いま見ている画面に floating で出す。
      floatInPlace = [
        "com.1password.1password"
        "com.apple.SecurityAgent" # sudo (pam_tid) の Touch ID などの認証ダイアログ
      ];
    in
    {
      enable = true;
      settings = {
        mode.main.binding = lib.concatMapAttrs (
          ws: _:
          let
            key = lib.toLower ws;
          in
          {
            "ctrl-alt-${key}" = "workspace ${ws}";
            "ctrl-alt-shift-${key}" = "move-node-to-workspace ${ws}";
          }
        ) (workspaces // { ${fallback} = [ ]; });
        # 最初に当てはまったルールで止まるので、受け皿は必ず最後に置く。
        on-window-detected =
          map (id: {
            "if".app-id = id;
            run = "layout floating";
          }) floatInPlace
          ++ lib.concatLists (
            lib.mapAttrsToList (
              ws:
              map (id: {
                "if".app-id = id;
                run = "move-node-to-workspace ${ws}";
              })
            ) workspaces
          )
          ++ [
            {
              run = [
                "layout floating"
                "move-node-to-workspace ${fallback}"
              ];
            }
          ];
      };
    };

  # The official app owns the personal tailnet. Configure additional
  # tailnets interactively with tailmux setup, outside the Nix store.
  homebrew.taps = [ "growlyx/tap" ];
  homebrew.brews = [ "growlyx/tap/tailmux" ];
  homebrew.casks = [
    "1password"
    "adobe-creative-cloud"
    "discord@canary"
    "hiddenbar"
    "microsoft-office"
    "obsidian"
    "raycast"
    "readdle-spark"
    "scroll-reverser"
    "slack"
    "spotify"
    "tailscale-app"
    "zoom"
  ];
}
