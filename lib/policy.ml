type predicate =
  | Relation of Relation.t
  | Source_prefix of string
  | Target_prefix of string
  | Any of predicate list
  | All of predicate list
  | Not of predicate

type rule = {
  name : string;
  because : string;
  relations : Relation.t list;
  forbids : predicate;
}

let starts_with prefix text =
  String.length text >= String.length prefix
  && String.sub text 0 (String.length prefix) = prefix

let rec validate_predicate = function
  | Relation _ -> Ok ()
  | Source_prefix prefix ->
      if prefix = "" then Error "source_prefix is empty" else Ok ()
  | Target_prefix prefix ->
      if prefix = "" then Error "target_prefix is empty" else Ok ()
  | Any [] -> Error "any is empty"
  | All [] -> Error "all is empty"
  | Any predicates | All predicates ->
      List.fold_left
        (fun acc predicate ->
          match acc with
          | Error error -> Error error
          | Ok () -> validate_predicate predicate)
        (Ok ()) predicates
  | Not predicate -> validate_predicate predicate

let rec predicate_relations = function
  | Relation relation -> [ relation ]
  | Source_prefix _ | Target_prefix _ -> []
  | Any predicates | All predicates ->
      List.concat_map predicate_relations predicates
  | Not predicate -> predicate_relations predicate

let validate rule =
  let non_empty name value =
    if value = "" then Error (name ^ " is empty") else Ok ()
  in
  match non_empty "name" rule.name with
  | Error error -> Error error
  | Ok () -> (
      match non_empty "because" rule.because with
      | Error error -> Error error
      | Ok () -> (
          match rule.relations with
          | [] -> Error "relations are empty"
          | _ -> (
              let unique = List.sort_uniq compare rule.relations in
              if List.length unique <> List.length rule.relations then
                Error "a relation is listed twice"
              else
                match validate_predicate rule.forbids with
                | Error error -> Error error
                | Ok () -> (
                    match
                      List.find_opt
                        (fun relation ->
                          not (List.mem relation rule.relations))
                        (predicate_relations rule.forbids)
                    with
                    | Some _ ->
                        Error "a predicate names a relation the rule does not read"
                    | None -> Ok ()))))

let rec matches predicate fact =
  match predicate with
  | Relation relation -> fact.Facts.relation = relation
  | Source_prefix prefix -> starts_with prefix fact.Facts.source
  | Target_prefix prefix -> starts_with prefix fact.Facts.target
  | Any predicates -> List.exists (fun p -> matches p fact) predicates
  | All predicates -> List.for_all (fun p -> matches p fact) predicates
  | Not predicate -> not (matches predicate fact)

let violation_name rule fact =
  "rule " ^ rule.name ^ ": " ^ fact.Facts.source ^ " -> "
  ^ fact.Facts.target ^ " " ^ Relation.to_string fact.Facts.relation

let blindness manifest rule =
  match
    List.find_opt
      (fun relation -> not (Facts.supports manifest relation))
      rule.relations
  with
  | Some relation ->
      Verdict.Unknown
        ("rule " ^ rule.name ^ " cannot see " ^ Relation.to_string relation)
  | None -> Verdict.Holds

let violating_facts rule facts =
  List.filter
    (fun fact ->
      List.mem fact.Facts.relation rule.relations && matches rule.forbids fact)
    facts

let check manifest rule facts =
  let refuted =
    List.fold_left
      (fun verdict fact ->
        Verdict.join verdict (Verdict.Refuted (violation_name rule fact)))
      Verdict.Holds
      (violating_facts rule facts)
  in
  Verdict.join (blindness manifest rule) refuted

type graph_demand =
  | Acyclic
  | Levels_at_most of int

type graph_rule = {
  g_name : string;
  g_because : string;
  g_relations : Relation.t list;
  g_demand : graph_demand;
}

let non_empty name value =
  if value = "" then Error (name ^ " is empty") else Ok ()

let validate_graph_demand = function
  | Acyclic -> Ok ()
  | Levels_at_most limit ->
      if limit >= 1 then Ok ()
      else Error "levels_at_most: must be at least one"

let validate_graph_rule rule =
  match non_empty "name" rule.g_name with
  | Error error -> Error error
  | Ok () -> (
      match non_empty "because" rule.g_because with
      | Error error -> Error error
      | Ok () -> (
          match rule.g_relations with
          | [] -> Error "relations are empty"
          | _ -> (
              let unique = List.sort_uniq compare rule.g_relations in
              if List.length unique <> List.length rule.g_relations then
                Error "a relation is listed twice"
              else validate_graph_demand rule.g_demand)))

let graph_blindness manifest rule =
  match
    List.find_opt
      (fun relation -> not (Facts.supports manifest relation))
      rule.g_relations
  with
  | Some relation ->
      Verdict.Unknown
        ("graph rule " ^ rule.g_name ^ " cannot see "
         ^ Relation.to_string relation)
  | None -> Verdict.Holds

let judge_graph manifest rule graph =
  let structural =
    match rule.g_demand with
    | Acyclic -> (
        match Graph.topological graph with
        | Ok _ -> Verdict.Holds
        | Error message ->
            Verdict.Refuted ("graph rule " ^ rule.g_name ^ ": " ^ message))
    | Levels_at_most limit -> (
        match Graph.levels graph with
        | Ok rounds ->
            let depth = List.length rounds in
            if depth <= limit then Verdict.Holds
            else
              Verdict.Refuted
                ("graph rule " ^ rule.g_name ^ ": "
                 ^ string_of_int depth ^ " levels exceed "
                 ^ string_of_int limit)
        | Error message ->
            Verdict.Refuted ("graph rule " ^ rule.g_name ^ ": " ^ message))
  in
  Verdict.join (graph_blindness manifest rule) structural

let judge_graph_rules manifest rules graph =
  List.fold_left
    (fun verdict rule -> Verdict.join verdict (judge_graph manifest rule graph))
    Verdict.Holds
    rules
