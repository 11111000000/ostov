open Ostov

let failures = ref 0

let check name condition =
  if not condition then begin
    incr failures;
    Printf.printf "FAIL %s\n%!" name
  end

let fact source target relation = { Facts.relation; source; target }

let a = fact "a" "b" Relation.Imports
let b = fact "b" "c" Relation.Imports
let c = fact "c" "a" Relation.Imports
let other = fact "x" "y" Relation.Calls

let graph = Graph.of_facts [ a; b ]
let policy_digest = "policy-digest-v1"

let certificate =
  match Graph.certificate ~policy_digest graph with
  | Ok certificate -> certificate
  | Error error -> failwith error

let () =
  check "the empty graph is empty"
    (Graph.of_facts [] = Graph.empty && Graph.nodes Graph.empty = []
   && Graph.edges Graph.empty = []);
  check "of_facts is the fold of adds"
    (Graph.of_facts [ a; b ]
    = List.fold_left Graph.add Graph.empty [ a; b ]);
  check "nodes are the sorted unique endpoints"
    (Graph.nodes graph = [ "a"; "b"; "c" ]
    && Graph.nodes (Graph.of_facts [ a; fact "b" "a" Relation.Calls ])
       = [ "a"; "b" ]);
  check "edges are canonical"
    (Graph.edges (Graph.of_facts [ b; a ]) = [ a; b ]);
  check "the digest is order-independent"
    (Graph.digest (Graph.of_facts [ b; a ]) = Graph.digest graph);
  check "the digest is duplicate-sensitive"
    (Graph.digest (Graph.add graph a) <> Graph.digest graph);
  check "the digest is deterministic"
    (Graph.digest graph = Graph.digest (Graph.of_facts [ a; b ]));
  check "add inserts the endpoints"
    (Graph.nodes (Graph.add Graph.empty a) = [ "a"; "b" ]);
  check "add keeps duplicates as a multiset"
    (Graph.edges (Graph.add (Graph.add Graph.empty a) a) = [ a; a ]);
  check "remove undoes an add"
    (Graph.remove (Graph.add Graph.empty a) a = Graph.empty);
  check "removing an absent fact changes nothing"
    (Graph.remove graph other = graph);
  check "the topological order of a DAG is deterministic"
    (match Graph.topological graph with
     | Ok order -> order = [ "a"; "b"; "c" ]
     | Error _ -> false);
  check "a cycle blocks the order"
    (match Graph.topological (Graph.of_facts [ a; b; c ]) with
     | Error message -> String.length message > 0
     | Ok _ -> false);
  check "the certificate order is a permutation of the nodes"
    (List.sort compare certificate.order = Graph.nodes graph);
  check "the certificate fields agree with the graph"
    (certificate.graph_digest = Graph.digest graph
    && certificate.edges = Graph.edges graph);
  check "verify holds for the same graph and policy"
    (Graph.verify ~policy_digest certificate graph);
  check "verify rejects another graph"
    (not (Graph.verify ~policy_digest certificate (Graph.add graph other)));
  check "verify rejects another policy"
    (not (Graph.verify ~policy_digest:"other" certificate graph));
  check "verify rejects a reversed order"
    (not
       (Graph.verify ~policy_digest
          { certificate with Graph.order = List.rev certificate.order }
          graph));
  check "verify rejects dropped edges"
    (not
       (Graph.verify ~policy_digest
          { certificate with Graph.edges = [] }
          graph));
  check "a cyclic graph refuses to certify"
    (match Graph.certificate ~policy_digest (Graph.of_facts [ a; b; c ]) with
     | Error _ -> true
     | Ok _ -> false);
  if !failures = 0 then print_endline "graph-laws: PASS"
  else begin
    Printf.printf "graph-laws: %d failure(s)\n%!" !failures;
    exit 1
  end
