(** Database migration runner for Octopus.

    Manages schema evolution through timestamped SQL migration files. Tracks
    applied migrations in a [schema_migrations] table with checksums to detect
    drift.

    Usage:
    {[
      let* () = Migrate.up ~migrations_dir:"priv/migrations" ~db_uri () in
      ...
    ]} *)

type error =
  [ `Db_error of string
  | `Io_error of string
  | `Parse_error of string
  | `Checksum_mismatch of string ]

type migration = {
  version : string;
  name : string;
  up_path : string;
  down_path : string;
}

val checksum_of_file : string -> (string, error) result Lwt.t
(** Compute the MD5 checksum of a file's contents. *)

val parse_migration_name : string -> (string * string) option
(** Parse a migration filename like ["20240101000001_create_users.up.sql"] into
    [("20240101000001", "create_users")]. Returns [None] if the name does not
    match the expected format. *)

val list_migrations : string -> (migration list, error) result Lwt.t
(** Scan a migrations directory and return all migration pairs sorted by
    version. *)

val create :
  name:string -> migrations_dir:string -> unit -> (string, error) result Lwt.t
(** Create a new timestamped migration file pair. Returns the version string on
    success. *)

val status :
  migrations_dir:string -> db_uri:string -> unit -> (unit, error) result Lwt.t
(** Print applied and pending migrations to stdout. Warns if an applied
    migration's file has changed (checksum drift). *)

val up :
  migrations_dir:string -> db_uri:string -> unit -> (unit, error) result Lwt.t
(** Apply all pending migrations in version order. Fails if any already-applied
    migration has drifted from its checksum. *)

val down :
  count:int ->
  migrations_dir:string ->
  db_uri:string ->
  unit ->
  (unit, error) result Lwt.t
(** Rollback the last [count] migrations in reverse order. *)

val seed :
  seeds_dir:string -> db_uri:string -> unit -> (unit, error) result Lwt.t
(** Execute all seed SQL files in [seeds_dir] in alphabetical order. Seed
    execution is idempotent — re-running the same seed is safe. *)
