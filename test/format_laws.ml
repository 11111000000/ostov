open Ostov
open Ostov_format

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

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

let fact =
  {
    Facts.relation = Relation.Uses_symbol;
    source = "src/app.ts";
    target = "src/domain/order.ts";
  }

let is_named error text =
  match error with Error message -> String.length message > 0 && message = text | Ok _ -> false

let () =
  check "encoding is deterministic"
    (Codec.encode_manifest complete = Codec.encode_manifest complete
    && Codec.encode_fact fact = Codec.encode_fact fact);
  check "a fact round-trips"
    (Codec.decode_fact (Codec.encode_fact fact) = Ok fact);
  check "a manifest round-trips"
    (Codec.decode_manifest (Codec.encode_manifest imports_only)
    = Ok imports_only);
  check "a complete manifest round-trips"
    (Codec.decode_manifest (Codec.encode_manifest complete)
    = Ok complete);
  check "an unknown extra fact field is rejected"
    (is_named
       (Codec.decode_fact
          "{\"schema_version\":1,\"relation\":\"imports\",\"source\":\"a\",\"target\":\"b\",\"extra\":1}")
       "extra: unknown field");
  check "an unknown extra manifest field is rejected"
    (is_named
       (Codec.decode_manifest
          "{\"schema_version\":1,\"language\":\"go\",\"extractor\":\"scip-go\",\"version\":\"1\",\"relations\":[],\"blindness\":[],\"note\":\"x\"}")
       "note: unknown field");
  check "an unknown relation name is rejected"
    (is_named
       (Codec.decode_fact
          "{\"schema_version\":1,\"relation\":\"teleports\",\"source\":\"a\",\"target\":\"b\"}")
       "relation: teleports is not a relation");
  check "duplicate relations are rejected"
    (is_named
       (Codec.decode_manifest
          "{\"schema_version\":1,\"language\":\"go\",\"extractor\":\"scip-go\",\"version\":\"1\",\"relations\":[\"imports\",\"imports\"],\"blindness\":[]}")
       "relations: imports is listed twice");
  check "a wrong schema version is rejected"
    (is_named
       (Codec.decode_fact
          "{\"schema_version\":2,\"relation\":\"imports\",\"source\":\"a\",\"target\":\"b\"}")
       "schema_version: 2 is not 1");
  check "a wrong-typed field is rejected"
    (is_named
       (Codec.decode_fact
          "{\"schema_version\":1,\"relation\":\"imports\",\"source\":7,\"target\":\"b\"}")
       "source: not a string");
  check "a missing field is rejected"
    (is_named
       (Codec.decode_fact "{\"schema_version\":1,\"relation\":\"imports\",\"source\":\"a\"}")
       "target: missing");
  check "malformed json is rejected"
    (match Codec.decode_fact "{" with
     | Error _ -> true
     | Ok _ -> false);
  if !failures = 0 then print_endline "format-laws: PASS"
  else begin
    Printf.printf "format-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
