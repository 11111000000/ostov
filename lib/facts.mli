(** A single code-level fact and the capability manifest of an extractor.

    A fact is one typed edge the extractor saw; the manifest is what the
    extractor can and cannot see. Ostov refuses silent blindness: a rule
    over relations the manifest does not list turns [Unknown], never a
    silent pass. *)

type fact = {
  relation : Relation.t;
      (** The kind of the edge the extractor recorded. *)
  source : string;
      (** The file, module or package the edge starts from. *)
  target : string;
      (** The file, module, package or external name the edge points at. *)
}

type manifest = {
  language : string;
      (** The language the extractor reads, non-empty. *)
  extractor : string;
      (** The name of the extractor, non-empty. *)
  version : string;
      (** The version of the extractor, non-empty: it enters provenance
          and ages the observation when it changes. *)
  relations : Relation.t list;
      (** The relations of the closed vocabulary this extractor sees.
          Duplicates are invalid. *)
  blindness : string list;
      (** What the extractor cannot see, each entry a named fact, not a
          promise. *)
}

(** Whether the extractor sees the relation. *)
val supports : manifest -> Relation.t -> bool

(** Validates a manifest: a non-empty language, extractor and version,
    relations drawn from the closed vocabulary, no duplicates. Returns
    the first error. *)
val validate_manifest : manifest -> (unit, string) result

(** Whether the manifest may have produced the fact: the fact's
    relation must be one the extractor sees. *)
val accepts : manifest -> fact -> bool
