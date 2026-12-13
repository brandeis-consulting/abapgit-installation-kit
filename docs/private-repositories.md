# Private repositories

The standard case is a public repository: it needs no login and no setup. This page is for projects in
private GitHub repositories.

Private repositories go through an **SM59 destination** that holds the GitHub token in the SAP secure store. The
kit never shows, stores or logs the token: it is not on the kit's screen, in a variant, in a job or in the run log.
Whoever may use the destination can act with the token, so protect it like any credential – limit who may use the
destination (SM59, *Logon & Security* → *Authorization for Destination*; SAP checks it with `S_ICF`, fields
`ICF_FIELD` = `DEST` and `ICF_VALUE` = that value) and give the token read access to these repositories only.
Set up once per system:

1. **Token** on GitHub (Settings → Developer settings → Personal access tokens → Fine-grained tokens): resource
   owner = the owner of the repositories, repository access = only the repositories of the descriptor, permission
   *Contents: Read-only*, with an expiry date.
2. **Destination** in SM59: type **G** (HTTP connection to external server), e.g. `GIT_GENERAL`.
   - Technical settings: host `github.com`, service no. `443`, path prefix empty.
   - Logon & security: basic authentication, user = the GitHub user of the token, password = the token. Everyone
     who may use the destination acts as that user on GitHub: prefer a GitHub account for the system (machine
     user) or a token owned by your organization over a personal one. Status of secure
     protocol: SSL **active**, SSL certificate `ANONYM` (as for abapGit).
   - The connection test should answer HTTP 200 (or 301).
3. **First use on a system: create abapGit's user exit.** Until the exit `ZCL_ABAPGIT_USER_EXIT` exists, abapGit
   reads the private repository without the destination, so **Load** cannot read the descriptor – and the screen
   starts no run, not even a test run, before **Load** has read it. Create the exit once in one of two ways:
   - **Test run with a list, then one click** (nothing of the project is changed): call the kit from your own
     program in dialog, without `P_NODISP`:

     ```abap
     SUBMIT zaik_install_and_repair
       WITH p_url    = 'https://github.com/<owner>/<entry-repository>'
       WITH p_gitdst = 'GIT_GENERAL'         " your SM59 destination
       WITH p_all    = 'Z_MY_PROJECT_ALL'    " root package
       WITH p_inst   = abap_true
       WITH p_uninst = space
       WITH p_test   = abap_true
       WITH p_safe   = space
       WITH p_full   = space
       WITH p_trkorr = 'DEVK900123'          " needed when the root package records changes
       AND RETURN.
     ```

     The test run stops at the open row `GIT_EXIT`. Click its action **Create abapGit exit ($TMP)** and confirm:
     only the exit is created. The click needs `S_DEVELOP` for the root package, like every click in the list.
   - **A real run as a job** (or a `SUBMIT` with `P_NODISP` = `abap_true`) with `P_GITDST` and `P_SAFE`: it creates
     the exit and then goes on with all safe steps of the project – without a test run before them.
4. **Run the kit** with the destination in **Private repo: SM59 destination** (`P_GITDST`), in dialog or as a job.
   The field sits right below the URL; it appears when the descriptor of the entry repository cannot be read
   without it (or when it is filled). Enter the destination and press **Load** again: until then the other fields
   stay read-only.

What the kit does with it:

- `GIT_DEST` tests the destination with a read of the entry repository and stops with a clear message when it is
  missing, has the wrong type, does not reach github.com (SSL: STRUST, client `ANONYM`) or GitHub refuses it
  (HTTP 401/403/404: token invalid, expired or without access to the repository).
- `GIT_EXIT` creates abapGit's user exit `ZCL_ABAPGIT_USER_EXIT` in `$TMP` once (abapGit's own class API, not
  transported). The exit holds **no token and no destination**: a run of the kit with `P_GITDST` passes the
  destination and the private repositories of that run in its ABAP memory (ID `ZAIK_GIT_LOGIN`), and only these
  requests go through the destination. When no program has filled this memory ID in the session – abapGit's own
  screens included – the exit does nothing. The kit does not clear the memory ID at the end of its run: a program
  that calls the kit with `SUBMIT ... AND RETURN` and `P_GITDST` keeps the routing for its own later abapGit calls
  to these repositories in the same session. A run without a destination reads a private repository without login
  and stops with a clear row. abapGit calls exactly this class name, so there is one per system: a foreign exit
  is never changed – the warning names the `IMPORT ... FROM MEMORY ID 'ZAIK_GIT_LOGIN'` to add to its method
  `CREATE_HTTP_CLIENT`. Remove it by deleting the class (SE24).
- The installation descriptor of a private entry repository is not readable via `raw.githubusercontent.com`; the
  kit reads it through abapGit (and thus through the destination), or you pass it with `p_desc`.

**Check:** **Load** fills the repository rows and the fields become editable; the test run shows no `GIT_DEST`
row and no open `GIT_EXIT` row.

