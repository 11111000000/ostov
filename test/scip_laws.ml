open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let fact relation source target = { Facts.relation; source; target }
let uses source target = fact Relation.Uses_symbol source target
let implements source target = fact Relation.Implements_nominal source target

(* Two documents: a defines x and references y; b defines y, references
   x twice, and declares y as an implementation of x. An unknown future
   field sits at the top level. *)
let fixture =
  {| {
    "metadata": {"projectRoot": "file:///tmp", "toolInfo": {"name": "demo-indexer", "version": "1.0"}},
    "documents": [
      {"language": "ocaml", "relativePath": "lib/a.ml",
       "occurrences": [
         {"range": [0, 0, 10], "symbol": "ocaml.a.x.", "symbol_roles": 1},
         {"range": [4, 2, 6], "symbol": "ocaml.b.y."}
       ]},
      {"language": "ocaml", "relativePath": "lib/b.ml",
       "occurrences": [
         {"range": [0, 0, 10], "symbol": "ocaml.b.y.", "symbol_roles": 1},
         {"range": [3, 4, 8], "symbol": "ocaml.a.x."},
         {"range": [6, 4, 8], "symbol": "ocaml.a.x."}
       ]}
    ],
    "symbol_information": [
      {"symbol": "ocaml.b.y.", "kind": 5, "relationships": [{"symbol": "ocaml.a.x.", "kinds": [2]}]}
    ],
    "unknown_future_field": {"whatever": true}
  } |}

