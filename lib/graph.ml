type t = { nodes : string list; edges : Facts.fact list }

type certificate = {
  graph_digest : string;
  policy_digest : string;
  order : string list;
  edges : Facts.fact list;
}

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

let rec insert_node node nodes =
  match nodes with
  | [] -> [ node ]
  | current :: rest ->
      if node = current then nodes
      else if String.compare node current < 0 then node :: nodes
      else current :: insert_node node rest

let rec insert_edge fact edges =
  match edges with
  | [] -> [ fact ]
  | current :: rest ->
      if compare_facts fact current <= 0 then fact :: edges
      else current :: insert_edge fact rest

let empty = { nodes = []; edges = [] }

let add (graph : t) fact =
  {
    nodes =
      insert_node fact.Facts.source
        (insert_node fact.Facts.target graph.nodes);
    edges = insert_edge fact graph.edges;
  }

let remove (graph : t) fact =
  let rec drop_one target edges =
    match edges with
    | [] -> []
    | current :: rest ->
        if current = target then rest
        else current :: drop_one target rest
  in
  let edges = drop_one fact graph.edges in
  let nodes =
    List.sort_uniq compare
      (List.concat_map
         (fun edge -> [ edge.Facts.source; edge.Facts.target ])
         edges)
  in
  { nodes; edges }

let of_facts facts = List.fold_left add empty facts

let nodes (graph : t) = graph.nodes

let edges (graph : t) = graph.edges

let wire fact =
  fact.Facts.source ^ "\x1f" ^ fact.Facts.target ^ "\x1f"
  ^ Relation.to_string fact.Facts.relation ^ "\n"

let digest (graph : t) =
  let payload =
    String.concat ""
      (List.map (fun node -> node ^ "\n") graph.nodes
      @ List.map wire graph.edges)
  in
  Digestif.SHA256.to_hex (Digestif.SHA256.digest_string payload)

let levels (graph : t) =
  let rec step remaining_nodes remaining_edges acc =
    let ready =
      List.filter
        (fun node ->
          not
            (List.exists
               (fun edge -> edge.Facts.target = node)
               remaining_edges))
        remaining_nodes
    in
    match ready with
    | [] ->
        if remaining_nodes = [] then Ok (List.rev acc)
        else
          Error
            ("no topological order: blocked nodes "
            ^ String.concat ", " remaining_nodes)
    | _ ->
        let nodes_left =
          List.filter (fun node -> not (List.mem node ready)) remaining_nodes
        in
        let edges_left =
          List.filter
            (fun edge -> not (List.mem edge.Facts.source ready))
            remaining_edges
        in
        step nodes_left edges_left (ready :: acc)
  in
  step graph.nodes graph.edges []

let topological (graph : t) =
  match levels graph with
  | Ok rounds -> Ok (List.concat rounds)
  | Error error -> Error error

let certificate ~policy_digest (graph : t) =
  match topological graph with
  | Error error -> Error error
  | Ok order ->
      Ok
        {
          graph_digest = digest graph;
          policy_digest;
          order;
          edges = graph.edges;
        }

let order_is_topological order edges =
  let positions = Hashtbl.create (List.length order) in
  List.iteri
    (fun index node -> Hashtbl.replace positions node index)
    order;
  List.for_all
    (fun fact ->
      match
        ( Hashtbl.find_opt positions fact.Facts.source,
          Hashtbl.find_opt positions fact.Facts.target )
      with
      | Some before, Some after -> before < after
      | _ -> false)
    edges

let verify ~policy_digest (certificate : certificate) (graph : t) =
  digest graph = certificate.graph_digest
  && policy_digest = certificate.policy_digest
  && graph.edges = certificate.edges
  && List.sort compare certificate.order = graph.nodes
  && order_is_topological certificate.order certificate.edges
