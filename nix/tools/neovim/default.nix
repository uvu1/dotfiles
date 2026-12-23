{ inputs, isPersonal, lib, pkgs, unstable, ... }:
let
  runtime = ./runtime;
  allPins = lib.importJSON ./plugins.json;
  pins = if isPersonal then allPins else removeAttrs allPins [ "cord.nvim" "vim-wakatime" "pi.nvim" ];
  specs = import ./specs.nix { inherit lib pins; inherit (inputs.nixvim.lib) nixvim; };
  plugin = name: pin:
    let
      repo = lib.splitString "/" pin.repo;
      src = pkgs.fetchFromGitHub {
        owner = builtins.head repo;
        repo = builtins.elemAt repo 1;
        inherit (pin) rev hash;
      };
    in pkgs.vimUtils.buildVimPlugin {
      pname = name;
      version = builtins.substring 0 12 pin.rev;
      inherit src;
      doCheck = false;
      postPatch = lib.optionalString (name == "codediff.nvim") "bash build.sh";
      postInstall = lib.optionalString (name == "blink.cmp") ''
        mkdir -p "$out/target/release"
        cp ${blinkFuzzy}/lib/libblink_cmp_fuzzy* "$out/target/release/"
      '';
    };
  blinkPin = pins."blink.cmp";
  blinkSrc = builtins.fetchTree {
    type = "github"; owner = "saghen"; repo = "blink.cmp";
    inherit (blinkPin) rev; narHash = blinkPin.hash;
  };
  blinkFuzzy = pkgs.rustPlatform.buildRustPackage {
    pname = "blink-cmp-fuzzy";
    version = builtins.substring 0 12 blinkPin.rev;
    src = blinkSrc.outPath;
    cargoLock.lockFile = blinkSrc.outPath + "/Cargo.lock";
    nativeBuildInputs = [ pkgs.git ];
    doCheck = false;
  };
  plugins = pkgs.linkFarm "nixvim-plugins" (lib.mapAttrs plugin pins);
  languages = [
    "lua" "python" "rust" "typescript" "tsx" "javascript" "json" "yaml" "css" "html"
    "bash" "markdown" "markdown_inline" "toml" "ruby" "embedded_template" "go" "gomod"
    "gosum" "gowork" "c" "cpp"
  ];
  selected = unstable.vimPlugins.nvim-treesitter.withPlugins
    (grammars: map (language: grammars.${language}) languages);
  parsers = pkgs.buildEnv {
    name = "nixvim-parsers";
    paths = lib.unique (lib.concatMap (p: [ p ] ++ (p.dependencies or [])) selected.dependencies);
    pathsToLink = [ "/parser" "/queries" ];
  };
  # SSH peers without Nix use the same commits and branch names.
  lock = lib.mapAttrs (_: pin: { inherit (pin) branch; commit = pin.rev; }) pins;
in
{
  imports = [ inputs.nixvim.homeModules.nixvim ];

  programs.nixvim = {
    enable = true;
    nixpkgs.source = inputs.nixpkgs;
    package = inputs.neovim-nightly-overlay.packages.${pkgs.stdenv.hostPlatform.system}.default;
    withPython3 = false;
    withRuby = false;
    extraPackages = [ unstable.openssh ];
    env = {
      DOTFILES_NVIM_PLUGINS = toString plugins;
      DOTFILES_NVIM_PARSERS = toString parsers;
    };
    globals = {
      dotfiles_ts_languages = languages;
      dotfiles_nixvim = true;
      nvim_surround_no_visual_mappings = true; # Visual S belongs to Flash.
      dotfiles_work_mac = !isPersonal;
      mapleader = " ";
      maplocalleader = " ";
      loaded_python3_provider = 0;
      loaded_node_provider = 0;
      loaded_perl_provider = 0;
      loaded_ruby_provider = 0;
    };
    opts = {
      exrc = true;
      autowriteall = true;
      number = true;
      relativenumber = true;
      termguicolors = true;
      wrap = false;
      scrolloff = 8;
      signcolumn = "yes";
      foldmethod = "indent";
      foldexpr = "v:lua.vim.treesitter.foldexpr()";
      foldcolumn = "1";
      foldlevel = 99;
      foldlevelstart = 99;
      foldenable = true;
      cursorline = false;
      pumblend = 20;
      winblend = 20;
      winborder = "rounded";
      pumborder = "rounded";
      tabstop = 2;
      shiftwidth = 2;
      expandtab = true;
      smartindent = true;
      updatetime = 300;
      undofile = true;
      clipboard = "unnamedplus";
      ignorecase = true;
      smartcase = true;
      splitbelow = true;
      splitright = true;
      splitkeep = "screen";
      jumpoptions = "clean,view";
      sessionoptions = "buffers,curdir,folds,help,tabpages,winsize,localoptions";
    };
    diagnostic.settings = { virtual_text = true; virtual_lines = false; };
    keymaps = import ./keymaps.nix;
    autoGroups = {
      auto-save.clear = true;
      treesitter-start.clear = true;
    };
    autoCmd = [
      {
        event = "VimEnter";
        callback.__raw = ''require("config.autocmds").open_explorer'';
      }
      {
        event = [ "BufLeave" "FocusLost" ];
        group = "auto-save";
        callback.__raw = ''require("config.autocmds").save'';
      }
      {
        event = "FileType";
        group = "treesitter-start";
        callback.__raw = ''require("config.autocmds").start_treesitter'';
      }
    ];
    extraConfigLua = ''
      vim.opt.fillchars:append({ stl = "─", stlnc = "─" })
      require("config.runtime-options")
      require("config.lazy")
      require("config.keymaps")
    '';
  };
  xdg.configFile = {
    "nvim/lua/nixvim-specs.lua".text = specs.lua;
    "nvim/after" = { source = runtime + "/after"; recursive = true; };
    "nvim/tools/mise.toml".source = (pkgs.formats.toml {}).generate "remote-tools.toml"
      (import ./remote-tools.nix);
    "nvim/stylua.toml".source = runtime + "/stylua.toml";
    "nvim/lazy-lock.json".text = builtins.toJSON lock;
  } // lib.genAttrs (map (name: "nvim/lua/${name}") [ "config" "lib" "statusline" ]) (name: {
    source = runtime + ("/" + lib.removePrefix "nvim/" name);
    recursive = true;
  }) // lib.genAttrs (map (name: "nvim/lua/plugins/${name}.lua") specs.modules) (name: {
    source = runtime + ("/" + lib.removePrefix "nvim/" name);
  });
}
