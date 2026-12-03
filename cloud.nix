# Tools to work with cloud environments

{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    cartography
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
  ];
}
