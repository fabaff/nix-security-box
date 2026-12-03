# Tools to capture network traffic

{ pkgs, lib, ... }:

{
  environment.systemPackages = with pkgs; [
    above
    dhcpdump
    dnstop
    driftnet
    fluere
    goreplay
    joincap
    # junkie
    netsniff-ng
    ngrep
    secrets-extractor
    sniffglue
    tcpdump
    tcpflow
    tcpreplay
    termshark
    # wireshark having both wireshark and wiresahr cli breaks as both provide libwiretap.so.16.0.9
    wireshark-cli
    zeek
  ] ++ lib.optionals (builtins.hasAttr "dsniff" pkgs && (builtins.tryEval pkgs.dsniff).success) [
    # dsniff was removed from nixpkgs as unmaintained and insecure.
    dsniff
  ];
}
