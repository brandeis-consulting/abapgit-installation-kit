# Install a project

Everything beyond the [quickstart](../README.md#quickstart-install-a-project), for developers and administrators who
install, update or remove a project that ships an installation descriptor – for example the
[ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc).
One run of the kit brings your development system to the state the project describes, whatever state it is in
now: empty, half installed, an older version, or broken by an earlier attempt.

## Before you start

- An on-premise or private cloud ABAP system (0.3.0 Beta tested on the S/4HANA 2025 developer trial only; 2023 not tested in this beta).
- The [abapGit developer version](abapgit-developer-version.md), once per system.
- The kit: the abapGit repository `https://github.com/brandeis-consulting/abapgit-installation-kit` in the local
  package `$ZAIK` (report `ZAIK_INSTALL_AND_REPAIR` and its run log) – see the
  [quickstart](../README.md#quickstart-install-a-project). Its tools are listed in its own
  [descriptor](../installer/installation-descriptor.json): the kit itself in `$ZAIK` and the
  [ABAP Fiori Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer) in `$ZFAD`, local packages below
  `$TMP`, never transported. A run installs a missing tool by itself (`KIT_UPDATE`); newer versions come with
  [Update kit](#update-the-kit). The installed projects do not depend on the tools.
- A root package with the ABAP language version the project needs (its descriptor key `rootLanguageVersion`,
  default ABAP for Cloud Development). You create it and enter it on the screen; the kit never creates or changes it.
- Private repositories only: [one-time setup](private-repositories.md).
- Your user's authorizations – see [Authorizations of the installing user](#authorizations-of-the-installing-user).

### Authorizations of the installing user

The kit uses your user for every step; it gives you no authorization of its own.

- **Always (Fiori level Developer):** a developer key and what a developer needs to pull with abapGit into the
  project's packages – create, change and delete repository objects (`S_DEVELOP`) and record them in your
  workbench request (`S_TRANSPRT`). For the launchpad content the app deployer checks before its step: `S_DEVELOP`
  for object types `UIAD` and `UIAC` (activity `01` in the Standard ABAP package of `fioriAuthContent`, `06` for an
  uninstall) and, when the project has apps or job catalogs, `SUSK` (SU24 values, activity `02`, uninstall `06`).
- **Fiori level Basis** (role and business catalog): `S_USER_AGR` for the role – activities `02` and `64`, `01`
  when the role is new, `21` when a customizing request for roles is given; `06` for an uninstall.
- **Fiori level My user** (role assignment): `S_USER_AGR` activity `22` for the role and `S_USER_GRP` activity
  `22` or `02` for the user group of the user.

When the app deployer finds one of these missing, it skips that step and says which authorization is missing
(row `NO_AUTH`); everything else still runs. Ask your role administration for it, or let them run the step.

## Install, update or repair

On top of the screen is the block **abapGit Installation Kit** ([Update the kit](#update-the-kit)), below it the blocks
**Project**, **Mode**, **Execution** and **Fiori apps**. Once a project is installed, the list
[Installed projects](#installed-projects) is docked at the bottom of the screen. Every field has F1 help: what happens, whether it is critical, reversible and
transported.

1. **Project – Entry repository (GitHub):** e.g. `https://github.com/brandeis-consulting/abap-prc` (no default),
   then **Load** (or Enter). Until then, and again after the URL or the destination changed, the other fields are
   read-only and Execute is not offered. The kit reads the installation descriptor and shows one check box per
   repository with its state (installed with N objects / not installed). Required ones are always installed;
   installed optional ones are checked (an unchecked one stays as it is and is not updated); check the other
   optional ones you want (e.g. demos). For a private repository the field **Private repo: SM59 destination**
   appears below the URL when the descriptor cannot be read without it ([one-time setup](private-repositories.md)).
2. **Project – Root package (all below):** for a new installation, the root package you created. For an installed
   project the kit proposes the root it is installed below. The run stops before anything is changed when the
   root is empty or missing (`ROOT_MISSING`), has another language version (`ROOT_LANG`), or is local (`$...`)
   while a request is set (`ROOT_LOCAL`). Repository packages installed below another root are named with a
   warning (`ROOT_PARENTS`): a real run moves them below the chosen root.
3. **Mode:** **Install, update or repair**. An installation is a repair of an empty system, an update is a repair
   of an older version – it is always the same run.
4. **Execution – Record changes in request:** a workbench request (F4 lists your modifiable requests). Packages,
   pulls, activation, launchpad content and SU24 values all go into it, so a transport landscape gets the same
   state. A real run without a request stops when the project's packages record changes (`NO_REQUEST`).
5. **Fiori apps – deploy up to level:** **Developer** (catalog, launchpad app, SU24 values; default), **Basis**
   (also the role with the catalogs and a business catalog) or **My user** (also the role assigned to you). With
   Basis or My user, the field **Customizing request for roles** appears in a client that records customizing
   changes (SCC4): the role is client customizing, its changes go into that request – required there, otherwise
   the run stops (`NO_ROLE_REQ`). The business catalog stays local in this client (no request, repeat it in every
   client); the user assignment is user master data and is never transported.
6. **Test run – change nothing** (default; it only writes its [run log](#run-log)), F8. The list starts with a plan
   (repositories, catalogs, apps, job catalogs) and shows every step: what it would do, whether it is critical,
   reversible and transported.
7. **Run it:** choose one and press F8 again. The status bar shows each step.
   - **Run all steps – including critical ones:** no popups, all steps run.
   - **Run safe steps – critical ones wait for your click:** critical steps stay open and run with a click on
     their row. Critical are, for example, a pull that would overwrite objects changed in your system or move
     same-named objects from other packages (`REPO_TAKEOVER`, the row lists them), deletions, and changes to roles,
     business catalogs and user assignments.
   - In a system that was changed by hand, you can also run single steps with a click in the action column of
     the test run's list.

After a real run the screen offers a test run again: every real run is chosen on purpose. Update or repair later:
the same run again.

A dialog step has a time limit (often 10 minutes). If a long run hits it, start the kit again with the same
entries: the next run completes what the stopped one left (inactive objects, a repository not fully pulled) and
says so (`RUN_STALE`). Only one run of the kit is active per system: a second one stops at once (`KIT_RUNNING`).
A project with `references[]` runs the referenced project's kit run inside its own; that run is part of it and does
not stop. After a system restart the lock of a background run can outlive its job: when no open run's job is still
running, `KIT_RUNNING` says so – check the job in SM37 (**Check status**), delete the lock `E_TABLE`
`ZAIK_INSTALL_AND_REPAIR` in SM12 and start again. The kit never deletes the lock itself.

A pull stops before it starts, with a red row, when objects of the repository are locked in another open request
than yours (also objects deleted there, e.g. by an earlier uninstall): enter that request as `P_TRKORR`, or release
it in SE09.

The line **Last run** in the kit block shows the newest run of the kit in this client and its verdict (Enter
refreshes it); **Show result** opens its result list from the [run log](#run-log), also for a run in a background
job.

## Reading the result

- **First row** `PLAN_WHAT`: what the run installs or deletes, in one line – e.g. "Would install: repository Core,
  repository Tools, catalog ZABAP_PROCESSING_CENTER, launchpad app "Processing Center"", or for an uninstall
  "Would delete: 600 objects of Core, …, role ZABAP_PROCESSING_CENTER (+1 user assignment(s))". The plan rows below show each part; a part the run changes has
  no info icon.
- **Verdict** in the title and the summary row: **red** = at least one error (a failed step, a blocker that
  stopped the run, a run that did not complete), **yellow** = something waits for you (an open step, a critical
  step waiting for your go, or "start it again" when another run was active) or the run is done with warnings,
  **green** = nothing open, no warning. Title and
  summary start with **TEST RUN (nothing changed)** or **REAL RUN**, followed by the next action, e.g.
  `next - run again with "Run all steps" (2 step(s), 1 CRITICAL: delete launchpad content (api))`.
- **Numbers:** in the details of the summary row (click it): `Rows: 3 plan, 2 done, 0 open, …` counts every row of
  the run once (plan rows, steps by status, log rows).
- **Order:** the result first; then what needs attention (errors, warnings, open steps, the steps of the plan);
  then what is in place – repositories, apps, job catalogs, catalog, authorizations, launchpad –, unit tests, ATC
  and translations; then rows about the kit itself (`KIT_*`); the run details last.
- **Short list:** three or more rows of one topic that are all fine show as one row – click it for the full list.
  Translation files that were not imported are one row with the count per repository. Rows with something to do
  or to read always show on their own.
- **Colours:** green only where the run created, changed or fixed something; rows that were already as wanted
  stay neutral; yellow and red are findings.
- **Rows:** status, topic, object, finding, action, result. The technical category is in the layout and in the run
  log; Action and Result are hidden when no row has one, and the object is left out when it is only the root
  package. A click on a row shows all details below: the step and its risk, the result, what the step does, the
  object and the abapGit messages.
- **Not complete:** if a real run stops before everything is done, or repeats the same step without effect, the
  red row `NOT_FINISHED` says why – for a pull, the files that differ from GitHub and the likely cause.
- **Foreign objects:** an object outside the project that cannot be activated because it uses a missing object of
  the project gets its own warning row `ACT_FOREIGN` (object, package, missing entities).
- **Objects:** the details of the summary row count the objects below the root package before and after the run
  (`objects in ZROOT: 0 at start, 25 at end (+25)`). The run details at the end of the list name the descriptor
  source, the requests that were used – or why none was needed (test run, packages that record no changes, a
  client that records no customizing changes) –, the repositories and the row counts.
- **Checks:** after a real installation the kit runs the unit tests of every installed repository of the project –
  a pull of one can break the tests of another that uses it – and ATC of the repositories selected for the run. ATC
  uses the system default check variant (transaction ATC, Setup). If that is missing or broken, SAP's ATC API cannot
  run at all: the kit leaves ATC out with the row `ATC NOT VERIFIED`, which says how to fix the setting, and the
  run is yellow, not green.

## Installed projects

At the bottom of the screen the list **Installed projects** shows every project installed with the kit in this client:
the last real installation per entry repository in the [run log](#run-log), without the ones a later uninstall
removed and the ones whose root package is gone. Columns: project (the entry repository's name), state, entry
repository, root package, the installed version with the branch and commit it was installed from (e.g. `0.2.0 (main 1a2b3c4)`), the version on GitHub (descriptor key `version`, read once when
the screen opens, about 5 seconds at most for all projects) and the last real run. A private repository (SM59
destination) is not read for the list.

- A real run that a blocker stopped before any change (a row with prio 0, e.g. `NO_REQUEST`) does not decide the
  state; the state names it as "last … blocked". A run still running is not counted until it ends.
- The list is not shown in a job or a call without screen, and not before the first installation.

### Update an installed project

Double click a project (or click its name or URL): the screen gets the settings of its last installation – URL,
destination, root package, the optional repositories (installed ones stay checked), the Fiori level, and the
request if it is still open – in mode Install with a test run. The list runs nothing itself: check the test run,
then choose a real run and F8. A new project: enter its entry repository below and press **Load**; after its first
real installation it is in the list.

**Without the screen (scripts, an AI):** `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )` returns the same projects with
their settings (`REPO_URL`, `ROOT_PACKAGE`, `VERSION`, `GIT_DEST`, `REPOS`, `STAGE`, `TRKORR`, last run). The same
by SQL: rows of `ZAIK_RUN` with `TEST_RUN` empty, `RUN_MODE` `INSTALL` or `UNINSTALL` and an end time, newest
`STARTED_AT` per `REPO_URL`; a project counts as installed when that row is an installation, or an uninstall that
ended red; runs a blocker stopped (an item with `PRIO` 0) are skipped. To update one, call the kit with `SUBMIT`
and these values.

## Uninstall

The same report in mode **Uninstall**. The screen shows for every repository whether it is installed; installed
ones are checked. Uncheck what should stay: to remove only an optional part (e.g. the demos), check only that one.
A repository that depends on a removed one goes as well (row `UNINST_ADDED`). The Fiori and authorization content
of the project goes only with all its repositories. A real uninstall asks for confirmation first and names the number of objects it deletes.
A project whose installation descriptor says `"uninstallable": false` (for example the kit's own tools) has no
mode Uninstall.

- Removes the repositories in the reverse order of the installation, and before them what would be left behind:
  scheduled jobs that run their code and their application logs in this client, and the launchpad content the kit
  created (role and assignment too, unless you choose a lower Fiori level; the role deletion goes into the
  customizing request for roles).
- Authorization objects that a role or SU24 values outside the project still use stay (row `UNINST_AUTH`). The kit
  itself stays.
- Only the project goes: the repository packages and the packages the installation descriptor names (with the
  Fiori and authorization content). The root package, objects directly in it and other packages below it stay.
- The kit checks every selected repository first. If one of the following applies to any of them, it is an
  error and the uninstall deletes **nothing at all** – fix it, then start again:
  - **No request although packages record changes** (`NO_REQUEST`): enter a workbench request in "Record
    changes in request" – the uninstall records every deletion, like an installation.
  - **Objects locked in another user's request** (`UNINST_LOCKED`): release the request in SE09. Sort and
    compress a request with duplicate entries first.
  - **Packages on another transport route** (`UNINST_ROUTE`): use a request with the right target.
  - **Objects outside the project use it** (`UNINST_USED`: CDS select from, association or value help, ABAP
    types; also users of those users, up to three steps): uninstall the other project first, then this one; install
    them again in the reverse order. The list comes from SAP's where-used index: an object the index does not know
    is missing from it (rebuild the index with report `SAPRSEQB`). A
    deliberate go is only `S_GO = UNINST_USED` (SUBMIT or job). With that go the uninstall goes on and a warning row `UNINST_IGNORED` names every object
    outside the project that uses it: those objects break (they cannot be activated until the project is installed
    again). Use it only when you may not change them and will reinstall the project.
- **Objects locked in another request of your own** (`UNINST_COLLECT`, critical): the kit merges that request into
  your request (`P_TRKORR`) like SE09 Request/Task > Merge – only when it holds nothing outside the project.
- **A job of the project is running** (`UNINST_JOB_RUN`): the repository waits; start again when SM37 shows the
  job finished.
- A repository that is still installed at the end of an uninstall is an error (`NOT_FINISHED`).
- Jobs and logs of other clients and systems are not transported – uninstall there too.

## Update the kit

The first block of the selection screen, **abapGit Installation Kit**, shows the installed version and compares it
with GitHub when the screen opens (5 seconds at most), and again at F8:

- **GitHub: up to date** – nothing to do.
- **GitHub: not checked** – neither the direct download nor abapGit reached GitHub (offline, no SSL, a timeout); the
  status bar names the reason. The screen works as usual; **Update kit anyway** pulls the kit all the same.
- **GitHub: 0.3.0 – update first** (or **changed – update first** for a newer state of the same version, with the
  branch when it is not `main`): the kit is outdated and the rest of the screen is locked – only **Update kit**
  works. It pulls the kit's repository `$ZAIK` and its tools (`KIT_UPDATE`) and starts the kit again on the new
  version; a message says what happened (updated from X to Y, already up to date, or failed). If the update fails,
  the message names the reason and the screen stays locked; update by hand in abapGit (repository of package
  `$ZAIK`, Pull).

A run without the screen (job, SUBMIT) on an old version goes on and shows the warning `KIT_OUTDATED` (an outdated
tool: `KIT_UPDATE`) at the end of the list; only a missing tool (e.g. the app deployer on a new system) is
installed by the run itself.

**From the pasted 0.1 Beta** (its result list shows the version `1.0.0`): a report `ZAIK_INSTALL_AND_REPAIR`
pasted into `$TMP` updates itself the same way: its next run pulls `$ZAIK`, and abapGit moves the report from
`$TMP` into `$ZAIK`. Start it again afterwards.
[`installer/zaik_install_and_repair.abap`](../installer/zaik_install_and_repair.abap) stays a copy of
[`src/zaik_install_and_repair.prog.abap`](../src/zaik_install_and_repair.prog.abap) for these systems.

## Call without the screen (SUBMIT, job, AI)

The kit runs the same without SAP GUI: `SUBMIT zaik_install_and_repair ... AND RETURN` from your own code, as a
background job, or by an AI through ADT. Start with a test run, read the result, then the real run: `P_SAFE`
first; `P_FULL` only when the test run lists critical steps (`GO NEEDED`) you want to run – or give them one by one
in `S_GO`. The screen's questions do not stop such a call; they come back as rows (e.g. `NO_REQUEST`).

ADT can run unit tests, not reports: an AI can do the `SUBMIT` in the test method of a throwaway ABAP Unit test
class in `$TMP` (`RISK LEVEL DANGEROUS` – the real run changes the system – and `DURATION LONG`), pass the run id
out (e.g. in the message of `cl_abap_unit_assert=>fail( )`) or read `ZAIK_RUN` afterwards, and delete the class at
the end.

```abap
SUBMIT zaik_install_and_repair
  WITH p_url    = 'https://github.com/<owner>/<entry-repository>'
  WITH p_gitdst = 'GITHUB'                " private repositories only: SM59 destination (see the table)
  WITH p_all    = 'Z_MY_PROJECT_ALL'      " root package: required for a new installation
  WITH p_inst   = abap_true               " or p_uninst = abap_true
  WITH p_test   = abap_true               " test run; real run: p_test = space, p_safe = abap_true
  WITH p_safe   = abap_false
  WITH p_trkorr = 'A4HK900123'            " needed when the packages record changes
  WITH p_nodisp = abap_true               " no list (no GUI)
  AND RETURN.
DATA lv_run_id TYPE sysuuid_x16.
IMPORT run_id = lv_run_id FROM MEMORY ID 'ZAIK_INSTALL_AND_REPAIR'.
SELECT SINGLE verdict, summary FROM zaik_run WHERE run_id = @lv_run_id INTO @DATA(ls_run).
" verdict G fine, Y steps open, R errors; the rows: ZAIK_RUN_ITEM with the same RUN_ID
```

Read the result by `RUN_ID` (exported to memory ID `ZAIK_INSTALL_AND_REPAIR`, together with `ISSUES`), not by the
newest `STARTED_AT`: other users may run the kit at the same time. The installed projects and the settings of their
last installation: `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )` (see [Update an installed project](#update-an-installed-project)).

| Parameter | Screen | Meaning |
| --- | --- | --- |
| `P_URL` | Entry repository | GitHub URL of the repository with `installer/installation-descriptor.json` |
| `P_GITDST` | Private repo: SM59 destination | Only for private repositories: an SM59 destination of type G to `github.com` that holds the token. Find yours in SM59 or table `RFCDES` (`RFCTYPE = 'G'`, host `github.com`); the name differs per system |
| `P_ALL` | Root package | Required for a new installation – you choose it, the descriptor names none. Empty on a re-run or uninstall: the kit finds the root the project is installed below |
| `S_REPO` | Repositories | Names from the descriptor (`repositories[].name`); empty = the required ones (uninstall: all installed) |
| `P_INST` / `P_UNINST` | Mode | Install, update or repair / Uninstall |
| `P_TEST` | Test run | Changes nothing except the run log (default) |
| `P_SAFE` | Run safe steps | Real run: safe steps run, critical ones wait (`GO NEEDED`) |
| `P_FULL` | Run all steps | Real run including critical steps |
| `S_GO` | – | Categories of critical steps that get a go without `P_FULL`, e.g. `UNINST_USED` |
| `P_TRKORR` | Record changes in request | Workbench request; required when a package of the project tree records changes |
| `P_LPDEV` / `P_LPBAS` / `P_LPUSR` | Fiori apps up to level | Developer / … and Basis (role, business catalog) / … and the user's role assignment |
| `P_RLTRK` | Customizing request for roles | For the role steps (Basis, My user) when the client records customizing changes |
| `P_NODISP` | – | No list: for callers without GUI |
| `P_DESC` | – | The descriptor as JSON instead of reading it from GitHub |
| `P_VERIFY` | – | Unit tests and ATC after a real installation (default on) |
| `P_BRANCH` | – | A branch to test before it is merged: the descriptor is read from it, and every repository is registered and pulled on it where GitHub has it, else on `main`. An installed repository on another branch is switched only with a go (`REPO_BRANCH`, critical). Empty = `main`, which also brings a repository back from a branch |

## Regression run

`ZAIK_REGRESSION` installs, uninstalls or reinstalls (uninstall, then install) a whole project without dialog, as a
background job by default – for a sandbox check of your installation set, run by hand or scheduled. Parameters:
entry repository, request, SM59 destination, root package (`P_ALL`, required to install or reinstall), branch
(`P_BRANCH`, optional), mode, go
(`P_GO`), go for usages outside the project (`P_USEGO`, default off: passes `S_GO = UNINST_USED` to the kit), job.

- Test run is the default; a real mode needs the go `P_GO` and runs all steps, the critical ones included.
- Before a real mode it checks that no other run of the kit or of the regression run is active.
- A reinstall installs only after a green or yellow uninstall.
- Each kit run lands in the [run log](#run-log) with the regression run as parent (`PARENT_ID`); the job spool
  lists the verdicts.

Use it only on sandboxes and development systems you own: a real run changes and deletes the project's objects.

## Run log

Every run (also a test run) writes one row into `ZAIK_RUN` and one row per finding into `ZAIK_RUN_ITEM` – for a
look back, and for an AI that should explain a run. The kit writes them during the run (the head at the start, the
rows after every round): a run without `FINISHED_AT` that no longer runs stopped there.

| `ZAIK_RUN` field | Content |
| --- | --- |
| `RUN_ID`, `PARENT_ID` | ID of the run; the run of a caller it belongs to (e.g. `ZAIK_REGRESSION`) |
| `SYSTEM_ID`, `REPO_URL`, `RUN_MODE`, `STAGE`, `TEST_RUN` | system, entry repository, `INSTALL` / `UNINSTALL` / `KIT_UPDATE`, Fiori level, test run |
| `STARTED_AT`, `FINISHED_AT` | UTC time stamps |
| `VERDICT`, `ERRORS`, `WARNINGS`, `OPEN_STEPS`, `SUMMARY` | `G` nothing open, `Y` steps open, `R` errors; a `G` run with `WARNINGS` shows yellow in the list |
| `RUN_USER`, `JOB_NAME`, `JOB_COUNT`, `TRKORR` | who, which background job, which request |
| `ROOT_PACKAGE`, `REPOS`, `GIT_DEST`, `VERSION` | root package, the repository check boxes (`X`/`-`), the SM59 destination and the project's version: what **Installed projects** fills the screen with |

`SUMMARY` keeps 255 characters; the details (requests, repositories, descriptor source) are in the `ZAIK_RUN_ITEM`
row with `CATEGORY = 'SUMMARY_MORE'`.

`ZAIK_RUN_ITEM` holds the rows of the result list (`LINE_NO`, `PRIO`, `STATUS`, `KIND`, `CATEGORY`, `OBJECT`,
`OBJ_NAME`, `DEVCLASS`, `INFO`, `ACTION`, `RESULT_TEXT`, `RISK`, `DURATION_MS` = run time of an executed step); the
single abapGit messages of a pull or purge are saved there as rows `LOG_DETAIL`.

What the kit takes care of on the way: [problems the kit solves](problems-it-solves.md).
