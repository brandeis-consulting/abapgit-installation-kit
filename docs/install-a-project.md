# Install a project

For developers who install, update, repair or remove a project that ships an installation descriptor – for example
the [ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc). One run installs the project, updates
it, or repairs what an earlier attempt left. What it cannot repair:
[What repair cannot fix](#what-repair-cannot-fix--and-when-to-uninstall).

On the screen: [before you start](#before-you-start) · [install, update or repair](#install-update-or-repair) ·
[read the result](#read-the-result) · [what a run changes](#what-a-run-changes) ·
[if a run stops](#if-a-run-stops) · [uninstall](#uninstall) · [update the kit](#update-the-kit).
By job, program or AI: [for scripts and AI](#for-scripts-and-ai).

## Before you start

- **Install only projects whose source you trust.** The kit does not check what a project's code does. The code,
  roles and SU24 values of all its repositories and references come into your system, and a class of the project can
  run with your user (`REPO_INITCLASS`).
- An on-premise or private cloud ABAP **development or sandbox system**; which releases are tested:
  [limitations](../README.md#limitations). The kit does not check what kind of system it runs in.
- The [abapGit developer version](abapgit-developer-version.md), once per system.
- The kit in the local package `$ZAIK` – see the [quickstart](../README.md#quickstart-install-a-project). It
  installs its helper, the [ABAP Fiori Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer)
  ("app deployer", local package `$ZFAD`), by itself.
- A root package with the ABAP language version the project needs (default ABAP for Cloud Development). You
  create it; the kit never changes it and creates the project's packages below it. Keep your own packages elsewhere:
  **an uninstall also deletes a package you put below one of the project's packages, with its objects and data.**
- A workbench request, if the root package records changes.
- Private repositories only: [one-time setup](private-repositories.md).

### Authorizations of the installing user

You run the kit with your own user. It needs the normal developer authorizations for the project: create, change,
activate and delete all its object types, and work with transport requests. The kit checks these **in addition**:

| For | Authorization | Without it |
| --- | --- | --- |
| Every real run and every click on a step | `S_DEVELOP`: `OBJTYPE` = `DEVC`, `DEVCLASS` and `OBJNAME` = the root package, `ACTVT` = `02` | The run stops before any change |
| Update and repair | `S_DEVELOP`: `OBJTYPE` = the object types of the project, `ACTVT` = `03`, any package and object name | That repository is not compared and not pulled, those that depend on it wait; the other steps run |
| Uninstall, and every step that changes SAP tables directly | `S_TABU_DIS`: `ACTVT` = `02`, `DICBERCLS` = `STRW` and `&NC&` (standard values; the groups of the tables `TADIR`, `DD02L` and `DDDDLSRC` in your system are in `TDDAT`) | The uninstall stops before any change; in an installation that step does not run |
| Uninstall, as far as the project has such objects | ICF services: `S_ICF_ADM` with `ICF_TYPE` = `NODE`, `ACTVT` = `06`<br>Service bindings: `S_GW_OP` with `GW_OPAREA` = `SUPPORT`, `ACTVT` = `06`<br>Classes, interfaces, programs: `S_ABPLNGVS` with `ACTVT` = `02` and `06`, `ABP_LNG_VS` = `5` (ABAP Cloud) and blank (Standard ABAP) | The uninstall stops before any change |
| Launchpad apps and SU24 values (every Fiori level) | `S_DEVELOP`: `OBJTYPE` = `UIAC` and `UIAD`, `DEVCLASS` = the project's package for this content (`fioriAuthContent.NAC`; uninstall: any), `ACTVT` = `01` (uninstall `06`); `OBJTYPE` = `SUSK`, `ACTVT` = `02` (uninstall `06`)<br>`S_WDR_ADM` with `ACTVT` = `02`, or `S_DEVELOP`: `OBJTYPE` = `WDCC`, `ACTVT` = `02` | Installation: that step is skipped, the others run (`NO_AUTH`). Uninstall: stops before any change (`NO_AUTH_DEV`) |
| Role and business catalog (level **Basis**) | `S_USER_AGR` for the role: `ACTVT` = `02` and `64`; `01` if it is new; `21` with a customizing request; uninstall of the whole project `06`<br>Business catalog: as in the row above, `ACTVT` = `02` and `03` | as above |
| Role assignment to you (level **My user**, includes Basis) | `S_USER_AGR` and `S_USER_SAS` for the role, `ACTVT` = `22`<br>`S_USER_GRP` for your user group, `ACTVT` = `22` or `02`<br>`S_TCODE` = `PFUD` | as above |
| Private repositories, if the SM59 destination is protected | `S_ICF`: `ICF_FIELD` = `DEST`, `ICF_VALUE` = the value in the destination | The repository cannot be read |

`S_TABU_DIS` allows changes to all tables of these groups: grant it in the development system only, for as long
as you need it.

**Make a test run with the user, the mode and the Fiori level of the real run.** It names what is missing: a red row
`NO_AUTH_DEV`, or for a launchpad step the hint row `NO_AUTH`. Two limits:

- **On a first installation** it cannot check launchpad, role and role assignment: the apps come with the pull.
  Install at level **Developer** first and make a test run at level **Basis** or **My user** then.
- What SAP checks only while a step runs shows as a red row with SAP's message; transaction SU53 names what was
  missing.

A launchpad step you may not run you hand to whoever maintains roles: they run it with the app deployer.

## Install, update or repair

1. Start `ZAIK_INSTALL_AND_REPAIR` (transaction `SA38`).
2. **Entry repository (GitHub):** the repository that holds the project's descriptor, e.g.
   `https://github.com/brandeis-consulting/abap-prc`, then **Load**. The kit shows one check box per repository with
   its state. Required ones are always installed; check the optional ones you want (e.g. demos). An installed
   repository you uncheck stays as it is and is not updated.
3. **Root package:** the package you created. For an installed project the kit proposes it.
4. **Record changes in request:** your workbench request (F4 lists yours).
5. **Fiori apps: deploy up to level**
   - **Developer** (default): catalog, launchpad app, SU24 values. No role, so nobody sees a new tile yet.
   - **Basis:** also the role with the project's apps and job catalogs, and the business catalog.
   - **My user:** also the role assigned to you, so you can open the apps.

   For Basis and My user also enter the **Customizing request for roles** when the screen shows the field.
6. Press F8 with **Test run – change nothing** (the default). Read the result (below), above all the critical
   steps.
7. Choose **Run all steps** (critical ones included) or **Run safe steps** (critical ones wait for a click in their
   row) and press F8 again.

Installing, updating and repairing are the same run: the kit compares the system with the project and does what is
missing. Every field has F1 help.

**Check that it worked:** the verdict of the real run says `all fine` or `done, N warning(s)`, and the project is
in **Installed projects** with state `up to date`. At level **My user** its launchpad app opens for you.

### Update an installed project

**Installed projects** at the bottom of the screen lists every project the kit installed, with its version and the
one on GitHub. Double click a project: the screen gets the settings of its last installation. Then test run and real
run as above. A click on **Last real run** opens that run's result.

**Objects deleted on GitHub:** the update names them (`REPO_TAKEOVER`, critical) and deletes them only with your go. A
table that holds data stays; the run is then yellow, and the row `REPO_DATALOSS` says what to do. Objects you created
in the project's packages stay, too – but an uninstall deletes them.
Known limit: the kit knows only objects that a pull created or changed. An object that was already in the system and
identical when abapGit registered the repository is not named and stays.

**SU24 values:** an update adds missing objects and values and does not change or remove yours. A value you deleted on
purpose is added again. The row `SU24_DIFFERS` names other differences; a click opens SU24.

## Read the result

Start with the verdict in the part **Result**:

- **Red:** an error, or a blocker stopped the run. Do what the first error row says, then run again.
- **Yellow:** steps are open, or there are warnings. Normal after a test run: the planned steps have not run yet.
  After a real run, read the open steps and warnings below the verdict.
- **Green:** nothing to do.

Click a row for its details. A click in the column **Action (click)** runs that single step after a confirmation –
**for real, also in the list of a test run.** An earlier run (**Show result**, **Last real run**) is for reading and
offers no step to run.

**An app is installed, but its tile is missing** (`LP_APP_HIDDEN`): level **Developer** changes neither the business
catalog nor the role. Run again with level **Basis**, or send the row to your role administration.

**An app is not created** (`LP_APP_WAITING`): its BSP application is not in the system. If it does not come from a
repository of the project, deploy it and run again. Otherwise tell the maintainer of the project: the descriptor names
another BSP application than the repository delivers.

## What a run changes

**A test run** changes nothing except the [run log](#read-the-run-log). It lists the steps possible now; later rounds
of the real run can bring more, critical ones too – e.g. the role after the first pull, or the packages of an
uninstall.

**A real run** uses official APIs where SAP has one and records in your request: packages, objects, launchpad
content and SU24 values – so a transport landscape gets the same state. Not in a request, and named in the row:
the caches, the business catalog, the user assignment, scheduled jobs, application logs and the few direct table
changes. The role is in the **Customizing request for roles**.

**Critical steps** run only with your go – **Run all steps**, or a click in their row:

- a pull that overwrites objects changed in your system, deletes objects that came with a pull and are gone on
  GitHub, discards inactive versions (also of other users), or takes same-named objects from other packages
  (`REPO_TAKEOVER`)
- a branch switch (`REPO_BRANCH`), a referenced project with all its steps (`REF_PROJECT`)
- a package move (`PKG_REPARENT`), the deletion of an empty package (`PKG_OBSOLETE`)
- a direct change of SAP tables where SAP has no API
- the role, the business catalog and the user assignment
- a class of the project that runs after the installation with your user (`REPO_INITCLASS`): what it changes is
  up to the class, and in a request only if the class records it there
- every step of an uninstall

Two steps need more than that, the go [`S_GO`](#call-without-the-screen-submit-job-ai) of a call without the screen:
deleting the content of a package for another release (`RELEASE_OBJ`), and an uninstall although objects outside the
project use it (`UNINST_USED`).

Read the critical steps in the test run first. If the pull after a branch switch would overwrite objects, the run
lists them and stops. Save the changes you need in Git: the next run with **Run all steps** overwrites them.

**Safe steps** are all others. "Safe" means only that they are not in the list above; it is no promise. They also
clean up and install:

- they remove directory and worklist entries of objects that no longer exist – also outside the root package, by the
  project's object names;
- they delete empty subpackages that record changes below a repository package that does not, because these keep
  abapGit from registering the repository. Only when each of them can go: none holds an object, and none is, or lies
  above or below, a package that is not the project's. The test run names them;
- they install a missing tool of the kit from GitHub (`KIT_UPDATE`); on a system that had kit 0.2 this uninstalls
  the app deployer's old package `$ZAFD`.

**Caches:** a real run that pulls or uninstalls clears the gateway cache of the whole system and recalculates the UI5
app index of the project's apps; after a launchpad change it also clears the launchpad caches of all users in all
clients. You cannot leave this out; the first calls afterwards are slower. Without the authorization for gateway
cache or app index the run ends red with the row `GW_CACHE`, which says what to run; the pull or uninstall itself is
done. For the launchpad caches it is a warning.

## If a run stops

| Row or situation | What you do |
| --- | --- |
| Time limit of a dialog step (`RUN_STALE` in the next run) | Start the kit again with the same entries; it completes what is left |
| Another run is active (`KIT_RUNNING`) | One run per system: start again when it has ended. A lock left by a cancelled job: check the job in SM37, then delete the lock in SM12 (table `RSTABLE`) |
| Objects locked in another request | Your request: enter it in **Record changes in request**, or release it. Somebody else's: ask the owner |
| Missing authorization (`NO_AUTH_DEV`, `NO_AUTH`) | See [authorizations](#authorizations-of-the-installing-user) |
| The connection to GitHub failed | Run again. If the message stays: check the network, the proxy and the [certificate](abapgit-developer-version.md) |
| Not complete (`NOT_FINISHED`) | The row says why. Fix it and run again |
| Root package missing (`ROOT_MISSING`), with another language version (`ROOT_LANG`), or local together with a request (`ROOT_LOCAL`) | Create or choose a fitting root package |
| Root package is a package of the project or lies below one (`ROOT_IN_DESC`; also stops an uninstall) | Enter the package above the project's packages. For an installed project you can leave the field empty: the kit finds the root |
| abapGit holds the root package for another repository (`REPO_FOREIGN`) | Remove that registration in abapGit (*Remove*, **not** *Uninstall*: the objects stay) and run again; a new installation can also take another root package. If abapGit could not say who holds it: just run again |

### What repair cannot fix – and when to uninstall

| Situation | What the kit does | What you do |
| --- | --- | --- |
| Objects of the project lie outside the root package (e.g. left from an installation by hand) | Does not look for them. A pull takes same-named objects from other packages, only with your go (`REPO_TAKEOVER`) | Move them into the project's package, or delete them; then run again |
| The project's packages hang below another root (`ROOT_PARENTS`) | Warns; a real run with a go moves them (`PKG_REPARENT`) | Choose their root (F4) to keep them where they are |
| abapGit holds a package of the project for another repository (`REPO_FOREIGN`) | Leaves it alone | Remove that registration in abapGit (*Remove*, **not** *Uninstall*), run again |
| An object outside the project fails to activate (`ACT_FOREIGN`) | Warns: it stops the activation | Repair that object. Or uninstall the product it belongs to and install it again afterwards – **that deletes the data of its tables** |
| A table would lose a field or get a type that does not hold its values (`REPO_DATALOSS`) | Leaves the table out and pulls the rest | Save the data, then do what the row says |

Last resort: uninstall and install again. **This deletes all data in the project's tables.** Save the data, run the
[uninstall](#uninstall) as a test run and read what it would delete.

## Uninstall

> **Not reversible.** The uninstall deletes the project's objects and packages **with all data in its tables**, its
> launchpad content, all SU24 values of its applications (your own additions included), its scheduled jobs and its
> application logs in this client. A package of your own below one of the project's packages goes as well. Save the
> data you still need first.

1. Start the kit in mode **Uninstall**. Every installed repository is checked; uncheck what should stay (to remove
   only the demos, check only them). **A repository that depends on a checked one is deleted too, even if you
   unchecked it.**
2. Test run: it names the repositories that go.
3. **Run all steps**, F8, and confirm. Every uninstall step is critical: with **Run safe steps** nothing is deleted.

What stays, and what you decide:

- **Role, user assignments and business catalog** change only at level **Basis** or **My user** (the screen's default
  for an uninstall). A role the app deployer created goes with its user assignments when the whole project goes;
  otherwise it stays and loses the entries of the removed part. Any other role only loses the project's entries – and
  at **My user**, with the whole project, your own assignment. The menu of an SAP role (`SAP_*`) is not changed.
- **Your request** records the deletions. To install the project again, enter the same request or release it first.
  Release it only if the project may be deleted in the [follow-on systems](#follow-on-systems-test-production) too,
  **with all data in its tables**.
- **Referenced projects** stay unless you check **Also uninstall referenced projects no other project uses** and
  uninstall the whole project. Then each goes by its own run (`UNINST_REF`, critical: all its uninstall steps, its
  optional repositories too). A reference stays (`UNINST_REFKEPT`) when another installed project names it or cannot
  be read, when its descriptor forbids the uninstall, or when you lack `S_DEVELOP` for its root package. If objects
  outside use it, that run stops: uninstall it with its own entry repository.
- **[Packages that are not the project's](make-your-project-installable.md#packages-that-are-not-your-projects)**
  stay. One below a package that should go stops the uninstall before any change: move it out (SE21).
- **Authorization objects** that a role or other SU24 values still use stay with their package (`UNINST_AUTH`). Remove
  the usage and uninstall again.
- **A repository whose code a running job uses** waits (`UNINST_JOB_RUN`): run again when the job has ended.
- **Inactive versions of other users:** the test run names them (`UNINST_INACT`). Ask these users to activate or delete
  them before the real run. Known limit: the kit does not delete an object that was never active. The run then ends
  red and names it: delete it in ADT and run the uninstall again.

**Usages outside the project:** the kit stops before any change when it finds one (`UNINST_USED`). It reads CDS views
named `Z*` or `Y*` and SAP's where-used index of ABAP types. It does not find dynamic calls, uses in function
groups or CDS views in a namespace: check critical uses yourself. What SAP checks only during the deletion can
still stop the uninstall halfway.

### Follow-on systems (test, production)

The import of the request deletes the objects, **all data of the project's tables**, the launchpad content and the
SU24 values there. The deletion of the role is in the **Customizing request for roles**, if you entered one.

1. Read the row `UNINST_REQUEST` of the uninstall: it names what can stop the release of the request.
2. Before the import, in each system and client: save the data you still need. Delete the project's scheduled jobs
   (SM37), otherwise they fail from then on, and its application logs (SLG2) if you no longer need them: the
   request removes neither.
3. Release and import the workbench request and, if you entered one, the customizing request.
4. Clean up the business catalog by hand in each client: its changes are in no request.

## Update the kit

When the block **abapGit Installation Kit** at the top of the screen says **update first**, the screen is locked:
press **Update kit**. It pulls `$ZAIK` and the kit's tools – **your own changes there are overwritten without a
question** – and restarts. If it says that its run log tables changed, start it again; this is normal when you come
from 0.2.

The kit checks a new version for syntax errors first and keeps the installed one if it finds any: report an issue. It
cannot check a version that brings new objects. After any other error, pull the repository of package `$ZAIK` in
abapGit.

A job or `SUBMIT` does not update the kit: it runs on with the old one and warns with `KIT_OUTDATED`.

**Who may start the kit:** the report has no authorization group. To limit it, give it a transaction or an
authorization group – and check the group after every **Update kit**. The same holds for `ZAIK_REGRESSION`.

## For scripts and AI

The rest of this page is reference for calls without the screen.

### Call without the screen (SUBMIT, job, AI)

Start with a test run, read the result, then the real run: `P_SAFE` first; `P_FULL` only when you want to run all
critical steps – or give them one by one in `S_GO`. The screen's questions do not stop such a call; they come back as
rows (e.g. `NO_REQUEST`).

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

- `P_INST` / `P_UNINST`, `P_TEST` / `P_SAFE` / `P_FULL` and `P_LPDEV` / `P_LPBAS` / `P_LPUSR` are radio button
  groups: pass every button of a group you set, exactly one of them `abap_true`.
- **Read the result by `RUN_ID`** (exported to memory ID `ZAIK_INSTALL_AND_REPAIR`, together with `ISSUES`), not by
  the newest `STARTED_AT`: another run may have started right after yours. The memory ID works only with
  `SUBMIT ... AND RETURN`. The run of a background job you find in `ZAIK_RUN` by `JOB_NAME` and `JOB_COUNT`, with
  initial `PARENT_ID`. A job of `ZAIK_REGRESSION` names the `PARENT_ID` of its kit runs in the spool.
- **Critical steps that wait for your go:** rows of `ZAIK_RUN_ITEM` with `RISK` = `CRITICAL` and `STATUS` = `TESTED`
  after a test run, `OPEN` after a real run. Later rounds can bring more, see
  [What a run changes](#what-a-run-changes).
- **A go for one category:** `P_SAFE` = `abap_true` and `S_GO` = e.g. `REPO_TAKEOVER` runs the safe steps and every
  step of that category. A single row can only be run by a click on the screen.
- **As a background job:** parameters without a screen field below (`S_REPO`, `S_GO`, `P_BRANCH`, `P_NODISP`, …)
  are in no variant. Use `SUBMIT ... VIA JOB`, or schedule a small program with the `SUBMIT`.
- **An uninstall as a job: name the repositories in `S_REPO`, or `*` for all.** The check boxes of the screen or a
  variant do not count in a job: without names it stops before any change (`REPO_UNNAMED`). **Not so with `P_NODISP`
  = `abap_true`: then an empty `S_REPO` means all repositories, with the data in their tables.**
- The installed projects and the settings of their last installation:
  `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )`.

| Parameter | Screen field | Meaning |
| --- | --- | --- |
| `P_URL` | Entry repository | GitHub URL of the repository with `installer/installation-descriptor.json` |
| `P_GITDST` | Private repo: SM59 destination | Private repositories only: the SM59 destination that holds the token, see [Private repositories](private-repositories.md). The name differs per system: find it in SM59 or table `RFCDES` (`RFCTYPE = 'G'`, host `github.com`) |
| `P_ALL` | Root package | Required for a new installation. On a re-run or uninstall: the root the project is installed below, or empty – the kit then finds it. Never a package of the project or below one (`ROOT_IN_DESC`) |
| `S_REPO` | Repositories | Names from the descriptor (`repositories[].name`, `references[].name`). Empty = the required ones; uninstall: all installed, but a job without `P_NODISP` stops (`REPO_UNNAMED`). See [below](#s_repo-choose-the-repositories) |
| `P_INST` / `P_UNINST` | Mode | Install, update or repair / Uninstall |
| `P_UNREF` | Also uninstall referenced projects no other project uses | Default off: references stay. See [Uninstall](#uninstall) |
| `P_TEST` | Test run | Changes nothing except the run log (default) |
| `P_SAFE` | Run safe steps | Real run: safe steps run, critical ones wait (`GO NEEDED`) |
| `P_FULL` | Run all steps | Real run including the critical steps, except `UNINST_USED` and `RELEASE_OBJ` |
| `S_GO` | – | Categories of critical steps that get a go without `P_FULL`. The only go for `UNINST_USED` and `RELEASE_OBJ`. `REPO_INITCLASS` here also runs an init class that is not needed. Not passed to the runs of referenced projects |
| `P_INIT` | Run init classes | Default on. Off: no init class runs in this run, also not in the runs of referenced projects. When a class runs: [`initClass`](make-your-project-installable.md#run-a-class-after-the-installation-initclass) |
| `P_TRKORR` | Record changes in request | Workbench request; required when a package of the project tree records changes |
| `P_LPDEV` / `P_LPBAS` / `P_LPUSR` | Fiori apps: deploy up to level | Developer (default) / Basis / My user. Also for an uninstall: without `P_LPBAS` or `P_LPUSR` the role, its user assignments and the business catalog's references to the apps stay |
| `P_RLTRK` | Customizing request for roles | For the role (Basis, My user): required when the client records customizing changes. A request you pass is used also when it does not |
| `P_NODISP` | – | No list and no popups: for callers without GUI |
| `P_DESC` | – | The descriptor as JSON instead of reading it from GitHub |
| `P_VERIFY` | – | Unit tests and ATC after a real installation (default on). Referenced projects are always checked |
| `P_BRANCH` | – | Install from another branch, see [below](#p_branch-install-from-another-branch). Empty = the descriptor's branch, or `main` if it names none |

#### S_REPO: choose the repositories

- From a dialog program, pass `P_NODISP` = `abap_true` with it. Without `P_NODISP` an empty `S_REPO` means the
  screen's empty check boxes: an uninstall then removes no repository.
- An optional reference is installed only when `S_REPO` names it: the screen has no check box for it.
- Installing a repository also installs what it depends on. Uninstalling one also removes what depends on it.

#### P_BRANCH: install from another branch

For example to test a change before it is merged.

- The descriptor is read from that branch. Every repository is registered and pulled on it where GitHub has it,
  else on the branch the descriptor names for it (`repositories[].branch`).
- If the descriptor names none, an installed repository stays on its current branch in this run, with a hint
  (`REPO_STAYS`). A new one, or one whose branch no longer exists on GitHub, takes `main`.
- Switching an installed repository, also back with an empty `P_BRANCH`, needs a go (`REPO_BRANCH`, critical).

#### Parameters for special cases

Not on the screen, and they matter when you decide who may call the kit with `SUBMIT`. The report's source
describes each one (comments at the declarations, help texts in method `SHOW_HELP`).

| Parameter | Default | What it does |
| --- | --- | --- |
| `S_ROOT` | the project's packages | Packages, with all subpackages, in which the object checks and their repairs run – the critical direct table steps included. Any package of the system can be named; the `S_DEVELOP` check stays the one for `P_ALL` |
| `S_PREF` | object names of the project | Object names the kit repairs leftovers for outside the root package |
| `P_TARGET` | empty: no repair | Target package for objects without a valid package |
| `P_TPLAC` / `P_TPLNAC` | `templates` | New packages take software component and transport layer from these packages; `PKG_ATTR` compares with them |
| `P_FAC` / `P_FACNAC` | `fioriAuthContent` | Packages for Fiori and authorization content, see below |
| `P_USER` | the calling user | User that level **My user** assigns the role to; the app deployer checks `S_USER_GRP` for that user's group |
| `P_ROLE`, `P_ROLDS` | `launchpad.role`, `.roleDescription` | Role of the levels Basis and My user, and its description |
| `P_BCAT` | `launchpad.businessCatalog` | Business catalog of these levels |
| `P_LANGV` | `5` (ABAP for Cloud Development) | Language version the critical step `LANG_DASH` writes directly into `DD02L` and `DDDDLSRC` |
| `P_WL` | off | Puts the project's CDS and RAP objects into the inactive worklist (`TO_WORKLIST`) |
| `P_KITCHK`, `P_KITSRC` | on, GitHub | Compares the kit with its source on GitHub (`KIT_OUTDATED`) |
| `P_KITUPD` | on | Installs a missing tool of the kit. Off: a run installs none |
| `P_KITONL` | off | Only updates the kit and its tools |
| `P_KITURL`, `P_KITPKG` | the kit's repository, `$ZAIK` | Which repository the kit's update pulls into which package. A caller can bring code from any repository into the system this way |
| `P_PARENT` | empty | Run id of a calling run: marks a child run, see below |
| `P_SHWRUN` | empty | Only shows the result of the run with this id |

- **`P_FAC` and `P_FACNAC`** lie below the root package, else the run stops (`ROOT_IN_DESC`). If the content is or was
  installed in the root itself or above it, give a root above that package (an uninstall can also leave `P_ALL`
  empty). An uninstall of the whole project **deletes the packages it is given, with their subpackages and
  objects**: never pass a package the content was not installed in. The kit does not store the values: pass those
  of the installation again, else the uninstall uses the descriptor's and leaves the other content packages in place.
- **The kit's own update** (`P_KITUPD`, `P_KITONL`, `P_KITURL`, `P_KITPKG`) is not covered by the `S_DEVELOP` check
  for the root package; only the checks of SAP and abapGit protect it.
- **A child run** (`P_PARENT`), as for a referenced project (`REF_PROJECT`, `UNINST_REF`): a run of the same user
  whose parent run is still open in `ZAIK_RUN` is not stopped by the one-run-per-system lock (`KIT_RUNNING`), so
  two runs of that user work on the system at once.

### Check a project on a sandbox (regression run)

`ZAIK_REGRESSION` installs, uninstalls or reinstalls (uninstall, then install) a whole project without dialog, as a
background job by default – for a sandbox check of your installation set, run by hand or scheduled. It selects
every repository and every reference of the descriptor, optional ones included.

Use it only on sandboxes and development systems you own: a real run changes and deletes the project's objects.
The report comes with the kit into every system and has no check of its own beyond the
[kit's](#authorizations-of-the-installing-user).

Parameters: entry repository, request, SM59 destination, root package (`P_ALL`, required to install or reinstall),
branch (`P_BRANCH`, optional), mode, go (`P_GO`), go for usages outside the project (`P_USEGO`, default off: passes
`S_GO = UNINST_USED` to the kit), job.

- **Test run** is the default and tests an installation only. To see an uninstall first, run the kit's own test
  run in mode Uninstall.
- **A real mode** needs the go `P_GO` and runs all steps, the critical ones included – also `REPO_BRANCH`,
  `REF_PROJECT` and the init classes (`REPO_INITCLASS`, which a regression run cannot switch off). `UNINST_USED`
  runs only with `P_USEGO`, `RELEASE_OBJ` never.
- It does not start a real mode while a job runs the kit or a regression run; a run in dialog is stopped later by the
  kit's lock (`KIT_RUNNING`). A reinstall installs only after a green or yellow uninstall.
- **What its uninstall leaves:** the referenced projects, and – it runs at level **Developer** – a role with its user
  assignments and the business catalog's references to the apps. Remove those with the kit in mode Uninstall at level
  **My user**.
- **Kit and tools:** it does not update the kit and installs no missing tool (`P_KITUPD` = space). On a new system
  run **Update kit** or one normal run of the kit first, so that the app deployer is in `$ZFAD`. Otherwise a
  project with apps gets no launchpad content and SU24 values, and the warning row `DEPLOYER` says so.
- Each kit run lands in the [run log](#read-the-run-log) with the regression run as parent (`PARENT_ID`); the job
  spool lists the verdicts.

### Read the run log

Every run (also a test run) writes one row into `ZAIK_RUN` and one row per finding into `ZAIK_RUN_ITEM` – for a
look back, and for an AI that should explain a run. The kit writes them during the run (the head at the start, the
rows after every round): a run without `FINISHED_AT` that no longer runs stopped there.

| `ZAIK_RUN` field | Content |
| --- | --- |
| `RUN_ID`, `PARENT_ID` | ID of the run; the run of a caller it belongs to (e.g. `ZAIK_REGRESSION`, or the run that installed or uninstalled a referenced project) |
| `SYSTEM_ID`, `REPO_URL` | System, entry repository |
| `RUN_MODE`, `STAGE`, `TEST_RUN` | `INSTALL` / `UNINSTALL` / `KIT_UPDATE`, Fiori level, test run |
| `STARTED_AT`, `FINISHED_AT` | UTC time stamps |
| `VERDICT` | `G` nothing open, `Y` something is open or was not checked (e.g. `REPO_ERROR`, `VERIFY_ATC`), `R` errors. A `G` run with `WARNINGS` shows yellow on the screen |
| `ERRORS`, `WARNINGS`, `OPEN_STEPS` | Counts |
| `SUMMARY` | Summary of the run, 255 characters. The details (requests, repositories, descriptor source) are in the `ZAIK_RUN_ITEM` row with `CATEGORY = 'SUMMARY_MORE'` |
| `RUN_USER`, `JOB_NAME`, `JOB_COUNT`, `TRKORR` | Who, which background job, which request |
| `ROOT_PACKAGE`, `REPOS`, `GIT_DEST`, `VERSION` | Root package, the repository check boxes (`X`/`-`), the SM59 destination and the project's version: what **Installed projects** fills the screen with |
| `BRANCH`, `COMMIT_SHA` | Branch and commit of the entry repository the descriptor was read from. `BRANCH` keeps 60 characters (`P_BRANCH` takes 100): a longer name is cut here and in **Installed projects** |

| `ZAIK_RUN_ITEM` field | Content |
| --- | --- |
| `LINE_NO`, `STATUS` | Number of the row; `TESTED`, `OPEN`, `DONE`, `OK`, `ERROR`, `WARNING`, `HINT` or `SUMMARY` |
| `PRIO`, `KIND` | Priority of the check (0 = a prerequisite that stops the run, 1 packages, 2 installation, 3 objects, higher: hints and summary) and its group (e.g. `Installation`, `Uninstall`, `Package`) |
| `CATEGORY`, `OBJECT`, `OBJ_NAME`, `DEVCLASS` | Kind of finding (e.g. `REPO_PULL`) and the object it is about |
| `INFO`, `ACTION`, `RESULT_TEXT`, `RISK` | The finding, the step, what the step returned, its risk (`SAFE`, `CRITICAL`) |
| `SHORT_TEXT`, `FULL_TEXT` | Text and details as the list shows them |
| `LIST_PART`, `SEQ` | Part of the list (`P` prerequisites, `R` run, `O` result and open points, `D` done) and place in it |
| `PARENT_NO` | For a row with `SEQ` 0: `LINE_NO` of the row that shows it (0 for `LOG_DETAIL` and for a run that did not finish) |
| `ROUND`, `DURATION_MS` | Round that executed the step (99 = a click) and its run time |

The table also holds headings, group rows and plan rows: take the counts from `ZAIK_RUN`. Rows
`LOG_DETAIL` hold single abapGit messages, files and objects a finding is about.

#### Personal data and clean-up

- **What the log holds:** SAP user names – who started a run (`RUN_USER`) and, in the row texts, e.g. who last
  changed an object, owns a request, has an inactive version or gets the role – and up to 245 characters of what an
  init class of the project writes. The spool of a regression run holds the summaries. The kit does not check who
  opens a run: every user of the screen sees the newest run (**Last run**), and any run by its id. How long you may
  keep this is up to the rules of your company.
- **Before you publish it** – a result list, log, spool or screenshot in a public issue or for an external AI
  service – remove user names, system ID, request numbers, URLs of private repositories and destination names.
  Never post a token.
- **The kit deletes no rows.** To remove old runs, delete their rows from `ZAIK_RUN` and `ZAIK_RUN_ITEM` by
  `RUN_ID` with your own program. **Of every project that is still installed keep its last installation that was not
  stopped before any change, and all real runs after it:** without them it leaves **Installed projects**, and an
  uninstall of another project with `P_UNREF` can delete a reference it still needs, with its data.
- **Uninstalling the kit** (abapGit, repository of package `$ZAIK`) removes both tables with all rows, with the same
  effect.

What the kit takes care of on the way: [problems the kit solves](problems-it-solves.md).
