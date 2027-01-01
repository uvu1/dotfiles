{ pkgs, unstable, pi }:
let
  manifest = builtins.fromJSON (builtins.readFile ./package.json);
  hostModules = "${pi}/lib/pi/node_modules";
  host = "${hostModules}/@earendil-works/pi-coding-agent";
in pkgs.buildNpmPackage {
  pname = manifest.name;
  inherit (manifest) version;
  src = pkgs.lib.fileset.toSource {
    root = ./.;
    fileset = pkgs.lib.fileset.unions [ ./package.json ./package-lock.json ];
  };
  npmDepsHash = "sha256-vHg+mPnSge/6g2uJmNqm4lscPRss12Pg6/p+x7HCQ4k=";
  # Pi supplies the host APIs. Use the bundled node-pty binaries, not install scripts.
  npmFlags = [ "--legacy-peer-deps" "--ignore-scripts" ];
  dontNpmBuild = true;
  installPhase = ''
    runHook preInstall
    patch -d node_modules/pi-subs-usage -p1 < ${./subs-usage.patch}
    patch -d node_modules/pi-freehand -p1 < ${./freehand.patch}
    patch -d node_modules/pi-lsp-extension -p1 < ${./lsp.patch}
    # Use upstream's parser, hard denials and classifier, not its configurable fast paths.
    guard=node_modules/@czottmann/pi-automode/extensions
    cp ${./automode}/* "$guard/"
    # Keep extension-owned loaders even without model compatibility metadata.
    subagents=$(grep -l 'mode: config.toolActivation,' node_modules/pi-subagents/bundle/*.js)
    substituteInPlace "$subagents" \
      --replace-fail 'mode: config.toolActivation,' 'mode: config.toolActivation ?? "dynamic",'
    substituteInPlace node_modules/pi-web-access/dist/index.js \
      --replace-fail 'initConfig.toolActivation ?? "auto"' 'initConfig.toolActivation ?? "dynamic"' \
      --replace-fail 'let sessionActive = false;' 'let sessionActive = false, ownerSession = "";' \
      --replace-fail 'sessionActive = true;' 'ownerSession = ctx.sessionManager.getSessionId(); sessionActive = true;' \
      --replace-fail 'pi.appendEntry("web-search-results", data);' 'pi.appendEntry("web-search-results", { ...data, ownerSession });'
    # Keep Pi itself untouched. Reuse the pinned tools' JSON parsing, context,
    # truncation and renderers in a separate same-name search extension.
    substituteInPlace "$guard/../package.json" \
      --replace-fail '"./extensions/auto-mode.ts"' '"./extensions/auto-mode.ts", "./extensions/search.ts"'
    for tool in grep find; do
      substitute "${host}/dist/core/tools/$tool.js" "$guard/protected-$tool.js" \
        --replace-fail 'from "./' 'from "${host}/dist/core/tools/' \
        --replace-fail 'import { ensureTool } from "../../utils/tools-manager.js";' 'import { exclusions, sensitivePath } from "./policy.mjs";' \
        --replace-fail 'const searchPath = lookup.candidate.absolutePath;' 'const searchPath = lookup.candidate.absolutePath; if (sensitivePath(searchPath)) throw new Error("Protected search root");'
    done
    substituteInPlace "$guard/protected-grep.js" \
      --replace-fail 'await ensureTool("rg")' '"${unstable.ripgrep}/bin/rg"' \
      --replace-fail 'args.push("--", pattern,' 'for (const glob of exclusions) args.push("--glob", "!" + glob); args.push("--", pattern,'
    substituteInPlace "$guard/protected-find.js" \
      --replace-fail 'from "minimatch"' 'from "${hostModules}/minimatch/dist/esm/index.js"' \
      --replace-fail 'await ensureTool("fd")' '"${unstable.fd}/bin/fd"' \
      --replace-fail 'const args = ["--color=never", "--hidden"];' 'const args = ["--color=never", "--hidden"]; for (const glob of exclusions) args.push("--exclude", glob);'
    mkdir -p "$out"
    cp -r node_modules "$out/"
    runHook postInstall
  '';
  doInstallCheck = true;
  installCheckPhase = ''
    export HOME=$(mktemp -d)
    node ${../../../tests/test_pi_automode.mjs} \
      ${host} "$out/node_modules" ${./extensions/pi-starship}/index.ts
    PATH=${pkgs.lib.makeBinPath [ unstable.ripgrep unstable.fd ]}:$PATH \
      node ${../../../tests/test_pi_search.mjs} ${host} "$out/node_modules"
  '';
}
