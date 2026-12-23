{ username, isPersonal, homeModules ? [ ] }:
{ inputs, pkgs, ... }:
{
  nixpkgs.hostPlatform = "aarch64-darwin";

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  system = {
    primaryUser = username;
    stateVersion = 6;

    defaults = {
      finder.AppleShowAllFiles = true;
      CustomUserPreferences.NSGlobalDomain."com.apple.mouse.scaling" = 1.0;
      CustomUserPreferences.NSGlobalDomain."com.apple.scrollwheel.scaling" = 0.75;

      # 漢字が PingFang SC(簡体字) で描画されるのを防ぐ。CoreText のフォント
      # フォールバックは優先言語リスト全体を見るため、ja を2番目に置けば
      # UI は英語のまま Hiragino Sans が優先される。反映には再ログインが必要。
      CustomUserPreferences.NSGlobalDomain.AppleLanguages = [
        "en-JP"
        "ja-JP"
      ];
    };
  };

  users.users.${username}.home = "/Users/${username}";

  # herdr のペインは GUI セッションから切り離されたサーバー配下で動くため、
  # pam_reattach で再接続しないと pam_tid の Touch ID が失敗する。
  security.pam.services.sudo_local = {
    touchIdAuth = true;
    reattach = true;
  };

  nix-homebrew = {
    enable = true;
    enableRosetta = false;
    mutableTaps = true;
    user = username;
  };

  homebrew = {
    enable = true;
    casks = [
      "karabiner-elements"
      "wezterm@nightly"
      "zen@twilight"
    ];
    onActivation = {
      # Only `make upgrade brew` refreshes installed packages.
      autoUpdate = false;
      cleanup = "none";
      upgrade = false;
    };
  };

  fonts.packages = [
    pkgs.nerd-fonts.jetbrains-mono
  ];

  home-manager = {
    extraSpecialArgs = { inherit inputs; };
    useGlobalPkgs = true;
    useUserPackages = true;
    users.${username} = {
      imports = [
        (import ./home.nix { inherit isPersonal; })
        ../tools/wezterm
        ../tools/karabiner
      ] ++ homeModules;
      # Keep the profile marker read by existing Neovim configurations.
      home.file.".config/dotfiles/mac-profile".text = if isPersonal then "macos\n" else "macos-work\n";
      home.username = username;
      home.homeDirectory = "/Users/${username}";
    };
  };
}
