{
  imports = [
    (import ../common/darwin.nix {
      username = "user";
      isPersonal = false;
    })
  ];
}
