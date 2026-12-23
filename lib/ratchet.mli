(** The ratchet: a baseline of known violations that only shrinks.

    A gate that fails on every legacy violation is unusable; a gate
    that tolerates everything forever is not a gate. The ratchet is
    the honest middle: a violation inside the baseline passes as a
    recorded decision, a violation outside it fails, and an entry
    whose violation was fixed disappears from the baseline. *)

type term = {
  owner : string;
      (** Who allowed the debt; non-empty. *)
  reason : string;
      (** Why the debt is allowed; non-empty. *)
  recovery : string;
      (** The action that will make the debt leave; non-empty. *)
  expires : int option;
      (** The last day the term is valid on the caller's clock;
          [None] carries no expiry. *)
}

type entry = {
  violation : Facts.fact;
      (** The fact the baseline records as a known violation. *)
  term : term;
      (** The decision that allows it, for now. *)
}

type t = entry list

(** Validates a term: a non-empty owner and reason. *)
val validate_term : term -> (unit, string) result

(** Validates a baseline: every term is valid and no violation is
    listed twice. *)
val validate : t -> (unit, string) result

(** The verdict of a run. A violation inside the baseline with a valid
    term is [Exempt] and names the owner and the reason; a new
    violation and an expired term are [Refuted] and name the fact. The
    join is worst-wins: one new violation refutes the whole run. *)
val check : now:int -> t -> Facts.fact list -> Verdict.t

(** The next baseline: keeps only the entries whose violations are
    still present, in canonical order. Fixing a debt removes it; the
    ratchet never adds an entry. *)
val shrink : t -> Facts.fact list -> t
