(** The verdict of a check: a lattice, not a bit.

    A check that could not read what it was asked about returns
    [Unknown], and [Unknown] never silently becomes a pass: joining it
    with [Holds] keeps [Unknown]. [Exempt] is a recorded decision with
    an owner, a reason and an expiry, not an absence of a violation. *)

type t =
  | Holds
      (** The check read its subject and found no violation. *)
  | Refuted of string
      (** The check found a violation; the payload names it. *)
  | Unknown of string
      (** The check could not read or judge part of its subject; the
          payload names the gap. *)
  | Exempt of string
      (** A recorded decision lifts this verdict; the payload names the
          waiver. *)

(** Worst-wins join. The order is [Holds] < [Exempt] < [Unknown] <
    [Refuted]: a composite verdict is as bad as its worst part, and the
    reasons of equal ranks merge as a canonically ordered set, so a
    composite verdict names every reason once, in a stable order. The join is commutative and associative, [Holds] is the
    identity and [Refuted] absorbs everything else. *)
val join : t -> t -> t

(** Whether the verdict passes the gate: only [Holds] and [Exempt] do.
    An unknown is never a pass. *)
val passes : t -> bool

(** One human-readable line for the verdict. *)
val to_string : t -> string
