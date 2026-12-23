type term = {
  owner : string;
  reason : string;
  recovery : string;
  expires : int option;
}

type entry = { violation : Facts.fact; term : term }

type t = entry list

let violation_name violation =
  violation.Facts.source ^ " -> " ^ violation.Facts.target ^ " "
  ^ Relation.to_string violation.Facts.relation

let non_empty name value =
  if value = "" then Error (name ^ " is empty") else Ok ()

let validate_term term =
  match non_empty "owner" term.owner with
  | Error error -> Error error
  | Ok () -> (
      match non_empty "reason" term.reason with
      | Error error -> Error error
      | Ok () -> non_empty "recovery" term.recovery)

let term_valid now term =
  match term.expires with
  | Some expiry -> now <= expiry
  | None -> true

let find_entry baseline violation =
  List.find_opt (fun entry -> entry.violation = violation) baseline

let validate baseline =
  match
    List.find_opt
      (fun entry -> Result.is_error (validate_term entry.term))
      baseline
  with
  | Some _ -> Error "a term is invalid"
  | None -> (
      let violations = List.map (fun entry -> entry.violation) baseline in
      let unique = List.sort_uniq compare violations in
      if List.length unique = List.length violations then Ok ()
      else Error "a violation is listed twice")

let check ~now baseline violations =
  List.fold_left
    (fun verdict violation ->
      let name = violation_name violation in
      match find_entry baseline violation with
      | Some entry when term_valid now entry.term ->
          Verdict.join verdict
            (Verdict.Exempt
               (name ^ " by " ^ entry.term.owner ^ ": " ^ entry.term.reason))
      | Some entry ->
          Verdict.join verdict
            (Verdict.Refuted ("term expired: " ^ name ^ " by " ^ entry.term.owner))
      | None ->
          Verdict.join verdict (Verdict.Refuted ("new violation: " ^ name)))
    Verdict.Holds
    violations

let compare_facts a b =
  match String.compare a.Facts.source b.Facts.source with
  | 0 -> (
      match String.compare a.Facts.target b.Facts.target with
      | 0 ->
          String.compare
            (Relation.to_string a.Facts.relation)
            (Relation.to_string b.Facts.relation)
      | order -> order)
  | order -> order

let compare_entries a b = compare_facts a.violation b.violation

let shrink baseline violations =
  List.filter (fun entry -> List.mem entry.violation violations) baseline
  |> List.sort compare_entries
