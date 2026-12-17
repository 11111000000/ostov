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
