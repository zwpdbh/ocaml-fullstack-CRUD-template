(** Check that every [.ml] file has a corresponding [.mli] file.

    Usage:
    {[
      let missing =
        Check_mli.run
          [ "packages/octopus-core/src"; "packages/octopus-server/src" ]
      in
      List.iter (fun (ml, mli) -> Printf.printf "Missing: %s\n" mli) missing
    ]} *)

type missing = { ml_path : string; mli_path : string }
(** A pair of paths: the [.ml] file and its missing [.mli] counterpart. *)

val run : string list -> missing list
(** [run dirs] scans each directory in [dirs] for [.ml] files and returns a list
    of those that lack a corresponding [.mli]. Does not recurse into
    subdirectories. *)

val run_recursive : string list -> missing list
(** [run_recursive dirs] scans each directory and all subdirectories for [.ml]
    files that lack a corresponding [.mli]. *)
