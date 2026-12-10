{
  imports = [
    (import ../common/darwin.nix {
      username = "user";
      profile = "macos-work";
    })
  ];
}
