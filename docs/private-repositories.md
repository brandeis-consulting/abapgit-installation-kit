# Private repositories

The standard case is a public repository: it needs no login and no setup. This page is for projects in
private GitHub repositories.

**abapGit asks for the login itself.** In a dialog run, abapGit shows its own login popup at the first access to a
private repository (GitHub user and a token as password) and keeps it for the session. The kit holds no token and
creates nothing in the system that would apply to other users.

1. **Token** on GitHub (Settings → Developer settings → Personal access tokens → Fine-grained tokens): resource
   owner = the owner of the repositories, repository access = only the repositories of the descriptor, permission
   *Contents: Read-only*, with an expiry date.
2. **Run the kit in dialog**, enter the entry repository and press **Load**. abapGit asks for the login once;
   enter your GitHub user and the token.

Limits:

- **Dialog runs only.** A background job has no login dialog: a private repository there stops with `REPO_ERROR`.
- The installation descriptor of a private entry repository is not readable via `raw.githubusercontent.com`; the
  kit reads it through abapGit (and thus with the login), or you pass it with `p_desc`.

**From kit 0.1:** kit 0.1 used an SM59 destination (`P_GITDST`) and created abapGit's user exit
`ZCL_ABAPGIT_USER_EXIT` in `$TMP`. That exit applies to every user of abapGit in the system, so 0.2 no longer
creates it and offers to delete it (`GIT_EXIT_DEL`, CRITICAL, only an exit the kit created – recognised by its
description). `P_GITDST` is no longer used (row `GIT_DEST_OLD`); the destination in SM59 can be deleted.
