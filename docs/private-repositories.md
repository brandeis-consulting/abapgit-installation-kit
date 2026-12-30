# Private repositories

For developers who install a project from private GitHub repositories. A public repository needs no login and
nothing of this page.

Private repositories go through an **SM59 destination** that holds the GitHub token in the SAP secure store. The
kit never shows, stores or logs the token.

**Who does what:** steps 1 and 2 need the owner of the repositories and somebody who may maintain SM59; steps 3 and 4
are yours. You need `S_ICF` for the destination if it is protected.

## Protect the token

Whoever may use the destination can act with the token. So:

- **Limit who may use the destination:** SM59, *Logon & Security* → *Authorization for Destination*. SAP checks
  that value with `S_ICF`, fields `ICF_FIELD` = `DEST` and `ICF_VALUE` = the value. **Empty means no check:** every
  user who can run a program with this destination can use the token.
- **Give the token read access to these repositories only,** with an expiry date (step 1).
- **Prefer a GitHub account for the system** (machine user) or a token owned by your organization over a personal
  one: everyone who may use the destination acts as that user on GitHub.
- **Revoke the token on GitHub** when it leaked or is no longer needed, and delete the
  destination. Deleting the destination or uninstalling the kit does not revoke the token.

## Set up once per system

1. **Token** on GitHub (Settings → Developer settings → Personal access tokens → Fine-grained tokens): resource
   owner = the owner of the repositories, repository access = only the entry repository and the repositories of its
   descriptor, permission *Contents: Read-only*, with an expiry date.
2. **Destination** in SM59: type **G** (HTTP connection to external server), e.g. `GIT_GENERAL`.
   - Technical settings: host `github.com`, service no. `443`, path prefix empty.
   - Logon & security: basic authentication, user = the GitHub user of the token, password = the token. Status of
     secure protocol: SSL **active**, SSL certificate `ANONYM` (as for abapGit).
   - The connection test should answer HTTP 200 (or 301). It does not check the token; the first
     run of the kit does (row `GIT_DEST`).
3. **Create abapGit's user exit** – only if the class `ZCL_ABAPGIT_USER_EXIT` does not exist yet (look in SE24). You have an exit of your own? Skip this step and see
   [what your exit must do](#what-the-kit-does-with-the-destination).
   Without it abapGit reads a private repository without the destination, so **Load** cannot read the descriptor
   and the screen starts no run.

   Call the kit once from a small program of your own:

   ```abap
   SUBMIT zaik_install_and_repair
     WITH p_url    = 'https://github.com/<owner>/<entry-repository>'
     WITH p_gitdst = 'GIT_GENERAL'         " your SM59 destination: must be filled
     WITH p_all    = 'Z_MY_PROJECT_ALL'    " root package
     WITH p_trkorr = 'DEVK900123'          " needed when the root package records changes
     WITH p_inst   = abap_true
     WITH p_uninst = space
     WITH p_test   = space
     WITH p_safe   = abap_true             " safe steps only
     WITH p_full   = space
     WITH p_nodisp = abap_true
     AND RETURN.
   ```

   The kit creates the exit in `$TMP` and stops with the yellow row `GIT_RESTART` (screen: **Last run**); nothing else
   is changed. If the kit's exit already exists, this call starts the installation with its
   safe steps instead.

   Without a program: `ZAIK_REGRESSION` (SA38) with entry repository, request, **Git destination**, root package,
   **Install** and the go (`P_GO`). **Only if the class does not exist and the destination is filled:** otherwise this
   installs the whole project, optional repositories included, with all critical steps. It runs as a background
   job: wait until it has ended (SM37); its spool shows the result.

   Then open a new session (`/n`): abapGit looks for its exit only once per session.
4. **Run the kit** with the destination in **Private repo: SM59 destination** (`P_GITDST`), in dialog or as a job.
   The field appears below the URL when the descriptor cannot be read without it. Enter the destination, press
   **Load** again, and **start with a test run**.

**Check:** **Load** fills the repository rows and the fields become editable; the test run shows no `GIT_DEST`
row and no open `GIT_EXIT` row. With an exit of your own, the warning `GIT_EXIT` always appears.

**Projects that reference other projects**
([`references`](make-your-project-installable.md#use-another-project-references)), limits:

- **A project with private repositories references another one:** the kit uses the same destination for both. If the
  other project is private too, the token needs read access to its repositories; otherwise its run stops with
  `GIT_DEST`. A complete installation of such a project has not been tested yet: start with a test run.
- **A public project references a private one:** install the private one first with its own entry repository and this
  destination, **below the same root package**; otherwise the run of the other project can move its packages.
  Then run the public project by `SUBMIT` with `P_GITDST`: the screen does not show the field for a public project, and
  without it the row `REF_PROJECT` is red. Uninstall the private one with its own entry repository.

## What the kit does with the destination

- **It tests it** and stops with the row `GIT_DEST` when the destination is missing, has the wrong type, does not
  reach github.com (SSL: STRUST, client `ANONYM`, [root certificate](abapgit-developer-version.md)) or GitHub
  refuses it (HTTP 401/403/404: token invalid, expired or without access to the repository).
- **The exit holds no token and no destination.** A run with `P_GITDST` passes both in ABAP memory (ID
  `ZAIK_GIT_LOGIN`): the destination and the private repositories of that run. Only these requests use the destination.
  After the first one abapGit keeps the login in memory for all requests to github.com until the run ends, also those to
  public repositories; abapGit's own screens are not affected. To remove the exit, delete the class in SE24.
- **The kit does not clear the memory ID:** a program that calls it with `SUBMIT ... AND RETURN` and `P_GITDST` keeps
  the routing for its own later abapGit calls to these repositories in the same session.
- **A system has only one such exit, and the kit never changes one you wrote yourself.** For private repositories, the
  method `CREATE_HTTP_CLIENT` of your exit must read the destination and the repositories of the run from the ABAP
  memory; F1 on the destination field shows the `IMPORT` statement. Every run with a destination then shows the
  warning `GIT_EXIT`. If your exit does not use the destination, the run ends red (`NO_DESCRIPTOR`).
- **The exit of kit 0.1** stops the run: delete it in SE24 and do step 3 again.
