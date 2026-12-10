(** The certificate of a verdict over a set of facts.

    A pass is a claim, not a promise: the certificate names the digest of
    the canonical fact multiset and the count of its members, so an
    independent reader can re-verify the green without re-extracting
    anything. *)

type t = {
  facts_digest : string;
      (** The SHA-256 hex digest of the canonically serialized fact
          multiset: sorted by source, then target, then relation name,
          each fact one line, fields joined with unit separators. *)
  fact_count : int;
      (** The number of facts the digest was taken over. *)
}

(** The certificate of a fact list. The digest is order-independent:
    the same facts in any order give the same certificate. *)
val of_facts : Facts.fact list -> t

(** Whether the facts still match the certificate: digest and count
    both agree. *)
val verify : t -> Facts.fact list -> bool
