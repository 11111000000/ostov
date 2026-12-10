type t =
  | Imports
  | Uses_symbol
  | Implements_nominal
  | Satisfies_structural
  | Calls

let all = [ Imports; Uses_symbol; Implements_nominal; Satisfies_structural; Calls ]

let equal = ( = )

let compare = compare

let to_string = function
  | Imports -> "imports"
  | Uses_symbol -> "uses_symbol"
  | Implements_nominal -> "implements_nominal"
  | Satisfies_structural -> "satisfies_structural"
  | Calls -> "calls"
