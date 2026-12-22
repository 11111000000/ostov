(** The first extractor: library-level facts from dune files.

    A dune file names its stanza and its dependencies; the extractor
    turns them into [imports] facts. Everything it cannot see is
    recorded in the manifest — blindness is a fact, never silence. *)

(** The capability manifest of the extractor: it sees only [imports]
    over `ocaml` dune files and names its blindness. *)
val manifest : Facts.manifest

(** The facts of a dune file: one [imports] fact per plain dependency
    atom of every `library`, `executable` or `test` stanza with a
    plain name. The source is qualified by the stanza kind —
    [library:X], [executable:X], [test:X] — so a library and an
    executable with the same name stay two nodes. The output is
    canonically sorted. Malformed input — an unclosed stanza or a
    stray parenthesis — is [Error] naming the problem, never an
    empty success. *)
val facts : string -> (Facts.fact list, string) result
