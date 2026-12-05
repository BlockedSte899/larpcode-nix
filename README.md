# LarpCode CLI for NixOS

An unofficial Nix flake that builds the [LarpCode](https://github.com/Tazmyan/LarpCode)
CLI from source. Upstream officially targets Windows, so Linux support is
experimental. This package does not include the desktop app or web UI.

The build and `--help` have been tested on `x86_64-linux`; `aarch64-linux`
and a complete session with a model provider have not yet been tested.

## Requirements

- Nix with the `nix-command` and `flakes` experimental features enabled.
- A configured AI provider; some providers require an API key.

The first build downloads and builds a large set of dependencies and can take
some time.

## Run without installing

```sh
nix run github:BlockedSte899/larpcode-nix
```

To see the available commands:

```sh
nix run github:BlockedSte899/larpcode-nix -- --help
```

## Install in your user profile

```sh
nix profile install github:BlockedSte899/larpcode-nix
larpcode
```

Update the package through Nix rather than using LarpCode's built-in updater.

## Install declaratively on NixOS

Add this repository to your NixOS flake's inputs:

```nix
inputs.larpcode.url = "github:BlockedSte899/larpcode-nix";
```

Pass the input to your NixOS modules. For example, in your existing
`nixpkgs.lib.nixosSystem` configuration:

```nix
specialArgs = { inherit inputs; };
```

Then add the package in a NixOS module:

```nix
{ inputs, pkgs, ... }:
{
  environment.systemPackages = [
    inputs.larpcode.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
```

Rebuild your system using your usual `nixos-rebuild switch --flake ...`
command. The flake also exposes the package as
`packages.<system>.larpcode`.

## Optional dependency warnings

LarpCode may report that Cloudflare WARP, Tor, and curl-impersonate are
missing. **All three are optional**; the CLI can run without them. Installing
them does not automatically make all traffic private or enable proxy routing.

### Tor

The upstream dependency check does not search `PATH` for Tor. To make it
available on NixOS, add the following to a system module:

```nix
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.tor ];
  environment.sessionVariables.LARPCODE_TOR_BIN = "${pkgs.tor}/bin/tor";
}
```

Rebuild and start a new login session, then restart LarpCode and recheck
dependencies. Tor routing is separately controlled by LarpCode's settings.
Upstream uses local ports 9150 and 9151 for its managed Tor process, so
conflicts with other processes may prevent it from starting.

### curl-impersonate

The Linux binary can be supplied explicitly with:

```nix
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.curl-impersonate ];
  environment.sessionVariables.LARPCODE_CURL_IMPERSONATE =
    "${pkgs.curl-impersonate}/bin/curl-impersonate";
}
```

Rebuild and start a new login session before restarting LarpCode. The upstream
dependency indicator only checks for a bundled Windows executable and may
still say `missing` even when this environment variable is set. The upstream
request code does recognize the variable, but Linux network compatibility has
not been verified. Without it, upstream falls back to native TLS.

### Cloudflare WARP

On NixOS, WARP requires the `services.cloudflare-warp` system service and the
unfree `cloudflare-warp` package. Enable unfree packages according to your
system's policy, then add:

```nix
{
  services.cloudflare-warp.enable = true;
}
```

Rebuild, configure and connect WARP separately, then restart LarpCode. Detection
of `warp-cli` only indicates that the command is present; it does not mean the
service is connected. This integration has not been tested with this flake.

The `no proxy` status means no supported proxy environment variable is set;
it is not an installation failure.
