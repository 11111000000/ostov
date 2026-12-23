let ( let* ) = Result.bind

let manifest =
  {
    Facts.language = "scip";
    extractor = "ostov-scip";
    version = "0.1.0";
    relations = [ Relation.Uses_symbol; Relation.Implements_nominal ];
    blindness =
      [
        "call semantics are not extracted: scip occurrences carry references, not calls";
        "only definition-versus-use is extracted; import, write and read roles are not";
        "relationships other than implementation (reference lookup, forward definition) are not extracted";
        "symbols without a defining document in the index are skipped";
        "metadata, the project root, tool info and occurrence positions are not extracted";
        "unknown fields of the evolving scip schema are ignored";
      ];
  }

let use_relation = Relation.Uses_symbol
let implements_relation = Relation.Implements_nominal

type occurrence = { symbol : string; is_definition : bool }

type relationship = { target_symbol : string; implements : bool }

type symbol_information = { symbol : string; relationships : relationship list }

type document = { path : string; occurrences : occurrence list }

type index = { documents : document list; symbols : symbol_information list }

let string_field name items =
  match List.assoc_opt name items with
  | Some `String value -> Ok value
  | Some _ -> Error (name ^ ": not a string")
  | None -> Error (name ^ ": missing")

(* protoc-JSON emitters disagree on the spelling: the scip CLI
   prints the proto field names (snake_case), while the JSON mapping
   also names them camelCase. Readers accept both. *)
let string_field_any alt name items =
  let read key =
    match List.assoc_opt key items with
    | Some `String value -> Some (Ok value)
    | Some _ -> Some (Error (key ^ ": not a string"))
    | None -> None
  in
  match read name with
  | Some result -> result
  | None -> (
      match read alt with
      | Some result -> result
      | None -> Error (name ^ ": missing"))

let occurrence_of_items items =
  let* symbol = string_field "symbol" items in
  let* () = if symbol = "" then Error "symbol: empty" else Ok () in
  let* roles =
    match List.assoc_opt "symbol_roles" items with
    | None -> Ok 0
    | Some `Int value -> Ok value
    | Some _ -> Error "symbol_roles: not an integer"
  in
  Ok { symbol; is_definition = roles land 1 <> 0 }

let occurrence_of_value = function
  | `Assoc items -> occurrence_of_items items
  | _ -> Error "occurrence: not an object"

let relationship_of_value = function
  | `Assoc items -> (
      let* target_symbol = string_field "symbol" items in
      let* implements =
        match List.assoc_opt "kinds" items with
        | None -> Ok false
        | Some `List members -> (
            let kinds =
              List.map (function `Int kind -> Some kind | _ -> None) members
            in
            if List.exists Option.is_none kinds then
              Error "kinds: not an array of integers"
            else
              let integers = List.map Option.get kinds in
              Ok (List.mem 2 integers))
        (* RelationshipKinds.Implementation = 2 *)
        | Some _ -> Error "kinds: not an array"
      in
      Ok { target_symbol; implements })
  | _ -> Error "relationship: not an object"

let symbol_information_of_value = function
  | `Assoc items -> (
      let* symbol = string_field "symbol" items in
      let* () = if symbol = "" then Error "symbol: empty" else Ok () in
      let* relationships =
        match List.assoc_opt "relationships" items with
        | None -> Ok []
        | Some `List members -> (
            let result =
              List.fold_left
                (fun acc value ->
                  match acc with
                  | Error error -> Error error
                  | Ok relationships -> (
                      match relationship_of_value value with
                      | Error error -> Error error
                      | Ok relationship -> Ok (relationship :: relationships)))
                (Ok []) members
            in
            match result with
            | Error error -> Error error
            | Ok relationships -> Ok (List.rev relationships))
        | Some _ -> Error "relationships: not an array"
      in
      Ok { symbol; relationships })
  | _ -> Error "symbol_information: not an object"

let document_of_value = function
  | `Assoc items -> (
      let* path = string_field_any "relative_path" "relativePath" items in
      let* () = if path = "" then Error "relativePath: empty" else Ok () in
      let* occurrences =
        match List.assoc_opt "occurrences" items with
        | None -> Ok []
        | Some `List members -> (
            let result =
              List.fold_left
                (fun acc value ->
                  match acc with
                  | Error error -> Error error
                  | Ok occurrences -> (
                      match occurrence_of_value value with
                      | Error error -> Error error
                      | Ok occurrence -> Ok (occurrence :: occurrences)))
                (Ok []) members
            in
            match result with
            | Error error -> Error error
            | Ok occurrences -> Ok (List.rev occurrences))
        | Some _ -> Error "occurrences: not an array"
      in
      Ok { path; occurrences })
  | _ -> Error "document: not an object"

let of_json text =
  match Yojson.Safe.from_string text with
  | exception Yojson.Json_error message -> Error ("json: " ^ message)
  | `Assoc items -> (
      let* documents =
        match List.assoc_opt "documents" items with
        | None -> Ok []
        | Some `List members -> (
            let result =
              List.fold_left
                (fun acc value ->
                  match acc with
                  | Error error -> Error error
                  | Ok documents -> (
                      match document_of_value value with
                      | Error error -> Error error
                      | Ok document -> Ok (document :: documents)))
                (Ok []) members
            in
            match result with
            | Error error -> Error error
            | Ok documents -> Ok (List.rev documents))
        | Some _ -> Error "documents: not an array"
      in
      let* symbols =
        match List.assoc_opt "symbol_information" items with
        | None -> Ok []
        | Some `List members -> (
            let result =
              List.fold_left
                (fun acc value ->
                  match acc with
                  | Error error -> Error error
                  | Ok symbols -> (
                      match symbol_information_of_value value with
                      | Error error -> Error error
                      | Ok symbol -> Ok (symbol :: symbols)))
                (Ok []) members
            in
            match result with
            | Error error -> Error error
            | Ok symbols -> Ok (List.rev symbols))
        | Some _ -> Error "symbol_information: not an array"
      in
      Ok { documents; symbols })
  | _ -> Error "json: not an object"

let definitions index =
  List.concat_map
    (fun document ->
      List.filter_map
        (fun occurrence ->
          if occurrence.is_definition then Some (occurrence.symbol, document.path)
          else None)
        document.occurrences)
    index.documents

let defining_document definitions symbol =
  match List.find_opt (fun (defined, _) -> defined = symbol) definitions with
  | Some (_, path) -> Some path
  | None -> None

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

let facts index =
  let definitions = definitions index in
  let uses =
    List.concat_map
      (fun document ->
        List.filter_map
          (fun occurrence ->
            if occurrence.is_definition then None
            else
              match defining_document definitions occurrence.symbol with
              | Some target when target <> document.path ->
                  Some
                    {
                      Facts.relation = use_relation;
                      source = document.path;
                      target;
                    }
              | _ -> None)
          document.occurrences)
      index.documents
  in
  let implementations =
    List.concat_map
      (fun information ->
        let source = defining_document definitions information.symbol in
        List.filter_map
          (fun relationship ->
            if not relationship.implements then None
            else
              match
                (source, defining_document definitions relationship.target_symbol)
              with
              | Some source, Some target when target <> source ->
                  Some
                    {
                      Facts.relation = implements_relation;
                      source;
                      target;
                    }
              | _ -> None)
          information.relationships)
      index.symbols
  in
  List.sort compare_facts (uses @ implementations)
