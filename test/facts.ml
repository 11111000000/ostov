open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let complete =
  {
    Facts.language = "go";
    extractor = "scip-go";
    version = "1.2.3";
    relations = Relation.all;
    blindness = [];
  }

let imports_only =
  {
    Facts.language = "typescript";
    extractor = "scip-typescript";
    version = "0.4.0";
    relations = [ Relation.Imports ];
    blindness = [ "member uses stay invisible until the symbol rules read them" ];
  }

let () =
  check "a complete manifest validates"
    (Facts.validate_manifest complete = Ok ());
  check "an imports-only manifest validates"
    (Facts.validate_manifest imports_only = Ok ());
  check "an empty language is rejected"
    (Facts.validate_manifest { complete with Facts.language = "" }
     = Error "language is empty");
  check "an empty extractor is rejected"
    (Facts.validate_manifest { complete with Facts.extractor = "" }
     = Error "extractor is empty");
  check "an empty version is rejected"
    (Facts.validate_manifest { complete with Facts.version = "" }
     = Error "version is empty");
  check "a duplicated relation is rejected"
    (Facts.validate_manifest
       { imports_only with Facts.relations = [ Relation.Imports; Relation.Imports ] }
     = Error "a relation is listed twice");
  check "a manifest supports what it lists"
    (Facts.supports imports_only Relation.Imports);
  check "a manifest does not support what it omits"
    (not (Facts.supports imports_only Relation.Uses_symbol));
  check "a fact is accepted when its relation is visible"
    (Facts.accepts imports_only
       { Facts.relation = Relation.Imports; source = "a.ts"; target = "b.ts" });
  check "a fact is rejected when its relation is invisible"
    (not
       (Facts.accepts imports_only
          {
            Facts.relation = Relation.Uses_symbol;
            source = "a.ts";
            target = "b.ts";
          }));
  if !failures = 0 then print_endline "facts-laws: PASS"
  else begin
    Printf.printf "facts-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
