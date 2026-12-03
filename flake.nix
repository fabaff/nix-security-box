{
  description = "Tools for penetration testing, security assessments, and other information security tasks";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { nixpkgs, ... }:
    let
      inherit (nixpkgs) lib;
      nstb = import ./modules { inherit lib; };
    in
    {
      # Configurable module:
      #
      #   nixSecurityBox = {
      #     enable = true;
      #     categories = [ "network" "web" ];
      #     excludePackages = [ "nmap" ];
      #   };
      nixosModules =
        {
          default = nstb.nixosModule;
        }
        // lib.mapAttrs (name: path: path) nstb.categories;

      # Helpers for building package lists and shells outside of NixOS.
      lib = builtins.removeAttrs nstb [ "nixosModule" ];
    };
}
