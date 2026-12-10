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
