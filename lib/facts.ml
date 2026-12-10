type fact = { relation : Relation.t; source : string; target : string }

type manifest = {
  language : string;
  extractor : string;
  version : string;
  relations : Relation.t list;
  blindness : string list;
}

let supports manifest relation = List.mem relation manifest.relations

let validate_manifest manifest =
  let non_empty name value =
    if value = "" then Error (name ^ " is empty") else Ok ()
  in
  let in_vocabulary relation = List.mem relation Relation.all in
  match non_empty "language" manifest.language with
  | Error error -> Error error
  | Ok () -> (
      match non_empty "extractor" manifest.extractor with
      | Error error -> Error error
      | Ok () -> (
          match non_empty "version" manifest.version with
          | Error error -> Error error
          | Ok () -> (
              match List.find_opt (fun r -> not (in_vocabulary r)) manifest.relations with
              | Some _ -> Error "a relation is outside the closed vocabulary"
              | None ->
                  if
                    List.length (List.sort_uniq compare manifest.relations)
                    = List.length manifest.relations
                  then Ok ()
                  else Error "a relation is listed twice")))

let accepts manifest fact = supports manifest fact.relation
