{
  lib ? import <nixpkgs/lib>,
}:
let
  ports = import ../lib/meta/facts/app-ports.nix;

  entries = builtins.removeAttrs ports [
    "mk"
    "legacy"
  ];
  names = builtins.attrNames entries;

  idOf = n: entries.${n}.id or null;
  httpOf = n: entries.${n}.http or null;

  missingFields = builtins.filter (n: idOf n == null || httpOf n == null) names;
  completeNames = builtins.filter (n: !(builtins.elem n missingFields)) names;

  ids = map idOf completeNames;
  https = map httpOf completeNames;

  countOf = x: l: builtins.length (builtins.filter (y: y == x) l);

  dupIds = builtins.filter (x: countOf x ids > 1) ids;
  dupHttps = builtins.filter (x: countOf x https > 1) https;

  derived = builtins.filter (n: entries.${n}.derived or false) completeNames;
  badDerived = builtins.filter (n: httpOf n > 29999) derived;
  badDerivedFormula = builtins.filter (n: httpOf n != 20000 + idOf n) derived;

  allTestsPass =
    dupIds == [ ]
    && dupHttps == [ ]
    && missingFields == [ ]
    && badDerived == [ ]
    && badDerivedFormula == [ ];
in
{
  testResults = {
    inherit
      dupIds
      dupHttps
      missingFields
      badDerived
      badDerivedFormula
      ;
    inherit allTestsPass;
  };

  assertion = lib.assertMsg allTestsPass ''
    Port registry consistency test failed!

    Duplicate ids:    ${toString dupIds}
    Duplicate https:  ${toString dupHttps}
    Missing fields:   ${toString missingFields}
    Derived out of range: ${toString badDerived}
    Derived formula mismatch (http != 20000 + id): ${toString badDerivedFormula}
  '';
}
