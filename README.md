# pi-roam-nix

This unofficial flake packages the [Pi Roam](https://pi.dev/roam) server and its `pi-roam` command. It does not install the Pi coding agent (`pi`) or a native desktop app.

The package targets `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin`. The optional Home Manager service requires Linux and systemd.

## Run from GitHub

```sh
nix run github:AodhanHayter/pi-roam-nix
```

To pin a release, append its [release tag](https://github.com/AodhanHayter/pi-roam-nix/releases) to the URL, for example `github:AodhanHayter/pi-roam-nix/v202612211633`.

## Try it from this checkout

With Nix flakes enabled, run these commands in the repository:

```sh
nix run . -- paths --json  # Print storage paths without starting a server
nix run .                  # Start the default Pi or connect to it
```

Open the one-time owner link in your browser. Keep the link private. The default port is 8799. If another installation already runs your default Pi, the command connects to it. To try a separate instance instead, run `nix run . -- --pi nix-test` and stop it with `nix run . -- stop --pi nix-test`.

To install the command without a service, run `nix profile add .`. The flake also exports `packages.<system>.pi-roam` and `overlays.default`.

## Run at login with Home Manager

Add this input to your configuration flake.

```nix
inputs.pi-roam.url = "github:AodhanHayter/pi-roam-nix";
```

Include `pi-roam` in your flake's `outputs` arguments. Add the following entries to the `modules` list in `homeManagerConfiguration`:

```nix
pi-roam.homeManagerModules.default
{
  services.pi-roam = {
    enable = true;
    port = 8799; # optional
  };
}
```

The module installs the command in your user profile and runs `pi-roam server` as your user. It uses your configuration's `pkgs` by default. To choose a different build, set `services.pi-roam.package`.

If you started the default server manually, stop it before you activate Home Manager. After activation, run:

```sh
systemctl --user start pi-roam.service
systemctl --user status pi-roam.service
pi-roam  # Print a fresh owner link for the running server
```

Use `systemctl --user restart pi-roam.service` to restart a managed instance. To start the service at boot and keep it running after logout, enable lingering for your account with `loginctl enable-linger "$USER"` if your system permits it.

The module does not open firewall ports or enable remote access. For remote sessions, connect to this server through Radius or an SSH tunnel. Each server keeps its own sessions.

## Build and test

```sh
nix build
nix flake check -L
./tests/server.sh  # Linux: start a temporary server and fetch its web page
```

The flake check runs the CLI, esbuild, and the local `pi-env` executable. The server test uses a temporary home directory and port 19001. Set `TEST_PORT` to choose another port.

## Releases and CI

The [CI workflow](https://github.com/AodhanHayter/pi-roam-nix/actions/workflows/ci.yml) checks the stable Pi Roam feed hourly. It also runs on pull requests and pushes to `main`. To check for an update now, choose **Run workflow** on `main` and enable the upstream check.

Every platform tests the same manifest. Only after all three platforms pass does the workflow commit a new manifest to `main` and publish a GitHub Release tagged `v<build>`. Tags use the upstream build number because different builds can share a package version. Existing tags are never moved.

GitHub Actions caches the Nix store for CI by platform and package inputs. That cache is not a binary cache for your workstation. To download builds on your own machines, configure Cachix.

## Use a Cachix binary cache

The cache is optional. Without it, Nix builds the package locally. Only enable a cache if you trust its publisher to supply binaries for your machine.

### Publish from GitHub Actions

1. In [Cachix](https://app.cachix.org/), create a dedicated cache with Cachix-managed signing. Choose a unique name such as `pi-roam-nix`. A public cache lets anyone download the package. Choose private if you want to restrict downloads.
2. Create a write token scoped to that cache. In the GitHub repository, go to **Settings → Secrets and variables → Actions**. Add the token as a repository **secret** named `CACHIX_AUTH_TOKEN`. Never put the token in the flake or a GitHub variable.
3. In the **Variables** tab, set `CACHIX_CACHE` to the cache name, not its URL. For a private cache, also set `CACHIX_PRIVATE` to `true`. This disables cache reads in CI so that build and test steps never need the token.
4. Push to `main` or select **Actions → CI → Run workflow** on `main`. Each platform uploads `./result` and its missing runtime dependencies after its own tests pass. The Cachix upload excludes test outputs and unrelated store paths. Pull requests never publish.

To disable the integration, remove `CACHIX_CACHE` from the repository variables.

### Download cached builds

For a public cache, replace `CACHE_NAME` with the name you chose. On a machine where Cachix can manage your Nix configuration, run:

```sh
nix run nixpkgs#cachix -- use CACHE_NAME
```

On NixOS, you can instead add these settings to your **system** configuration and rebuild. Copy the complete public signing key from the cache's setup page. For a private cache, also follow the [Cachix instructions for authenticated downloads](https://docs.cachix.org/). Use a read-only token on client machines.

```nix
nix.settings = {
  extra-substituters = [ "https://CACHE_NAME.cachix.org" ];
  extra-trusted-public-keys = [ "CACHE_NAME.cachix.org-1:REPLACE_WITH_PUBLIC_KEY" ];
};
```

Home Manager normally builds with your own `pkgs`. To request the same output as CI, keep this flake's nixpkgs pin and set this option in your Home Manager module, where `pi-roam` is the flake input:

```nix
services.pi-roam.package = pi-roam.packages.${pkgs.stdenv.hostPlatform.system}.pi-roam;
```

To verify that the cache contains the build for your current platform and checkout, run:

```sh
nix path-info --store https://CACHE_NAME.cachix.org "$(nix eval --raw .#pi-roam.outPath)"
```

## Update Pi Roam

`sources.json` pins the [stable release manifest](https://dl.earendil.com/pi-roam/stable/manifest.json). Nix verifies each archive against its SHA-256 hash. The package uses the matching Node.js and esbuild binaries and keeps the `pi-env` executables for remote SSH hosts. On Linux the build patches Node's loader and library paths, so it does not require `nix-ld`.

To test a new release, download the manifest, review the changes, then repeat the build and tests above:

```sh
curl -fSL https://dl.earendil.com/pi-roam/stable/manifest.json -o sources.json.new && mv sources.json.new sources.json
git diff -- sources.json
```

`nix flake update nixpkgs` updates the Nix packages separately. If another flake consumes this checkout, refresh its `pi-roam` input after you change the package.
