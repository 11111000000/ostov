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
