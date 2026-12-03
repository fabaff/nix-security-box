# Usage

## Flake

Add the flake as an input and import the configurable module. `categories`
correspond to the `.nix` files in this repository, and `excludePackages`
removes individual packages from the selected categories.

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nix-security-box = {
      url = "github:fabaff/nix-security-box";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, nix-security-box, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        nix-security-box.nixosModules.default
        {
          nixSecurityBox = {
            enable = true;
            categories = [ "network" "port-scanners" "web" ];
            excludePackages = [ "nmap" "metasploit" ];
          };
        }
      ];
    };
  };
}
```

| Option | Default | Description |
| --- | --- | --- |
| `nixSecurityBox.enable` | `false` | Add the selected categories to `environment.systemPackages`. |
| `nixSecurityBox.categories` | all categories | Category files to include, with or without the `.nix` suffix. See [imports](imports.md) for the available names. |
| `nixSecurityBox.excludePackages` | `[]` | Package names to remove, for example `nmap` or `angr` (or `python314Packages.angr`). |
| `nixSecurityBox.allowUnfree` | `false` | Set `nixpkgs.config.allowUnfree = true` while the module is enabled. Some tools, such as Burp Suite, are unfree. |

A single category can also be imported directly:

```nix
imports = [ nix-security-box.nixosModules.network ];
```

### Package list helper

`lib.mkPackages` returns a plain list of packages. Use it when you want to
compose the selected tools yourself, for example in an existing
`environment.systemPackages`, a `buildEnv`, or another custom package list.

```nix
let
  pkgs = nixpkgs.legacyPackages.x86_64-linux;
  nstb = nix-security-box.lib;
in
nstb.mkPackages {
  inherit pkgs;
  categories = [ "network" "port-scanners" ];
  exclude = [ "nmap" ];
}
```

Both `categories` and `exclude` are optional. If `categories` is omitted, all
categories are used.

### Shell helper

`lib.mkShell` wraps `mkPackages` in `pkgs.mkShell` and adds the selected tools
to `nativeBuildInputs`. This is useful for `devShells`, `nix-shell`, or
`nix develop` outside of the NixOS module.

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nix-security-box.url = "github:fabaff/nix-security-box";
  };

  outputs = { self, nixpkgs, nix-security-box, ... }: {
    devShells.x86_64-linux.default = nix-security-box.lib.mkShell {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      categories = [ "network" "port-scanners" ];
      exclude = [ "nmap" ];
      # Optional extra tools for the shell.
      extraInputs = [ pkgs.git pkgs.jq ];
    };
  };
}
```

## Without flakes

Make the repository available on your machine and include the category you want in `/etc/nixos/configuration.nix`.

```nix
{ config, pkgs, ... }:

{
  imports =
    [
      ./hardware-configuration.nix
      ./port-scanners.nix
    ];
[...]
```

Or cherry-pick the tools you want and create a new [shell](https://nixos.wiki/wiki/Development_environment_with_nix-shell). E.g., `portscan.nix`:

```nix
{ pkgs ? import <nixpkgs> {} }:

with pkgs;

mkShell {
  nativeBuildInputs = [
    nmap
    masscan
  ];
}
```

```bash
$ nix-shell portscan.nix
````
