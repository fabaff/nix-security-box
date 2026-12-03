# Tools to work with cloud environments

{ pkgs, lib, ... }:

{
  environment.systemPackages = with pkgs; [
    cloud-nuke
    cloudfox
    ec2stepshell
    gato
    gcp-scanner
    # ggshield
    goblob
    grimoire
    imdshift
    pacu
    peirates
    poutine
    prowler
    yatas
  ] ++ lib.optionals (builtins.hasAttr "cartography" pkgs && (builtins.tryEval pkgs.cartography).success) [
    # cartography is currently only in nixpkgs master, not nixos-unstable.
    cartography
  ];
}
