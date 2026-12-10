open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let fact source target relation =
  { Facts.relation; source; target }

let a = fact "src/app.ts" "src/domain/order.ts" Relation.Imports
let b = fact "src/ui/view.ts" "src/domain/order.ts" Relation.Uses_symbol
let c = fact "src/ui/view.ts" "src/domain/other.ts" Relation.Imports

let () =
  check "the digest is order-independent" (Cert.of_facts [ a; b; c ] = Cert.of_facts [ c; b; a ]);
  check "duplicates change the certificate" (Cert.of_facts [ a ] <> Cert.of_facts [ a; a ]);
  check "the count counts the multiset"
    ((Cert.of_facts [ a; b ]).Cert.fact_count = 2);
  check "verify accepts the same multiset in any order"
    (Cert.verify (Cert.of_facts [ a; b; c ]) [ c; a; b ]);
  check "verify rejects a changed fact"
    (not
       (Cert.verify (Cert.of_facts [ a; b ])
          [ a; fact "src/ui/view.ts" "src/domain/renamed.ts" Relation.Uses_symbol ]));
  check "verify rejects an added fact"
    (not (Cert.verify (Cert.of_facts [ a; b ]) [ a; b; c ]));
  let is_hex text =
    String.for_all (function '0' .. '9' | 'a' .. 'f' -> true | _ -> false) text
  in
  let digest = (Cert.of_facts [ a ]).Cert.facts_digest in
  check "the digest is SHA-256 hex" (String.length digest = 64 && is_hex digest);
  check "the empty set certifies itself"
    ((Cert.of_facts []).Cert.fact_count = 0 && Cert.verify (Cert.of_facts []) []);
  if !failures = 0 then print_endline "cert-laws: PASS"
  else begin
    Printf.printf "cert-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
