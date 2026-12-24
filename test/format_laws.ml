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

let facts =
  [
    { Facts.relation = Relation.Calls; source = "a.ts"; target = "b.ts" };
    { Facts.relation = Relation.Imports; source = "a.ts"; target = "b.ts" };
  ]

let certificate = Ostov.Cert.of_facts facts

let graph = Ostov.Graph.of_facts facts

let verdict_certificate =
  match Ostov.Graph.certificate ~policy_digest:"p" graph with
  | Ok certificate -> certificate
  | Error error -> failwith error

let rule =
  {
    Policy.name = "r";
    because = "b";
    relations = [ Relation.Imports ];
    forbids = Policy.Source_prefix "src/";
  }

let rules = [ rule ]

let evidence =
  {
    Ostov.Evidence.command = "ostov verify-cert certificate.json facts.json";
    subject = certificate;
    verdict = Verdict.Refuted "the certificate does not match the facts";
    at = 100;
  }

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
  check "a facts list round-trips"
    (Codec.decode_facts (Codec.encode_facts facts) = Ok facts);
  check "facts-list encoding is deterministic"
    (Codec.encode_facts facts = Codec.encode_facts facts);
  check "a non-array facts file is rejected"
    (is_named (Codec.decode_facts "{\"schema_version\":1}")
       "facts: not an array");
  check "a facts element error names the element"
    (is_named
       (Codec.decode_facts
          "[{\"schema_version\":2,\"relation\":\"imports\",\"source\":\"a\",\"target\":\"b\"}]")
       "facts[0]: schema_version: 2 is not 1");
  check "a certificate round-trips"
    (Codec.decode_certificate (Codec.encode_certificate certificate)
    = Ok certificate);
  check "a certificate digest must be lowercase hex"
    (is_named
       (Codec.decode_certificate
          "{\"schema_version\":1,\"facts_digest\":\"abc\",\"fact_count\":2}")
       "facts_digest: not a SHA-256 hex digest");
  check "a negative fact_count is rejected"
    (is_named
       (Codec.decode_certificate
          "{\"schema_version\":1,\"facts_digest\":\"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\",\"fact_count\":-1}")
       "fact_count: -1 is negative");
  check "an unknown certificate field is rejected"
    (is_named
       (Codec.decode_certificate
          "{\"schema_version\":1,\"facts_digest\":\"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\",\"fact_count\":2,\"extra\":1}")
       "extra: unknown field");
  check "a wrong certificate version is rejected"
    (is_named
       (Codec.decode_certificate
          "{\"schema_version\":2,\"facts_digest\":\"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\",\"fact_count\":2}")
       "schema_version: 2 is not 1");
  check "verdicts round-trip"
    (List.for_all
       (fun verdict ->
         Codec.decode_verdict (Codec.encode_verdict verdict) = Ok verdict)
       [ Verdict.Holds;
         Verdict.Refuted "a";
         Verdict.Unknown "u";
         Verdict.Exempt "e" ]);
  check "an unknown verdict kind is rejected"
    (is_named (Codec.decode_verdict "{\"kind\":\"maybe\"}")
       "kind: maybe is not a verdict");
  check "a verdict without a reason is rejected"
    (is_named (Codec.decode_verdict "{\"kind\":\"refuted\"}")
       "reason: missing");
  check "holds carries no reason"
    (is_named (Codec.decode_verdict "{\"kind\":\"holds\",\"reason\":\"x\"}")
       "reason: unknown field");
  check "an evidence record round-trips"
    (Codec.decode_evidence (Codec.encode_evidence evidence) = Ok evidence);
  check "a non-object verdict in evidence is rejected"
    (is_named
       (Codec.decode_evidence
          "{\"schema_version\":1,\"command\":\"ostov\",\"subject\":{\"schema_version\":1,\"facts_digest\":\"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\",\"fact_count\":2},\"verdict\":\"holds\",\"at\":1}")
       "verdict: not an object");
  check "an unknown evidence field is rejected"
    (is_named
       (Codec.decode_evidence
          "{\"schema_version\":1,\"command\":\"ostov\",\"subject\":{\"schema_version\":1,\"facts_digest\":\"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\",\"fact_count\":2},\"verdict\":{\"kind\":\"holds\"},\"at\":1,\"extra\":1}")
       "extra: unknown field");
  check "a negative evidence clock is rejected"
    (is_named
       (Codec.decode_evidence
          "{\"schema_version\":1,\"command\":\"ostov\",\"subject\":{\"schema_version\":1,\"facts_digest\":\"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\",\"fact_count\":2},\"verdict\":{\"kind\":\"holds\"},\"at\":-1}")
       "at: -1 is negative");
  check "a wrong evidence version is rejected"
    (is_named
       (Codec.decode_evidence
          "{\"schema_version\":2,\"command\":\"ostov\",\"subject\":{\"schema_version\":1,\"facts_digest\":\"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\",\"fact_count\":2},\"verdict\":{\"kind\":\"holds\"},\"at\":1}")
       "schema_version: 2 is not 1");
  let predicate_round_trip () =
    match
      Codec.decode_predicate
        (Codec.encode_predicate
           (Policy.All
              [
                Policy.Source_prefix "src/app/";
                Policy.Not (Policy.Target_prefix "src/lib/");
              ]))
    with
    | Ok predicate ->
        predicate
        = Policy.All
            [
              Policy.Source_prefix "src/app/";
              Policy.Not (Policy.Target_prefix "src/lib/");
            ]
    | Error _ -> false
  in
  check "a predicate round-trips" (predicate_round_trip ());
  check "two condition keys are rejected"
    (is_named
       (Codec.decode_predicate "{\"relation\":\"imports\",\"source_prefix\":\"a\"}")
       "predicate: expected exactly one condition");
  check "an unknown condition key is rejected"
    (is_named (Codec.decode_predicate "{\"teleports\":true}")
       "predicate: teleports is not a condition");
  check "a rule round-trips"
    (Codec.decode_rule (Codec.encode_rule rule) = Ok rule);
  check "an unknown rule relation is rejected"
    (is_named
       (Codec.decode_rule
          "{\"name\":\"r\",\"because\":\"b\",\"relations\":[\"teleports\"],\"forbids\":{\"source_prefix\":\"a\"}}")
       "relations: teleports is not a relation");
  check "a policy round-trips with no graph rules"
    (Codec.decode_policy (Codec.encode_policy ~fact_rules:rules ~graph_rules:[])
     = Ok (rules, []));
  check "a policy round-trips with graph rules"
    (let graph_rules =
       [
         Policy.{
                   g_name = "acyclic";
                   g_because = "cycles refute";
                   g_relations = [ Relation.Imports ];
                   g_demand = Policy.Acyclic;
                 }
       ]
     in
     Codec.decode_policy (Codec.encode_policy ~fact_rules:rules ~graph_rules)
     = Ok (rules, graph_rules));
  check "the policy digest is order-independent"
    (Codec.policy_digest ~fact_rules:rules ~graph_rules:[] = Codec.policy_digest ~fact_rules:(List.rev rules) ~graph_rules:[]);
  check "the policy digest is duplicate-sensitive"
    (Codec.policy_digest ~fact_rules:rules ~graph_rules:[] <> Codec.policy_digest ~fact_rules:(rules @ rules) ~graph_rules:[]);
  check "a broken policy rule names its index"
    (match Codec.decode_policy "{\"schema_version\":1,\"rules\":[{\"name\":\"r\"}]}" with
     | Error message -> message = "rules[0]: because: missing"
     | Ok _ -> false);
  check "a wrong policy version is rejected"
    (is_named
       (Codec.decode_policy "{\"schema_version\":2,\"rules\":[]}")
       "schema_version: 2 is not 1");
  check "a verdict certificate round-trips"
    (Codec.decode_verdict_certificate
       (Codec.encode_verdict_certificate verdict_certificate)
     = Ok verdict_certificate);
  check "an unknown verdict certificate field is rejected"
    (is_named
       (Codec.decode_verdict_certificate
          "{\"schema_version\":1,\"graph_digest\":\"g\",\"policy_digest\":\"p\",\"order\":[],\"edges\":[],\"extra\":1}")
       "extra: unknown field");
  check "a wrong verdict certificate version is rejected"
    (is_named
       (Codec.decode_verdict_certificate
          "{\"schema_version\":2,\"graph_digest\":\"g\",\"policy_digest\":\"p\",\"order\":[],\"edges\":[]}")
       "schema_version: 2 is not 1");
  check "a non-array verdict certificate order is rejected"
    (is_named
       (Codec.decode_verdict_certificate
          "{\"schema_version\":1,\"graph_digest\":\"g\",\"policy_digest\":\"p\",\"order\":\"a\",\"edges\":[]}")
       "order: not an array");
  check "a wrong-typed order entry is rejected"
    (is_named
       (Codec.decode_verdict_certificate
          "{\"schema_version\":1,\"graph_digest\":\"g\",\"policy_digest\":\"p\",\"order\":[1],\"edges\":[]}")
       "order: not an array of strings");
  check "a wrong-shaped edge is rejected by its index"
    (is_named
       (Codec.decode_verdict_certificate
          "{\"schema_version\":1,\"graph_digest\":\"g\",\"policy_digest\":\"p\",\"order\":[],\"edges\":[{\"schema_version\":1}]}")
       "edges[0]: relation: missing");
  let ratchet_entry expires =
    {
      Ratchet.violation =
        { Facts.relation = Relation.Imports; source = "a"; target = "b" };
      term =
        {
          Ratchet.owner = "az";
          reason = "legacy";
          recovery = "rewrite the module";
          expires;
        };
    }
  in
  check "a baseline round-trips with and without expiry"
    (Codec.decode_baseline
       (Codec.encode_baseline [ ratchet_entry (Some 100); ratchet_entry None ])
     = Ok [ ratchet_entry (Some 100); ratchet_entry None ]);
  check "the baseline encoding is deterministic"
    (Codec.encode_baseline [ ratchet_entry None ]
     = Codec.encode_baseline [ ratchet_entry None ]);
  check "an unknown baseline field is rejected"
    (is_named
       (Codec.decode_baseline "{\"schema_version\":1,\"entries\":[],\"extra\":1}")
       "extra: unknown field");
  check "a wrong baseline version is rejected"
    (is_named
       (Codec.decode_baseline "{\"schema_version\":2,\"entries\":[]}")
       "schema_version: 2 is not 1");
  check "a wrong-typed baseline entry is rejected by its index"
    (match Codec.decode_baseline "{\"schema_version\":1,\"entries\":[5]}" with
     | Error message -> message = "entries[0]: json: not an object"
     | Ok _ -> false);
  check "a wrong-shaped violation is rejected by its index"
    (is_named
       (Codec.decode_baseline
          "{\"schema_version\":1,\"entries\":[{\"violation\":{\"schema_version\":1},\"owner\":\"az\",\"reason\":\"r\"}]}")
       "entries[0]: violation: relation: missing");
  check "an expires of a wrong type is rejected"
    (is_named
       (Codec.decode_baseline
          "{\"schema_version\":1,\"entries\":[{\"violation\":{\"schema_version\":1,\"relation\":\"imports\",\"source\":\"a\",\"target\":\"b\"},\"owner\":\"az\",\"reason\":\"r\",\"recovery\":\"rewrite\",\"expires\":\"soon\"}]}")
       "entries[0]: expires: not an integer");
  check "an entry without recovery is rejected"
    (is_named
       (Codec.decode_baseline
          "{\"schema_version\":1,\"entries\":[{\"violation\":{\"schema_version\":1,\"relation\":\"imports\",\"source\":\"a\",\"target\":\"b\"},\"owner\":\"az\",\"reason\":\"r\"}]}")
       "entries[0]: recovery: missing");
  check "the emptiness of owner is left to the ratchet"
    (match
       Codec.decode_baseline
         "{\"schema_version\":1,\"entries\":[{\"violation\":{\"schema_version\":1,\"relation\":\"imports\",\"source\":\"a\",\"target\":\"b\"},\"owner\":\"\",\"reason\":\"r\",\"recovery\":\"rewrite\"}]}"
    with
     | Ok entries -> Ostov.Ratchet.validate entries = Error "a term is invalid"
     | Error _ -> false);
  if !failures = 0 then print_endline "format-laws: PASS"
  else begin
    Printf.printf "format-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
