{ lib, pkgs, ... }:
let
  # Patch the generated installer, retaining the pinned module's menu and cleanup.
  # Fail at build time if nixpkgs changes any of the integration points.
  tools = pkgs.systemdUkify;
  helper = pkgs.replaceVars ./uki.py {
    systemd = "${tools}/lib/systemd";
    inherit (pkgs) sbsigntool;
  };
in
{
  config.system.systemBuilderCommands = ''touch "$out/native-uki-v1"'';
  options.system.build.installBootLoader = lib.mkOption {
    apply = installer: pkgs.runCommand "native-limine-install" { } ''
      cp ${installer} "$out"
      chmod u+w "$out"
      substituteInPlace "$out" \
        --replace-fail 'def generate_config_entry(' "$(cat ${helper})

def generate_config_entry(" \
        --replace-fail '    specialisation_list = boot_spec.specialisations.items()' \
          '    if os.path.isfile(os.path.join(boot_spec.toplevel, "native-uki-v1")):
        return uki_entry(boot_spec, gen)
    specialisation_list = boot_spec.specialisations.items()' \
        --replace-fail 'dest_path, b2sum.hexdigest()])' 'dest_path, b2sum.hexdigest()], check=True)' \
        --replace-fail "subprocess.run([sbctl, 'sign', dest_path])" "subprocess.run([sbctl, 'sign', dest_path], check=True)"
      python=${pkgs.python3}/bin/python3
      "$python" -c 'import sys; compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "$out"
    '';
  };
}
