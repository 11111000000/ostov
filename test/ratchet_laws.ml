open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let fact source target relation = { Facts.relation; source; target }

let a = fact "src/app.ts" "src/lib.ts" Relation.Imports
let b = fact "src/app.ts" "src/old.ts" Relation.Uses_symbol

let term =
  {
    Ratchet.owner = "az";
    reason = "legacy module";
    recovery = "rewrite the module";
    expires = Some 100;
  }

let forever =
  {
    Ratchet.owner = "az";
    reason = "legacy module";
    recovery = "rewrite the module";
    expires = None;
  }

let baseline = [ { Ratchet.violation = a; term } ]

let () =
  check "no violations hold" (Ratchet.check ~now:0 baseline [] = Verdict.Holds);
  check "a known violation with a valid term is exempt"
    (match Ratchet.check ~now:50 baseline [ a ] with
     | Verdict.Exempt reason -> String.length reason > 0
     | _ -> false);
  check "an exempt verdict passes"
    (Verdict.passes (Ratchet.check ~now:50 baseline [ a ]));
  check "a new violation is refuted"
    (match Ratchet.check ~now:50 baseline [ b ] with
     | Verdict.Refuted reason -> String.length reason > 0
     | _ -> false);
  check "one new violation refutes the whole run"
    (not (Verdict.passes (Ratchet.check ~now:50 baseline [ a; b ])));
  check "an expired term returns to violation"
    (not (Verdict.passes (Ratchet.check ~now:101 baseline [ a ])));
  check "the expiry day itself is still valid"
    (Verdict.passes (Ratchet.check ~now:100 baseline [ a ]));
  check "a term without expiry never expires"
    (Verdict.passes
       (Ratchet.check ~now:1_000_000 [ { Ratchet.violation = a; term = forever } ] [ a ]));
  check "an expired entry with a present violation stays in the baseline"
    (Ratchet.shrink baseline [ a ] = baseline);
  check "shrink drops fixed violations" (Ratchet.shrink baseline [] = []);
  check "shrink keeps present violations"
    (Ratchet.shrink baseline [ a ] = baseline);
  check "shrink adds nothing"
    (List.for_all
       (fun entry -> List.mem entry baseline)
       (Ratchet.shrink baseline [ a; b ]));
  check "shrink orders canonically"
    (Ratchet.shrink
       [ { Ratchet.violation = b; term }; { Ratchet.violation = a; term } ]
       [ a; b ]
     = [ { Ratchet.violation = a; term }; { Ratchet.violation = b; term } ]);
  check "an empty owner is rejected"
    (Ratchet.validate_term { term with Ratchet.owner = "" }
     = Error "owner is empty");
  check "an empty reason is rejected"
    (Ratchet.validate_term { term with Ratchet.reason = "" }
     = Error "reason is empty");
  check "an empty recovery is rejected"
    (Ratchet.validate_term { term with Ratchet.recovery = "" }
     = Error "recovery is empty");
  check "a duplicated violation is rejected"
    (Ratchet.validate [ { Ratchet.violation = a; term }; { Ratchet.violation = a; term } ]
     = Error "a violation is listed twice");
  if !failures = 0 then print_endline "ratchet-laws: PASS"
  else begin
    Printf.printf "ratchet-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
