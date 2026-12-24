open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let fact source target relation = { Facts.relation; source; target }

let manifest =
  {
    Facts.language = "typescript";
    extractor = "scip-typescript";
    version = "0.4.0";
    relations = [ Relation.Imports; Relation.Uses_symbol ];
    blindness = [];
  }

let rule =
  {
    Policy.name = "no-lib-into-app";
    because = "src/app owns composition; lib must not leak back";
    relations = [ Relation.Imports ];
    forbids =
      Policy.All
        [
          Policy.Source_prefix "src/app/";
          Policy.Target_prefix "src/lib/";
        ];
  }

let good = fact "src/app/a.ts" "src/domain/b.ts" Relation.Imports
let violation = fact "src/app/a.ts" "src/lib/b.ts" Relation.Imports
let outside = fact "src/app/a.ts" "src/lib/b.ts" Relation.Calls

let () =
  check "a complete rule validates" (Policy.validate rule = Ok ());
  check "an empty name is rejected"
    (Policy.validate { rule with Policy.name = "" } = Error "name is empty");
  check "an empty because is rejected"
    (Policy.validate { rule with Policy.because = "" }
     = Error "because is empty");
  check "empty relations are rejected"
    (Policy.validate { rule with Policy.relations = [] }
     = Error "relations are empty");
  check "duplicated relations are rejected"
    (Policy.validate
       { rule with Policy.relations = [ Relation.Imports; Relation.Imports ] }
     = Error "a relation is listed twice");
  check "an empty source prefix is rejected"
    (Policy.validate
       { rule with Policy.forbids = Policy.Source_prefix "" }
     = Error "source_prefix is empty");
  check "an empty target prefix is rejected"
    (Policy.validate
       { rule with Policy.forbids = Policy.Target_prefix "" }
     = Error "target_prefix is empty");
  check "an empty any is rejected"
    (Policy.validate { rule with Policy.forbids = Policy.Any [] }
     = Error "any is empty");
  check "an empty all is rejected"
    (Policy.validate { rule with Policy.forbids = Policy.All [] }
     = Error "all is empty");
  check "a predicate naming an unread relation is rejected"
    (Policy.validate
       {
         rule with
         Policy.forbids = Policy.Any [ Policy.Relation Relation.Calls ];
       }
     = Error "a predicate names a relation the rule does not read");
  check "a relation condition matches the fact's relation"
    (Policy.matches (Policy.Relation Relation.Imports) good);
  check "a source prefix matches the source"
    (Policy.matches (Policy.Source_prefix "src/") good);
  check "a target prefix matches the target"
    (Policy.matches (Policy.Target_prefix "src/domain/") good);
  check "all requires every condition"
    (Policy.matches
       (Policy.All
          [
            Policy.Source_prefix "src/app/";
            Policy.Target_prefix "src/domain/";
          ])
       good
    && not
         (Policy.matches
            (Policy.All
               [
                 Policy.Source_prefix "src/app/";
                 Policy.Target_prefix "src/other/";
               ])
            good));
  check "any requires one condition"
    (Policy.matches
       (Policy.Any
          [
            Policy.Source_prefix "src/other/";
            Policy.Target_prefix "src/domain/";
          ])
       good
    && not
         (Policy.matches
            (Policy.Any
               [
                 Policy.Source_prefix "src/other/";
                 Policy.Target_prefix "src/other/";
               ])
            good));
  check "not inverts a condition"
    (Policy.matches (Policy.Not (Policy.Source_prefix "src/other/")) good
    && not (Policy.matches (Policy.Not (Policy.Source_prefix "src/")) good));
  check "an empty subject holds" (Policy.check manifest rule [] = Verdict.Holds);
  check "a clean fact holds"
    (Policy.check manifest rule [ good ] = Verdict.Holds);
  check "a violation is refuted and names the rule"
    (match Policy.check manifest rule [ violation ] with
     | Verdict.Refuted reason ->
         String.length reason >= 22
         && String.sub reason 0 22 = "rule no-lib-into-app: "
     | _ -> false);
  check "a fact outside the declared relations is not judged"
    (Policy.check manifest rule [ outside ] = Verdict.Holds);
  let blind =
    { rule with Policy.relations = [ Relation.Imports; Relation.Calls ] }
  in
  check "a blind rule is unknown"
    (match Policy.check manifest blind [] with
     | Verdict.Unknown reason -> String.length reason > 0
     | _ -> false);
  check "a blind rule does not pass"
    (not (Verdict.passes (Policy.check manifest blind [])));
  check "a blind rule with a violation is refuted"
    (match Policy.check manifest blind [ violation ] with
     | Verdict.Refuted _ -> true
     | _ -> false);
  check "a rule is a negative-control-compatible checker"
    (Control.prove (Policy.check manifest rule) [ good ] violation
     = Control.Proven);
  let dag = Ostov.Graph.of_facts [ good ] in
  let cycle_graph =
    Ostov.Graph.of_facts
      [
        Ostov.Facts.{
                       relation = Relation.Imports;
                       source = "a";
                       target = "b";
                     };
        Ostov.Facts.{
                       relation = Relation.Imports;
                       source = "b";
                       target = "a";
                     };
      ]
  in
  let graph_rule =
    {
      Policy.g_name = "acyclic";
      g_because = "cycles make every change global";
      g_relations = [ Relation.Imports ];
      g_demand = Policy.Acyclic;
    }
  in
  check "acyclic holds on a DAG"
    (Policy.judge_graph manifest graph_rule dag = Verdict.Holds);
  check "acyclic refutes a cycle and names the rule"
    (match Policy.judge_graph manifest graph_rule cycle_graph with
     | Verdict.Refuted reason ->
         String.length reason > 0
         && String.sub reason 0 11 = "graph rule "
     | _ -> false);
  check "a blind graph rule is unknown"
    (let blind_manifest =
       {
         manifest with
         Facts.relations = [ Relation.Calls ];
         Facts.blindness = [ "imports are invisible" ];
       }
     in
     match Policy.judge_graph blind_manifest graph_rule dag with
     | Verdict.Unknown _ -> true
     | _ -> false);
  check "levels within the limit hold"
    (let shallow =
       {
         graph_rule with
         Policy.g_demand = Policy.Levels_at_most 2;
       }
     in
     Policy.judge_graph manifest shallow dag = Verdict.Holds);
  check "levels beyond the limit refute"
    (let tight =
       { graph_rule with Policy.g_demand = Policy.Levels_at_most 1 }
     in
     not (Verdict.passes (Policy.judge_graph manifest tight dag)));
  check "an empty graph rule name is rejected"
    (Policy.validate_graph_rule
       { graph_rule with Policy.g_name = "" }
     = Error "name is empty");
  check "an empty graph because is rejected"
    (Policy.validate_graph_rule
       { graph_rule with Policy.g_because = "" }
     = Error "because is empty");
  check "empty graph relations are rejected"
    (Policy.validate_graph_rule
       { graph_rule with Policy.g_relations = [] }
     = Error "relations are empty");
  check "duplicated graph relations are rejected"
    (Policy.validate_graph_rule
       {
         graph_rule with
         Policy.g_relations = [ Relation.Imports; Relation.Imports ];
       }
     = Error "a relation is listed twice");
  check "a non-positive level limit is rejected"
    (Policy.validate_graph_demand (Policy.Levels_at_most 0)
     = Error "levels_at_most: must be at least one");
  check "violating facts are the matching ones inside the relations"
    (Policy.violating_facts rule [ good; violation; outside ] = [ violation ]);
  check "blindness does not change the violating facts"
    (Policy.violating_facts blind [ violation ] = [ violation ]);
  if !failures = 0 then print_endline "policy-laws: PASS"
  else begin
    Printf.printf "policy-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
