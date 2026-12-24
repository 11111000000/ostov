open Ostov
(** Strict versioned JSON codecs for facts and capability manifests.

    The codec loses no field silently: a missing field, an unknown
    extra field, a wrong type, a wrong schema version, an unknown
    relation name and a duplicated relation are all errors that name
    the field and the problem. Encoding is deterministic. *)

val encode_fact : Facts.fact -> string

val decode_fact : string -> (Facts.fact, string) result

val encode_manifest : Facts.manifest -> string

val decode_manifest : string -> (Facts.manifest, string) result

(** A facts file: a JSON array of strict fact objects. A non-array top
    level and any element error are errors that name the element and
    the field. *)
val encode_facts : Facts.fact list -> string

val decode_facts : string -> (Facts.fact list, string) result

(** The strict codec for the certificate of a fact multiset:
    [schema_version] (1), [facts_digest] (64 lowercase hex
    characters) and [fact_count] (non-negative). *)
val encode_certificate : Cert.t -> string

val decode_certificate : string -> (Cert.t, string) result

(** The strict codec for a verdict: [kind] and, for every kind except
    [holds], [reason]. *)
val encode_verdict : Verdict.t -> string

val decode_verdict : string -> (Verdict.t, string) result

(** The strict codec for the evidence of one verification run:
    [schema_version] (1), [command], [subject] (a certificate object),
    [verdict] (a verdict object) and [at] (non-negative). *)
val encode_evidence : Evidence.t -> string

val decode_evidence : string -> (Evidence.t, string) result

(** The strict wire schema of a policy: [schema_version] (1) and the
    rules. A predicate is a single-key object; two condition keys and
    unknown condition names are errors. *)
(** The name of a relation to the relation — the same names the
    codecs accept in wire forms. *)
val relation_of_name : string -> (Relation.t, string) result

val encode_predicate : Policy.predicate -> string

val decode_predicate : string -> (Policy.predicate, string) result

val encode_rule : Policy.rule -> string

val decode_rule : string -> (Policy.rule, string) result

val encode_policy :
  fact_rules:Policy.rule list -> graph_rules:Policy.graph_rule list -> string

val decode_policy : string -> ((Policy.rule list * Policy.graph_rule list), string) result

(** The SHA-256 digest of the sorted canonical encodings of both
    kinds of rules: order-independent and duplicate-sensitive. *)
val policy_digest :
  fact_rules:Policy.rule list -> graph_rules:Policy.graph_rule list -> string

(** The strict wire schema of the verdict certificate of ADR 0003:
    [schema_version] (1), [graph_digest], [policy_digest], [order]
    and [edges]. *)
val encode_verdict_certificate : Graph.certificate -> string

val decode_verdict_certificate : string -> (Graph.certificate, string) result

(** The strict wire schema of the ratchet baseline: [schema_version]
    (1) and the entries — each carrying [violation] (a fact object),
    [owner], [reason] and an optional [expires] (a day number);
    protojson-style, [expires] is omitted when there is none. The
    emptiness of [owner] and [reason] is left to [Ratchet.validate]. *)
val encode_baseline : Ratchet.t -> string

val decode_baseline : string -> (Ratchet.t, string) result
