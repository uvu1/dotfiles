{ lib }:
let
  # Sheldon activates plugins in TOML declaration order. Attribute sets in Nix
  # are sorted, so keep the ordering in a list and render each table separately.
  plugin = name: settings: "[plugins.${name}]\n" + lib.concatStrings
    (lib.mapAttrsToList (key: value: "${key} = ${builtins.toJSON value}\n") settings);
in
  ''
    shell = "zsh"
    [templates]
    defer = "{% for file in files %}zsh-defer source \"{{ file }}\"\n{% endfor %}"
  '' + lib.concatStringsSep "\n" [
    (plugin "wsl-local-bin" { inline = builtins.readFile ./wsl-local-bin.zsh; })
    (plugin "mise" {
      inline = "eval \"$(mise activate zsh)\"";
    })
    (plugin "dotflow" { inline = "eval \"$(dotflow shell-init zsh)\"\n"; })
    (plugin "direnv" {
      inline = "eval \"$(direnv hook zsh)\"";
    })
    (plugin "starship" {
      inline = "eval \"$(starship init zsh)\"";
    })
    (plugin "zsh-defer" {
      github = "romkatv/zsh-defer";
    })
    (plugin "zsh-autosuggestions" {
      github = "zsh-users/zsh-autosuggestions";
      apply = [ "defer" ];
    })
    (plugin "fzf" {
      github = "junegunn/fzf";
      apply = [ "defer" ];
    })
    (plugin "fzf-tab" {
      github = "Aloxaf/fzf-tab";
      apply = [ "defer" ];
    })
    (plugin "zsh-syntax-highlighting" {
      github = "zsh-users/zsh-syntax-highlighting";
      apply = [ "defer" ];
    })
    (plugin "zsh-completions" {
      github = "zsh-users/zsh-completions";
      apply = [ "defer" ];
    })
    (plugin "aliases" {
      local = "~/.config/zsh";
      use = [ "aliases.zsh" ];
      apply = [ "defer" ];
    })
    (plugin "completion" {
      local = "~/.config/zsh";
      use = [ "completion.zsh" ];
      apply = [ "defer" ];
    })
    (plugin "ghq" {
      local = "~/.config/zsh";
      use = [ "ghq.zsh" ];
      apply = [ "defer" ];
    })
    (plugin "history" {
      local = "~/.config/zsh";
      use = [ "history.zsh" ];
      apply = [ "defer" ];
    })
    (plugin "zoxide" {
      local = "~/.config/zsh";
      use = [ "zoxide.zsh" ];
      apply = [ "defer" ];
    })
  ]
