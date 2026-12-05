# LarpCode CLI for NixOS

An unofficial Nix flake that builds the [LarpCode](https://github.com/Tazmyan/LarpCode)
CLI from source. Upstream officially targets Windows, so Linux support is
experimental. This package does not include the desktop app or web UI.

The build and `--help` have been tested on `x86_64-linux`; `aarch64-linux`
and a complete session with a model provider have not yet been tested.

## Package variants

- `larpcode` (also `default`): the original minimal CLI.
- `larpcode-routed`: includes Tor and curl-impersonate and selects Tor as
  LarpCode's default egress. Cloudflare WARP can be used when installed,
  configured and selected separately.

**Privacy limitations:** upstream routes only supported `opencode.ai` requests
through Tor; other providers and applications can connect directly. Its early
network wrapper can also fall back to a direct connection after an error. This
package is **not a fail-closed VPN or an anonymity guarantee**. Do not use it
when a direct connection would put you at risk.

## Requirements

- Nix with the `nix-command` and `flakes` experimental features enabled.
- A configured AI provider; some providers require an API key.

The first build downloads and builds a large set of dependencies and can take
some time.

If flakes are not enabled in your Nix configuration, you can enable them on
individual Nix commands by adding:

```text
--extra-experimental-features 'nix-command flakes'
```

## Option 1: minimal LarpCode

This variant is the original package. It does not bundle or configure Tor,
curl-impersonate, or WARP. It is suitable if you only want the CLI or prefer
to manage optional network tools yourself.

### Try it without installing

```sh
nix run github:BlockedSte899/larpcode-nix#larpcode
```

### Install it in your user profile

```sh
nix profile install github:BlockedSte899/larpcode-nix#larpcode
larpcode
```

`github:BlockedSte899/larpcode-nix` without an attribute also selects the
minimal package.

## Option 2: LarpCode with Tor configured

This variant supplies Tor and curl-impersonate and selects Tor as LarpCode's
default egress. It can also use WARP, but WARP needs separate system setup
described below.

### Try it without installing

```sh
nix run github:BlockedSte899/larpcode-nix#larpcode-routed
```

### Install it in your user profile

```sh
nix profile install github:BlockedSte899/larpcode-nix#larpcode-routed
larpcode
```

### Check the selected mode

```sh
larpcode settings
```

Look for `egress tor (env)` and `Tor installed`. This checks configuration
and binary detection, **not** whether Tor connected or whether traffic went
through it. `curl-impersonate` may still be reported missing; see below.

Tor does not require a separate NixOS service in this variant: LarpCode
manages its own process. It needs network access and free local ports 9150
and 9151. A live Tor connection has not been tested with this flake.

## First launch and everyday use

Both variants expose the same `larpcode` command. After profile or NixOS
installation:

1. Open a terminal in the project directory.
2. Run `larpcode auth login` and follow the prompts to connect a provider if
   one is needed.
3. Run `larpcode` to open the terminal interface.
4. Run `larpcode --help` to see commands and flags.

With `nix run`, pass CLI arguments after `--`, for example:

```sh
nix run github:BlockedSte899/larpcode-nix#larpcode-routed -- settings
```

The two packages provide the same executable name, so install only one at a
time in a given profile or system package set. To switch profile installations,
first use `nix profile list`, then remove the LarpCode entry by the name shown
with `nix profile remove <name>`, and install the other variant. Reopen your
terminal if the command is not found.

## Install declaratively on NixOS

If you manage NixOS with a flake, you can install **either** variant system-wide.
This example shows the relevant parts of an existing system flake. Replace
`your-hostname` and `./configuration.nix` with your own values; merge the
entries into your existing flake rather than replacing your configuration:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    larpcode.url = "github:BlockedSte899/larpcode-nix";
  };

  outputs = inputs@{ nixpkgs, ... }: {
    nixosConfigurations.your-hostname = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux"; # Use aarch64-linux on ARM64.
      specialArgs = { inherit inputs; };
      modules = [ ./configuration.nix ];
    };
  };
}
```

In `configuration.nix`, choose **one** package:

```nix
{ inputs, pkgs, ... }:
{
  environment.systemPackages = [
    # Minimal variant:
    inputs.larpcode.packages.${pkgs.stdenv.hostPlatform.system}.larpcode
    # For the routed variant, replace the line above with:
    # inputs.larpcode.packages.${pkgs.stdenv.hostPlatform.system}.larpcode-routed
  ];
}
```

From the directory containing your system flake, rebuild with your actual
hostname:

```sh
sudo nixos-rebuild switch --flake .#your-hostname
larpcode --help
```

## Updating

For a user-profile installation, run `nix profile list` and use the displayed
entry name:

```sh
nix profile upgrade <name>
```

For a NixOS flake installation, update the `larpcode` input in your system
flake and rebuild:

```sh
nix flake update larpcode
sudo nixos-rebuild switch --flake .#your-hostname
```

Use Nix to update; do not use LarpCode's built-in updater.

## Optional dependency warnings

LarpCode may report that Cloudflare WARP, Tor, and curl-impersonate are
missing. **All three are optional**; the CLI can run without them. Installing
them does not automatically make all traffic private or enable proxy routing.

The following manual Tor and curl-impersonate setup is only needed for the
minimal variant. The routed variant supplies their paths automatically.

### Tor

With `larpcode-routed`, no separate Tor installation is required. Tor mode is
selected through `LARPCODE_EGRESS=tor` by the launcher. LarpCode manages its
own Tor process; it needs network access and free local ports 9150 and 9151.
This has not been verified with a live Tor connection.

The upstream dependency check does not search `PATH` for Tor. To make it
available in the **minimal** variant on NixOS, add this to a system module:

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
system's policy, then add the following to your NixOS configuration:

```nix
{
  services.cloudflare-warp.enable = true;
}
```

Alternatively, import `inputs.larpcode.nixosModules.warp` into your NixOS
configuration; it enables the same service and does not change your unfree
package policy. WARP is not installed by `nix run` or by the routed package
alone. For example, you can add the module to the `modules` list in the system
flake example above:

```nix
modules = [
  ./configuration.nix
  inputs.larpcode.nixosModules.warp
];
```

If your system rejects the package because it is unfree, configure your
existing unfree-package policy accordingly. `nixpkgs.config.allowUnfree = true;`
in a NixOS module allows **all** unfree packages; use a narrower policy if
that is not what you want. Rebuild your system before running the following
commands.

After rebuilding, a personal WARP installation can be registered and connected
as described in [Cloudflare's Linux guide](https://developers.cloudflare.com/warp-client/get-started/linux/):

```sh
warp-cli registration new
warp-cli connect
warp-cli status
```

These commands register and connect your device and can change system-wide
network routing. Zero Trust users should follow their organization's enrollment
instructions instead. To select WARP in the routed variant, start a fresh
LarpCode process with:

```sh
LARPCODE_EGRESS=warp larpcode
```

Or, without a profile installation:

```sh
LARPCODE_EGRESS=warp nix run github:BlockedSte899/larpcode-nix#larpcode-routed
```

To switch back to Tor:

```sh
LARPCODE_EGRESS=tor larpcode
```

The launcher's `LARPCODE_EGRESS` default takes precedence over saved UI
settings; set it explicitly to `warp` or `tor` when switching. Stop any
already-running LarpCode background service first with `larpcode service stop`,
then start LarpCode with the intended environment; otherwise the service may
keep the previous mode. If you only use `nix run`, the equivalent stop command
is:

```sh
nix run github:BlockedSte899/larpcode-nix#larpcode-routed -- service stop
```

Use `LARPCODE_EGRESS=warp larpcode settings` (or `tor`) to check the selected
mode and `warp-cli status` to check WARP. Detection of `warp-cli` only indicates
that the command is present, not that WARP is connected. This integration has
not been tested with this flake.

The `no proxy` status means no supported proxy environment variable is set;
it is not an installation failure.
