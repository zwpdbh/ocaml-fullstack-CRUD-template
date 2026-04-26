(** Exercise 04: Graph Structure and Routing

    A workflow is a directed graph where nodes are roles and edges show who
    tasks can be routed to. We need to validate the graph and find valid routing
    paths.

    Concepts practiced:
    - Association lists and Map modules
    - Graph algorithms (reachability)
    - List processing (map, filter, fold)
    - Option type for lookup failures *)

type node = { name : string; skills : string list }

type t
(** Abstract type representing the workflow graph. *)

val empty : t
(** The empty graph with no nodes and no edges. *)

val add_node : t -> node -> t
(** [add_node graph node] adds a node to the graph. If a node with the same name
    already exists, it is replaced. *)

val add_edge : t -> from:string -> to_:string -> (t, string) result
(** [add_edge graph ~from ~to_] adds a directed edge. Returns [Error] if either
    node does not exist. *)

val nodes : t -> node list
(** List all nodes in the graph. *)

val edges : t -> (string * string) list
(** List all edges as (from, to) pairs. *)

val downstream : t -> node:string -> node list
(** [downstream graph ~node] returns all nodes directly reachable from [node]
    via outgoing edges.

    Returns empty list if [node] has no outgoing edges or does not exist. *)

val can_reach : t -> from:string -> to_:string -> bool
(** [can_reach graph ~from ~to_] returns true if there is a path (of any length)
    from [from] to [to_].

    HINT: This is a classic graph reachability problem. Use recursion with a
    "visited" set to avoid infinite loops on cycles. *)

val topological_order : t -> (string list, string) result
(** [topological_order graph] returns a valid ordering of nodes such that for
    every edge (u → v), u comes before v in the list.

    Returns [Error] if the graph contains a cycle.

    HINT: Kahn's algorithm is elegant for this. *)
