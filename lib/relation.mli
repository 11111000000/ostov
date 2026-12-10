(** The kind of a code-level relation between two nodes of the graph.

    Ostov refuses the single notion of «a dependency»: every edge of the
    graph carries its kind, and a policy names the kinds it reads. An
    extractor that cannot see a kind says so in its capability manifest
    instead of leaving the rule silently blind. *)

type t =
  | Imports
      (** A module names another module: an import, a require, a use. *)
  | Uses_symbol
      (** A file writes a name defined in another file, members included. *)
  | Implements_nominal
      (** A declared subtyping relation the language records. *)
  | Satisfies_structural
      (** A structural match: the method set of one type satisfies
          another with no written name — the Go duplicate-interface
          case. *)
  | Calls
      (** A call edge an extractor resolved beyond a name use. *)

(** The closed vocabulary, in a stable order. *)
val all : t list

val equal : t -> t -> bool

val compare : t -> t -> int

(** The wire name of the kind, as facts and policies spell it. *)
val to_string : t -> string
