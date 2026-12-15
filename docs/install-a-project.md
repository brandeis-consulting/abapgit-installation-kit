# Install a project

Everything beyond the [quickstart](../README.md#quickstart-install-a-project), for developers and administrators who
install, update or remove a project that ships an installation descriptor – for example the
[ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc).
One run of the kit brings your development system to the state the project describes, whatever state it is in
now: empty, half installed, an older version, or broken by an earlier attempt.

## Before you start

- An on-premise or private cloud ABAP system (0.3.0 Beta is tested on the SAP ABAP Platform 2025 developer trial
  (`SAP_BASIS` 8.16) only; SAP S/4HANA and ABAP Platform 2023 (`SAP_BASIS` 7.58) are not tested in this beta).
- The [abapGit developer version](abapgit-developer-version.md), once per system. The standalone report
  `ZABAPGIT_STANDALONE` alone is not enough: the kit then stops with "abapGit developer version missing" (row
  `ABAPGIT_ABSENT`).
- The kit: the abapGit repository `https://github.com/brandeis-consulting/abapgit-installation-kit` in the local
  package `$ZAIK` – see the [quickstart](../README.md#quickstart-install-a-project). It brings the reports
  `ZAIK_INSTALL_AND_REPAIR` and `ZAIK_REGRESSION`, the classes `ZCL_AIK_ABAPGIT`, `ZCL_AIK_DESCRIPTOR` and
  `ZCL_AIK_RUN_LOG` and the run log tables `ZAIK_RUN` and `ZAIK_RUN_ITEM`; for private repositories it adds
  abapGit's user exit `ZCL_ABAPGIT_USER_EXIT` in `$TMP`. Its tools are listed in its own
  [descriptor](../installer/installation-descriptor.json): the kit itself in `$ZAIK` and the
  [ABAP Fiori Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer) in `$ZFAD`, local packages below
  `$TMP`, never transported. A real run – also with **Run safe steps** – installs a missing tool by itself from
  GitHub (`KIT_UPDATE`, local objects, no request); newer versions come only with [Update kit](#update-the-kit). A
  [regression run](#check-a-project-on-a-sandbox-regression-run) installs no tool.
  The installed projects do not depend on the tools.
- A root package with the ABAP language version the project needs (its descriptor key `rootLanguageVersion`,
  default ABAP for Cloud Development). You create it and enter it on the screen; the kit never creates or changes it.
- Private repositories only: [one-time setup](private-repositories.md).
- Your user's authorizations – see [Authorizations of the installing user](#authorizations-of-the-installing-user).

### Authorizations of the installing user

The kit runs every step under your user and has no authorization object of its own. It checks two SAP
authorizations itself (row `NO_AUTH_DEV`, red):

- **Every real run, and every step you start with a click in the result:** `S_DEVELOP` with `OBJTYPE` =
  `DEVC`, `DEVCLASS` and `OBJNAME` = the root package (`P_ALL`, field **Root package**), `ACTVT` = `02`. Without it
  a real run stops before any change, and a click in the column **Action (click)** of a test run's result runs
  nothing; a test run shows the
  row and goes on. The check runs once the root package is known, also for a `SUBMIT` or job without `P_ALL` (the
  kit derives the installed root); a real run without any root stops. Not covered by this check: the kit's own
  update and its tools (local packages `$ZAIK` and `$ZFAD`) and the abapGit user exit for private repositories (a
  local class in `$TMP`; created with a click in the result, it needs the check like every click). **Update kit** and
  the user exit run before the check; a missing tool (`KIT_UPDATE`) is installed later in the run, but the check is
  for the root package only.
- **A referenced project** (`REF_PROJECT`, and `UNINST_REF` with `P_UNREF`) runs in a child run of the kit whose
  root package is the one that project is installed in (not installed yet: yours). The child run makes the same
  `S_DEVELOP` check there, so you need it for that root package as well. Without it a `REF_PROJECT` child run stops
  before any change to that project and its row is red; for `UNINST_REF` the kit checks it before anything is
  deleted and keeps the reference (warning row `UNINST_REFKEPT` naming the root package), your project's uninstall
  goes on.
- **Every real uninstall, and the steps that change SAP tables directly** (list below): also `S_TABU_DIS` with
  `ACTVT` = `02` and `DICBERCLS` = the authorization groups of the tables changed. The kit reads the groups of
  `TADIR`, `DD02L` and `DDDDLSRC` from table `TDDAT` (on a standard system `STRW` for `TADIR`, none for the
  other two) and always adds `&NC&` (tables without group). It does not read the groups of the object tables the
  steps `DRAFT_NOTADIR` and `G4BA_NOHASH` delete from: it assumes they have none (`&NC&`). A real uninstall without
  this authorization stops before any change (`NO_AUTH_DEV`); an uninstall test run shows the row and goes on. The other steps of the list below need it every time
  they run, whether or not a direct change turns out to be needed: without it such a step is not run and fails
  with `NO_AUTH_DEV` (also on a click in the result); the other steps of the run go on. A click on any uninstall step
  of a test run's result (`UNINST_*`) also needs `S_TABU_DIS`; without it the step is not run (`NO_AUTH_DEV`).
- **The safe step `REPO_MISSING`, only when it must delete empty subpackages:** when abapGit refuses to register a
  repository because its package tree mixes packages with and without change recording, and the repository
  package itself records no changes, the kit deletes the empty subpackages with recording (for example left by an
  uninstall), each with its empty subpackages, in your request (`P_TRKORR`) and registers the repository again;
  the pull (or `PKG_RECORD`) creates again those that are folders of the repository, a later round (`PKG_MISSING`)
  those that are packages of the descriptor; others do not come back.
  Empty means no object entry in it or below it at all, also none with the deletion flag of an open request. It
  deletes them only when every one of them can go. When one must stay – it is not empty, or it, a package below it
  or a package above it (between it and the root package)
  is not the project's: in a namespace this system only receives, held by another abapGit repository, or one
  abapGit cannot say who holds – nothing is deleted: the row names the subpackages that must stay and asks you to
  align the change recording (SE21), then run again. When the repository package records changes, nothing is
  deleted: the row asks you to give its subpackages the same change recording (SE21), then run again. The kit
  checks `S_TABU_DIS` as above; without it nothing is deleted and the row says so (`NO_AUTH_DEV`; or align the
  change recording). The test run names the subpackages that may be deleted at the start of its row when the tree
  mixes change recording below a repository package without recording. The first deletion that fails stops the
  deletions (the rest stays) and the repository is not registered: the row asks you to align the change recording
  (SE21), names the subpackages already deleted (they stay deleted in your request; take them out of the open
  request, SE01) and ends with the failure. If every deletion works but the registration still fails, the row
  names the deleted subpackages and asks you to align the change recording (SE21) or take their names out of the
  open request (SE01), then run again. The deletion runs at most once per repository package in a run: in both
  cases a later round of the same run creates the deleted packages of the descriptor again (`PKG_MISSING`) and
  deletes nothing again; when abapGit still refuses, the row says that deleting was already tried in this run and
  asks you to align the change recording of the repository package, its subpackages and the root package (SE21),
  then run again, and names the packages deleted earlier in the run that were not created again (take them out
  of the open request, SE01). Deleted folders of the repository come back with the pull once the registration works. When
  neither the repository package nor a subpackage records changes: give the
  repository package, its subpackages and the root package the same change recording (SE21). abapGit's own text
  comes last.
  The deletion uses abapGit and CTS, no direct table change.

Everything else is checked by SAP's APIs the kit calls (abapGit, package API, CTS, PFCG, launchpad, job and log
APIs, ABAP Unit, ATC, the gateway cache cleanup and the UI5 app index) when the step runs; a missing authorization
shows as a red row of that step with SAP's message. An init class of the project (`initClass`) runs with your
authorizations and checks only what it checks itself. The app deployer checks its steps in advance (launchpad content,
role, role assignment – see below). A run in a background job runs every step under the job step's user, who needs
the same authorizations; scheduling the job is checked by SAP's job scheduling.

The report has no authorization group, and the kit does not check who starts it. You can add SAP's start checks in
your development system; each covers only its own way to start the report, and these are SAP's checks, not the
kit's:

- A transaction for the report, checked by `S_TCODE` (`TCD` = your transaction): limits only starts through that
  transaction, not a start in SA38 or SE38.
- An authorization group of `S_PROGRAM` (`P_GROUP` = your group, `P_ACTION` = `SUBMIT` for SA38 and SE38,
  `BTCSUBMIT` for a job step): SAP checks it when the report is started there; a `SUBMIT` statement in another
  program is not limited by it. Who may write and run such a program is decided by the development
  authorizations (`S_DEVELOP`).

The program of the kit has no group in its repository: check after every [Update kit](#update-the-kit) that a
group you set by hand is still set.

**Direct table changes** (need `S_TABU_DIS` as above):

- `LANG_DASH` (critical) – a table or CDS view with language version `-` (abapGit "Ignore") cannot be activated
  or deleted. The step writes the value of the hidden parameter `P_LANGV` (default `5` = ABAP for Cloud
  Development) into the language version in tables `DD02L` and `DDDDLSRC`, for every such row of the project's
  object names it finds – also in Standard ABAP packages and outside the root package. The row's action names the
  value (`Set language version '5'`): check it before you give the go. Not transported by itself: activate the
  object afterwards so that a request carries it.
- `DRAFT_NOTADIR`, `G4BA_NOHASH` (critical) – delete the rows of a source without directory entry, or of a service
  group without hash, from their tables.
- `TADIR_DELFLAG` (critical) – clears a deletion flag in `TADIR`.
- The uninstall (`UNINST_OBJ`, `UNINST_PKG`), `PKG_OBSOLETE` and the go `S_GO = RELEASE_OBJ` (all critical) –
  they use CTS (`TR_TADIR_INTERFACE`); when CTS refuses it for an entry in an open request, they set or delete
  the `TADIR` entry directly.

**You need no new role for the kit.** Each level asks for what the people who do that work have already: a
developer who develops in the root package has the Developer level, the Basis administration the level Basis (the
role), the user administration the level My user (the assignment). The kit and the app deployer check in advance
what they can, run what you may, and name what is missing (rows `NO_AUTH_DEV`, `NO_AUTH`). Run the kit up to the
level you have, and hand the rest over to whoever has it: they run that step on its own with the app deployer
(report `ZFAD_APP_DEPLOYER`, step Basis or My user; its steps and their authorizations:
[app deployer, authorizations](https://github.com/brandeis-consulting/abap-fiori-deployer/blob/main/docs/authorizations.md)).
The table below is a reference: to see why a
step stopped, or to set up a dedicated installation or job user.

**What each level needs.** Besides the two checks above, the values are what SAP's tools check; the kit
does not check them in advance. The rows marked *(test)* were found with a background job user on SAP S/4HANA 2025
that had only the authorizations of this table: another release or project may need more – the user's SU53 names
what was missing.

| Level | Object | Fields and values | For |
| --- | --- | --- | --- |
| Always (Developer) | `S_DEVELOP` | `OBJTYPE` = `DEVC`, `DEVCLASS` and `OBJNAME` = the root package, and the root package of each referenced project the run installs or uninstalls, `ACTVT` = `02` | Every real run – checked by the kit (`NO_AUTH_DEV`; for a reference: its child run, `UNINST_REFKEPT` with `P_UNREF`) |
| Always (Developer) | `S_TABU_DIS` | `DICBERCLS` = the groups from `TDDAT` (standard system: `STRW`) and `&NC&`, `ACTVT` = `02` | Every real uninstall, the direct table steps and `REPO_MISSING` when it deletes empty subpackages – checked by the kit (`NO_AUTH_DEV`) |
| Always (Developer) | `S_DEVELOP` | `DEVCLASS` = the project's packages, `OBJTYPE` = the object types of the project (`DEVC` for its packages), `ACTVT` = `01`, `02`, `03`, `06`, `07` | Packages, pulls, activation, deletions (SAP's checks; `03`: abapGit reads objects before it changes them, e.g. service definitions and bindings) |
| Always (Developer) *(test)* | `S_CTS_ADMI`, `S_CTS_SADM` | `S_CTS_ADMI`: `CTS_ADMFCT` = `TABL`; `S_CTS_SADM`: `CTS_ADMFCT` = `TABL`, `DOMAIN` = your transport domain, `DESTSYS` = this system | Changes of object directory entries through CTS (`TR_TADIR_INTERFACE`) during pulls and the directory steps (SAP's check) |
| Always (Developer) *(test)* | `S_TCODE` | `TCD` = `SICF` | Pulling ICF services (`SICF` objects) with abapGit (SAP's check) |
| Always (Developer) *(test)*, when the project has OData V4 services or launchpad apps | `S_TABU_NAM`, `S_TABU_DIS` | `S_TABU_NAM`: `TABLE` = `/IWFND/I_MED_CTC` (`ACTVT` `03`), `/IWFND/C_V4_MSGR` (`02`), `/IWBEP/I_V4_MSGR` (`02`, `03`); `S_TABU_DIS`: `DICBERCLS` = `IWAD`, `IWDV`, `ACTVT` = `02`, `03` | Service groups of OData V4 services (`G4BA`) pulled by abapGit, and the gateway cache cleanup after the pulls. Without it the cache row is red ("gateway cache not cleared") and the run goes on |
| Always (Developer) | `S_TRANSPRT` | `TTYPE` = `DTRA`, `TASK`; `ACTVT` = `01`, `02` | Recording in your workbench request (SAP's checks). Merging a request (`UNINST_COLLECT`, function `TR_MERGE_REQUESTS`) is checked by SAP when the step runs; its activities are not listed here |
| Always (Developer) | developer key | – | Changing repository objects: the key of your user, registered in SSCR (asked at your first change in SE38 or ADT; a job user of type B cannot be asked – register its key before) |
| Always (Developer) | `S_DEVELOP` | `OBJTYPE` = `UIAC`, `UIAD` (launchpad catalog and app); `DEVCLASS` = the Standard ABAP package for launchpad content (named in the descriptor, shown in the test run); `ACTVT` = `01` (uninstall: `06`, any package) | Launchpad content – checked in advance by the app deployer |
| Always (Developer) | `S_DEVELOP` | `OBJTYPE` = `SUSK` (SU24 values); `DEVCLASS` = any; `ACTVT` = `02` (uninstall `06`) | Launchpad content and SU24 values, whenever the project has launchpad catalogs, apps or job catalogs – also for apps on a service binding outside the project (no SU24 values are written for those). Checked in advance by the app deployer; without it the deployer skips its whole Developer step (`NO_AUTH`): no launchpad catalog, no launchpad app and no SU24 values are created |
| Always (Developer), when the kit installs or updates its tools | `S_DEVELOP` | `DEVCLASS` = the kit's local packages `$ZAIK` and `$ZFAD`, on a system with kit 0.2 also `$ZAFD`; `OBJTYPE` = `DEVC` and the object types of the kit and the app deployer; `ACTVT` = `01`, `02`, `06`, `07` | The kit's tools (`KIT_UPDATE`, **Update kit**): create the local package, register and pull it with abapGit, uninstall the old `$ZAFD` – SAP's checks when the step runs, not the kit's. Every run also reads them (`ACTVT` = `03`, `OBJTYPE` = `PROG`) to compare the kit's version *(test)* |
| Private repositories only | `S_DEVELOP` | `DEVCLASS` = `$TMP`, `OBJTYPE` = `CLAS`, `ACTVT` = `01`, `02`, `07` | The abapGit user exit `ZCL_ABAPGIT_USER_EXIT` (`GIT_EXIT`), created once – SAP's checks when the step runs, not the kit's |
| Basis | `S_USER_AGR` | `ACT_GROUP` = the role (descriptor key `launchpad.role`); `ACTVT` = `02`, `64`; `01` when the role is new; `21` with a customizing request for roles; uninstall `06` | Role – checked in advance |
| Basis | `S_TRANSPRT` | `TTYPE` = `CUST`, `TASK`; `ACTVT` = `01`, `02` | Recording the role in the customizing request for roles (`P_RLTRK`) – SAP's check, only when a request is entered |
| Basis | `S_USER_STA`, `S_USER_VAL` | `S_USER_STA`: `AUTHPGMID`, `AUTHOBJTYP`, `AUTHOBJNAM` = the start authorizations of the role's menu entries; `S_USER_VAL`: `OBJECT`, `AUTH_FIELD`, `AUTH_VALUE` = the authorization values PFCG puts into the role (e.g. `S_START` with the values of the SU24 data). Neither object has a role field; `*` in a field covers every value | Menu entries and values of the role – checked by PFCG per value when the role is changed, not in advance |
| My user | `S_USER_AGR` | `ACT_GROUP` = the role; `ACTVT` = `22` | Role assignment – checked in advance |
| My user | `S_USER_GRP` | `CLASS` = the user group of the user who gets the role (default: you); `ACTVT` = `22` or `02` | Role assignment – checked in advance |
| Private repositories only | `S_ICF` | `ICF_FIELD` = `DEST`, `ICF_VALUE` = the value in the destination (SM59, *Logon & Security* → *Authorization for Destination*) | Using the SM59 destination ([private repositories](private-repositories.md)) – SAP's check, only when the destination has a value |

- **Basis:** the role gets the authorizations of the project's SU24 values as the repositories deliver them, and is
  generated. A role of that name that exists already and is not an SAP role is extended, not replaced. The business
  catalog step has no authorization check of its own (SAP's API has none).
- **My user:** you assign the role to yourself. In a system where developers may not assign roles, leave this level
  to the role administration.
- **Uninstall:** it also needs `S_TABU_DIS` (above). With launchpad apps it also needs `S_WDR_ADM` (`WD_ACTVT` =
  `02`) – checked in advance by a test run of the app deployer, for its other steps as well: without it a real uninstall stops before any change (`NO_AUTH_DEV`), a
  test run shows the row and goes on – and `S_DEVELOP` with `OBJTYPE` = `WDCC`, `ACTVT` = `02`, SAP's check when
  the app is deleted *(test)*. For the objects it deletes itself, SAP's delete APIs check, and the kit checks in
  advance in the same way (`NO_AUTH_DEV`):
  - classes, interfaces and programs of a restricted ABAP language version (e.g. ABAP for Cloud Development), when
    the system has the SACF scenario `ABAP_LANGUAGE_VERSION` active: `S_ABPLNGVS` with `ABP_LNG_VS` = that version
    (`5` for ABAP for Cloud Development) and `ACTVT` = `02` and `06`;
  - SICF services: `S_ICF_ADM` with `ICF_TYPE` = `NODE`, `ACTVT` = `06`, `ICF_HOST` = `DEFAULT_HOST` (or `*`);
  - service bindings: `S_GW_OP` with `GW_OPAREA` = `SUPPORT`, `ACTVT` = `06`, and `S_TABU_NAM` with `TABLE` =
    `/IWFND/C_V4_RSAG`, `ACTVT` = `02` and `TABLE` = `/IWFND/C_V4_MSGR`, `ACTVT` = `03` *(test; not checked in
    advance)*.

  The uninstall deletes scheduled jobs of the project of every user: classic
  jobs with `BP_JOB_DELETE` (SAP's check when the step runs: for other users' jobs `S_BTCH_JOB` with `JOBACTION` =
  `DELE` and `JOBGROUP` = `*`, or the batch administrator authorization `S_BTCH_ADM` with `BTCADMIN` = `Y`; the kit
  checks neither in advance), application jobs with SAP's application job API (`CL_APJ_RT_API=>CANCEL_JOB`, checked by
  SAP
  when the step runs; not listed here). It deletes the application logs of the project with `BAL_DB_DELETE`
  (SAP's check of `S_APPL_LOG` – fields `ALG_OBJECT`, `ALG_SUBOBJ`, `ACTVT` – when the step runs) and may merge one
  of your own requests into your request (`UNINST_COLLECT`).
- **Lock left behind** ([If a run stops or fails](#if-a-run-stops-or-fails)): deleting it in SM12 is checked by
  SAP (`S_ENQUE`) when you delete it.

When the app deployer finds one of its authorizations missing, it skips that whole step (Developer, Basis or My
user) and says which authorization is missing (row `NO_AUTH`); the other steps still run. Hand that step over to
whoever does that work (Basis: the role, user administration: the assignment): they run it on its own with the app
deployer (report `ZFAD_APP_DEPLOYER`).

## Install, update or repair

On top of the screen is the block **abapGit Installation Kit** ([Update the kit](#update-the-kit)), below it the
blocks **Project**, **Mode**, **Execution** and **Fiori apps**. Once a project is installed, the list
[Installed projects](#see-the-installed-projects) is docked at the bottom of the screen. Every field has F1 help:
what happens, whether it is critical, reversible and transported.

1. **Project – Entry repository (GitHub):** e.g. `https://github.com/brandeis-consulting/abap-prc` (no default),
   then **Load** (or Enter). Until then, and again after the URL or the destination changed, the other fields are
   read-only and Execute is not offered. The kit reads the installation descriptor and shows one check box per
   repository with its state (`installed, N object(s)` / `only empty packages` / `not installed`). Required ones are
   always installed;
   installed optional ones are checked (an unchecked one stays as it is and is not updated); check the other
   optional ones you want (e.g. demos). For a private repository the field **Private repo: SM59 destination**
   appears below the URL when the descriptor cannot be read without it ([one-time setup](private-repositories.md)):
   enter the destination and press **Load** again. On a system without abapGit user exit yet, create it first (same
   page).
2. **Project – Root package (all below):** for a new installation, the root package you created. For an installed
   project (update, repair, uninstall) the kit proposes the root it is installed below – the first package above
   the project's own packages (when the repository packages differ, the one most of them are below); you can also
   leave the field empty, the run then finds that root itself. An installation, update or repair stops before
   anything is changed when the root is empty or missing (`ROOT_MISSING`). It also stops when the root has
   another language version (`ROOT_LANG`), or is local (`$...`) while a request is set (`ROOT_LOCAL`). It also
   stops when the root is, or lies below, a package of the project's descriptor – an entry of `packages`, a
   repository package, a `fioriAuthContent` package – or the `P_FAC`/`P_FACNAC` of the run (`ROOT_IN_DESC`; the
   root is the package above the project's packages, and `P_FAC`/`P_FACNAC` lie below it).
   And it stops when abapGit holds the root for another repository, or cannot say who holds it (`REPO_FOREIGN`).
   If that registration is not needed, remove it in abapGit (*Remove*, not *Uninstall* – the objects stay) and run
   again – for an installed project the only way; a new installation can also choose another root package. If
   abapGit could not say who holds the root, just run again. Only the root's
   own abapGit registration counts: a root in a namespace this system only receives is fine (a vendor's own,
   or a reference's root below its parent's root), and the packages above the root are not checked. A
   reference's own run is checked like any run. An uninstall, the test run too, also stops on `ROOT_IN_DESC`
   before anything is changed. For `ROOT_IN_DESC`: give the package above the project's packages as root, or for
   an installed project leave the field empty (the run then finds the root). When the row names `P_FAC` or
   `P_FACNAC` (set by a `SUBMIT` caller; they lie below the root), in every mode: if it is the package the
   project's content is or was installed in, give a root above it (an uninstall can also leave the root
   `P_ALL` empty); otherwise give that parameter a package below the root (installation) or leave it empty (uninstall – it would
   delete that package). The uninstall does not
   check the root's language version or abapGit registration: it removes only the project's own packages,
   wherever the root lies.
   A repository package whose first package above the project's
   own packages is not the chosen root is named with a warning (`ROOT_PARENTS`; below an entry of `packages` is
   fine): a real run with a go moves the packages to where the descriptor expects them, below the chosen root
   (`PKG_REPARENT`, critical).
3. **Mode:** **Install, update or repair**. An installation is a repair of an empty system, an update is a repair
   of an older version – it is always the same run.
4. **Execution – Record changes in request:** a workbench request (F4 lists your modifiable requests). Packages,
   pulls, activation, launchpad content and SU24 values all go into it, so a transport landscape gets the same
   state. Not in a request: the direct table changes (see
   [Authorizations](#authorizations-of-the-installing-user)), deleted jobs and logs, the business catalog, the user
   assignment, the cleanup of the whole system's gateway cache (below, after the critical steps), the clearing of the
   launchpad caches (`LP_CACHE`), the folder exclusions in the local abapGit settings (`REPO_RELEASE`)
   and what an init class (`REPO_INITCLASS`) changes, unless the class records it itself. A real run
   without a request stops when the project's packages record changes (`NO_REQUEST`). Whether yours do: new
   packages take the recording of the root package (SE21, attribute *Record object changes in transport request*;
   a local `$` package records none), and a test run without a request warns with `NO_REQUEST` and names the
   package. A local root with a package of the project below it that records changes cannot run either way:
   without a request `NO_REQUEST` stops it, with one `ROOT_LOCAL`. Move or delete that package first (SE21), then
   run again.
5. **Fiori apps – deploy up to level:** **Developer** (catalog, launchpad app, SU24 values; default), **Basis**
   (also the role with the catalogs and a business catalog) or **My user** (also the role assigned to you). With
   Basis or My user, the field **Customizing request for roles** appears in a client that records customizing
   changes (SCC4): the role is client customizing, its changes go into that request – required there, otherwise
   the run stops (`NO_ROLE_REQ`). The business catalog stays local in this client (no request, repeat it in every
   client); the user assignment is user master data and is never transported.
6. **Test run – change nothing** (default; it only writes its [run log](#read-the-run-log)), F8. The result shows a
   plan (repositories, catalogs, apps, job catalogs) after the rows that need attention, and every step: what it would do, whether it is
   critical, reversible and transported. Read the critical steps before the real run: the verdict
   names them (`N CRITICAL: …`), a click on a row shows the step and its risk (`CRITICAL`).
   A test run is one round: its steps and the step count in its verdict are what a real run starts with. A real
   run repeats in rounds (up to 16) while it makes progress, so it can run more steps than the test run counts –
   the row `PLAN_WHAT` names everything the run installs or deletes.
7. **Run it:** choose one and press F8 again. The status bar shows each step.
   - **Run all steps – including critical ones:** no popups, all steps run – except `UNINST_USED` and
     `RELEASE_OBJ`, which only the go `S_GO` releases ([without the screen](#call-without-the-screen-submit-job-ai)).
   - **Run safe steps – critical ones wait for your click:** critical steps stay open and run with a click in
     the column **Action (click)** of their row. Init classes (`initClass`) are critical too: a
     new real run offers them again as long as they have not run since their repository changed.
   - In a system that was changed by hand, you can also run single steps with a click in the column
     **Action (click)** of the test run's result (not init classes: they run only in a real run; a click on `REF_PROJECT`
     starts a real run of the referenced project, with all its steps – its init classes run too, without a go of their own, unless **Run init classes** is
     off; read the referenced project's test run first).

**Critical steps** are: a pull that would overwrite objects changed in your system or move same-named objects from
other packages (`REPO_TAKEOVER`, the row lists them); switching a repository to another branch (`REPO_BRANCH`);
installing a referenced project (`REF_PROJECT`, below); moving a package from below another package
(`PKG_REPARENT`); deleting an empty package nothing asks for (`PKG_OBSOLETE`); the direct table changes
(`LANG_DASH`, `DRAFT_NOTADIR`, `G4BA_NOHASH`, `TADIR_DELFLAG`); deleting content for another release
(`RELEASE_OBJ`); changes to roles, business catalogs and user assignments (`ROLE_UPDATE`, `BCAT_UPDATE`,
`USER_ASSIGN`); running the init class of a repository (`REPO_INITCLASS`); and every uninstall step (`UNINST_*`).
Every other step is a safe step: "safe" means only that
it is not in this list – it is no promise, read the test run. Safe steps may still exclude the folders of packages for another release in the repository's
local abapGit settings (`REPO_RELEASE`; not transported, reversible in abapGit), remove directory and worklist
entries of objects that no longer exist (`ORPHAN_TADIR`, `TADIR_STALE`, `WORKLIST`), delete empty subpackages with
change recording that block abapGit's registration of a repository (`REPO_MISSING`; only when the repository
package records no changes, every one of them can go and `S_TABU_DIS` is granted – none has an object entry in it
or below it, also none with the deletion flag of an open request, and none is, has below it or has above it up to
the root package a package in a namespace this system only receives, one another abapGit repository holds or one
abapGit cannot say who holds; each goes with its empty subpackages; those that are folders of the repository
come back with the pull once the registration works, packages of the descriptor in a later round (`PKG_MISSING`),
others do not – the first deletion that fails stops the deletions and leaves the ones already deleted in your
request; it runs at most once per repository package in a run, a later round deletes nothing again, see
"Authorizations of the installing user"; the test
run names these subpackages at the start of
its row when the tree mixes change recording below a repository package without recording, since only abapGit's
answer in the real run decides), and install
a missing tool (`KIT_UPDATE`) – on a system with kit 0.2 this also uninstalls the app deployer's old
local package `$ZAFD` with its objects. The object checks look not only below the root package: they also look
for the object names the project's registered repositories deliver anywhere in the system and repair leftovers
there (for example `ORPHAN_TADIR`, `TADIR_STALE`, `WORKLIST`; the critical `LANG_DASH`, `DRAFT_NOTADIR` and
`G4BA_NOHASH` only with a go). A lock in a request that holds no entry for the object (`LOCK_ORPHAN`) is only
reported, not repaired: release that request yourself.

**Not a step you choose:** after a pull or an uninstall of objects, every real run – also with **Run safe steps** –
clears the gateway cache of the whole system (`/IWFND/R_MED_CACHE_CLEANUP`, all models and proxies, not only the
project's) and recalculates the UI5 app index of the project's apps (`/UI5/APP_INDEX_CALCULATE`), row `GW_CACHE`.
No objects change and nothing is transported; the first service calls of other applications afterwards are
slower. After a launchpad change the same holds for the launchpad caches (`LP_CACHE`; with the authorization
globally, all users in all clients). Init classes of the project (`REPO_INITCLASS`) are not of this kind: they are
critical steps.

**Check that it worked:**

- The verdict of the real run says `all fine` or `done, N warning(s)` – no error and nothing open.
  Read each warning (yellow row): some leave the project complete, e.g. `KIT_OUTDATED` (the kit differs from its
  version on GitHub – [Update the kit](#update-the-kit) before the next run) or `VERIFY_ATC` with
  `ATC NOT VERIFIED` (see [Read the result](#read-the-result)).
- The project shows in [Installed projects](#see-the-installed-projects) with state `up to date`, or
  `installed (no version)` when its descriptor has no `version`, or `GitHub not checked (private repository)` for a
  private repository.
- At level **My user**: the project's launchpad app opens for you with the role. At level **Basis** the role
  exists – assign it to a user first. At level **Developer** the kit creates no role: the catalog and the app
  exist (plan rows), a role is up to your role administration.

After a real run the screen offers a test run again: every real run is chosen on purpose. Update or repair later:
the same run again.

### Projects that reference another project

Some projects need another project with its own installation descriptor (descriptor key `references[]`, e.g. a
demo project that builds on the ABAP Processing Center). The test run shows it as the critical step `REF_PROJECT`
and lists the other project's test run in the run log as a child run (`PARENT_ID` = your run). With its go – a
click in the column **Action (click)** or **Run all steps** – the kit installs or updates that project in its own run:
without dialog and
**with all its steps, the critical ones included**, from
the branch the descriptor names for it (or `P_BRANCH` where
that project has it), below the root package it is installed in, else below yours, recorded in your request. Its init classes run too, by the rules under [Read the result](#read-the-result), unless
**Run init classes** is off; what they change is in a request only if the class records it there. Read
the child's test run before you give the go. The child run runs inside your run and is not stopped by
`KIT_RUNNING`. It installs only the required repositories of that project, at the Fiori level **Developer**: its
optional repositories, role and role assignment need a run of their own with its entry repository. A reference
to a project that is already installed higher up in the same chain of runs (a reference cycle) is not run: the
`REF_PROJECT` row is red. Uninstalling your project removes it only with the option **Also uninstall referenced
projects no other project uses** ([Uninstall](#uninstall)); otherwise uninstall it with its own entry repository.

### Projects on another branch

A run from the screen installs every repository from the branch its descriptor names (default `main`). A repository
on another branch – installed with `P_BRANCH` or switched by hand in abapGit – gets the critical step `REPO_BRANCH`,
which switches it back; **Run all steps** gives that go. To stay on the branch, run the kit with `P_BRANCH`
([without the screen](#call-without-the-screen-submit-job-ai)); a double click in **Installed projects** does not
restore it.

### If a run stops or fails

- **Time limit:** a dialog step has a time limit (often 10 minutes). If a long run hits it, start the kit again with
  the same entries: the next run completes what the stopped one left (inactive objects, a repository not fully
  pulled) and says so (`RUN_STALE`).
- **Another run is active** (`KIT_RUNNING`): only one run of the kit is active per system; a second one stops at
  once. Start it again when the other run has ended (SM37 for a job).
- **Lock left behind:** after a restart, the lock of a background run can outlive its job. When every open run in
  the run log was a background job and none of them runs any more, the `KIT_RUNNING` row says so; otherwise it
  reports an active run. Check the job in SM37 (select it, menu *Job → Check status*). When no job and no session
  of the lock owner runs the kit, delete the lock in SM12 – table `RSTABLE`, argument `ZAIK_INSTALL_AND_REPAIR`
  (needs `S_ENQUE`) – and start the kit again. The kit never deletes the lock itself.
- **Objects locked in another request:** if objects of a repository are locked in another open request than the
  one in **Record changes in request** (`P_TRKORR`) – yours included, and also objects deleted there, e.g. by an
  earlier uninstall – the `REPO_PULL` row is red and names that request; the test run shows the repository as
  "would not be pulled". Enter that request in **Record changes in request**: after an uninstall that is usually
  the right choice, the reinstall then cancels the deletion in the same request. Release the request in SE09 only
  if everything in it (deletions too) may go to the follow-on systems. A request of another user needs a task of
  yours in it, or its owner.
- **Not complete** (`NOT_FINISHED`, red): the row says why – for a pull, the files that differ from GitHub and the
  likely cause. Fix the cause and run again.
- **Missing authorization:** `NO_AUTH_DEV` names the missing `S_DEVELOP` or `S_TABU_DIS`; an app deployer step
  shows `NO_AUTH`; any other step ends red with SAP's message. Get the authorization and run again.

The line **Last run** in the kit block shows the newest run of the kit in this client and its verdict (Enter
refreshes it); **Show result** opens its result from the [run log](#read-the-run-log), also for a run in a
background job. The result of a project's last real run: click its cell **Last real run** in
[Installed projects](#see-the-installed-projects).

### What repair cannot fix – and when to uninstall

A repair run works on the packages below the root package (`P_ALL`) and on what the installation descriptor names.
For the cases below it stops, warns or leaves things as they are. The row tells you what it found; this is what
you do:

| Situation | What the kit does | What you do |
|---|---|---|
| Objects of the project lie outside the root tree (e.g. left from an installation by hand) | Sees only the root tree: does not find, move or delete them | Move them into the project's package by hand, or delete them; then run again |
| The repository packages hang below another root (a second root, `ROOT_PARENTS`) | Warns; an installation moves them below the chosen root (`PKG_REPARENT`, critical) | To keep them where they are, choose their root (F4); otherwise let the run move them |
| abapGit holds the package for another URL or an offline import (`REPO_FOREIGN`) | Leaves it: no pull, no second registration, no move, no deletion | Remove that registration in abapGit ("Remove", the objects stay) and run again – or uninstall it with the tool that installed it |
| Objects are locked in another open request (`LOCKED_IN_REQ`) | Cannot record its changes in `P_TRKORR` | Release that request or merge it into `P_TRKORR` (SE09) – its owner decides |
| An object outside the project fails to activate (`ACT_FOREIGN`) | Warns: its error stops the activation of the pulled repository | Uninstall the other product first, install it again after this project |
| Objects of the project were changed in the system since the last pull (`REPO_TAKEOVER`) | Overwrites them only with your go (critical) | Keep the changes in Git first if you need them; then let the pull overwrite them |

When several of these come together, or the state is unclear (half installed by hand, objects in several roots),
an uninstall followed by a fresh installation is the clean way: see [Uninstall](#uninstall). First run the
uninstall as a test run and read what it would delete.

## Read the result

The result is a list: on the screen in the upper part, with the details of a row below it; a background job
writes the same rows to its spool. The window title shows the verdict in short, e.g. `TEST RUN: 3 step(s) would
run`. The first row is the result with the verdict; when the result opens, the lower part shows its details: the
verdict with the next action, the numbers and the run details.

Click a row (its topic or finding) for its details below. A click in the column **Action (click)** runs that step:
it tests the step, asks for your confirmation and then runs it (a result opened from the run log is for reading:
there it runs nothing). When a run has exactly one warning, the verdict names it, e.g. `done, 1 warning: ATC Demos
(ZDEMO)`.

- **Plan** `PLAN_WHAT` (after the rows that need attention): what the run installs or deletes, in one line – e.g.
  "Would install: repository Core, repository Tools, catalog ZABAP_PROCESSING_CENTER, launchpad app "Processing
  Center"", or for an uninstall "Would delete: 600 objects of Core, …, role ZABAP_PROCESSING_CENTER (+1 user
  assignment(s))". The plan rows show each part; a part the run changes has no info icon.
- **Verdict:** a text in the result row and its details (in short in the window title) – `all fine`,
  `done, N warning(s)` or the next action. The list and the run log (`VERDICT`) also give it a colour:
  **red** = at least one error (a failed step, a blocker that stopped the run, a run that did not complete),
  **yellow** = something waits for you (an open step, a critical step waiting for your go, or "start it again" when
  another run was active), the run is done with warnings, or ATC was not verified, **green** = nothing open, no
  warning. A run done with warnings is yellow in the list, while its verdict in the run log stays `G`. A test
  run with steps to do is yellow: its next action names the real run to choose; a test run is green only when
  nothing is to do and nothing warns (`all fine, nothing to do`). The verdict starts with
  **TEST RUN (nothing changed)** or **REAL RUN**, followed by the next action, e.g.
  `next - run again with "Run all steps" (3 step(s), 1 CRITICAL: pull and overwrite) or click single steps (column
  Action (click))`.
- **Numbers:** in the details of the result row:
  `Rows: 3 plan, 2 done, 0 open, …` counts every row of the run once (plan rows, steps by status, log rows). A
  result opened from the run log shows the run details it kept (cut at 255 characters) and the counts of errors,
  warnings and open steps.
- **Order:** the result first; then what needs attention (errors, warnings, open steps, the steps of the plan);
  then what is in place – repositories, apps, job catalogs, catalog, authorizations, launchpad –, unit tests, ATC
  and translations; then rows about the kit itself (`KIT_*`); the run details last.
- **Short list:** three or more fine rows of one category (in a real run also five or more done steps of one
  category) show as one row; its details list them all.
  Translation files that were not imported are one row with the count per repository. Rows with something to do
  or to read always show on their own.
- **Colours:** green only where the run created, changed or fixed something; rows that were already as wanted
  stay neutral; yellow and red are findings.
- **Rows:** status, topic, object, finding, action, result. The status is an icon; its tooltip says what it means
  (e.g. "Test run - this step would run"). In the run log it is a word: `TESTED` (a test run: a real run would
  run this step), `OPEN` (click the action to run it), `DONE`, `OK`, `ERROR`, `WARNING`, `HINT` (information,
  nothing to do). The technical category is in the layout and in the run log; the list on the screen hides Action
  and Result when no row has one (the job spool shows every column, also category, risk and explanation), and the
  object is left out when it is only the root package. A click on a row shows all details below: the step and its
  risk, the result, what the step does, the object and the abapGit messages (for `REPO_DIFFSTAYS`: the files that
  still differ).
- **Foreign objects:** an object outside the project that cannot be activated because it uses a missing object of
  the project gets its own warning row `ACT_FOREIGN` (object, package, missing entities).
- **A package held by another repository** (`REPO_FOREIGN`, warning): abapGit connects the repository's package to
  another repository – another URL or owner, or an offline ZIP import (e.g. SAP demo content you installed
  before). The kit leaves it as it is: no pull, no second registration, no move, no deletion; an uninstall keeps
  it. The kit asks abapGit this for every package of the project, not only for repository packages: a package
  is someone else's when abapGit holds it for a repository that is not the descriptor's repository for that
  package, or as an offline repository. When abapGit cannot answer for a package (it reports an error), the kit
  treats that package as not the project's for that run – the row then says abapGit could not say who holds it:
  an installation skips it like a held package, so a passing abapGit error can make it skip a repository. An
  uninstall stops before any change instead when it is a selected repository's package, or, when the whole
  project goes, an existing `fioriAuthContent` package or entry of `packages` that the kit does not keep anyway,
  or a package between it and the root (error `REPO_FOREIGN`, referenced
  projects included, see [Uninstall](#uninstall)); an unselected repository counts as installed, so the
  uninstall is partial. Run again once abapGit answers. An entry of `packages` held so is not created or moved
  either (no `PKG_PARENT`, no `PKG_REPARENT`). A `fioriAuthContent` package (`P_FAC`, `P_FACNAC`) receives the
  project's content – packages, launchpad catalogs and apps, moved objects – so it must be the project's: when
  one is held so (also when abapGit could not say who holds it), is in a namespace this system only receives
  that is not the project's own, or lies below a package that is either of these, an installation stops before
  any change, the test run too (error `REPO_FOREIGN`, the row names the reason). Choose another package
  (`P_FAC`, `P_FACNAC`) or move it (SE21), then run again; if abapGit could not say who holds it, just run
  again. For the root package (`P_ALL`) an installation, update or repair checks only its own abapGit registration
  and stops when another repository holds it (or abapGit cannot say who holds it) – remove that registration
  (*Remove*; for an installed project the only way) or, for a new installation, choose another root, see
  step 2 of [Install, update or repair](#install-update-or-repair); an uninstall does not check the root's
  registration. An
  entry of `packages` that is not a repository package and lies below a package held so, or
  below one in a namespace this system only receives that is not the project's own – in the system, or by its
  direct `parent` in the descriptor (not the `parent` of that parent) – belongs to that package, not to the
  project: the kit never creates, moves or changes it (no `PKG_PARENT`, `PKG_REPARENT`, `PKG_ATTR`, `PKG_LANG` or
  `PKG_TEXT`), `FIORI_AUTH` moves no content out of it, and an uninstall never deletes it. The root package
  itself never counts for "below a package held so or in such a namespace" (here and for `fioriAuthContent`
  above): it is the parent you chose for the project, so the project's packages directly below it (entries with
  `parent` `ROOT`, the `fioriAuthContent` packages) are the project's: installed there also when the root is in
  a namespace this system only receives, and deleted by a whole-project uninstall in that case and also when
  abapGit holds the root for another repository (for example registered after the installation; an installation,
  update or repair then stops, see above). The uninstall never purges the root itself. Only the packages between
  the root and an entry count. A repository package is
  the project's by its abapGit registration, wherever it lies: the kit registers it and pulls into it, and an
  uninstall purges it like any repository package. When it is not listed in `packages`, the kit also moves it
  below its parent when it sits below another package (`PKG_REPARENT`, critical). When it is listed in
  `packages` and lies below, or has as its `parent`, a package held so or one in a namespace this system only
  receives (or a package below one), the kit leaves it where it is: no `PKG_REPARENT`, `PKG_ATTR`, `PKG_LANG` or
  `PKG_TEXT`, and it is not part of the root package's tree – it is still registered, pulled and purged. A
  package below a repository package that is not the project's is never touched – it stops the uninstall
  (`REPO_NAMESPACE`, see [Uninstall](#uninstall)). No package held so – a repository package, an
  entry of `packages`, a `fioriAuthContent` package or a subpackage below them – nor any package below it gets
  `PKG_ATTR`, `PKG_LANG` or `PKG_TEXT`. `PKG_OBSOLETE` lists neither such a package nor an empty package with such
  a package, or one in a namespace this system only receives, anywhere below it: deleting it would take that
  package along. To let the kit manage it, remove that registration in abapGit (*Remove* – the objects stay) and
  run again.
- **A package in a namespace this system only receives:** an installation does not keep such a package out of the
  project the way an uninstall does (`REPO_NAMESPACE`, see [Uninstall](#uninstall)). An existing package in a
  namespace with the role *C* in `TRNSPACE` that is not the project's own (e.g. SAP's `/DMO/FLIGHT`) is never moved
  below the root or another parent (no `PKG_PARENT`, no `PKG_REPARENT`) and gets no `PKG_ATTR`, `PKG_LANG` or
  `PKG_TEXT`; a `fioriAuthContent` package in such a namespace stops the installation (error `REPO_FOREIGN`,
  above). When the descriptor names it as a repository package and abapGit holds it for no repository, the
  safe step `REPO_MISSING` registers the repository on it (with the deletion of empty subpackages with change
  recording described in [Authorizations](#authorizations-of-the-installing-user)) and `REPO_PULL` pulls into
  it; objects there that the pull would overwrite, or same-named objects in other packages, are overwritten or
  moved only with a go for `REPO_TAKEOVER` (critical, the row lists them). An uninstall later keeps the package
  (`REPO_NAMESPACE`).
- **Files that still differ after a pull** (`REPO_DIFFSTAYS`, warning, real run only): the kit pulled the
  repository completely in this run – no error message, nothing skipped for data loss, no package without change
  recording – but the same files still differ from GitHub: abapGit writes them differently from the files in Git,
  e.g. a final line break. Another pull would change nothing, so the kit does not pull it again and the run goes
  on with the next steps (launchpad content included). Click the row for the files (heading **Files that
  still differ**); each is also a detail row in the run log. The cause is in the project's files, not in your
  system: report the listed files to the project's maintainers, who align them in Git. Until they do, the state
  stays: the kit knows it only within one real run, so every later real run pulls that repository once more
  before the warning comes back, and every test run lists that pull as a step. A pull with errors is
  no such case: the kit pulls the repository again in the next round and shows the errors (`PULL_LOG`).
- **Content for another release** (`RELEASE_OBJ`, warning): objects in a package meant for another release or
  stack. A run never deletes them, because something may still use them. Delete them yourself if nothing uses them,
  or give the go `S_GO = RELEASE_OBJ` ([without the screen](#call-without-the-screen-submit-job-ai)).
- **Objects:** the details of the result row (shown when the result opens) count the objects of the project –
  the packages of its descriptor
  below the root package – before and after the run
  (`objects of this project (packages of its descriptor below ZROOT): 0 at start, 25 at end (+25)`). The run
  details (in the details of the result row, and as rows at the end of the list) name the descriptor source, the requests that were used
  – or why none was needed
  (test run, packages that record no changes, a client that records no customizing changes) –, the repositories
  and the row counts.
- **Init classes** (`REPO_INITCLASS`, critical): a repository whose descriptor names an init class (`initClass`)
  gets it as a step after the pulls and before the checks – when the run installs, pulls or takes over the
  repository, and also later as long as the class has not run successfully since the repository last changed
  (after **Run safe steps** without the click, with **Run init classes** off, after an exception, or when you
  completed the repository by a click in an earlier result). Otherwise the row is green, `not needed`, and an
  installed project stays `all fine, nothing to do`; to force the class, give `S_GO` `REPO_INITCLASS`
  ([without the screen](#call-without-the-screen-submit-job-ai)).
  It is code of the repository and runs with your user and your authorizations (in a job: the job's user), so it
  is critical: it runs with **Run all steps** or a click in the column **Action (click)** of its row in the open
  result of a real run; with **Run safe steps** it waits for your go. When other steps of the run are still
  open or failed (e.g. `REF_PROJECT` waiting for its go), the class waits for them (with **Run all steps**: red,
  `Not run - other steps …`): run or repeat them by a click, then click **Action (click)** of the init class row
  in the same result – or start a new real run. Every other open or failed step of the run blocks the class,
  also in a new real run and with `S_GO` `REPO_INITCLASS`: a step you choose not to run keeps the init class
  from running. This includes the pull, takeover or branch switch of its own
  repository: the class is checked only after them (a class that only comes with the switch is not judged before). A test run names the class as a step, without checking it; a
  click in the column **Action (click)** of its row in a test run's result shows a hint and runs nothing (a click
  on `REF_PROJECT` there starts a real run of the referenced project with all its steps – its init classes run too,
  without a go of their own, unless **Run init classes** is off). **Run init classes** (`P_INIT`) off skips the classes for one run.
  The row's result shows `Output: ` and up to 245 characters of the output (longer: the first 242 and `...`;
  `No output` when it writes nothing). When the class raises an exception, the row is red and names it – report
  it to the project; a click in **Action (click)** of the row, or the next real run, runs it again. The open
  database changes are rolled back, but what the class committed, explicitly or implicitly (RFC, `WAIT`,
  `SUBMIT`, a started job), stays. A runtime error (dump), or an error message the class sends, ends the whole
  run before the checks; the run log then shows the run as still running, without its result: run again with
  **Run init classes** off and report it to the project.
  The kit runs the class only when it is a class of the repository's package tree that implements
  `IF_OO_ADT_CLASSRUN`, the repository is completely pulled and the run did not stop before – otherwise the row
  says why: "not a class of …" or "does not implement …" is an error of the project – report it there; a package
  that another abapGit repository holds (`REPO_FOREIGN`) does not get it either. **The init class is code from
  the repository**, and its newest version runs with every update that changes its repository: install only
  projects you trust, read the class and the code it calls at the branch you install, or switch **Run init
  classes** off and run it yourself. An uninstall does not undo what an init class did outside the project's
  objects (data in other tables, customizing, jobs): ask the project how to remove it.
- **Launchpad caches** (`LP_CACHE`): after the launchpad changes of a real run – catalogs, apps, role, business
  catalog, user assignment, or their deletion – the kit asks the app deployer once, after the last launchpad
  change of the run (before the checks), to clear the launchpad caches. A step you click in the result does it
  right after the step. Read the row for what was cleared: all caches (`/UI2/INVALIDATE_GLOBAL_CACHES`), or only
  those of your user and `P_USER` when you lack the authorization for the global report (`S_PB_CHIP`, `CHIP_NAME`
  `X-SAP-UI2*`, `ACTVT` `06`). The global clearing affects all users in all clients: their next launchpad start is slower; the UI5 resources
  are reloaded for all users in either case. A
  clearing that was only partial or failed, or an older app deployer (then [update the kit](#update-the-kit)), gives a warning row: run transaction `/UI2/INVAL_CACHES` or have an administrator run it.
- **Checks:** after a real installation the kit runs the unit tests of every installed repository of the project –
  a pull of one can break the tests of another that uses it – and ATC of the repositories selected for the run. ATC
  uses the system default check variant (transaction ATC, Setup). If that is missing or broken, SAP's ATC API cannot
  run at all: the kit leaves ATC out, the `VERIFY_ATC` row says `ATC NOT VERIFIED` and how to fix the setting, and
  the run is yellow, not green.

## See the installed projects

At the bottom of the screen the list **Installed projects** shows every project installed with the kit in this
client: the last real installation per entry repository in the [run log](#read-the-run-log) that a blocker did
not stop, without the ones whose repositories the clean uninstalls since then removed completely and the ones
whose root package is gone. A clean uninstall removes its checked repositories from the list: its summary says
`all fine` or `done, N warning(s)` (verdict `G`), and it has no row `UNINST_JOB_RUN` (a job runs its code, so a
checked repository of the project stayed). Other warnings do not keep the project listed: e.g. `UNINST_AUTH` for
authorization objects that stay, `UNINST_REFKEPT` for a reference that stays, `KIT_OUTDATED`, and `REPO_FOREIGN`
(another abapGit repository holds the package) or `REPO_NAMESPACE` (the package is in a namespace this system only
receives) – such a package stays, but it is not the project's: a clean uninstall takes such a repository off the
list as well, checked or not, so it never keeps the project listed. An uninstall with a row `UNINST_JOB_RUN`, with
steps still open
(e.g. critical steps waiting for a go, or only the safe steps run) or with errors removes nothing, even if it
removed some repositories: the run log keeps no result per repository, so the list keeps a project rather than
drop it too early. After such a run the project stays in the list with the repositories it had, until a clean
uninstall
removes them or a new installation replaces the entry. A project of which clean uninstalls removed only some
repositories – in one run or in several – stays in the list with the rest.
Columns: project (the entry repository's name), state,
entry repository, root package, the installed version with the branch and commit it was installed from (e.g.
`0.2.0 (main 1a2b3c4)`), the version on GitHub (descriptor key `version` on branch `main` of the entry repository,
also for a project installed with `P_BRANCH`; read once when the screen opens, about 5 seconds at most for all
projects) and the last real run. A private repository (SM59 destination) is not read for the list. The state compares
the two: `up to date`, `update available`, `installed (no version)` (the descriptor
has no `version`), `GitHub not checked (…)` with the reason (`private repository`, `time limit` or
`descriptor not readable`), or `last run had errors`. The last real run shows date, time, `Install` or
`Uninstall` and its result: `fine` (`all fine`), `warnings` (`done, N warning(s)`), `steps open` (also for ATC
not verified) or `errors`; click it to open that run's result (for reading: to run its open steps, load the project
and start a new test run). A project whose last real run is an uninstall with `steps open` or `errors`, or with
`warnings` among them `UNINST_JOB_RUN`, stays listed with all the repositories it had.

- A real run that a blocker stopped before any change (a row with prio 0, e.g. `NO_REQUEST`) does not decide the
  state; the state names it as "last … blocked". A run still running is not counted until it ends.
- The list is not shown in a job or a call without screen, and not before the first installation.

### Update an installed project

Double click a project (or click its name or URL; a click on its cell **Last real run** opens that run's
result instead): the screen gets the settings of its last installation – URL,
destination, root package, the optional repositories (installed ones stay checked), the Fiori level, and the
request if it is still open – in mode Install with a test run. The branch is not filled in
([Projects on another branch](#projects-on-another-branch)). The list runs nothing itself: check the test run,
then choose a real run and F8. A new project: enter its entry repository below and press **Load**; after its first
real installation it is in the list.

**Without the screen (scripts, an AI):** `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )` returns the same projects with
their settings (`REPO_URL`, `ROOT_PACKAGE`, `VERSION`, `BRANCH`, `COMMIT_SHA`, `GIT_DEST`, `REPOS`, `STAGE`,
`TRKORR`, last run) – use it rather than your own SQL. What it does: it reads the rows of `ZAIK_RUN` with
`TEST_RUN` empty, `RUN_MODE` `INSTALL` or `UNINSTALL` and an end time, per `REPO_URL` compared without case and
without a trailing `/` or `.git`. The newest of these runs is the project's last run – a run that ended not green
and has an item with `PRIO` 0 (a blocker stopped it before any change) is skipped. From there it goes back to the
newest `INSTALL` run that a blocker did not stop (`VERDICT` `G`, or no item with `PRIO` 0); a project without one
is left out. An `UNINSTALL` run in between counts only with `VERDICT` `G` (`WARNINGS` may be above 0) and no item
in `ZAIK_RUN_ITEM` with `CATEGORY` `UNINST_JOB_RUN`: the repositories checked in its `REPOS` (`X`)
are then taken as gone. Any other `UNINSTALL` run does not count, whatever it removed –
the run log has no result per repository. Left are the
repositories checked in the `REPOS` of the `INSTALL` run that no counted uninstall removed, and `REPOS` returns
only these. When an uninstall counts, the project is left out if nothing is left, or if that uninstall or the
installation has no `REPOS` (runs before kit 0.2). The settings come from that `INSTALL` run, branch and commit
from the newest `INSTALL` run that recorded a commit; a project whose root package no longer exists is left out. To
update one, call the kit with `SUBMIT` and
these values.

## Uninstall

The same report in mode **Uninstall**. The screen shows for every repository whether it is installed
(`installed, N object(s)`, `only empty packages` or `not installed`); every repository whose package exists is
checked, also one with only empty packages. Uncheck what should stay: to remove only an optional part (e.g. the
demos), check only that one.
A repository that depends on a removed one goes as well (row `UNINST_ADDED`). A partial uninstall removes the
launchpad apps and job catalogs (SU24 values) of the removed repositories; the catalogs, the business catalog, the
role and the packages for Fiori and authorization content go only when no repository of the project stays
installed: every repository is checked, or the unchecked ones are not installed (their package does not exist) or
their package belongs to another abapGit repository (`REPO_FOREIGN`; not one abapGit cannot answer for: that
one counts as installed) or is in a namespace this system only receives
(`REPO_NAMESPACE`). On the screen a real uninstall asks for
confirmation first: it names the checked repositories, the number of objects it deletes, the request (when given)
and "Not reversible." – with `P_UNREF` checked and references in the descriptor also "if the whole project goes,
also referenced projects no other uses" (without their names: the test run's `PLAN_WHAT` names them).
SAP's popup shows at most 400 characters of this text: with many long repository names
its end can be cut off. A `SUBMIT` or job does not ask. A project whose installation descriptor says
`"uninstallable": false` (for example the kit's own tools) has no mode Uninstall.

**Referenced projects** (descriptor key `references[]`, optional ones included) stay installed, unless you check
**Also uninstall referenced projects no other project uses** (`P_UNREF`; shown only in mode Uninstall, default
off). It works only for an uninstall of the whole project – every installed repository checked (one with a row
`REPO_FOREIGN` or `REPO_NAMESPACE` may stay unchecked: it is not the project's – except one abapGit cannot
answer for, which counts as installed); a partial
uninstall keeps every reference (row `UNINST_REFKEPT`). With it, each referenced project that is installed (a
repository package of its descriptor exists outside a namespace this system only receives – the `REPO_NAMESPACE`
rule below, seen from your project) is uninstalled after your project is gone, by its own run of the kit
for its entry repository (critical step `UNINST_REF`, a child run in the run log with `PARENT_ID` = your run):
without dialog, with all its uninstall steps, below the root package it is installed in, at your run's Fiori
level, recorded in your requests ("Record changes in request", roles in the customizing request for roles); the
child run passes the option on to that project's own references. The child run gets no repository selection: it
removes **every installed repository** of that project, its optional ones too (e.g. demos installed later with its
own entry repository), although your installation installed only its required ones. It gets no `S_GO` either:
usages of that project outside it stop the child run (`UNINST_USED` – your run's go is not passed on); then
uninstall that project with its own entry repository. The `UNINST_REF` row shows the child run's result (its
summary; red when the child run is red).

A referenced project stays when another installed project names its entry repository in the `repositories` or
`references` of its descriptor. Installed means here: listed in **Installed projects** and a repository package of
its descriptor exists – also a project an uninstall removed only in part, and a project that an uninstall which did
not end clean (steps open, errors, or a row `UNINST_JOB_RUN`) left in the list, as long as one of its repository
packages still exists. A
project whose descriptor cannot be read counts as naming it as long as it is listed in **Installed projects**
(until a clean uninstall takes it off, see [See the installed projects](#see-the-installed-projects)). Then a
warning row `UNINST_REFKEPT` names those projects. An unreadable descriptor is always the case for another installed
project from a private repository: an SM59 destination routes only the private repositories of its own
run, so the kit cannot read that project's descriptor here – while such a project is listed in **Installed
projects**, `P_UNREF` uninstalls no reference at all. A referenced project also stays, with a warning row
`UNINST_REFKEPT` that names the reason, when its own descriptor says `"uninstallable": false`, or when you have no
`S_DEVELOP` for the root package it is installed in (its child run would need it – see
[authorizations](#authorizations-of-the-installing-user)); both are checked before anything is deleted. A reference
that is not installed (no repository package of
its descriptor exists outside such a namespace, e.g. a reference whose packages are only SAP's `/DMO/` content) or
whose own descriptor cannot be read gets no row and stays. The test run plans the
`UNINST_REF` rows and names the referenced projects in `PLAN_WHAT` ("referenced project <NAME>"); the child run
starts only in the real run. While steps of your project are still open, the row only announces the later run, and
the step itself comes in the round after your project is gone: **Run all steps** gives its go, with **Run safe
steps** it waits for a click. Only a new installation brings the referenced project back.

**Run it:** first the test run, then **Run all steps – including critical ones**. Every uninstall step (`UNINST_*`)
is critical: with **Run safe steps** nothing of the project is deleted, the steps wait for a click in the column
**Action (click)** of their row.

- **The test run shows only the first round.** The real uninstall works in rounds: per repository first the
  launchpad content, then scheduled jobs, application logs, objects and packages, one step per repository and
  round; a repository that others use waits until they are gone (row `UNINST_WAITING`, "waits: the repositories
  that use it are uninstalled first"). The test run lists the steps of the first round only, and the step count
  in its verdict counts only these – e.g. `1 step(s), 1 CRITICAL: delete launchpad content (api); further rounds
  remove the rest listed in PLAN_WHAT`. What the whole uninstall deletes is in the row `PLAN_WHAT` (after the rows that need
  attention) ("Would delete: …").
  **Run all steps** runs all rounds and removes everything `PLAN_WHAT` lists (not what an init class did outside the project's objects), except what a
  row says stays
  (`UNINST_AUTH`, `REPO_FOREIGN`, `REPO_NAMESPACE`); a referenced project it lists (`P_UNREF`) goes by its child run,
  which
  `UNINST_USED` can stop. A click in the column **Action (click)** runs that one step only – do not remove a project
  row by row.
- The plan rows of the repositories say `to be removed` in the test run and `gone` after the real uninstall – except
  a repository the kit keeps: `<other repository> - left as it is (REPO_FOREIGN)` or
  `namespace /<NS>/ - kept (REPO_NAMESPACE)`, checked or not. `PLAN_WHAT` does not name such a repository.
- **Business catalogs that use the project's apps** (`UNINST_LP_REF`, hint): business catalogs, also ones outside
  the project, reference apps of the project's catalog. After the uninstall they show nothing for these apps. A new
  installation creates the apps with the same IDs, so the references work again without changes.

What the uninstall removes and checks:

- Removes the repositories in the reverse order of the installation, and before them what would be left behind:
  scheduled and released jobs of any user that run their code, their application logs in this client, and the
  launchpad content the kit created – the role with the assignments of all users too, unless you choose a lower
  Fiori level; the role deletion goes into the customizing request for roles. On the screen, mode Uninstall
  preselects **My user**. A `SUBMIT` or a job runs at the level it passes; passing none means **Developer**: the
  role with its user assignments and the business catalog's references to the project's apps stay. Pass
  `p_lpbas` or `p_lpusr` as `abap_true` (the other two buttons of the group as `space`) to remove them too, as in
  the example below.
- Authorization objects that a role or SU24 values outside the project still use stay (row `UNINST_AUTH`, a warning;
  it does not keep the project in [Installed projects](#see-the-installed-projects)). The kit
  itself stays.
- Only the project goes: the repository packages and the packages the installation descriptor names (with the
  Fiori and authorization content), each with every package below it, also one the descriptor does not name. The
  root package, objects directly in it and the other packages below the root (not the project's packages or below
  them) stay, and so does every package another abapGit repository holds or that is in a namespace this system
  only receives (`REPO_FOREIGN`, `REPO_NAMESPACE`, below) – a repository package as well as an entry of
  `packages` (e.g. `/DMO/FLIGHT`) or a `fioriAuthContent` package – and every package below them, also an entry
  of `packages` below such a package (in the system, or by its `parent` in the descriptor): that one is not
  the project's
  either. A package of the project with a subpackage another abapGit repository holds or one in such a namespace
  (or one abapGit cannot say who holds) could not be deleted without it, so the uninstall then deletes nothing at
  all, see the blockers below. Move the subpackage out (SE21) and run again.
  For an app on a service binding outside the project only its launchpad content goes; the binding and its SU24
  values stay with their owner.
  The objects of the project's packages below the root (row `UNINST_OBJ` "Root tree") are deleted with the abapGit
  API without a purge; the empty packages go afterwards (`UNINST_PKG`). The root package itself is never purged
  with abapGit: a root that is, or lies below, one of the project's own packages stops the uninstall before any change
  (`ROOT_IN_DESC`, see step 2 of [Install, update or repair](#install-update-or-repair)).
- The kit checks every selected repository first – except one whose own package it keeps (warning `REPO_FOREIGN`
  or `REPO_NAMESPACE`): its
  package is not deleted, so its locks, transport route and users outside the project are not checked (no
  `UNINST_LOCKED`, `UNINST_ROUTE`, `UNINST_USED`, `UNINST_IGNORED` or `UNINST_COLLECT` for it). If one of the
  following applies to any of the others, it is an error and the uninstall deletes **nothing at all** – fix it,
  then start again:
  - **abapGit cannot say who holds a selected repository's package** (`REPO_FOREIGN`, error): abapGit reported an
    error when the kit asked it. The kit does not guess: the run stops before any change – no referenced
    project goes either (`P_UNREF`) – the row says "nothing is uninstalled; run again when abapGit answers",
    and no repository counts as removed. Run again once abapGit answers. An unselected repository abapGit
    cannot answer for is no blocker: it counts as installed, so the uninstall is partial and keeps the
    project's launchpad and authorization content and its references (`UNINST_REFKEPT`).
  - **A subpackage that is not the project's below a repository package** (`REPO_NAMESPACE`, error): below the
    repository's package lies a package in a namespace this system only receives or one another abapGit
    repository holds (or abapGit cannot say who holds it); the row names it and, in brackets, why: the received
    namespace (`received namespace /<NS>/`), the other repository's abapGit registration, or that abapGit could
    not say who holds it. abapGit's purge and the project's root content would delete it with the repository.
    The run stops before any change – no referenced project goes either (`P_UNREF`). Move it out of the
    repository package (SE21); where abapGit could not say who holds it, just run again. The other blockers of
    that repository are checked in the run after that.
  - **A subpackage that is not the project's below another package of the project** (`REPO_NAMESPACE`, error,
    only when the whole project goes): below an entry of `packages`, a `fioriAuthContent` package or a package
    below them lies a package in a namespace this system only receives or one another abapGit repository holds
    (or abapGit cannot say who holds it). The project's root content would have to delete the package of the
    project and cannot take the subpackage along; the row names both packages and, in brackets, why (as above).
    The run stops before any change, referenced projects included. Move the subpackage out of that package
    (SE21) and run again; where abapGit could not say who holds it, just run again.
  - **abapGit cannot say who holds another package of the project** (`REPO_FOREIGN`, error, only when the whole
    project goes): for an existing `fioriAuthContent` package or entry of `packages`, or a package above it up to the
    root, abapGit reported an error when the kit asked it. The kit would leave that package out and the run could end
    green while it and its
    content stay, so the run stops before any change, referenced projects included; the row says "nothing is
    uninstalled; run again when abapGit answers". Run again once abapGit answers. The kit checks this and the
    blocker above only when the root package exists and no other blocker is left except a missing request
    (`NO_REQUEST`).
  - **Missing `S_TABU_DIS`** (`NO_AUTH_DEV`): see
    [Authorizations](#authorizations-of-the-installing-user); the last steps of every uninstall need it.
  - **No request although packages record changes** (`NO_REQUEST`): enter a workbench request in "Record
    changes in request" – the uninstall records the deletion of the project's objects and packages, like an
    installation.
  - **Objects locked in another user's request** (`UNINST_LOCKED`): release that request in SE09 (its owner or
    your transport administration) – only if everything in it may go to the follow-on systems: the release exports
    all its objects and deletions, also changes that have nothing to do with the project. Sort and compress a
    request with duplicate entries first. If the lock is in one of your own requests and "Record changes in
    request" is empty, enter a request there instead (your own requests are then merged into it,
    `UNINST_COLLECT`).
  - **Packages on another transport route** (`UNINST_ROUTE`): use a request with the right target.
  - **Objects outside the project use it** (`UNINST_USED`: CDS select from, association or value help, ABAP
    types; also users of those users, up to three steps): uninstall the other project first, then this one; install
    them again in the reverse order. The list comes from SAP's where-used index: an object the index does not know
    is missing from it (rebuild the index with report `SAPRSEQB` as a background job – it can run for hours). The
    only go is `S_GO = UNINST_USED` (below); **Run all steps** does not give it. With that go the uninstall goes on
    and a warning row `UNINST_IGNORED` names the objects outside the project that the where-used index lists: those
    objects break (they cannot be activated until the project is installed again). Use it only when you may not
    change them and will reinstall the project.
- **Objects locked in another request of your own** (`UNINST_COLLECT`, critical): the kit merges that request into
  your request (`P_TRKORR`) like SE09 *Request/Task → Merge* – only when every entry of that request, sub-objects
  included, belongs to the project.
- **A job of the project is running** (`UNINST_JOB_RUN`, warning): the repository waits and stays installed, so a
  run that executes steps ends red with the error `NOT_FINISHED` (a warning instead while critical steps still wait
  for your go), and [Installed projects](#see-the-installed-projects) shows the project with `last run had errors`.
  Start the uninstall again when SM37 shows the jobs finished.
- **A package held by another repository** (`REPO_FOREIGN`, warning): abapGit holds the repository's package for
  another repository (another URL or owner, or an offline ZIP import). The kit never uninstalls it: objects,
  package and that registration stay.
- **A package in a namespace this system only receives** (`REPO_NAMESPACE`, warning): the repository's package is
  in a namespace with the role *C* (recipient) in table `TRNSPACE` – e.g. SAP's `/DMO/` demo content – that is not
  the project's own. The namespace is the project's own only when the package of the project's entry repository
  (the repository of `P_URL`, as the descriptor gives it) is in it; the root package (`P_ALL`) does not count. With
  a raw descriptor URL (`….json`) or `P_DESC` no repository matches `P_URL`: then no such namespace is the
  project's own, and every package in it stays. The kit never
  uninstalls it, whether abapGit registers it for this project, for no repository or for another one (then the row
  is `REPO_FOREIGN`): other projects or SAP content may use it. Objects, package and any abapGit registration stay;
  remove them yourself in abapGit (*Uninstall*) and SE80 if nothing uses them. A project in its own namespace (the
  namespace's own vendor) uninstalls its packages there as usual. A package in
  the customer namespace (`Z`, `Y`) or in a namespace with another role is not covered by this rule.
- A repository that is still installed at the end of an uninstall is an error (`NOT_FINISHED`) – except one whose
  own package has a warning row `REPO_FOREIGN` or `REPO_NAMESPACE`: the kit never uninstalls it.
- Jobs and logs of other clients and systems are not transported – uninstall there too.

The go for usages outside the project, from your own code:

```abap
DATA lv_go TYPE c LENGTH 14.
DATA lt_go LIKE RANGE OF lv_go.
lt_go = VALUE #( ( sign = 'I' option = 'EQ' low = 'UNINST_USED' ) ).
SUBMIT zaik_install_and_repair
  WITH p_url    = 'https://github.com/<owner>/<entry-repository>'
  WITH p_inst   = space                   " pass every button of a group: P_INST is the default
  WITH p_uninst = abap_true
  WITH p_test   = space
  WITH p_safe   = space
  WITH p_full   = abap_true
  WITH p_lpdev  = space                   " level My user, as on the screen: without it the role, its user
  WITH p_lpbas  = space                   " assignments and the business catalog's references stay
  WITH p_lpusr  = abap_true
  WITH p_trkorr = 'DEVK900123'
  WITH p_rltrk  = 'DEVK900124'            " customizing request for the role deletion (client with recording)
  WITH s_go     IN lt_go
  WITH p_nodisp = abap_true               " without it, a call from a dialog program uninstalls no repository
  AND RETURN.
```

On a sandbox, [`ZAIK_REGRESSION`](#check-a-project-on-a-sandbox-regression-run) with `P_USEGO` does the same.

**Check that it worked:** the verdict of the real uninstall says `all fine` or `done, N warning(s)`
(e.g. `UNINST_AUTH` for authorization objects that stay, `UNINST_REFKEPT` for a reference that stays,
`REPO_FOREIGN` or `REPO_NAMESPACE` for a repository package that stays, or `KIT_OUTDATED`) – no error, nothing
open; `PLAN_WHAT` says "Deleted: …" with nothing still to delete; the plan rows of the removed repositories say
`gone` (a repository the kit keeps: `left as it is (REPO_FOREIGN)` or `kept (REPO_NAMESPACE)`); and your request
holds the deletions. In
[Installed projects](#see-the-installed-projects):

- after `all fine`, or `done, N warning(s)` without a row `UNINST_JOB_RUN`, the project is gone from the list (or
  shows only the repositories that stay) – also with a warning row `REPO_FOREIGN` or `REPO_NAMESPACE`: that
  repository's
  package stays in the system, but it is not the project's, and the uninstall takes it off the list, checked or
  not. A repository whose package abapGit could not say who holds (an error) is never taken off the list that way: an
  unselected one stays listed as installed;
- a package that stayed with `REPO_NAMESPACE` stays with every later uninstall too, also once no abapGit
  repository holds it any more;
- a package that stayed with `REPO_FOREIGN` stays only as long as the other registration exists. Once that
  registration is gone from abapGit (e.g. removed there by whoever installed it), the kit treats the package as the
  project's: a later uninstall of the project with that repository checked (the screen checks every repository
  whose package exists) deletes it with the rest – unless the package is in a namespace this system only receives
  (`REPO_NAMESPACE`, above). For a package in the customer namespace (e.g. `Z…`) this stays so: check the test run's
  `PLAN_WHAT` before every real uninstall;
- after a row `UNINST_JOB_RUN` (a job runs its code), the run ends red (`NOT_FINISHED`, above) and the project
  stays listed with `last run had errors` until an uninstall started after SM37 shows the jobs finished ends clean.

An uninstall with steps still open (e.g. waiting for a go) or errors did not complete; it also keeps the project
listed with all its repositories.

## Update the kit

The first block of the selection screen, **abapGit Installation Kit**, shows the installed version and compares it
with GitHub when the screen opens (5 seconds at most), and again at F8:

- **GitHub: up to date** – nothing to do.
- **GitHub: not checked** – neither the direct download nor abapGit reached GitHub (offline, no SSL, a timeout); the
  status bar names the reason. The screen works as usual; **Update kit anyway** pulls the kit all the same.
- **GitHub: 0.3.0 – update first** (or **changed – update first** for a newer state of the same version, with the
  branch when it is not `main`): the kit is outdated and the rest of the screen is locked – only **Update kit**
  works. It pulls the kit's repository `$ZAIK` and its tools (`KIT_UPDATE`) and starts the kit again on the new
  version. The kit's repository stays on the branch it is registered on in abapGit (else `main`); each other tool
  is pulled from that branch where its repository has it, else from `main`. A message says what happened (updated
  from X to Y, already up to date, or failed). If the update fails,
  the message names the reason and the screen stays locked; update by hand in abapGit (repository of package
  `$ZAIK`, Pull).

A run without the screen (job, SUBMIT) on an old version goes on and shows the warning `KIT_OUTDATED` (an outdated
tool: `KIT_UPDATE`) at the end of the list; only a missing tool (e.g. the app deployer on a new system) is
installed by the run itself (not by a regression run).

**From the pasted 0.1 Beta** (its result list shows the version `1.0.0`): a report `ZAIK_INSTALL_AND_REPAIR`
pasted into `$TMP` updates itself the same way: its next run pulls `$ZAIK`, and abapGit moves the report from
`$TMP` into `$ZAIK`. Start it again afterwards.
[`installer/zaik_install_and_repair.abap`](../installer/zaik_install_and_repair.abap) stays a copy of
[`src/zaik_install_and_repair.prog.abap`](../src/zaik_install_and_repair.prog.abap) for these systems.

## Call without the screen (SUBMIT, job, AI)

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

## Check a project on a sandbox (regression run)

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

## Read the run log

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
