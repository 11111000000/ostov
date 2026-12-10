type t = { facts_digest : string; fact_count : int }

let wire fact =
  fact.Facts.source ^ "\x1f" ^ fact.Facts.target ^ "\x1f"
  ^ Relation.to_string fact.Facts.relation ^ "\n"

let compare_facts a b =
  match String.compare a.Facts.source b.Facts.source with
  | 0 -> (
      match String.compare a.Facts.target b.Facts.target with
      | 0 ->
          String.compare
            (Relation.to_string a.Facts.relation)
            (Relation.to_string b.Facts.relation)
      | order -> order)
  | order -> order

let of_facts facts =
  let canonical = List.sort compare_facts facts in
  let payload = String.concat "" (List.map wire canonical) in
  {
    facts_digest = Digestif.SHA256.to_hex (Digestif.SHA256.digest_string payload);
    fact_count = List.length facts;
  }

let verify certificate facts = of_facts facts = certificate
