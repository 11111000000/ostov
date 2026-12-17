type t = {
  command : string;
  subject : Cert.t;
  verdict : Verdict.t;
  at : int;
}

let exit_code = function
  | Verdict.Holds | Verdict.Exempt _ -> 0
  | Verdict.Refuted _ -> 1
  | Verdict.Unknown _ -> 3

let validate record =
  if record.command = "" then Error "command is empty"
  else if record.at < 0 then Error "at is negative"
  else Ok ()
