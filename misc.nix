# Various tools

{ pkgs, lib, ... }:

{
  environment.systemPackages = with pkgs; [
    ares-rs
    badchars
    changetower
    creds
    cve-prioritizer
    doona
    exposor
    flawz
    galleta
    honeytrap
    jwt-cli
    kepler
    nali
    nmap-formatter
    penelope
    pwntools
    python314Packages.pytenable
    snscrape
    sr2t
    sttr
    troubadix
  ] ++ lib.optionals (builtins.hasAttr "yardstick" pkgs && (builtins.tryEval pkgs.yardstick).success) [
    yardstick
  ];
}
