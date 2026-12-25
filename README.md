# LarpCode for NixOS

An unofficial Nix flake that installs the [LarpCode](https://github.com/Tazmyan/LarpCode)
terminal UI (TUI) and desktop app (GUI, Electron) on NixOS and with Home
Manager.

The flake provides:

- `larpcode-cli` — the TUI (`larpcode` on `PATH`). It wraps the Linux release
  binary and bundles the same Tor and curl-impersonate helpers as the Arch
  package. WARP helpers (`wireproxy`, `wgcf`) still install into the user data
  directory on first use.
- `larpcode-desktop` — the Electron GUI (`larpcode-desktop` on `PATH`). It
  wraps the `larpcode-desktop-linux-x86_64.AppImage` release asset and installs
  the desktop entry and icons.
- `homeManagerModules.default` — installs either or both with Home Manager.

## Requirements

- Nix with the `nix-command` and `flakes` experimental features.
- `x86_64-linux` or `aarch64-linux`. The desktop AppImage is built for
  `x86_64-linux` only.

If flakes are not enabled in your Nix configuration, add this to each command:

```text
--extra-experimental-features 'nix-command flakes'
```

## Quick start

Run without installing:

```sh
nix run github:BlockedSte899/larpcode-nix#larpcode-cli
nix run github:BlockedSte899/larpcode-nix#larpcode-desktop
```

Arguments for the TUI go after `--`:

```sh
nix run github:BlockedSte899/larpcode-nix#larpcode-cli -- --help
```

Build or install into your profile:

```sh
nix build github:BlockedSte899/larpcode-nix#larpcode-cli
nix profile install github:BlockedSte899/larpcode-nix#larpcode-cli
nix profile install github:BlockedSte899/larpcode-nix#larpcode-desktop
```

The default package is `larpcode-cli`.

## Home Manager

Add the flake as an input and import the module. Both options are independent.

### Standalone Home Manager

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    larpcode = {
      url = "github:BlockedSte899/larpcode-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ nixpkgs, home-manager, larpcode, ... }: {
    homeConfigurations.me = home-manager.lib.homeManagerConfiguration {
      pkgs = import nixpkgs { system = "x86_64-linux"; };
      modules = [
        larpcode.homeManagerModules.default
        {
          home.username = "me";
          home.homeDirectory = "/home/me";
          home.stateVersion = "26.11";

          programs.larpcode.enable = true;          # TUI: larpcode
          programs.larpcode.desktop.enable = true;  # GUI: larpcode-desktop
        }
      ];
    };
  };
}
```

### NixOS with the Home Manager module

In your system flake, add the input and pass it to Home Manager:

```nix
{
  inputs = {
    # ...
    larpcode.url = "github:BlockedSte899/larpcode-nix";
  };

  outputs = inputs@{ nixpkgs, home-manager, ... }: {
    nixosConfigurations.my-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        home-manager.nixosModules.home-manager
        {
          home-manager.users.me = {
            imports = [ inputs.larpcode.homeManagerModules.default ];
            programs.larpcode = {
              enable = true;
              desktop.enable = true;
            };
          };
        }
        ./configuration.nix
      ];
    };
  };
}
```

Rebuild with `sudo nixos-rebuild switch --flake .#my-host` (or
`home-manager switch --flake .#me` for standalone Home Manager).

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `programs.larpcode.enable` | bool | `false` | Install the TUI (`larpcode`) |
| `programs.larpcode.package` | package | `packages.<system>.larpcode-cli` | Package to use for the TUI |
| `programs.larpcode.desktop.enable` | bool | `false` | Install the desktop GUI (`larpcode-desktop`) |
| `programs.larpcode.desktop.package` | package | `packages.<system>.larpcode-desktop` | Package to use for the GUI |

## Updating

Nix installs are read-only, so the CLI wrapper sets
`OPENCODE_DISABLE_AUTOUPDATE=1`. Update through Nix instead:

```sh
nix flake update larpcode
```

Then rebuild your Home Manager or NixOS configuration. To move to a new
LarpCode version, update `release.json` (see below).

## Version and CI

`release.json` holds the LarpCode version, asset URLs and SRI hashes for both
architectures. It is the only place that pins the version.

GitHub Actions (`.github/workflows/nix.yml`) does three things:

1. **`check`** (on every push and pull request, and on manual runs without a
   tag): runs `nix flake check`, including the CLI smoke test, the Home
   Manager module checks and a NixOS VM test, then runs `larpcode --version`
   and checks that the desktop package evaluates.
2. **`desktop-appimage`** (manual run with a tag): checks out
   `Tazmyan/LarpCode` at that tag, builds the Linux x64 desktop AppImage, smoke
   tests it and uploads it to a `desktop-<tag>` release in this repository.
   The upstream LarpCode release does not include a Linux AppImage, so the
   flake fetches this one.
3. **`update-release`** (after `desktop-appimage`): recomputes the hashes of
   the CLI binaries and the AppImage, writes `release.json` and commits it to
   the default branch.

To build the AppImage for the current version and fill in its hash:

1. Open **Actions → nix → Run workflow**.
2. Enter the upstream tag, for example `v1.1.1`.
3. Run the workflow. When it finishes, `release.json` has the AppImage hash
   and `nix build github:BlockedSte899/larpcode-nix#larpcode-desktop` works.

Until the AppImage hash is set (`"hash": null`), the desktop package fails at
build time with a message that points to this workflow. The AppImage build
job needs the repository variables `TOR_EXPERT_URL`, `TOR_EXPERT_SHA256`,
`CURL_IMPERSONATE_URL` and `CURL_IMPERSONATE_SHA256` (same as in the LarpCode
CI).

To update `release.json` locally:

```sh
bash update-release.sh v1.1.1
```

It needs `curl`, Nix and `jq`. Optional variables: `UPSTREAM_REPO` (default
`Tazmyan/LarpCode`), `DESKTOP_REPO` (default `BlockedSte899/larpcode-nix`),
`DESKTOP_TAG` (default `desktop-<tag>`).

## Desktop notes

- The GUI package uses the AppImage published in the `desktop-<tag>` release;
  `release.json` holds its hash.
- The AppImage runs inside a FUSE-free FHS wrapper from nixpkgs. If Electron
  reports a sandbox error on NixOS, run it with `ELECTRON_DISABLE_SANDBOX=1`
  or pass `--no-sandbox`.
- The desktop module installs the desktop entry and icons, so the app appears
  in application menus as **LarpCode**.

## Status and limitations

- The CLI package was built and smoke tested on `x86_64-linux`: `larpcode
  --version`, `--help`, the bundled `tor` and `curl-impersonate` start with
  the patched NixOS glibc. `aarch64-linux` was not tested.
- The desktop AppImage was built in GitHub Actions for `v1.1.1`. The
  `larpcode-desktop` package builds on `x86_64-linux` and installs the desktop
  entry and icons. The GUI itself was not launched in a graphical session.
- GitHub Actions run 51788905015 passed: `desktop-appimage` built and smoke
  tested the AppImage, and `update-release` wrote its hash to `release.json`.
- This flake is unofficial and is not affiliated with the LarpCode authors.
  LarpCode is distributed under the MIT license.
