{ lib, system, upstream, followInput, devPorts }:
let
  package = upstream.packages.${system}.default;
  patches = lib.optional followInput.enable ./follow-input.patch
    ++ lib.optional devPorts.enable ./forward-ports.patch;
in
if patches == [ ] then
  package
else
  package.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ patches;
    # Upstream's build-only fileset omits fixtures embedded by the Rust test binary.
    postPatch = (old.postPatch or "") + ''
      mkdir -p tests
      cp -r ${upstream}/tests/fixtures tests/
      cp ${upstream}/distribution/latest.json distribution/
    '' + lib.optionalString devPorts.enable ''
      cp ${./forward_ports.rs} src/remote/forward_ports.rs
      echo '&${builtins.toJSON devPorts.exclude}' > src/remote/excluded_ports.in
    '';
    doCheck = true;
    checkPhase = ''
      cargo test --offline --locked --release --bin herdr -- \
        ${lib.optionalString followInput.enable "platform::ssh_agent::tests"} ${lib.optionalString devPorts.enable "remote::forward_ports::tests"}
    '';
  })
