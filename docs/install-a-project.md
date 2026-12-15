# Install a project

For developers who install, update, repair or remove a project that ships an installation descriptor – for example
the [ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc). One run of the kit brings your
development system to the state the project describes, whatever state it is in now: empty, half installed, an
older version, or broken by an earlier attempt.

## Before you start

- An on-premise or private cloud ABAP system. 0.3.0 Beta is tested on the SAP ABAP Platform 2025 developer trial
  only.
- The [abapGit developer version](abapgit-developer-version.md), once per system.
- The kit in the local package `$ZAIK` – see the [quickstart](../README.md#quickstart-install-a-project). It
  installs its helper, the [ABAP Fiori Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer), by
  itself.
- A root package with the ABAP language version the project needs (default ABAP for Cloud Development). You
  create it; the kit never changes it.
- A workbench request, if the root package records changes.
- Private repositories only: [one-time setup](private-repositories.md).

### Authorizations of the installing user

The kit is a helper: you run it with your own user and the authorizations a developer of the project has anyway.
It has no role of its own, and nobody has to grant new authorizations for it.

Before it changes anything, the kit and the app deployer check what they can and show what is missing as a red row
(`NO_AUTH_DEV`, `NO_AUTH`) that names the authorization. A real run then stops before any change; a test run shows
the row and goes on – so a test run tells you in advance. A launchpad step you may not run (the role, the role
assignment) is skipped, and the other steps run: hand that step to whoever does that work, who runs it on its own
with the [app deployer](https://github.com/brandeis-consulting/abap-fiori-deployer). Anything SAP checks only
while a step runs shows as a red row with SAP's message; transaction SU53 names what was missing.

## Install, update or repair

1. Start `ZAIK_INSTALL_AND_REPAIR` (transaction `SA38`).
2. **Entry repository (GitHub):** e.g. `https://github.com/brandeis-consulting/abap-prc`, then **Load**. The kit
   reads the project and shows one check box per repository with its state. Required ones are always installed;
   check the optional ones you want (e.g. demos).
3. **Root package:** the package you created. For an installed project the kit proposes it.
4. **Record changes in request:** your workbench request (F4 lists yours).
5. **Fiori apps up to level:** **Developer** (catalog, launchpad app, SU24 values), **Basis** (also the role) or
   **My user** (also the role assigned to you).
6. Press F8 with **Test run – change nothing** (the default). Read the result (below), above all the critical
   steps.
7. Choose **Run all steps** (critical ones included) or **Run safe steps** (critical ones wait for a click in their
   row) and press F8 again.

Installing, updating and repairing are the same run: an installation repairs an empty system, an update repairs an
older version. Every field has F1 help: what happens, whether it is critical, reversible and transported.

**Check that it worked:** the verdict of the real run says `all fine` or `done, N warning(s)`, and the project is
in **Installed projects** with state `up to date`. At level **My user** its launchpad app opens for you.

### Update an installed project

Once a project is installed, the list **Installed projects** is docked at the bottom of the screen: version
installed, version on GitHub, last real run. Double click a project: the screen gets the settings of its last
installation. Then test run and real run as above. A click on **Last real run** opens that run's result.

## Read the result

The result is a list. The first row is the verdict with the next action, coloured **red** (an error, or a blocker
stopped the run), **yellow** (something waits for you, or warnings) or **green** (nothing open). Then come the rows
that need attention, the plan (what the run installs or deletes), and what is in place – repositories, apps,
catalogs, unit tests, ATC, translations. Several fine rows of one kind show as one row.

Click a row for its details below the list: what the step does, whether it is critical, reversible and
transported. A click in the column **Action (click)** runs that single step after a confirmation.

**Critical steps** wait for your go: a pull that overwrites objects changed in your system (`REPO_TAKEOVER`), a
branch switch, a referenced project, a package move, a direct table change, roles and user assignments, a
repository's init class, and every uninstall step. Read them in the test run before you run them.

**Without your choice:** after a pull or an uninstall every real run clears the gateway cache of the whole system
and, after a launchpad change, the launchpad caches. No objects change; the first calls afterwards are slower.

## If a run stops

- **Time limit** of a dialog step: start the kit again with the same entries; it completes what is left
  (`RUN_STALE`).
- **Another run is active** (`KIT_RUNNING`): one run per system. Start again when it has ended. A lock left by a
  cancelled job: the row says so; check the job in SM37, then delete the lock in SM12 (table `RSTABLE`).
- **Objects locked in another request:** the row names it. Enter that request in **Record changes in request**,
  or release it.
- **Missing authorization:** the row names it – see [above](#authorizations-of-the-installing-user).
- **Not complete** (`NOT_FINISHED`): the row says why. Fix it and run again.

### What repair cannot fix – and when to uninstall

| Situation | What the kit does | What you do |
|---|---|---|
| Objects of the project lie outside the root package (e.g. left from an installation by hand) | Does not find, move or delete them | Move them into the project's package, or delete them; then run again |
| The project's packages hang below another root (`ROOT_PARENTS`) | Warns; a real run with a go moves them (`PKG_REPARENT`) | Choose their root (F4) to keep them where they are |
| abapGit holds the package for another repository (`REPO_FOREIGN`) | Leaves it alone | Remove that registration in abapGit ("Remove", the objects stay), run again |
| An object outside the project fails to activate (`ACT_FOREIGN`) | Warns: it stops the activation | Uninstall the other product first, install it again afterwards |
| Objects changed in the system since the last pull (`REPO_TAKEOVER`) | Overwrites them only with your go | Save the changes in Git first if you need them |

When several of these come together, or the state is unclear, uninstall and install again: run the uninstall as a
test run first and read what it would delete.

## Uninstall

The same report in mode **Uninstall**. Every installed repository is checked; uncheck what should stay (to remove
only the demos, check only them). Test run first, then the real run, which asks for a confirmation.

> **Not reversible.** The uninstall deletes the project's objects and packages, its launchpad content and SU24
> values, its scheduled jobs and application logs, and – at level Basis or My user – the role the app deployer
> created, with its user assignments. Your request records the deletions; release it only if they may go to the follow-on systems.

The kit stops before deleting anything when objects outside the project use the project, or when your user may not
delete everything – the row names it. Referenced projects stay unless you check **Also uninstall referenced
projects no other project uses**.

## Update the kit

The block **abapGit Installation Kit** at the top of the screen compares the kit with GitHub. When it says
**update first**, the rest of the screen is locked: press **Update kit**. If that fails, pull the repository of
package `$ZAIK` in abapGit.

## Good to know

- **Request:** packages, objects, launchpad content and SU24 values go into your request, so a transport landscape
  gets the same state. Not in a request: the caches, the business catalog, the user assignment, and the few direct
  table changes.
- **Projects that need another project** (`references[]`): the kit installs it too, in its own run, as a
  critical step.
- **Another branch:** a run from the screen installs every repository from the branch its descriptor names. To
  install from another branch, call the kit with `P_BRANCH` (below).
- **Who may start the kit:** the report has no authorization group. To limit it, give it a transaction or an
  authorization group – and check the group after every **Update kit**.

## For scripts and AI

The rest of this page is reference for calls without the screen.

### Call without the screen (SUBMIT, job, AI)

The kit runs the same without SAP GUI: `SUBMIT zaik_install_and_repair ... AND RETURN` from your own code or as a
background job. Start with a test run, read the result, then the real run: `P_SAFE` first; `P_FULL` only when the
test run lists critical steps (`N CRITICAL: …` in `SUMMARY`, `RISK` = `CRITICAL` in `ZAIK_RUN_ITEM`) you want to
run – or give them one by one in `S_GO`. The screen's questions do not stop such a call; they come back as rows (e.g.
`NO_REQUEST`).

```abap
SUBMIT zaik_install_and_repair
  WITH p_url    = 'https://github.com/<owner>/<entry-repository>'
  WITH p_gitdst = 'GIT_GENERAL'           " private repositories only: SM59 destination (see the table)
  WITH p_all    = 'Z_MY_PROJECT_ALL'      " root package: required for a new installation
  WITH p_inst   = abap_true               " uninstall: p_inst = space, p_uninst = abap_true
  WITH p_uninst = space
  WITH p_test   = abap_true               " test run; real run: p_test = space, p_safe = abap_true
  WITH p_safe   = space
  WITH p_full   = space
  WITH p_trkorr = 'DEVK900123'            " needed when the packages record changes
  WITH p_nodisp = abap_true               " no list (no GUI)
  AND RETURN.
DATA lv_run_id TYPE sysuuid_x16.
IMPORT run_id = lv_run_id FROM MEMORY ID 'ZAIK_INSTALL_AND_REPAIR'.
SELECT SINGLE verdict, summary FROM zaik_run WHERE run_id = @lv_run_id INTO @DATA(ls_run).
" verdict G fine, Y steps open or ATC not verified, R errors; the rows: ZAIK_RUN_ITEM with the same RUN_ID
```

`P_INST` / `P_UNINST`, `P_TEST` / `P_SAFE` / `P_FULL` and `P_LPDEV` / `P_LPBAS` / `P_LPUSR` are radio button
groups: pass every button of a group you set, exactly one of them `abap_true`.

Read the result by `RUN_ID` (exported to memory ID `ZAIK_INSTALL_AND_REPAIR`, together with `ISSUES`), not by the
newest `STARTED_AT`: another run may have started right after yours. The installed projects and the settings of
their last installation: `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )` (see
[Update an installed project](#update-an-installed-project)).

| Parameter | Screen | Meaning |
| --- | --- | --- |
| `P_URL` | Entry repository | GitHub URL of the repository with `installer/installation-descriptor.json` |
| `P_GITDST` | Private repo: SM59 destination | Only for private repositories: an SM59 destination of type G to `github.com` that holds the token. Find yours in SM59 or table `RFCDES` (`RFCTYPE = 'G'`, host `github.com`); the name differs per system |
| `P_ALL` | Root package | Required for a new installation – you choose it, the descriptor names none; never one of the project's own packages or a package below one (`ROOT_IN_DESC`, every mode). On a re-run or uninstall the root the project is installed below, or empty: the kit then finds that root itself (the screen proposes it) |
| `S_REPO` | Repositories | Names from the descriptor (`repositories[].name`, `references[].name`); empty = the required ones (uninstall: all installed) – for a `SUBMIT` from a dialog program only with `P_NODISP` = `abap_true`: without it the kit reads the screen's empty check boxes, and an uninstall removes no repository. An optional reference is installed only when `S_REPO` names it – the screen has no check box for it |
| `P_INST` / `P_UNINST` | Mode | Install, update or repair / Uninstall |
| `P_UNREF` | Also uninstall referenced projects no other project uses | Uninstall of the whole project only: also uninstalls each installed reference that no other installed project names, whose descriptor allows an uninstall and for whose root package you have `S_DEVELOP`, by its own child run (`UNINST_REF`, critical); see [Uninstall](#uninstall). Default off: references stay |
| `P_TEST` | Test run | Changes nothing except the run log (default) |
| `P_SAFE` | Run safe steps | Real run: safe steps run, critical ones wait (`GO NEEDED`) |
| `P_FULL` | Run all steps | Real run including critical steps, except `UNINST_USED` and `RELEASE_OBJ` |
| `S_GO` | – | Categories of critical steps that get a go without `P_FULL`; the only go for `UNINST_USED` and `RELEASE_OBJ`; `REPO_INITCLASS` also runs an init class that is not needed (not passed to the runs of referenced projects) |
| `P_INIT` | Run init classes | Default on: a real run that installs, pulls or takes over a repository – and every later real run until its class has run successfully since then – offers its init class (`initClass`) after the pulls as a critical step (`REPO_INITCLASS`: it runs with **Run all steps** or a click in a real run's result); off skips them for this run, also in the runs of referenced projects |
| `P_TRKORR` | Record changes in request | Workbench request; required when a package of the project tree records changes |
| `P_LPDEV` / `P_LPBAS` / `P_LPUSR` | Fiori apps up to level | Developer (default) / … and Basis (role, business catalog) / … and the user's role assignment – a radio button group: pass all three. Also for an uninstall: without `P_LPBAS` or `P_LPUSR` the role, its user assignments and the business catalog's references to the apps stay |
| `P_RLTRK` | Customizing request for roles | For the role steps (Basis, My user): required when the client records customizing changes; a request passed with `SUBMIT` or a job is used also when it does not (the screen then hides the field) |
| `P_NODISP` | – | No list: for callers without GUI |
| `P_DESC` | – | The descriptor as JSON instead of reading it from GitHub |
| `P_VERIFY` | – | Unit tests and ATC after a real installation (default on) |
| `P_BRANCH` | – | Install the project from another branch, e.g. to test a change before it is merged: the descriptor is read from it, and every repository is registered and pulled on it where GitHub has it, else on its branch in the descriptor (`repositories[].branch`, default `main`). An installed repository on another branch is switched only with a go (`REPO_BRANCH`, critical). Empty = the descriptor's branch, which also brings a repository back from another branch |

The report has further hidden parameters for the kit's own use (tool update, the app deployer's role, business
catalog and user, language version repairs, child runs) and for the object set of the checks (`S_ROOT`, `S_PREF`,
`P_TARGET`).
The report's source describes them (comments at their declarations, help texts in method `SHOW_HELP`). These
matter when you decide who may call the kit with `SUBMIT`:

- `S_ROOT` replaces the project's packages below the root by any packages of the system and all their
  subpackages: the object checks and their repairs – the critical direct table steps included – then run there.
  The kit's `S_DEVELOP` check stays the one for the root package (`P_ALL`).
- `S_PREF` (object names) and `P_TARGET` (target package) repair objects outside the root package. Empty `S_PREF`
  is the normal case: the kit fills it with the object names of the project's registered repositories (see the
  object checks under [critical steps](#install-update-or-repair)).
- `P_TPLAC` / `P_TPLNAC` and `P_FAC` / `P_FACNAC` override the descriptor's `templates` and `fioriAuthContent`:
  new packages then take software component and transport layer from the packages the caller names (and the
  `PKG_ATTR` check compares with them), and moved Fiori and authorization content goes there. `P_FAC` and
  `P_FACNAC` lie below the root package: the root itself or a package above it stops the run (`ROOT_IN_DESC`).
  An uninstall of the whole project deletes the `P_FAC` and `P_FACNAC` packages with their subpackages and
  objects – only the ones it is given. The kit does not store them: a project installed with other values than
  the descriptor's needs the same values for its uninstall; with empty ones the uninstall uses the descriptor's
  and leaves the other content packages in place. Never pass a package the content was not installed in.
- `P_USER` (default: the calling user) is the user the Fiori level **My user** assigns the role to; the app
  deployer checks `S_USER_GRP` for that user's group.
- `P_KITUPD` (default on), `P_KITURL` and `P_KITPKG` (default `$ZAIK`) control the kit's own update: which
  repository is pulled into which package. The kit's `S_DEVELOP` check does not cover it (it is for the root
  package only); only the checks of SAP and abapGit protect it. With `P_KITUPD` = space a run installs no missing
  tool.
- `P_LANGV` (default `5` = ABAP for Cloud Development) is the language version the critical `LANG_DASH` step
  writes directly into `DD02L` and `DDDDLSRC` (see the direct table changes above).
- `P_PARENT` (run id of a calling run) marks a child run, as for a referenced project (`REF_PROJECT`, `UNINST_REF`): a
  run of
  the same user whose parent run is still open in the run log (`ZAIK_RUN`) is not stopped by the
  one-run-per-system lock (`KIT_RUNNING`), so two runs of that user work on the system at once.

### Check a project on a sandbox (regression run)

`ZAIK_REGRESSION` installs, uninstalls or reinstalls (uninstall, then install) a whole project without dialog, as a
background job by default – for a sandbox check of your installation set, run by hand or scheduled. It selects
every repository and every reference of the descriptor, optional ones included. Parameters: entry repository,
request, SM59 destination, root package (`P_ALL`, required to install or reinstall), branch (`P_BRANCH`,
optional), mode, go (`P_GO`), go for usages outside the project (`P_USEGO`, default off: passes
`S_GO = UNINST_USED` to the kit), job.

- Test run is the default and tests an installation only – to see an uninstall first, run the kit's own test run
  in mode Uninstall. A real mode needs the go `P_GO` and runs all steps, the critical ones included – also
  `REPO_BRANCH`, `REF_PROJECT` and the init classes (`REPO_INITCLASS`, which a regression run cannot switch off);
  `UNINST_USED` only with `P_USEGO`, `RELEASE_OBJ` never.
- Before a real mode it checks that no other run of the kit or of the regression run is active in a background
  job; a run in dialog is stopped later by the kit's lock (`KIT_RUNNING`).
- A reinstall installs only after a green or yellow uninstall.
- It passes no Fiori level, so the kit runs at level **Developer**, also for an uninstall: a role (with its user
  assignments) and the business catalog's references to the project's apps from an earlier installation at level
  Basis or My user stay. Remove them with a run of the kit in mode Uninstall at level **My user**.
- It does not pass `P_UNREF`: its uninstall keeps the referenced projects.
- It does not update the kit and installs no missing tool (it calls the kit with `P_KITUPD` = space): on a new
  system run **Update kit** or one normal run of the kit first, so that the app deployer is in `$ZFAD` –
  otherwise a project with apps gets no launchpad content and SU24 values, and the warning row `DEPLOYER` says
  the app deployer is missing.
- Each kit run lands in the [run log](#read-the-run-log) with the regression run as parent (`PARENT_ID`); the job
  spool lists the verdicts.

Use it only on sandboxes and development systems you own: a real run changes and deletes the project's objects.
`ZAIK_REGRESSION` comes with the kit into every system and has no check of its own beyond the kit's: limit who
may start it as for the kit ([Authorizations](#authorizations-of-the-installing-user)).

### Read the run log

Every run (also a test run) writes one row into `ZAIK_RUN` and one row per finding into `ZAIK_RUN_ITEM` – for a
look back, and for an AI that should explain a run. The kit writes them during the run (the head at the start, the
rows after every round): a run without `FINISHED_AT` that no longer runs stopped there.

| `ZAIK_RUN` field | Content |
| --- | --- |
| `RUN_ID`, `PARENT_ID` | ID of the run; the run of a caller it belongs to (e.g. `ZAIK_REGRESSION`, or the run that installed or uninstalled a referenced project) |
| `SYSTEM_ID`, `REPO_URL`, `RUN_MODE`, `STAGE`, `TEST_RUN` | system, entry repository, `INSTALL` / `UNINSTALL` / `KIT_UPDATE`, Fiori level, test run |
| `STARTED_AT`, `FINISHED_AT` | UTC time stamps |
| `VERDICT`, `ERRORS`, `WARNINGS`, `OPEN_STEPS`, `SUMMARY` | `G` nothing open, `Y` steps open or ATC not verified (`VERIFY_ATC`), `R` errors; a `G` run with `WARNINGS` shows yellow on the screen (the result row) |
| `RUN_USER`, `JOB_NAME`, `JOB_COUNT`, `TRKORR` | who, which background job, which request |
| `ROOT_PACKAGE`, `REPOS`, `GIT_DEST`, `VERSION` | root package, the repository check boxes (`X`/`-`), the SM59 destination and the project's version: what **Installed projects** fills the screen with |
| `BRANCH`, `COMMIT_SHA` | branch and commit of the entry repository the descriptor was read from; `BRANCH` keeps 60 characters (`P_BRANCH` takes 100), a longer name is cut here and in **Installed projects** |

`SUMMARY` keeps 255 characters; the details (requests, repositories, descriptor source) are in the `ZAIK_RUN_ITEM`
row with `CATEGORY = 'SUMMARY_MORE'`.

`ZAIK_RUN_ITEM` holds the rows of the result (`LINE_NO`, `PRIO`, `STATUS` = `TESTED`, `OPEN`, `DONE`, `OK`,
`ERROR`, `WARNING`, `HINT` or `SUMMARY`, `KIND`, `CATEGORY`, `OBJECT`,
`OBJ_NAME`, `DEVCLASS`, `INFO`, `ACTION`, `RESULT_TEXT`, `RISK`, `DURATION_MS` = run time of an executed step); the
single abapGit messages of a pull or purge and the files that still differ after a pull (`REPO_DIFFSTAYS`) are
saved there as rows `LOG_DETAIL`.

The run log holds SAP user names: the user that started each run (`RUN_USER`) and, in the row texts (`INFO`,
`RESULT_TEXT`), other users – owners of requests that lock objects, the holder of the kit's lock, the user checked
for or given the role. **Last run** shows the newest run in the client to every user of the screen. SAP user names
are personal data: how long you keep them is your decision. The kit keeps the rows and deletes none and has no
function to delete them. To remove old runs, delete their rows from `ZAIK_RUN` and `ZAIK_RUN_ITEM` by `RUN_ID`
with your own program; uninstalling the kit (abapGit, repository of package `$ZAIK`) removes the tables with all
their rows.

What the kit takes care of on the way: [problems the kit solves](problems-it-solves.md).
