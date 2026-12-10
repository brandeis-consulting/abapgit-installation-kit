# Install a project

Everything beyond the [quickstart](../README.md#quickstart-install-a-project), for developers and administrators who
install, update or remove a project that ships an installation descriptor – for example the
[ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc).
One run of the kit brings your development system to the state the project describes, whatever state it is in
now: empty, half installed, an older version, or broken by an earlier attempt.

## Before you start

- An on-premise or private cloud ABAP system (tested on S/4HANA 2023 and 2025).
- The [abapGit developer version](abapgit-developer-version.md), once per system.
- The kit: the abapGit repository `https://github.com/brandeis-consulting/abapgit-installation-kit` in the local
  package `$ZAIK` (report `ZAIK_INSTALL_AND_REPAIR` and its run log) – see the
  [quickstart](../README.md#quickstart-install-a-project). Nothing else: before every run the kit pulls its tools,
  listed in its own [descriptor](../installer/installation-descriptor.json), into local packages below `$TMP`
  (never transported): itself and its run log into `$ZAIK`, the
  [ABAP Fiori Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer) into `$ZAFD`. The installed
  projects do not depend on them.
- A root package with the ABAP language version the project's descriptor names. You choose it on the screen; when the
  project is installed, the screen proposes the one it is installed below. The kit never
  creates or changes it: if it is missing, has another language version or is local (`$...`) while a request is set,
  the run stops with a message and changes nothing.
- Private repositories only: [one-time setup](private-repositories.md).

## Install, update or repair

The screen has the blocks **Project**, **Mode**, **Execution** and **Fiori apps**. Every field has F1 help: what happens, whether it
is critical, reversible and transported.

1. **Project – Entry repository (GitHub):** e.g. `https://github.com/brandeis-consulting/abap-prc` (no default),
   then **Load** (or Enter). Until then, and again after the URL or the destination changed, all other fields
   are read-only and Execute is not offered. The kit reads the installation descriptor and shows one check box per
   repository with its state (installed, N objects / not installed):
   required ones are always installed; installed optional ones are checked (an unchecked one stays as it is and is
   not updated); check the other optional ones you want (e.g. demos). Back from the result list, the kit loads the
   URL again by itself. For a private repository
   the field **Private repo: SM59 destination** appears right below the URL when the descriptor cannot be read
   without it ([one-time setup](private-repositories.md)); for a public repository it stays hidden.
2. **Mode:** **Install, update or repair**. An installation is a repair of an empty system, an update is a repair
   of an older version – it is always the same run.
3. **Execution – Record changes in request:** a workbench request. Packages, pulls, activation, launchpad content
   and SU24 values all go into it, so a transport landscape gets the same state.
4. **Fiori apps – deploy up to level:** **Developer** (catalog, launchpad app, SU24 values; default), **Basis**
   (also the role with the catalogs and a business catalog) or **My user** (also the role assigned to you). With
   Basis or My user, the field **Customizing request for roles** appears: the role is client customizing, so its
   changes go into a customizing request – required when the client records customizing changes (SCC4), otherwise
   the run stops (`NO_ROLE_REQ`). The business catalog stays local in this client (no request, repeat it in every
   client); the user assignment is user master data and is never transported.
5. **Test run – change nothing** (default; it only writes its [run log](#run-log)), F8. The list starts with a plan (repositories, catalogs, apps, job
   catalogs) and shows every step: what it would do, whether it is critical, reversible and transported.
6. **Run it:** choose one and press F8 again. The status bar shows each step. A dialog step has a time limit
   (often 10 minutes): if a long run hits it, start the kit again with the same entries – the next run completes
   what the stopped one left (inactive objects, a repository not fully pulled) and says so in its list
   (`RUN_STALE`). The line **Last run** in the kit block shows the newest run and its verdict; **Show result** opens
   its result list from the [run log](#run-log).
   - **Run all steps – including critical ones:** no popups, all steps run.
   - **Run safe steps – critical ones wait for your click:** critical steps stay open and run with a click on
     their row. Critical are, for example, a pull that would overwrite objects changed in your system or move
     same-named objects from other packages (`REPO_TAKEOVER`, the finding lists them) and changes to roles and
     user assignments.
   - In a system that was changed by hand, you can also run single steps with a click in the action column of
     the test run's list.

After a real run the screen offers a test run again: every real run is chosen on purpose.

Update or repair later: the same run again.

## Reading the result

- **First row** `PLAN_WHAT`: what the run installs or deletes, in one line – e.g. "Would delete: 9 objects of UX test,
  launchpad app "UX Test Data", catalog ZABAP_UXT, business catalog ZBC_ABAP_UXT, role ZABAP_UXT (+1 user
  assignment(s))". The plan rows below show each part; a part the run changes has no icon.
- **Verdict** in the title and the summary row: **red** = at least one error (a failed step, a blocker that
  stopped the run, a run that did not complete), **yellow** = something waits for you (an open step, a critical
  step waiting for your go, or "start it again" when another run was active), **green** = nothing open. Light and
  numbers come from the same rows. Title and summary start with **TEST RUN (nothing changed)** or **REAL RUN**,
  followed by the next action, e.g. `next - run again with "Run all steps" (2 step(s), 1 CRITICAL: delete launchpad
  content (api))`.
- **Numbers:** in the details of the summary row (click it): `Rows: 3 plan, 2 done, 0 open, …` counts every row of
  the run once (plan rows, steps by status, log rows) – the run log keeps them all.
- **Order:** the result first; then what needs attention (errors, warnings, open steps, the steps of the plan);
  then what is in place – repositories, apps, job catalogs, catalog, authorizations, launchpad –, unit tests, ATC
  and translations; then rows about the kit itself (`KIT_*`); the run details last.
- **Short list:** three or more rows of one topic that are all fine (e.g. 20 × "the user has all authorizations")
  show as one row – click it for the full list. Translation files that were not imported are one row with the count
  per repository. Rows with something to do or to read always show on their own.
- **Colours:** green only where the run created, changed or fixed something; rows that were already as wanted
  stay neutral; yellow and red are findings.
- **Rows:** status, topic, object, finding, action, result. The technical category is in the layout and in the run
  log; Action and Result are hidden when no row has one, and the object is left out when it is only the root
  package. A click on a row shows all details below: the step and its risk, the result, what the step does, the
  object and the abapGit messages.
- **Not complete:** if a real run stops before everything is done, or repeats the same step without effect, the
  red row `NOT_FINISHED` says why – for a pull, the files that differ from GitHub and the likely cause.
- **Objects:** the details of the summary row count the objects of the project before and after the run
  (`objects in ZROOT: 0 at start, 25 at end (+25)`). The run details at the end of the list (one row each) name
  the descriptor source, the requests that were used – or why none was needed (test run, packages that record no
  changes, a client that records no customizing changes) –, the repositories and the row counts.
- **Checks:** after a real installation the kit runs the unit tests and ATC of every repository. ATC uses the
  system default check variant (transaction ATC, Setup). If that is missing or broken, SAP's ATC API cannot run at
  all: the kit leaves ATC out with a row that says how to fix the setting, instead of ending with a short dump.

### Update an installed project

On top of the screen the list **Installed projects** shows every project installed with the kit on this system (the
last real installation per entry repository in the [run log](#run-log), without the ones a later uninstall removed):
state, root package, the installed version, the version on GitHub (the descriptor key `version`, read once when the
screen opens) and the last real run. A private repository (SM59 destination) is not read for the list. Double click
a project (or click its URL): the screen gets the settings of its last installation – URL, destination, root
package, the optional repositories, the Fiori level, and the request if it is still open – in mode Install with a
test run. The list runs nothing itself: start the test run, then F8. A new project: enter its entry repository in
the field below and press **Load**; after its first real installation it is in the list. The list is not shown in
a job or a call without screen.

**Without the screen (scripts, an AI):** `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )` returns the same projects with
their settings (`REPO_URL`, `ROOT_PACKAGE`, `VERSION`, `GIT_DEST`, `REPOS`, `STAGE`, `TRKORR`, last run). The same
by SQL: rows of `ZAIK_RUN` with `TEST_RUN` empty, `RUN_MODE` `INSTALL` or `UNINSTALL` and an end time, newest
`STARTED_AT` per `REPO_URL`; a project counts as installed when that row is an installation, or an uninstall that
ended red. To update one, call the kit with `SUBMIT` and these values.

## Uninstall

The same report in mode **Uninstall**. The screen shows for every repository whether it is installed; installed
ones are checked. The required repositories are the project you chose: they are always removed (checked,
read-only); optional ones can be left out, and a repository that depends on a removed one goes as well (row
`UNINST_ADDED`). To remove only optional parts (e.g. the demos), uninstall them with their own repository URL, if
they have an installation descriptor. A real uninstall
asks for confirmation first and names the number of objects it deletes. A project whose installation descriptor says
`"uninstallable": false` (for example the kit's own tools) has no mode Uninstall.

- Removes the repositories in reverse order, and before them what would be left behind: scheduled jobs that run
  their code and their application logs in this client, and the launchpad content the kit created (role and
  assignment too, unless you choose a lower Fiori step; the role deletion goes into the customizing request for
  roles).
- Authorization objects that a role still uses stay (warning `UNINST_AUTH`). The kit itself stays.
- Only the project goes: the repository packages and the packages the installation descriptor names (with the
  Fiori and authorization content). The root package, objects directly in it and other packages below it stay –
  the root package is only the parent of the project's packages.
- The kit checks every selected repository first. If one of the following applies to any of them, it is an
  error and the uninstall deletes **nothing at all** – fix it, then start again:
  - **No request although packages record changes** (`NO_REQUEST`): enter a workbench request in "Record
    changes in request" – the uninstall records every deletion, like an installation.
  - **Objects locked in another user's request** (`UNINST_LOCKED`): release the request in SE09. Sort and
    compress a request with duplicate entries first.
  - **Packages on another transport route** (`UNINST_ROUTE`): use a request with the right target.
  - **Objects outside the project use it** (`UNINST_USED`: CDS select from, association or value help, ABAP
    types): uninstall the other product first, then this project; install them again in the reverse order. A
    deliberate go is only `S_GO = UNINST_USED` (SUBMIT or job).
- **Objects locked in another request of your own** (`UNINST_COLLECT`, critical): the kit merges that request into
  your request (`P_TRKORR`) like SE09 Request/Task > Merge – only when it holds nothing outside the project.
- A repository that is still installed at the end of an uninstall is an error (`NOT_FINISHED`).
- During an installation, an object outside the project that cannot be activated because it uses a missing
  object of the project gets its own warning row `ACT_FOREIGN` (object, package, missing entities).
- **A job of the project is running** (`UNINST_JOB_RUN`): start again when SM37 shows it finished.
- Jobs and logs of other clients and systems are not transported – uninstall there too.

## Update the kit

The first block of the selection screen, **abapGit Installation Kit**, shows the installed version and compares it
with GitHub when the screen opens (5 seconds at most):

- **GitHub: up to date** – nothing to do.
- **GitHub: not checked** – neither the direct download nor abapGit reached GitHub (offline, no SSL, a timeout); the
  status bar names the reason. The screen works as usual; **Update kit anyway** pulls the kit all the same.
- **GitHub: 0.3.0 – update first** (or **changed – update first** for a newer state of the same version, with the
  branch when it is not `main`): the kit is outdated and the rest of the screen is locked – only **Update kit**
  works. It pulls the kit's repository `$ZAIK` and its tools (`KIT_UPDATE`) and starts the kit again on the new
  version; a message says what happened (updated from X to Y, already up to date, or failed). If the update fails, a message names the reason and the screen stays locked; update by hand in abapGit
  (repository of package `$ZAIK`, Pull).

A run without the screen (job, SUBMIT) on an old version goes on and shows the warning `KIT_OUTDATED` at the end of
the list; only a missing tool (e.g. the app deployer on a new system) is installed by the run itself.

**From the pasted 0.1 Beta** (its result list shows `1.0.0`): a report `ZAIK_INSTALL_AND_REPAIR` pasted into `$TMP` updates itself the same way: its
next run pulls `$ZAIK`, and abapGit moves the report from `$TMP` into `$ZAIK`. Start it again afterwards.
[`installer/zaik_install_and_repair.abap`](../installer/zaik_install_and_repair.abap) stays a copy of
[`src/zaik_install_and_repair.prog.abap`](../src/zaik_install_and_repair.prog.abap) for these systems.

## Run log

Every run (also a test run) writes one row into `ZAIK_RUN` and one row per finding into `ZAIK_RUN_ITEM` – for a
look back, and for an AI that should explain a run. The kit writes them during the run (the head at the start, the
rows after every round): a run without `FINISHED_AT` that no longer runs stopped there.

| `ZAIK_RUN` field | Content |
| --- | --- |
| `RUN_ID` | ID of the run |
| `SYSTEM_ID`, `REPO_URL`, `RUN_MODE`, `STAGE`, `TEST_RUN` | system, entry repository, `INSTALL` / `UNINSTALL` / `KIT_UPDATE`, Fiori stage, test run |
| `STARTED_AT`, `FINISHED_AT` | UTC time stamps |
| `VERDICT`, `ERRORS`, `WARNINGS`, `OPEN_STEPS`, `SUMMARY` | `G` green, `Y` yellow, `R` red – as the summary row |
| `RUN_USER`, `JOB_NAME`, `JOB_COUNT`, `TRKORR` | who, which background job, which request |
| `ROOT_PACKAGE`, `REPOS`, `GIT_DEST`, `VERSION` | root package, the repository check boxes (`X`/`-`), the SM59 destination and the project's version: what **Installed projects** fills the screen with |

`ZAIK_RUN_ITEM` holds the rows of the result list (`PRIO`, `STATUS`, `CATEGORY`, object, `INFO`, `ACTION`,
`RESULT_TEXT`, `RISK`, `DURATION_MS` = run time of an executed step); the single abapGit messages of a pull or purge are saved there as rows `LOG_DETAIL`.

What the kit takes care of on the way: [problems the kit solves](problems-it-solves.md).
