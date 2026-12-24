let ( let* ) = Result.bind

open Ostov
let schema_version = 1

let relation_of_name = function
  | "imports" -> Ok Relation.Imports
  | "uses_symbol" -> Ok Relation.Uses_symbol
  | "implements_nominal" -> Ok Relation.Implements_nominal
  | "satisfies_structural" -> Ok Relation.Satisfies_structural
  | "calls" -> Ok Relation.Calls
  | other -> Error ("relation: " ^ other ^ " is not a relation")

let parse text =
  match Yojson.Safe.from_string text with
  | exception Yojson.Json_error message -> Error ("json: " ^ message)
  | `Assoc items -> Ok items
  | _ -> Error "json: not an object"

let check_no_extra known items =
  match
    List.find_opt (fun (name, _) -> not (List.mem name known)) items
  with
  | Some (name, _) -> Error (name ^ ": unknown field")
  | None -> Ok ()

let string_field name items =
  match List.assoc_opt name items with
  | Some (`String value) -> Ok value
  | Some _ -> Error (name ^ ": not a string")
  | None -> Error (name ^ ": missing")

let version_field items =
  match List.assoc_opt "schema_version" items with
  | Some (`Int version) when version = schema_version -> Ok ()
  | Some (`Int version) ->
      Error
        ("schema_version: " ^ string_of_int version ^ " is not "
       ^ string_of_int schema_version)
  | Some _ -> Error "schema_version: not an integer"
  | None -> Error "schema_version: missing"

let relations_field items =
  match List.assoc_opt "relations" items with
  | Some (`List members) ->
      let result =
        List.fold_left
          (fun acc member ->
            match (acc, member) with
            | Error error, _ -> Error error
            | Ok relations, `String name -> (
                match relation_of_name name with
                | Ok relation ->
                    if List.mem relation relations then
                      Error ("relations: " ^ name ^ " is listed twice")
                    else Ok (relation :: relations)
                | Error _ ->
                    Error ("relations: " ^ name ^ " is not a relation"))
            | Ok _, _ -> Error "relations: not an array of strings")
          (Ok []) members
      in
      (match result with
       | Error error -> Error error
       | Ok relations -> Ok (List.rev relations))
  | Some _ -> Error "relations: not an array"
  | None -> Error "relations: missing"

let strings_field name items =
  match List.assoc_opt name items with
  | Some (`List members) ->
      let result =
        List.fold_left
          (fun acc member ->
            match (acc, member) with
            | Error error, _ -> Error error
            | Ok acc, `String value -> Ok (value :: acc)
            | Ok _, _ -> Error (name ^ ": not an array of strings"))
          (Ok []) members
      in
      (match result with
       | Error error -> Error error
       | Ok values -> Ok (List.rev values))
  | Some _ -> Error (name ^ ": not an array")
  | None -> Error (name ^ ": missing")

let fact_json fact =
  `Assoc
    [
      ("schema_version", `Int schema_version);
      ("relation", `String (Relation.to_string fact.Facts.relation));
      ("source", `String fact.Facts.source);
      ("target", `String fact.Facts.target);
    ]

let encode_fact fact = Yojson.Safe.to_string (fact_json fact)

let decode_fact text =
  match parse text with
  | Error error -> Error error
  | Ok items -> (
      match check_no_extra [ "schema_version"; "relation"; "source"; "target" ] items with
      | Error error -> Error error
      | Ok () -> (
          match version_field items with
          | Error error -> Error error
          | Ok () -> (
              match
                ( string_field "relation" items,
                  string_field "source" items,
                  string_field "target" items )
              with
              | Ok name, Ok source, Ok target -> (
                  match relation_of_name name with
                  | Ok relation -> Ok { Facts.relation; source; target }
                  | Error error -> Error error)
              | Error error, _, _ | _, Error error, _ | _, _, Error error ->
                  Error error)))

let encode_manifest manifest =
  Yojson.Safe.to_string
    (`Assoc
       [
         ("schema_version", `Int schema_version);
         ("language", `String manifest.Facts.language);
         ("extractor", `String manifest.Facts.extractor);
         ("version", `String manifest.Facts.version);
         ( "relations",
           `List
             (List.map (fun relation -> `String (Relation.to_string relation)) manifest.Facts.relations) );
         ("blindness", `List (List.map (fun text -> `String text) manifest.Facts.blindness));
       ])

