(** The typed multigraph of facts: content-addressed, incremental.

    A fact is an edge; the graph is the canonical home of the fact
    multiset. Its digest addresses the content, its topological order
    certifies acyclicity, and the verdict certificate makes a green
    re-checkable in one linear pass. *)

type t

(** The certificate of a verdict over a graph: the digests of the
    graph and the policy, a topological order of the nodes, and the
    edge list. *)
type certificate = {
  graph_digest : string;
      (** The SHA-256 hex digest of the canonical graph. *)
  policy_digest : string;
      (** The opaque digest of the policy the verdict used. *)
  order : string list;
      (** A topological order of the nodes: every edge points
          forward. *)
  edges : Facts.fact list;
      (** The edge multiset in canonical order. *)
}

(** The empty graph. *)
val empty : t

(** The graph of a fact list: nodes are the sorted, unique endpoints,
    edges are the fact multiset in canonical order. *)
val of_facts : Facts.fact list -> t

(** Adds one fact incrementally. *)
val add : t -> Facts.fact -> t

(** Removes one occurrence of a fact. *)
val remove : t -> Facts.fact -> t

(** The sorted, unique node list. *)
val nodes : t -> string list

(** The edge multiset in canonical order (source, target, relation
    name). *)
val edges : t -> Facts.fact list

(** The SHA-256 digest of the canonical serialization (nodes, then
    edges): the content address of the graph — order-independent and
    duplicate-sensitive. *)
val digest : t -> string

(** Kahn's algorithm in rounds: [Ok rounds] for a DAG — each round
    is one topological level, sorted; a cycle is [Error message]
    naming the blocked nodes. *)
val levels : t -> (string list list, string) result

(** Kahn's algorithm over all edges: [Ok order] for a DAG (every
    edge points forward), [Error message] naming the blocked nodes
    when no topological order exists. *)
val topological : t -> (string list, string) result

(** The verdict certificate of a graph under a policy digest. A
    cyclic graph refuses: [Error] names the blocked nodes. *)
val certificate : policy_digest:string -> t -> (certificate, string) result

(** Whether the certificate still matches the graph and the policy:
    digest, policy digest, edges, and a valid topological order.
    Linear in nodes and edges. *)
val verify : policy_digest:string -> certificate -> t -> bool
