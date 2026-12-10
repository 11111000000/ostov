open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let samples =
  [ Verdict.Holds;
    Verdict.Refuted "a";
    Verdict.Refuted "b";
    Verdict.Unknown "u";
    Verdict.Unknown "v";
    Verdict.Exempt "e" ]

let () =
  (* The join is commutative. *)
  List.iter
    (fun a ->
      List.iter
        (fun b ->
          check "join is commutative" (Verdict.join a b = Verdict.join b a))
        samples)
    samples;
  (* The join is associative. *)
  List.iter
    (fun a ->
      List.iter
        (fun b ->
          List.iter
            (fun c ->
              check "join is associative"
                (Verdict.join a (Verdict.join b c)
                = Verdict.join (Verdict.join a b) c))
            samples)
        samples)
    samples;
  (* Holds is the identity. *)
  List.iter
    (fun x ->
      check "Holds is the identity" (Verdict.join Verdict.Holds x = x))
    samples;
  (* Refuted absorbs every verdict. *)
  List.iter
    (fun x ->
      match Verdict.join (Verdict.Refuted "a") x with
      | Verdict.Refuted _ -> ()
      | _ -> check "Refuted absorbs every verdict" false)
    samples;
  (* An unknown is never silenced: fail-closed. *)
  check "Unknown survives a join with Holds"
    (Verdict.join (Verdict.Unknown "u") Verdict.Holds
    = Verdict.Unknown "u");
  check "Unknown outranks Exempt"
    (match Verdict.join (Verdict.Unknown "u") (Verdict.Exempt "e") with
     | Verdict.Unknown _ -> true
     | _ -> false);
  (* Only a hold or a recorded exemption passes. *)
  check "Holds passes" (Verdict.passes Verdict.Holds);
  check "Exempt passes" (Verdict.passes (Verdict.Exempt "e"));
  check "Refuted does not pass"
    (not (Verdict.passes (Verdict.Refuted "a")));
  check "Unknown does not pass"
    (not (Verdict.passes (Verdict.Unknown "u")));
  (* Equal ranks merge their payloads. *)
  check "payloads of equal ranks merge"
    (Verdict.join (Verdict.Refuted "a") (Verdict.Refuted "b")
     = Verdict.Refuted "a; b");
  (* The relation vocabulary is closed and uniquely named. *)
  check "the relation vocabulary is closed" (List.length Relation.all = 5);
  check "relation names are unique"
    (List.length
       (List.sort_uniq compare (List.map Relation.to_string Relation.all))
    = 5);
  if !failures = 0 then print_endline "verdict-laws: PASS"
  else begin
    Printf.printf "verdict-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
