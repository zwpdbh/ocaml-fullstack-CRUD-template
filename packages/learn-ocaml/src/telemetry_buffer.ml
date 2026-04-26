(* Exercise 06: Lwt and Mutable State Done Right

   TODO: Implement a thread-safe ring buffer using Lwt_mutex.

   Key OCaml concepts to practice:
   - Lwt.Syntax (let* for monadic bind)
   - Lwt_mutex.with_lock
   - Mutable record fields (the <- operator)
   - Array-based circular buffer logic

   HINT: The internal representation needs:
   - An array of events
   - A mutable head pointer (where to write next)
   - A mutable count (how many events are valid)
   - A max_size
   - A Lwt_mutex.t

   Ring buffer logic:
   - Write at head position
   - head = (head + 1) mod max_size
   - If count < max_size, increment count
   - To read: start from (head - count) mod max_size, read 'count' items
*)

type level = Debug | Info | Warn | Error

type event = {
  timestamp : float;
  level : level;
  source : string;
  message : string;
}

type t = {
  max_size : int;
  events : event array;
  mutable head : int;
  mutable count : int;
  mutex : Lwt_mutex.t;
}

let create ?(max_events = 100) () =
  {
    max_size = max_events;
    events =
      Array.make max_events
        { timestamp = 0.0; level = Info; source = ""; message = "" };
    head = 0;
    count = 0;
    mutex = Lwt_mutex.create ();
  }

let record t ~source ~level message =
  ignore (t, source, level, message);
  failwith "TODO: implement record"

let recent t ?(limit = t.max_size) () =
  ignore (t, limit);
  failwith "TODO: implement recent"

let count t =
  ignore t;
  failwith "TODO: implement count"

let clear t =
  ignore t;
  failwith "TODO: implement clear"
