(** The evidence of one verification run and the mathc exit codes.

    A green claim without evidence is an opinion. The record names
    what ran, over what subject, with what verdict and when; the exit
    code carries the verdict to the caller — [Unknown] never silently
    becomes success. *)

type t = {
  command : string;
      (** The command line that produced the record; non-empty. *)
  subject : Cert.t;
      (** The certificate of the facts the run checked. *)
  verdict : Verdict.t;
      (** The verdict of the run. *)
  at : int;
      (** The caller's clock when the record was made. *)
}

(** The mathc-compatible exit code: [holds] and [exempt] exit [0],
    [refuted] exits [1], [unknown] exits [3]. [Unknown] never exits
    [0]. *)
val exit_code : Verdict.t -> int

(** Validates a record: a non-empty command and a non-negative clock. *)
val validate : t -> (unit, string) result