let () =
  check "the manifest validates"
    (Facts.validate_manifest Scip.manifest = Ok ());
  check "the manifest sees uses and implements"
    (Facts.supports Scip.manifest Relation.Uses_symbol
    && Facts.supports Scip.manifest Relation.Implements_nominal);
  check "the manifest does not see imports or calls"
    (not (Facts.supports Scip.manifest Relation.Imports)
    && not (Facts.supports Scip.manifest Relation.Calls));
  check "the manifest leaves a control violation"
    (Control.synthesize Scip.manifest <> None);
  check "the fixture parses"
    (match Scip.of_json fixture with Ok _ -> true | Error _ -> false);
  check "the fixture yields uses and implements between defining documents"
    (match Scip.of_json fixture with
     | Ok index ->
         Scip.facts index
         = [
             uses "lib/a.ml" "lib/b.ml";
             implements "lib/b.ml" "lib/a.ml";
             uses "lib/b.ml" "lib/a.ml";
             uses "lib/b.ml" "lib/a.ml";
           ]
     | Error _ -> false);
  check "every fact is accepted by the manifest"
    (match Scip.of_json fixture with
     | Ok index -> List.for_all (Facts.accepts Scip.manifest) (Scip.facts index)
     | Error _ -> false);
  check "a definition alone yields no fact"
    (match Scip.of_json {| {"documents": [{"relativePath": "a.ml", "occurrences": [{"range": [0,0,1], "symbol": "s.", "symbol_roles": 1}]}]} |} with
     | Ok index -> Scip.facts index = []
     | Error _ -> false);
  check "a self-reference is skipped"
    (match
       Scip.of_json
         {| {"documents": [{"relativePath": "a.ml", "occurrences": [{"range": [0,0,1], "symbol": "s.", "symbol_roles": 1}, {"range": [1,0,2], "symbol": "s."}]}]} |}
     with
     | Ok index -> Scip.facts index = []
     | Error _ -> false);
  check "an external symbol is skipped"
    (match
       Scip.of_json
         {| {"documents": [{"relativePath": "a.ml", "occurrences": [{"range": [0,0,1], "symbol": "external.s."}]}]} |}
     with
     | Ok index -> Scip.facts index = []
     | Error _ -> false);
  check "a non-implementation relationship is skipped"
    (match
       Scip.of_json
         {| {"documents": [{"relativePath": "a.ml", "occurrences": [{"range": [0,0,1], "symbol": "s.", "symbol_roles": 1}]}], "symbol_information": [{"symbol": "s.", "relationships": [{"symbol": "t.", "kinds": [1]}]}]} |}
     with
     | Ok index -> Scip.facts index = []
     | Error _ -> false);
  check "an implementation without a defined target is skipped"
    (match
       Scip.of_json
         {| {"documents": [{"relativePath": "a.ml", "occurrences": [{"range": [0,0,1], "symbol": "s.", "symbol_roles": 1}]}], "symbol_information": [{"symbol": "s.", "relationships": [{"symbol": "external.t.", "kinds": [2]}]}]} |}
     with
     | Ok index -> Scip.facts index = []
     | Error _ -> false);
  check "facts are deterministic"
    (match (Scip.of_json fixture, Scip.of_json fixture) with
     | Ok i1, Ok i2 -> Scip.facts i1 = Scip.facts i2
     | _ -> false);
  check "absent symbol_information reads as empty"
    (match
       Scip.of_json {| {"documents": [{"relativePath": "a.ml", "occurrences": []}]} |}
     with
     | Ok index -> Scip.facts index = []
     | Error _ -> false);
  check "documents of a wrong type are rejected"
    (match Scip.of_json {| {"documents": 5} |} with
     | Error message -> message = "documents: not an array"
     | Ok _ -> false);
  check "an occurrence symbol of a wrong type is rejected"
    (match
       Scip.of_json {| {"documents": [{"relativePath": "a.ml", "occurrences": [{"symbol": 7}]}]} |}
     with
     | Error message -> message = "symbol: not a string"
     | Ok _ -> false);
  check "an occurrence without a symbol is rejected"
    (match
       Scip.of_json {| {"documents": [{"relativePath": "a.ml", "occurrences": [{"range": [0,0,1]}]}]} |}
     with
     | Error message -> message = "symbol: missing"
     | Ok _ -> false);
  check "an empty path is rejected"
    (match
       Scip.of_json {| {"documents": [{"relativePath": "", "occurrences": []}]} |}
     with
     | Error message -> message = "relativePath: empty"
     | Ok _ -> false);
  check "kinds of a wrong shape are rejected"
    (match
       Scip.of_json
         {| {"documents": [{"relativePath": "a.ml", "occurrences": []}], "symbol_information": [{"symbol": "s.", "relationships": [{"symbol": "t.", "kinds": "all"}]}]} |}
     with
     | Error message -> message = "kinds: not an array"
     | Ok _ -> false);
  check "malformed json is rejected"
    (match Scip.of_json "{" with
     | Error _ -> true
     | Ok _ -> false);
  (* The real output of a real indexer: scip-typescript 0.6.2 over a
     two-file demo project, converted with scip print --json. The
     fixture lives in the repository so the law reads the true shape
     of another tool's data, not our imagination of it. *)
  let root =
    let rec up dir =
      if Sys.file_exists (Filename.concat dir "dune-project") then dir
      else
        let parent = Filename.dirname dir in
        if parent = dir then
          failwith "dune-project not found above the executable"
        else up parent
    in
    up (Filename.dirname (Filename.dirname Sys.executable_name))
  in
  let real_index_path = Filename.concat root "test/fixtures/scip-demo.json" in
  let read_real_index () =
    let ic = open_in_bin real_index_path in
    let text = really_input_string ic (in_channel_length ic) in
    close_in ic;
    text
  in
  check "the real scip-typescript index parses"
    (match Scip.of_json (read_real_index ()) with
     | Ok _ -> true
     | Error _ -> false);
  check "the real index yields cross-file uses facts"
    (match Scip.of_json (read_real_index ()) with
     | Ok index ->
         List.exists
           (fun f ->
             f.Facts.relation = Relation.Uses_symbol
             && f.Facts.source = "src/api.ts"
             && f.Facts.target = "src/user.ts")
           (Scip.facts index)
     | Error _ -> false);
  check "every real fact is accepted by the manifest"
    (match Scip.of_json (read_real_index ()) with
     | Ok index ->
         List.for_all (Facts.accepts Scip.manifest) (Scip.facts index)
     | Error _ -> false);
  if !failures = 0 then print_endline "scip-laws: PASS"
  else begin
    Printf.printf "scip-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
