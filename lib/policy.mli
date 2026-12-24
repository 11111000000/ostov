(** A policy rule: data that explains itself.

    A rule names the relations it reads and carries its reason. When
    the extractor's manifest does not see one of those relations, the
    rule is blind — and a blind rule returns [Unknown], never a
    silent pass. *)

type predicate =
  | Relation of Relation.t
      (** The fact's relation. *)
  | Source_prefix of string
      (** The fact's source starts with the prefix; non-empty. *)
  | Target_prefix of string
      (** The fact's target starts with the prefix; non-empty. *)
  | Any of predicate list
      (** At least one condition holds; non-empty list. *)
  | All of predicate list
      (** Every condition holds; non-empty list. *)
  | Not of predicate
      (** The condition does not hold. *)

type rule = {
  name : string;
      (** The rule's name; non-empty. *)
  because : string;
      (** Why the rule exists; non-empty. *)
  relations : Relation.t list;
      (** The closed set of relations the rule reads; non-empty, no
          duplicates. *)
  forbids : predicate;
      (** A fact inside the relations that matches this condition is
          a violation. *)
}

(** Validates a condition: non-empty prefixes and non-empty
    compositions. *)
val validate_predicate : predicate -> (unit, string) result

(** Validates a rule: a non-empty name, because and relation set, no
    duplicate relations, a valid condition that names no relation the
    rule does not read. *)
val validate : rule -> (unit, string) result

(** Whether one fact matches the condition. *)
val matches : predicate -> Facts.fact -> bool

(** The facts inside the rule's relations that match its condition —
    blind or not: the blindness of a rule changes the verdict, not
    the list of violations. *)
val violating_facts : rule -> Facts.fact list -> Facts.fact list

(** [Unknown] when the rule reads a relation the manifest does not
    list — the rule cannot see its subject; [Holds] otherwise. Over
    several rules the blindness joins like every other verdict. *)
val blindness : Facts.manifest -> rule -> Verdict.t

(** The verdict of a rule over a fact list. A rule that reads a
    relation the manifest does not list is [Unknown]; a violation is
    [Refuted] and names the rule and the fact; the join is
    worst-wins, so a blind rule that still found a violation is
    [Refuted] with both reasons. *)
val check : Facts.manifest -> rule -> Facts.fact list -> Verdict.t

type graph_demand =
  | Acyclic
      (** The dependency graph must not contain cycles. *)
  | Levels_at_most of int
      (** The graph must not exceed [N] topological levels;
          at least one. *)

type graph_rule = {
  g_name : string;
      (** The rule's name; non-empty. *)
  g_because : string;
      (** Why the structure is demanded; non-empty. *)
  g_relations : Relation.t list;
      (** The relations the rule needs visible; non-empty, no
          duplicates — a relation the manifest does not list makes
          the rule unknown. *)
  g_demand : graph_demand;
      (** The structural demand over the whole extracted graph. *)
}

val validate_graph_demand : graph_demand -> (unit, string) result

val validate_graph_rule : graph_rule -> (unit, string) result

val judge_graph : Facts.manifest -> graph_rule -> Graph.t -> Verdict.t
(** One graph rule over the extracted graph: blindness first, then
    the demand — a cycle refutes with the blocked nodes, depth
    beyond the limit refutes with the numbers. *)

val judge_graph_rules : Facts.manifest -> graph_rule list -> Graph.t -> Verdict.t
(** Every graph rule joined worst-wins over the graph. *)