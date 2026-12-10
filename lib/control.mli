(** The negative-control engine of Ostov.

    A check that rejects nothing checks nothing. [prove] runs a checker
    on a green subject, applies a synthesized violation, and demands
    that the verdict stop passing: the control protocol in miniature,
    the same one math-coding runs on every verifier. *)

type outcome =
  | Invalid_subject
      (** The subject was not green before the control: the protocol
          requires an initial pass. *)
  | Subject_unchanged
      (** The violation was already part of the subject: the control
          changed nothing and proves nothing. *)
  | Proven
      (** The subject was green, the control changed it, and the
          checker stopped passing: the check is sensitive to this
          violation. *)
  | Not_sensitive
      (** The control changed the subject, and the checker still
          passes: the check does not reject this violation. *)

(** Applies a violation to a subject: the violation comes first. *)
val apply : Facts.fact list -> Facts.fact -> Facts.fact list

(** Whether the subject already carries the violation. *)
val carries : Facts.fact list -> Facts.fact -> bool

(** Synthesizes a minimal violation for a manifest: a fact whose
    relation the extractor does not see. [None] when the manifest
    claims every relation of the vocabulary — nothing is left to
    violate. *)
val synthesize : Facts.manifest -> Facts.fact option

(** Proves the sensitivity of a checker to one violation. The subject
    must pass first, the control must change the subject, and the
    checker must then stop passing. *)
val prove :
  (Facts.fact list -> Verdict.t) -> Facts.fact list -> Facts.fact -> outcome
