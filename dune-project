(lang dune 3.21)

(name octopus)

(generate_opam_files true)

(using melange 1.0)

(source
 (github octopus-umbrella/octopus))

(authors "Octopus Team")

(maintainers "Octopus Team")

(license MIT)

(package
 (name octopus-core)
 (synopsis "Shared types and protocols for Octopus")
 (description
  "Core protocol definitions, domain types, and serialization for the Octopus multi-agent workflow orchestrator.")
 (depends
  (ocaml
   (>= 5.0))
  (dune
   (>= 3.21))
  (atdgen-runtime
   (= 3.0.1))
  (yojson
   (= 3.0.0))
  (lwt (>= 5.0))
  (ppx_deriving_yojson (= 3.10.0))
  (alcotest :with-test)
 )
)

(package
 (name dream-mcp)
 (synopsis "Model Context Protocol server for Dream")
 (description "SSE-over-HTTP MCP server mountable as Dream routes.")
 (depends
  (ocaml (>= 5.0))
  (dune (>= 3.21))
  (dream (= 1.0.0~alpha8))
  (lwt (>= 5.0))
  (yojson (= 3.0.0))
  (jsonrpc (>= 1.25.0))
  (alcotest :with-test)))

(package
 (name octopus-server)
 (allow_empty)
 (synopsis "HTTP/WebSocket hub for Octopus")
 (description "Dream-based server for the Octopus multi-agent workflow orchestrator.")
 (depends
  (ocaml
   (>= 5.0))
  (dune
   (>= 3.21))
  octopus-core
  dream-mcp
  (dream
   (= 1.0.0~alpha8))
  (caqti
   (= 2.2.4))
  (caqti-lwt
   (= 2.2.4))
  (caqti-driver-postgresql
   (= 2.2.4))
  (cmdliner
   (>= 1.2.0))
  (alcotest :with-test)))

(package
 (name octopus-gui)
 (allow_empty)
 (synopsis "Desktop GUI client for Octopus")
 (description "GTK3/TUI client for connecting to the Octopus server.")
 (depends
  (ocaml
   (>= 5.0))
  (dune
   (>= 3.21))
  octopus-core
  (cmdliner
   (>= 1.2.0))
  (caqti
   (= 2.2.4))
  (caqti-lwt
   (= 2.2.4))
  (caqti-driver-sqlite3
   (= 2.2.4))
  (alcotest :with-test)))

(package
 (name octopus-web)
 (allow_empty)
 (synopsis "Web frontend for Octopus")
 (description "Melange-based React web frontend for the Octopus workflow orchestrator.")
 (depends
  (ocaml
   (>= 5.0))
  (dune
   (>= 3.21))
  octopus-core
  (melange
   (= 6.0.1-54))
  (reason-react
   (= 0.17.0))
  (reason-react-ppx
   (= 0.17.0))
  (melange-webapi
   (= 0.22.0))
  (melange-fetch
   (= 0.2.0))))

(package
 (name octopus-dev)
 (allow_empty)
 (synopsis "Development tooling for Octopus")
 (description "Quality checks, convention enforcement, and developer utilities.")
 (depends
  (ocaml
   (>= 5.0))
  (dune
   (>= 3.21))
  (cmdliner
   (>= 1.2.0))
  (alcotest :with-test)))
