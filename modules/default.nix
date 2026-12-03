# Category selection, package filtering helpers, and the configurable NixOS
# module for Nix Security Tool Box.
{ lib }:

let
  categories = {
    ai = ../ai.nix;
    bluetooth = ../bluetooth.nix;
    cloud = ../cloud.nix;
    code = ../code.nix;
    container = ../container.nix;
    dns = ../dns.nix;
    exploits = ../exploits.nix;
    forensics = ../forensics.nix;
    fuzzers = ../fuzzers.nix;
    generic = ../generic.nix;
    hardware = ../hardware.nix;
    host = ../host.nix;
    information-gathering = ../information-gathering.nix;
    kubernetes = ../kubernetes.nix;
    ldap = ../ldap.nix;
    load-testing = ../load-testing.nix;
    malware = ../malware.nix;
    misc = ../misc.nix;
    mobile = ../mobile.nix;
    network = ../network.nix;
    packet-generators = ../packet-generators.nix;
    password = ../password.nix;
    port-scanners = ../port-scanners.nix;
    proxies = ../proxies.nix;
    services = ../services.nix;
    smartcards = ../smartcards.nix;
    terminals = ../terminals.nix;
    tls = ../tls.nix;
    traffic = ../traffic.nix;
    tunneling = ../tunneling.nix;
    voip = ../voip.nix;
    web = ../web.nix;
    windows = ../windows.nix;
    wireless = ../wireless.nix;
  };

  categoryNames = builtins.attrNames categories;

  # Accept category names with or without the `.nix` suffix.
  normalizeCategory = name: lib.removeSuffix ".nix" name;

  # Placeholder used while evaluating a category so an excluded package is
  # never forced. This allows excluding broken or unfree packages without
  # disabling those checks globally.
  excluded = { __nstbExcluded = true; };

  # Match package names (pname), full derivation names, and the value exposed by
  # lib.getName. This makes exclusions such as "nmap" and "angr" (for
  # python314Packages.angr) work.
  packageNames = pkg:
    lib.unique (
      [
        (lib.getName pkg)
        (pkg.name or (lib.getName pkg))
      ]
      ++ lib.optional (pkg ? pname && pkg.pname != null) pkg.pname
    );

  isExcluded = exclude: pkg:
    builtins.any (name: builtins.elem name (packageNames pkg)) exclude;

  # Wrap `pkgs` so attribute lookups that match an exclusion return a cheap
  # placeholder instead of evaluating the real package. Nested package sets
  # (for example python314Packages.angr) are covered as well. Attribute names
  # and full attribute paths (python314Packages.angr) are both accepted.
  pkgsFor = pkgs: exclude:
    let
      wrap = path: value:
        let
          attrName = lib.last path;
          attrPath = lib.concatStringsSep "." path;
          isExcludedPath = builtins.elem attrName exclude || builtins.elem attrPath exclude;
        in
        if isExcludedPath then
          excluded
        else if builtins.isAttrs value && (value.type or null) != "derivation" then
          builtins.mapAttrs (name: child: wrap (path ++ [ name ]) child) value
        else
          value;
    in
    if exclude == [ ] then pkgs else builtins.mapAttrs (name: value: wrap [ name ] value) pkgs;

  # Evaluate one category file as a standalone module. The category files only
  # need `pkgs`, but using evalModules keeps them compatible with future module
  # arguments as well.
  packagesFor = pkgs: category: exclude:
    let
      result = (lib.evalModules {
        modules = [
          {
            options.environment.systemPackages = lib.mkOption {
              type = lib.types.listOf lib.types.anything;
              default = [ ];
            };
          }
          categories.${category}
        ];
        specialArgs.pkgs = pkgsFor pkgs exclude;
      }).config.environment.systemPackages;
    in
    builtins.filter (pkg: !(pkg ? __nstbExcluded)) result;

  mkPackages = { pkgs, categories ? categoryNames, exclude ? [ ] }:
    let
      selected = lib.unique (
        map normalizeCategory (
          if builtins.isString categories then [ categories ] else categories
        )
      );
      unknown = builtins.filter (name: !(builtins.elem name categoryNames)) selected;
    in
    if unknown != [ ] then
      throw "Unknown Nix Security Tool Box categor${if builtins.length unknown == 1 then "y" else "ies"}: ${lib.concatStringsSep ", " unknown}"
    else
      builtins.filter (pkg: !(isExcluded exclude pkg))
        (lib.concatMap (category: packagesFor pkgs category exclude) selected);

  mkShell = { pkgs, categories ? categoryNames, exclude ? [ ], extraInputs ? [ ] }:
    pkgs.mkShell {
      nativeBuildInputs = mkPackages { inherit pkgs categories exclude; } ++ extraInputs;
    };

  nixosModule = { config, pkgs, ... }:
    let
      cfg = config.nixSecurityBox;
    in
    {
      options.nixSecurityBox = {
        enable = lib.mkEnableOption "the Nix Security Tool Box tool set";

        categories = lib.mkOption {
          type = lib.types.listOf (lib.types.enum (
            categoryNames ++ map (name: "${name}.nix") categoryNames
          ));
          default = categoryNames;
          description = ''
            Category files to include. Each name corresponds to a `.nix` file in
            the repository root and may be given with or without the `.nix`
            suffix. Defaults to all categories.
          '';
          example = [ "network" "port-scanners.nix" "web" ];
        };

        excludePackages = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          description = ''
            Package names to remove from the selected categories. Names are
            matched against the package name (for example `nmap`), including
            packages from nested sets (for example `angr` or the full attribute
            path `python314Packages.angr`).
          '';
          example = [ "nmap" "metasploit" ];
        };

        allowUnfree = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Set `nixpkgs.config.allowUnfree = true` while this module is enabled.
            Some tools in the set (for example Burp Suite) are unfree.
          '';
        };
      };

      config = lib.mkMerge [
        (lib.mkIf cfg.enable {
          environment.systemPackages = mkPackages {
            inherit pkgs;
            categories = cfg.categories;
            exclude = cfg.excludePackages;
          };
        })

        (lib.mkIf (cfg.enable && cfg.allowUnfree) {
          nixpkgs.config.allowUnfree = true;
        })
      ];
    };
in
{
  inherit categories categoryNames mkPackages mkShell nixosModule;
}
