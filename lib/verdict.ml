type t =
  | Holds
  | Refuted of string
  | Unknown of string
  | Exempt of string

(* The rank of a verdict: the worse, the higher. The join of two
   verdicts is the verdict with the higher rank, so a violation is
   never silenced by another rule that passed, and an unknown is never
   silenced by a hold. *)
let rank = function
  | Holds -> 0
  | Exempt _ -> 1
  | Unknown _ -> 2
  | Refuted _ -> 3

let payload = function
  | Holds -> ""
  | Refuted reason | Unknown reason | Exempt reason -> reason

(* The reasons of a verdict are a set: joined canonically, so the join
   is commutative and associative however the verdicts were grouped. *)
let split_reasons text =
  if text = "" then []
  else
    String.split_on_char ';' text
    |> List.map String.trim
    |> List.filter (fun reason -> reason <> "")

let canonical reasons =
  reasons |> List.sort_uniq String.compare |> String.concat "; "

let join_text a b = canonical (split_reasons a @ split_reasons b)

let with_text text = function
  | Holds -> Holds
  | Refuted _ -> Refuted text
  | Unknown _ -> Unknown text
  | Exempt _ -> Exempt text

let join a b =
  let text = join_text (payload a) (payload b) in
  if rank a > rank b then with_text text a
  else if rank b > rank a then with_text text b
  else with_text text a

let passes = function Holds -> true | Exempt _ -> true | _ -> false

let to_string = function
  | Holds -> "holds"
  | Refuted reason -> "refuted: " ^ reason
  | Unknown reason -> "unknown: " ^ reason
  | Exempt reason -> "exempt: " ^ reason
