# Tools and libraries to access hardware

{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    cantoolz
    # chipsec currently broken
    cmospwd
    embedxpl
    esptool
    extrude
    gallia
    hachoir
    iottack
    mithril
    moria
    nrfutil
    packetry
    teensy-loader-cli
    termineter
    tytools
    python3Packages.angr
    python3Packages.angrop
    python3Packages.python-can
    python3Packages.pyi2cflash
    python3Packages.pyspiflash
    # routersploit
  ];
}
