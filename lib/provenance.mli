(** The provenance of a run: who ran what, with which extractor, on
    which revision. A green without provenance is an opinion. *)

type t = {
  tool : string;
      (** The name and version of ostov itself. *)
  extractor_name : string;
      (** The extractor that produced the facts; non-empty. *)
  extractor_version : string;
      (** The extractor's version; non-empty. *)
  git_sha : string option;
      (** The revision of the checked repository, when it is a git
          repository; absent fields are omitted from the wire. *)
}

val make :
  tool:string ->
  extractor_name:string ->
  extractor_version:string ->
  git_sha:string option ->
  t

val encode : t -> string
(** Deterministic JSON: [tool], [extractor] as an object and
    [git_sha] — omitted when there is no revision. *)

val to_json : t -> Yojson.Safe.t
(** The JSON value embedded into a report by the report module. *)
