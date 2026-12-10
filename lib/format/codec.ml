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

let decode_certificate text =
  match parse text with
  | Error error -> Error error
  | Ok items -> (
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
              | Error error, _ | _, Error error -> Error error)))
