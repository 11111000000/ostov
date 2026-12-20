type sexp = Atom of string | List of sexp list

let manifest =
  {
    Facts.language = "ocaml";
    extractor = "ostov-dune";
    version = "0.1.0";
    relations = [ Relation.Imports ];
    blindness =
      [
        "module-level opens, symbol uses, nominal and structural \
         matches and calls are not extracted";
        "variable and selected dependencies are not resolved";
        "dependencies and names that are not plain atoms are skipped";
        "directories without a dune file are invisible";
        "a library and an executable with the same name collapse \
 into one node";
      ];
  }

let fact_relation = Relation.Imports

let tokenize text =
  let length = String.length text in
  let tokens = ref [] in
  let atom = Buffer.create 16 in
  let flush () =
    if Buffer.length atom > 0 then begin
      tokens := Buffer.contents atom :: !tokens;
      Buffer.clear atom
    end
  in
  let index = ref 0 in
  let in_comment = ref false in
  while !index < length do
    let character = text.[!index] in
    begin
      if !in_comment then begin
        if character = '\n' then in_comment := false
      end
      else
        match character with
        | ';' -> flush (); in_comment := true
        | '(' | ')' ->
            flush ();
            tokens := String.make 1 character :: !tokens
        | ' ' | '\t' | '\n' | '\r' -> flush ()
        | _ -> Buffer.add_char atom character
    end;
    incr index
  done;
  flush ();
  List.rev !tokens

let rec parse_all tokens =
  match tokens with
  | [] -> Ok []
  | ")" :: _ -> Error "dune: unexpected )"
  | "(" :: rest -> (
      match parse_list rest [] with
      | Error error -> Error error
      | Ok (elements, remaining) -> (
          match parse_all remaining with
          | Error error -> Error error
          | Ok tail -> Ok (List elements :: tail)))
  | atom :: rest -> (
      match parse_all rest with
      | Error error -> Error error
      | Ok tail -> Ok (Atom atom :: tail))

and parse_list tokens acc =
  match tokens with
  | [] -> Error "dune: unclosed stanza"
  | ")" :: rest -> Ok (List.rev acc, rest)
  | "(" :: rest -> (
      match parse_list rest [] with
      | Error error -> Error error
      | Ok (elements, remaining) ->
          parse_list remaining (List elements :: acc))
  | atom :: rest -> parse_list rest (Atom atom :: acc)

let find_field name fields =
  match
    List.find_opt
      (fun item ->
        match item with
        | List (Atom field :: _) when field = name -> true
        | _ -> false)
      fields
  with
  | Some (List (_ :: Atom value :: _)) -> Some value
  | _ -> None

let dependencies fields =
  match
    List.find_opt
      (fun item ->
        match item with
        | List (Atom field :: _) when field = "libraries" -> true
        | _ -> false)
      fields
  with
  | Some (List (_ :: members)) ->
      List.filter_map
        (function Atom dependency -> Some dependency | _ -> None)
        members
  | _ -> []

let compare_facts a b =
  match String.compare a.Facts.source b.Facts.source with
  | 0 -> String.compare a.Facts.target b.Facts.target
  | order -> order

let facts text =
  match parse_all (tokenize text) with
  | Error error -> Error error
  | Ok stanzas ->
      stanzas
      |> List.filter_map
           (fun stanza ->
             match stanza with
             | List (Atom kind :: fields)
               when kind = "library" || kind = "executable"
                    || kind = "test" -> (
                 match find_field "name" fields with
                 | Some name ->
                     Some
                       (List.map
                          (fun dependency ->
                            {
                              Facts.relation = fact_relation;
                              source = name;
                              target = dependency;
                            })
                          (dependencies fields))
                 | None -> None)
             | _ -> None)
      |> List.concat
      |> List.sort compare_facts
      |> fun facts -> Ok facts
