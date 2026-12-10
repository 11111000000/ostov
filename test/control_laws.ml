open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

(* A checker in the image of the future gate: every fact must be
   accepted by the manifest; an invisible fact makes the verdict
   unknown — fail-closed, never a silent pass. *)
let gate manifest facts =
  List.fold_left
    (fun verdict fact ->
      if Facts.accepts manifest fact then verdict
      else
        Verdict.join verdict
          (Verdict.Unknown
             ("invisible relation: " ^ Relation.to_string fact.Facts.relation)))
    Verdict.Holds facts

let imports_only =
  {
    Facts.language = "typescript";
    extractor = "scip-typescript";
    version = "0.4.0";
    relations = [ Relation.Imports ];
    blindness = [ "member uses stay invisible" ];
  }

let complete =
  {
    Facts.language = "go";
    extractor = "scip-go";
    version = "1.2.3";
    relations = Relation.all;
    blindness = [];
  }

let subject =
  [
    {
      Facts.relation = Relation.Imports;
      source = "src/app.ts";
      target = "src/domain/order.ts";
    };
  ]

let violation =
  {
    Facts.relation = Relation.Uses_symbol;
    source = "src/app.ts";
    target = "src/domain/order.ts";
  }

let () =
  check "a green subject passes the gate" (Verdict.passes (gate imports_only subject));
  (match Control.synthesize imports_only with
  | Some fact ->
      check "synthesis picks a relation the manifest omits"
        (not (Facts.supports imports_only fact.Facts.relation));
      check "a synthesized violation proves the gate"
        (Control.prove (gate imports_only) subject fact = Control.Proven)
  | None -> check "an imports-only manifest leaves something to violate" false);
  check "a complete manifest leaves nothing to synthesize"
    (Control.synthesize complete = None);
  (* A subject that already carries the violation is only green to a
     checker that ignores it; then the control changes nothing. *)
  check "a violation already present changes nothing"
    (Control.prove (fun _ -> Verdict.Holds) (violation :: subject) violation
    = Control.Subject_unchanged);
  check "a subject that is not green invalidates the control"
    (Control.prove (gate imports_only) (violation :: subject)
       {
         Facts.relation = Relation.Calls;
         source = "src/app.ts";
         target = "src/domain/order.ts";
       }
    = Control.Invalid_subject);
  check "a checker that always passes is not sensitive"
    (Control.prove (fun _ -> Verdict.Holds) subject violation
    = Control.Not_sensitive);
  check "apply puts the violation first" (Control.apply subject violation = violation :: subject);
  check "carries sees a present violation"
    (Control.carries subject (List.hd subject));
  if !failures = 0 then print_endline "control-laws: PASS"
  else begin
    Printf.printf "control-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
