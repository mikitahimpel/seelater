{
  # Every tool this repo needs and every way it ships, in one place:
  #   nix develop              the dev shell; CI runs its steps through it too
  #   nix run .#release-ios    a TestFlight build of the iPhone app (macOS)
  #   nix run .#deploy         stage `prod` on Cloudflare
  # What Nix can't provide is checked instead: Xcode (Apple's license keeps it out of nixpkgs)
  # must match `xcodeVersion`, and pp (Proton Pass) comes from the machine.
  description = "stash: the project's tools";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      # The Xcode every iOS build and TestFlight upload is made with. Change it on purpose, after
      # installing that Xcode, so an Xcode update never changes a release unnoticed.
      xcodeVersion = "27.3";

      systems = [
        "aarch64-darwin"
        "x86_64-linux"
        "aarch64-linux"
      ];
      # A universal macOS binary with its `share/xcodegen` presets, used as it is unpacked.
      xcodegen =
        pkgs:
        pkgs.fetchzip {
          url = "https://github.com/yonaskolb/XcodeGen/releases/download/2.49.0/xcodegen.zip";
          hash = "sha256-x8FsTCeEXQ2XjX0yN+JpYAZE6UCMmt+0dv+E7anCr7g=";
        };

      forEachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      # A release command: release/common.sh and the command's script as one program, checked by
      # shellcheck when it is built, with exactly these tools ahead of the machine's on PATH.
      releaseCommand =
        pkgs: name: script: extraInputs:
        pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = [
            pkgs.git
            pkgs.gh
            pkgs.jq
            pkgs.curl
            pkgs.nodejs_24
            pkgs.corepack_24
          ]
          ++ extraInputs;
          runtimeEnv = {
            XCODE_VERSION = xcodeVersion;
            COREPACK_ENABLE_DOWNLOAD_PROMPT = "0";
          };
          text = builtins.readFile ./release/common.sh + builtins.readFile script;
        };

      allReleaseCommands = pkgs: {
        deploy = releaseCommand pkgs "deploy" ./release/deploy.sh [ ];
        release-ios = releaseCommand pkgs "release-ios" ./release/ios.sh [ (xcodegen pkgs) ];
      };

      # The iPhone app is released only from macOS, which has Xcode.
      releaseCommands =
        pkgs:
        let
          commands = allReleaseCommands pkgs;
        in
        if pkgs.stdenv.hostPlatform.isDarwin then commands else { inherit (commands) deploy; };
    in
    {
      packages = forEachSystem releaseCommands;

      # `nix flake check` (CI) builds both commands on any system, so shellcheck sees every script.
      checks = forEachSystem allReleaseCommands;

      apps = forEachSystem (
        pkgs:
        builtins.mapAttrs (name: command: {
          type = "app";
          program = pkgs.lib.getExe command;
        }) (releaseCommands pkgs)
      );

      devShells = forEachSystem (pkgs: {
        default = pkgs.mkShellNoCC {
          packages = [
            # pnpm is not listed: Corepack runs the exact version in package.json's
            # `packageManager`, which stays its only definition.
            pkgs.nodejs_24
            pkgs.corepack_24
            pkgs.gh
            pkgs.jq
          ]
          # The iPhone app is built only on macOS. XcodeGen comes from its own release binary:
          # nixpkgs has no cached Darwin build, and building it compiles a Swift toolchain.
          ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ (xcodegen pkgs) ];

          XCODE_VERSION = xcodeVersion;

          shellHook = ''
            # Corepack's shims go into the shell's own folder: the Nix store is read-only.
            export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
            shims="''${XDG_CACHE_HOME:-$HOME/.cache}/stash-dev-shell/bin"
            mkdir -p "$shims"
            corepack enable --install-directory "$shims" pnpm
            export PATH="$shims:$PATH"
          ''
          + pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
            installed="$(/usr/bin/xcodebuild -version 2>/dev/null | /usr/bin/head -1)"
            if [ "$installed" != "Xcode ${xcodeVersion}" ]; then
              echo "warning: flake.nix expects Xcode ${xcodeVersion}, found: ''${installed:-none}" >&2
            fi
          '';
        };
      });
    };
}
