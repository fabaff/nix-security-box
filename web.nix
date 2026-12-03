# Tools for working with web servers, web applications, APIs, etc.

{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # apachetomcatscanner
    albedo
    arjun
    atac
    brakeman
    cameradar
    cansina
    cariddi
    cf-hero
    chopchop
    # clairvoyance broken dependency on python aio-unnittest
    cogitator
    commix
    crackql
    crlfsuite
    dalfox
    dismap
    # dirsearch currently broken
    dirstalk
    forbidden
    galer
    gau
    genzai
    gospider
    gotestwaf
    gowitness
    graphpython
    graphqlmaker
    graphqlmap
    graphw00f
    h2spec
    hakrawler
    python314Packages.hakuin
    hey
    http-server
    httpx
    hvt
    nodePackages.hyperpotamus
    introspectre
    jaeles
    jsubfinder
    jwt-hack
    katana
    kiterunner
    mantra
    mitmproxy2swagger
    monsoon
    nikto
    nomore403
    ntlmrecon
    offat
    photon
    plecost
    scraper
    slowlorust
    snallygaster
    subjs
    swaggerhole
    terminus-rs
    uddup
    urlfinder
    urx
    wad
    wappalyzergo
    webanalyze
    websecprobe
    whatweb
    wprecon
    wpscan
    wsrepl
    wuzz
    xcrawl3r
    xnlinkfinder
    xssearch
    xsstrike
    xsubfind3r
  ];
}
