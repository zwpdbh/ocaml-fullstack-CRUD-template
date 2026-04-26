(** Quality check runner.

    Executes [dune] commands and returns structured results suitable for both
    human-readable output and machine parsing. *)

type step = Build | Test | Format_check | Mli_check
type step_result = { step : step; status : [ `Pass | `Fail ]; output : string }

val run_step :
  ?packages:string list ->
  ?test_dirs:string list ->
  dune:string ->
  step ->
  step_result
(** [run_step ?packages ?test_dirs ~dune step] executes a single quality check
    step. [packages] optionally limits the check to specific packages (passed as
    [-p] to dune). [test_dirs] optionally limits tests to specific directories
    (passed to [dune runtest]). [dune] is the path to the dune executable. *)

val run_all : dune:string -> step_result list
(** [run_all ~dune] runs all quality check steps in sequence: build, test,
    format check, and .mli check. *)

val format_result : step_result -> string
(** [format_result r] produces a single-line human-readable summary. *)

val has_failures : step_result list -> bool
(** [has_failures results] returns [true] if any step failed. *)
