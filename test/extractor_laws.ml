open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let import source target = { Facts.relation = Relation.Imports; source; target }

let () =
  check "the manifest validates"
    (Facts.validate_manifest Extractor.manifest = Ok ());
  check "the manifest sees only imports"
    (Facts.supports Extractor.manifest Relation.Imports
    && not (Facts.supports Extractor.manifest Relation.Calls));
  check "the manifest leaves a control violation"
    (Control.synthesize Extractor.manifest <> None);
  check "empty text yields no facts" (Extractor.facts "" = Ok []);
  check "a library stanza yields one fact per dependency"
    (Extractor.facts "(library (name ostov) (libraries digestif))"
     = Ok [ import "library:ostov" "digestif" ]);
  check "an executable stanza yields a fact per dependency"
    (Extractor.facts
       "(executable (name ostov) (libraries ostov ostov_format unix))"
     = Ok
         [
           import "executable:ostov" "ostov";
           import "executable:ostov" "ostov_format";
           import "executable:ostov" "unix";
         ]);
  check "a test stanza yields facts"
    (Extractor.facts "(test (name laws) (libraries ostov))"
     = Ok [ import "test:laws" "ostov" ]);
  check "a stanza without libraries yields no facts"
    (Extractor.facts "(library (name solo))" = Ok []);
  check "non-atom dependencies are skipped"
    (Extractor.facts "(library (name x) (libraries (select y from z) plain))"
     = Ok [ import "library:x" "plain" ]);
  check "a stanza without a name is skipped"
    (Extractor.facts "(library (modules foo))" = Ok []);
  check "other stanzas are ignored"
    (Extractor.facts "(rule (alias run) (action (run echo hi)))" = Ok []);
  check "facts do not depend on stanza order"
    (Extractor.facts
       "(library (name b) (libraries c))\n(library (name a) (libraries c))"
    = Extractor.facts
        "(library (name a) (libraries c))\n(library (name b) (libraries c))");
  check "comments are ignored"
    (Extractor.facts "; a comment\n(library (name x) (libraries y))"
     = Ok [ import "library:x" "y" ]);
  check "an unclosed stanza is an error"
    (match Extractor.facts "(library (name x)" with
     | Error message -> String.length message > 0
     | Ok _ -> false);
  check "a stray parenthesis is an error"
    (match Extractor.facts ")" with
     | Error message -> String.length message > 0
     | Ok _ -> false);
  check "every fact is accepted by the manifest"
    (match
       Extractor.facts
         "(executable (name ostov) (libraries ostov ostov_format unix))"
     with
     | Ok facts -> List.for_all (Facts.accepts Extractor.manifest) facts
     | Error _ -> false);
  if !failures = 0 then print_endline "extractor-laws: PASS"
  else begin
    Printf.printf "extractor-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
