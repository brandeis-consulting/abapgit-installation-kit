# Private repositories

The standard case is a public repository: it needs no login and no setup. This page is for projects in
private GitHub repositories.

Private repositories go through an **SM59 destination** that holds the GitHub token in the SAP secure store. The
kit never shows, stores or logs the token: it is not on the kit's screen, in a variant, in a job or in the run log.
Whoever may use the destination can act with the token, so protect it like any credential – limit who may use the
destination (in SM59 an authorization for the destination, checked with `S_ICF`) and give the token read access
to these repositories only. Set up once per system:

1. **Token** on GitHub (Settings → Developer settings → Personal access tokens → Fine-grained tokens): resource
   owner = the owner of the repositories, repository access = only the repositories of the descriptor, permission
   *Contents: Read-only*, with an expiry date.
2. **Destination** in SM59: type **G** (HTTP connection to external server), e.g. `GIT_GENERAL`.
   - Technical settings: host `github.com`, service no. `443`, path prefix empty.
   - Logon & security: basic authentication, user = your GitHub user, password = the token; status of secure
     protocol: SSL **active**, SSL certificate `ANONYM` (as for abapGit).
   - The connection test should answer HTTP 200 (or 301).
3. **Run the kit** with the destination in **Private repo: SM59 destination** (`P_GITDST`), in dialog or as a job.
   The field sits right below the URL; it appears when the descriptor of the entry repository cannot be read
   without it (or when it is filled).

What the kit does with it:

- `GIT_DEST` tests the destination with a read of the entry repository and stops with a clear message when it is
  missing, has the wrong type, does not reach github.com (SSL: STRUST, client `ANONYM`) or GitHub refuses it
  (HTTP 401/403/404: token invalid, expired or without access to the repository).
- `GIT_EXIT` creates abapGit's user exit `ZCL_ABAPGIT_USER_EXIT` in `$TMP` once (abapGit's own class API, not
  transported). The exit holds **no token and no destination**: a run of the kit with `P_GITDST` passes the destination
  and the private repositories of that run in its ABAP memory (ID `ZAIK_GIT_LOGIN`), and only these requests go
  through the destination. For every other user, program and repository – abapGit's own screens included – the
  exit does nothing. A run without a destination reads a private repository without login and stops with a clear
  row. abapGit calls exactly this class name, so there is one per system: a foreign exit is never changed – the
  warning names the `IMPORT ... FROM MEMORY ID 'ZAIK_GIT_LOGIN'` to add to its method `CREATE_HTTP_CLIENT`.
  Remove it by deleting the class (SE24).
- The installation descriptor of a private entry repository is not readable via `raw.githubusercontent.com`; the
  kit reads it through abapGit (and thus through the destination), or you pass it with `p_desc`.

