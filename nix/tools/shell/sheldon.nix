{ lib, zshScripts }:
let
  # Sheldon activates plugins in declaration order, not alphabetical order.
  plugin = name: settings: "[plugins.${name}]\n" + lib.concatStrings
    (lib.mapAttrsToList (key: value: "${key} = ${builtins.toJSON value}\n") settings);
  github = repo: plugin (builtins.baseNameOf repo) {
    github = repo;
    apply = [ "defer" ];
  };
  localScript = name: plugin name {
    local = "~/.config/zsh";
    use = [ "${name}.zsh" ];
    apply = [ "defer" ];
  };
in
  ''
    shell = "zsh"
    [templates]
    defer = "{% for file in files %}zsh-defer source \"{{ file }}\"\n{% endfor %}"
  '' + lib.concatStringsSep "\n" ([
    (plugin "wsl-local-bin" { inline = builtins.readFile ./wsl-local-bin.zsh; })
    (plugin "mise" { inline = "eval \"$(mise activate zsh)\""; })
    (plugin "dotflow" { inline = "eval \"$(dotflow shell-init zsh)\"\n"; })
    (plugin "direnv" { inline = "eval \"$(direnv hook zsh)\""; })
    (plugin "starship" { inline = "eval \"$(starship init zsh)\""; })
    (plugin "zsh-defer" { github = "romkatv/zsh-defer"; })
    (github "zsh-users/zsh-autosuggestions")
    (github "junegunn/fzf")
    (github "Aloxaf/fzf-tab")
    (github "zsh-users/zsh-syntax-highlighting")
    (github "zsh-users/zsh-completions")
  ] ++ map localScript ([ "aliases" ] ++ zshScripts))
