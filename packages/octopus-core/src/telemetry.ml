type level = Debug | Info | Warn | Error

type event = {
  timestamp : float;
  level : level;
  source : string;
  message : string;
  data : (string * string) list;
}

type t = {
  mutable events : event array;
  mutable head : int;
  mutable count : int;
  max_size : int;
  mutex : Lwt_mutex.t;
}

let create ?(max_events = 1000) () =
  let dummy =
    { timestamp = 0.0; level = Info; source = ""; message = ""; data = [] }
  in
  {
    events = Array.make max_events dummy;
    head = 0;
    count = 0;
    max_size = max_events;
    mutex = Lwt_mutex.create ();
  }

let level_to_string = function
  | Debug -> "debug"
  | Info -> "info"
  | Warn -> "warn"
  | Error -> "error"

let record t ~source ~level ?(data = []) message =
  Lwt_mutex.with_lock t.mutex (fun () ->
      let evt =
        { timestamp = Unix.gettimeofday (); level; source; message; data }
      in
      t.events.(t.head) <- evt;
      t.head <- (t.head + 1) mod t.max_size;
      if t.count < t.max_size then t.count <- t.count + 1;
      Lwt.return_unit)

let debug t ~source ?data msg = record t ~source ~level:Debug ?data msg
let info t ~source ?data msg = record t ~source ~level:Info ?data msg
let warn t ~source ?data msg = record t ~source ~level:Warn ?data msg
let error t ~source ?data msg = record t ~source ~level:Error ?data msg

let recent t ?(limit = 100) () =
  Lwt_mutex.with_lock t.mutex (fun () ->
      let n = min limit t.count in
      let events =
        if t.count < t.max_size then
          List.init n (fun i -> t.events.(t.count - n + i))
        else
          List.init n (fun i ->
              let idx = (t.head - n + i + t.max_size) mod t.max_size in
              t.events.(idx))
      in
      Lwt.return events)

let count t = Lwt_mutex.with_lock t.mutex (fun () -> Lwt.return t.count)

let event_to_json e =
  `Assoc
    [
      ("timestamp", `Float e.timestamp);
      ("level", `String (level_to_string e.level));
      ("source", `String e.source);
      ("message", `String e.message);
      ("data", `Assoc (List.map (fun (k, v) -> (k, `String v)) e.data));
    ]

let events_to_json events = `List (List.map event_to_json events)