let decode_manifest text =
  match parse text with
  | Error error -> Error error
  | Ok items -> (
      match
        check_no_extra
          [ "schema_version"; "language"; "extractor"; "version"; "relations"; "blindness" ]
          items
      with
      | Error error -> Error error
      | Ok () -> (
          match version_field items with
          | Error error -> Error error
          | Ok () -> (
              match
                ( string_field "language" items,
                  string_field "extractor" items,
                  string_field "version" items,
                  relations_field items,
                  strings_field "blindness" items )
              with
              | Ok language, Ok extractor, Ok version, Ok relations, Ok blindness ->
                  Ok
                    {
                      Facts.language;
                      extractor;
                      version;
                      relations;
                      blindness;
                    }
              | Error error, _, _, _, _ | _, Error error, _, _, _
              | _, _, Error error, _, _ | _, _, _, Error error, _
              | _, _, _, _, Error error ->
                  Error error)))

let encode_facts facts =
  Yojson.Safe.to_string (`List (List.map fact_json facts))

let decode_facts text =
  match Yojson.Safe.from_string text with
  | exception Yojson.Json_error message -> Error ("json: " ^ message)
  | `List members ->
      let result =
        List.fold_left
          (fun acc (index, member) ->
            match acc with
            | Error error -> Error error
            | Ok facts -> (
                match decode_fact (Yojson.Safe.to_string member) with
                | Error error ->
                    Error ("facts[" ^ string_of_int index ^ "]: " ^ error)
                | Ok fact -> Ok (fact :: facts)))
          (Ok [])
          (List.mapi (fun index member -> (index, member)) members)
      in
      (match result with
       | Error error -> Error error
       | Ok facts -> Ok (List.rev facts))
  | _ -> Error "facts: not an array"

let is_sha256_hex text =
  String.length text = 64
  && String.for_all
       (function '0' .. '9' | 'a' .. 'f' -> true | _ -> false)
       text

let digest_field items =
  match List.assoc_opt "facts_digest" items with
  | Some (`String digest) ->
      if is_sha256_hex digest then Ok digest
      else Error "facts_digest: not a SHA-256 hex digest"
  | Some _ -> Error "facts_digest: not a string"
  | None -> Error "facts_digest: missing"

let count_field items =
  match List.assoc_opt "fact_count" items with
  | Some (`Int count) when count >= 0 -> Ok count
  | Some (`Int count) ->
      Error ("fact_count: " ^ string_of_int count ^ " is negative")
  | Some _ -> Error "fact_count: not an integer"
  | None -> Error "fact_count: missing"

let certificate_json certificate =
  `Assoc
    [
      ("schema_version", `Int schema_version);
      ("facts_digest", `String certificate.Cert.facts_digest);
      ("fact_count", `Int certificate.Cert.fact_count);
    ]

let encode_certificate certificate =
  Yojson.Safe.to_string (certificate_json certificate)

let certificate_of_items items =
  match
    check_no_extra [ "schema_version"; "facts_digest"; "fact_count" ] items
  with
  | Error error -> Error error
  | Ok () -> (
      match version_field items with
      | Error error -> Error error
      | Ok () -> (
          match (digest_field items, count_field items) with
          | Ok digest, Ok count ->
              Ok { Cert.facts_digest = digest; fact_count = count }
          | Error error, _ | _, Error error -> Error error))

let decode_certificate text =
  match parse text with
  | Error error -> Error error
  | Ok items -> certificate_of_items items

let verdict_json = function
  | Verdict.Holds -> `Assoc [ ("kind", `String "holds") ]
  | Verdict.Refuted reason ->
      `Assoc [ ("kind", `String "refuted"); ("reason", `String reason) ]
  | Verdict.Unknown reason ->
      `Assoc [ ("kind", `String "unknown"); ("reason", `String reason) ]
  | Verdict.Exempt reason ->
      `Assoc [ ("kind", `String "exempt"); ("reason", `String reason) ]

let encode_verdict verdict = Yojson.Safe.to_string (verdict_json verdict)

let verdict_of_items items =
  let known =
    match List.assoc_opt "kind" items with
    | Some (`String "holds") -> [ "kind" ]
    | Some (`String ("refuted" | "unknown" | "exempt")) ->
        [ "kind"; "reason" ]
    | _ -> [ "kind" ]
  in
  match check_no_extra known items with
  | Error error -> Error error
  | Ok () -> (
      match List.assoc_opt "kind" items with
      | Some (`String "holds") -> Ok Verdict.Holds
      | Some (`String kind) -> (
          match kind with
          | "refuted" | "unknown" | "exempt" -> (
              match List.assoc_opt "reason" items with
              | Some (`String reason) ->
                  if kind = "refuted" then Ok (Verdict.Refuted reason)
                  else if kind = "unknown" then Ok (Verdict.Unknown reason)
                  else Ok (Verdict.Exempt reason)
              | Some _ -> Error "reason: not a string"
              | None -> Error "reason: missing")
          | _ -> Error ("kind: " ^ kind ^ " is not a verdict"))
      | Some _ -> Error "kind: not a string"
      | None -> Error "kind: missing")

let decode_verdict text =
  match parse text with
  | Error error -> Error error
  | Ok items -> verdict_of_items items

let at_field items =
  match List.assoc_opt "at" items with
  | Some (`Int at) when at >= 0 -> Ok at
  | Some (`Int at) -> Error ("at: " ^ string_of_int at ^ " is negative")
  | Some _ -> Error "at: not an integer"
  | None -> Error "at: missing"

let evidence_json record =
  `Assoc
    [
      ("schema_version", `Int schema_version);
      ("command", `String record.Evidence.command);
      ("subject", certificate_json record.Evidence.subject);
      ("verdict", verdict_json record.Evidence.verdict);
      ("at", `Int record.Evidence.at);
    ]

let encode_evidence record = Yojson.Safe.to_string (evidence_json record)

let evidence_of_items items =
  match
    check_no_extra
      [ "schema_version"; "command"; "subject"; "verdict"; "at" ]
      items
  with
  | Error error -> Error error
  | Ok () -> (
      match version_field items with
      | Error error -> Error error
      | Ok () -> (
          match string_field "command" items with
          | Error error -> Error error
          | Ok command -> (
              match List.assoc_opt "subject" items with
              | Some (`Assoc subject_items) -> (
                  match certificate_of_items subject_items with
                  | Error error -> Error error
                  | Ok subject -> (
                      match List.assoc_opt "verdict" items with
                      | Some (`Assoc verdict_items) -> (
                          match verdict_of_items verdict_items with
                          | Error error -> Error error
                          | Ok verdict -> (
                              match at_field items with
                              | Error error -> Error error
                              | Ok at ->
                                  Ok
                                    {
                                      Evidence.command = command;
                                      subject;
                                      verdict;
                                      at;
                                    }))
                      | Some _ -> Error "verdict: not an object"
                      | None -> Error "verdict: missing"))
              | Some _ -> Error "subject: not an object"
              | None -> Error "subject: missing")))

let decode_evidence text =
  match parse text with
  | Error error -> Error error
  | Ok items -> evidence_of_items items

let rec predicate_json = function
  | Policy.Relation relation ->
      `Assoc [ ("relation", `String (Relation.to_string relation)) ]
  | Policy.Source_prefix prefix ->
      `Assoc [ ("source_prefix", `String prefix) ]
  | Policy.Target_prefix prefix ->
      `Assoc [ ("target_prefix", `String prefix) ]
  | Policy.Any predicates ->
      `Assoc [ ("any", `List (List.map predicate_json predicates)) ]
  | Policy.All predicates ->
      `Assoc [ ("all", `List (List.map predicate_json predicates)) ]
  | Policy.Not predicate -> `Assoc [ ("not", predicate_json predicate) ]

let rec decode_predicate text =
  match parse text with
  | Error error -> Error error
  | Ok items -> (
      if List.length items <> 1 then
        Error "predicate: expected exactly one condition"
      else
      match items with
      | [ ("relation", `String name) ] -> (
          match relation_of_name name with
          | Ok relation -> Ok (Policy.Relation relation)
          | Error _ -> Error ("relation: " ^ name ^ " is not a relation"))
      | [ ("source_prefix", `String prefix) ] ->
          Ok (Policy.Source_prefix prefix)
      | [ ("target_prefix", `String prefix) ] ->
          Ok (Policy.Target_prefix prefix)
      | [ ("any", `List members) ] -> (
          match predicate_list_of_members members with
          | Error error -> Error error
          | Ok predicates -> Ok (Policy.Any predicates))
      | [ ("all", `List members) ] -> (
          match predicate_list_of_members members with
          | Error error -> Error error
          | Ok predicates -> Ok (Policy.All predicates))
      | [ ("not", predicate_value) ] -> (
          match predicate_of_value predicate_value with
          | Error error -> Error error
          | Ok predicate -> Ok (Policy.Not predicate))
      | (key, _) :: _ -> Error ("predicate: " ^ key ^ " is not a condition")
      | [] -> Error "predicate: expected exactly one condition")

and predicate_of_value value = decode_predicate (Yojson.Safe.to_string value)

and predicate_list_of_members members =
  let result =
    List.fold_left
      (fun acc member ->
        match acc with
        | Error error -> Error error
        | Ok predicates -> (
            match predicate_of_value member with
            | Error error -> Error error
            | Ok predicate -> Ok (predicate :: predicates)))
      (Ok []) members
  in
  match result with
  | Error error -> Error error
  | Ok predicates -> Ok (List.rev predicates)

let encode_predicate predicate =
  Yojson.Safe.to_string (predicate_json predicate)

let rule_json rule =
  `Assoc
    [
      ("name", `String rule.Policy.name);
      ("because", `String rule.Policy.because);
      ( "relations",
        `List
          (List.map
             (fun relation -> `String (Relation.to_string relation))
             rule.Policy.relations) );
      ("forbids", predicate_json rule.Policy.forbids);
    ]

let encode_rule rule = Yojson.Safe.to_string (rule_json rule)

let rule_of_items items =
  match check_no_extra [ "name"; "because"; "relations"; "forbids" ] items with
  | Error error -> Error error
  | Ok () -> (
      match string_field "name" items with
      | Error error -> Error error
      | Ok name -> (
          match string_field "because" items with
          | Error error -> Error error
          | Ok because -> (
              match relations_field items with
              | Error error -> Error error
              | Ok relations -> (
                  match List.assoc_opt "forbids" items with
                  | Some forbids_value -> (
                      match predicate_of_value forbids_value with
                      | Error error -> Error error
                      | Ok forbids ->
                          Ok { Policy.name; because; relations; forbids })
                  | None -> Error "forbids: missing"))))

let decode_rule text =
  match parse text with
  | Error error -> Error error
  | Ok items -> rule_of_items items

let demand_json = function
  | Policy.Acyclic -> `Assoc [ ("acyclic", `Bool true) ]
  | Policy.Levels_at_most limit ->
      `Assoc [ ("levels_at_most", `Int limit) ]

let decode_demand_of_value = function
  | `Assoc [ ("acyclic", `Bool true) ] -> Ok Policy.Acyclic
  | `Assoc [ ("acyclic", `Bool false) ] -> Error "acyclic: must be true"
  | `Assoc [ ("levels_at_most", `Int limit) ] when limit >= 1 ->
      Ok (Policy.Levels_at_most limit)
  | `Assoc [ ("levels_at_most", `Int limit) ] ->
      Error "levels_at_most: must be at least one"
  | `Assoc [ (key, _) ] -> Error ("demand: " ^ key ^ " is not a condition")
  | `Assoc _ -> Error "demand: expected exactly one condition"
  | _ -> Error "demand: not an object"

let graph_rule_json rule =
  `Assoc
    [
      ("name", `String rule.Policy.g_name);
      ("because", `String rule.Policy.g_because);
      ( "relations",
        `List
          (List.map
             (fun relation -> `String (Relation.to_string relation))
             rule.Policy.g_relations) );
      ("demand", demand_json rule.Policy.g_demand);
    ]

let graph_rule_string rule = Yojson.Safe.to_string (graph_rule_json rule)


let graph_rule_of_value value =
  let* () =
    match value with
    | `Assoc _ -> Ok ()
    | _ -> Error "graph rule: not an object"
  in
  let* () =
    match value with
    | `Assoc items ->
        check_no_extra [ "name"; "because"; "relations"; "demand" ] items
    | _ -> Error "graph rule: not an object"
  in
  let* g_name = string_field "name" (match value with `Assoc items -> items | _ -> []) in
  let* g_because = string_field "because" (match value with `Assoc items -> items | _ -> []) in
  let* g_relations =
    match value with
    | `Assoc items -> relations_field items
    | _ -> Error "relations: missing"
  in
  let* g_demand =
    match value with
    | `Assoc items -> (
        match List.assoc_opt "demand" items with
        | Some demand_value -> decode_demand_of_value demand_value
        | None -> Error "demand: missing")
    | _ -> Error "demand: missing"
  in
  Ok { Policy.g_name; g_because; g_relations; g_demand }

let encode_policy ~fact_rules ~graph_rules =
  Yojson.Safe.to_string
    (`Assoc
      [
        ("schema_version", `Int schema_version);
        ("rules", `List (List.map rule_json fact_rules));
        ("graph_rules", `List (List.map graph_rule_json graph_rules));
      ])

let graph_rules_of_members members =
  let result =
    List.fold_left
      (fun acc (index, member) ->
        match acc with
        | Error error -> Error error
        | Ok rules -> (
            match graph_rule_of_value member with
            | Error error -> Error ("graph_rules[" ^ string_of_int index ^ "]: " ^ error)
            | Ok rule -> Ok (rule :: rules)))
      (Ok [])
      (List.mapi (fun index member -> (index, member)) members)
  in
  match result with
  | Error error -> Error error
  | Ok rules -> Ok (List.rev rules)

let decode_policy_of_items items =
  let* () =
    check_no_extra [ "schema_version"; "rules"; "graph_rules" ] items
  in
  let* () = version_field items in
  let* fact_rules =
    match List.assoc_opt "rules" items with
    | Some `List members -> (
        let result =
          List.fold_left
            (fun acc (index, member) ->
              match acc with
              | Error error -> Error error
              | Ok rules -> (
                  match decode_rule (Yojson.Safe.to_string member) with
                  | Error error ->
                      Error ("rules[" ^ string_of_int index ^ "]: " ^ error)
                  | Ok rule -> Ok (rule :: rules)))
            (Ok [])
            (List.mapi (fun index member -> (index, member)) members)
        in
        match result with
        | Error error -> Error error
        | Ok rules -> Ok (List.rev rules))
    | Some _ -> Error "rules: not an array"
    | None -> Ok []
  in
  let* graph_rules =
    match List.assoc_opt "graph_rules" items with
    | None -> Ok []
    | Some `List members -> graph_rules_of_members members
    | Some _ -> Error "graph_rules: not an array"
  in
  Ok (fact_rules, graph_rules)

let decode_policy text =
  match parse text with
  | Error error -> Error error
  | Ok items -> decode_policy_of_items items

let graph_rule_to_string rule =
  Yojson.Safe.to_string (graph_rule_json rule)

let policy_digest ~fact_rules ~graph_rules =
  let encodings =
    List.map encode_rule fact_rules
    @ List.map graph_rule_string graph_rules
    |> List.sort String.compare
    |> String.concat "\n"
  in
  Digestif.SHA256.to_hex (Digestif.SHA256.digest_string encodings)

let verdict_certificate_json certificate =
  `Assoc
    [
      ("schema_version", `Int schema_version);
      ("graph_digest", `String certificate.Graph.graph_digest);
      ("policy_digest", `String certificate.Graph.policy_digest);
      ( "order",
        `List
          (List.map (fun node -> `String node) certificate.Graph.order) );
      ("edges", `List (List.map fact_json certificate.Graph.edges));
    ]

let encode_verdict_certificate certificate =
  Yojson.Safe.to_string (verdict_certificate_json certificate)

let strings_of_members error_name members =
  let result =
    List.fold_left
      (fun acc member ->
        match acc with
        | Error error -> Error error
        | Ok acc -> (
            match member with
            | `String value -> Ok (value :: acc)
            | _ -> Error (error_name ^ ": not an array of strings")))
      (Ok []) members
  in
  match result with
  | Error error -> Error error
  | Ok values -> Ok (List.rev values)

let facts_of_members members =
  let result =
    List.fold_left
      (fun acc (index, member) ->
        match acc with
        | Error error -> Error error
        | Ok facts -> (
            match decode_fact (Yojson.Safe.to_string member) with
            | Error error -> Error ("edges[" ^ string_of_int index ^ "]: " ^ error)
            | Ok fact -> Ok (fact :: facts)))
      (Ok [])
      (List.mapi (fun index member -> (index, member)) members)
  in
  match result with
  | Error error -> Error error
  | Ok facts -> Ok (List.rev facts)

let ( let* ) = Result.bind

let verdict_certificate_of_items items =
  let* () =
    match
      check_no_extra
        [ "schema_version"; "graph_digest"; "policy_digest"; "order"; "edges" ]
        items
    with
    | Ok () -> Ok ()
    | Error error -> Error error
  in
  let* () = version_field items in
  let* graph_digest = string_field "graph_digest" items in
  let* policy_digest = string_field "policy_digest" items in
  let* order =
    match List.assoc_opt "order" items with
    | Some (`List members) -> strings_of_members "order" members
    | Some _ -> Error "order: not an array"
    | None -> Error "order: missing"
  in
  let* edges =
    match List.assoc_opt "edges" items with
    | Some (`List members) -> facts_of_members members
    | Some _ -> Error "edges: not an array"
    | None -> Error "edges: missing"
  in
  Ok { Graph.graph_digest; policy_digest; order; edges }

let decode_verdict_certificate text =
  match parse text with
  | Error error -> Error error
  | Ok items -> verdict_certificate_of_items items

let entry_json entry =
  let fields =
    [
      ("violation", fact_json entry.Ratchet.violation);
      ("owner", `String entry.Ratchet.term.Ratchet.owner);
      ("reason", `String entry.Ratchet.term.Ratchet.reason);
      ("recovery", `String entry.Ratchet.term.Ratchet.recovery);
    ]
  in
  let fields =
    match entry.Ratchet.term.Ratchet.expires with
    | Some expires -> fields @ [ ("expires", `Int expires) ]
    | None -> fields
  in
  `Assoc fields

let encode_baseline entries =
  Yojson.Safe.to_string
    (`Assoc
      [
        ("schema_version", `Int schema_version);
        ("entries", `List (List.map entry_json entries));
      ])

let fact_of_value value = decode_fact (Yojson.Safe.to_string value)

let entry_of_items items =
  let* () =
    check_no_extra
      [ "violation"; "owner"; "reason"; "recovery"; "expires" ]
      items
  in
  let* violation_value =
    match List.assoc_opt "violation" items with
    | Some value -> Ok value
    | None -> Error "violation: missing"
  in
  let* violation =
    match fact_of_value violation_value with
    | Error error -> Error ("violation: " ^ error)
    | Ok violation -> Ok violation
  in
  let* owner = string_field "owner" items in
  let* reason = string_field "reason" items in
  let* recovery = string_field "recovery" items in
  let* expires =
    match List.assoc_opt "expires" items with
    | Some `Int expires -> Ok (Some expires)
    | Some _ -> Error "expires: not an integer"
    | None -> Ok None
  in
  Ok
    {
      Ratchet.violation;
      term = { Ratchet.owner = owner; reason; recovery; expires };
    }

let decode_entry text =
  match parse text with
  | Error error -> Error error
  | Ok items -> entry_of_items items

let entries_of_members members =
  let result =
    List.fold_left
      (fun acc (index, member) ->
        match acc with
        | Error error -> Error error
        | Ok entries -> (
            match decode_entry (Yojson.Safe.to_string member) with
            | Error error -> Error ("entries[" ^ string_of_int index ^ "]: " ^ error)
            | Ok entry -> Ok (entry :: entries)))
      (Ok [])
      (List.mapi (fun index member -> (index, member)) members)
  in
  match result with
  | Error error -> Error error
  | Ok entries -> Ok (List.rev entries)

let decode_baseline text =
  match parse text with
  | Error error -> Error error
  | Ok items -> (
      match check_no_extra [ "schema_version"; "entries" ] items with
      | Error error -> Error error
      | Ok () -> (
          match version_field items with
          | Error error -> Error error
          | Ok () -> (
              match List.assoc_opt "entries" items with
              | Some (`List members) -> entries_of_members members
              | Some _ -> Error "entries: not an array"
              | None -> Error "entries: missing")))
