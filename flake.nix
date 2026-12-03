{
  description = "Pi 1.7.0 with Mangrove retry settings injection";

  inputs = {
    nixpkgs.url = "https://github.com/NixOS/nixpkgs/archive/3ed67ec0a4d3c7ab4ae1f04f8ee8df07bfa506a2.tar.gz";
    nixpkgs-darwin-x64.url = "https://github.com/NixOS/nixpkgs/archive/c19db427a1fdfc7591c0b0baeb4665dcef2c61da.tar.gz";
    pi.url = "https://github.com/badlogic/pi-mono/archive/fb0fe823539f6d04850f6e34748c01f01f212e1f.tar.gz";
    pi.inputs.nixpkgs.follows = "nixpkgs";
    pi.inputs.nixpkgs-darwin-x64.follows = "nixpkgs-darwin-x64";
  };

  outputs = { self, nixpkgs, pi, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          piPackage = pi.packages.${system}.pi;
          wrappedPi = pkgs.writeShellScriptBin "pi" ''
            if [ -n "''${PI_CODING_AGENT_DIR:-}" ] && [ -f "$PI_CODING_AGENT_DIR/settings.json" ]; then
              ${pkgs.nodejs}/bin/node -e '
                const fs = require("fs");
                const path = process.env.PI_CODING_AGENT_DIR + "/settings.json";
                const settings = JSON.parse(fs.readFileSync(path, "utf8"));
                const maxRetries = Number(process.env.HARBOR_PI_MAX_RETRIES || "1000000");
                if (!Number.isFinite(maxRetries) || maxRetries < 0) {
                  throw new Error("HARBOR_PI_MAX_RETRIES must be a non-negative finite number");
                }
                const retry = settings.retry || {};
                settings.retry = {
                  ...retry,
                  enabled: true,
                  maxRetries,
                  baseDelayMs: retry.baseDelayMs ?? 2000,
                  maxAgentDelayMs: retry.maxAgentDelayMs ?? 60000,
                  provider: { ...(retry.provider || {}), maxRetries: 0 },
                };
                fs.writeFileSync(path, JSON.stringify(settings));
              '
            fi
            exec ${piPackage}/bin/pi "$@"
          '';
        in
        {
          default = wrappedPi;
          pi = wrappedPi;
        });
    };
}
