# Changelog

Legend: `+` added, `*` changed, `!` fixed, `-` removed, `[BREAKING]` you must act.

## v0.5.0 (Beta) – 2026-12-30

Bug fixes. The descriptor format, the parameters and the run log stay as they are. Tested on the ABAP Platform 2023
developer trial (`SAP_BASIS` 7.58), with this version not yet on a 2025 release, see
[Limitations](README.md#limitations).

**New in short**

- An update names the objects that are gone on GitHub and deletes them only with your go. Objects you created in the
  project's packages stay
- An uninstall job without repository names stops. Before, it removed the whole project with the data in its tables.
  Only a job with `P_NODISP` still does that
- Runs that looked better than they were are yellow or red now and say why

**How to update from 0.4**

1. Read "You must act" below.
2. Start the kit on the screen and press **Update kit**. A job does not update the kit.
3. Make a test run of your project before the next real run: it can name objects that earlier updates left.

**You must act**

* [BREAKING] **You uninstall in a background job:** without repository names in `S_REPO` and without `P_NODISP` the job
  now stops before any change (`REPO_UNNAMED`). The check boxes in a variant do not count in a job. Name the
  repositories in `S_REPO`; `*` means all. With `P_NODISP` nothing changes: an empty `S_REPO` still means all
  repositories, with the data in their tables
* [BREAKING] **Your update jobs run with `P_SAFE`:** when a project deleted objects on GitHub, that repository now waits
  for your go (`REPO_TAKEOVER`) with all its changes, and so do the repositories that depend on it. The run is
  yellow. Read the list in the row, then start the kit on the screen and click the step. `S_GO` = `REPO_TAKEOVER` in
  a job is a standing go: it also overwrites objects changed in your system

**Install and update**

* ! Objects deleted on GitHub were not named when nothing else changed, and the run ended green. Now `REPO_TAKEOVER`
  names them; your go deletes them. A table that holds data stays
* ! A pull with your go also deleted objects you had created in a package of the project. They stay now, and the list
  no longer names them
* ! A package the project gave up keeps its language version, software component and transport layer. Before, a Standard
  ABAP package could become ABAP Cloud, and the request could not be released
* ! A package text changed by hand no longer needs your go: the kit sets the text itself (`PKG_TEXT`)
* ! A project installed again with the still open request of its uninstall is complete in that request: the SU22 values
  of its services were missing in the object directory
* ! A test run with a request that does not exist compares the repositories with GitHub all the same and names a waiting
  update. It said "all fine"
* ! A connection to GitHub that breaks is named as such. The run asked for a login instead
* + A hint names an app that is not created because its BSP application is not in the system (`LP_APP_WAITING`). It
  comes from ABAP Fiori Deployer 0.4, which **Update kit** installs as well
* The kit now works with ABAP Fiori Deployer 0.4:
  [what changed there](https://github.com/brandeis-consulting/abap-fiori-deployer/blob/main/CHANGELOG.md)

**Private repositories**

* ! An abapGit user exit of your own no longer stops every run with a destination. It has to read the destination, see
  [Private repositories](docs/private-repositories.md#what-the-kit-does-with-the-destination)

**Uninstall**

* ! The test run names inactive versions of other users before anything is deleted (`UNINST_INACT`)
* ! An object that exists only as an inactive version of another user is not deleted. The run now names it and ends
  red; before, it ended green. Known limit, what to do:
  [Uninstall](docs/install-a-project.md#uninstall)
* ! With the go `UNINST_USED` the result keeps the list of objects outside the project that no longer work, and the run is
  yellow
* ! SU24 values of the project no longer stop the merge of your own requests (`UNINST_COLLECT`)
* ! No short dump in the clean-up of a left-over source (`DRAFT_NOTADIR`) on releases that lack one of SAP's tables

## v0.4.0 (Beta) – 2026-12-29

All changes since v0.2.0. 0.3.0 Beta was only on `main`, without a release; its changes are part of this version.
Tested on the ABAP Platform 2023 developer trial (`SAP_BASIS` 7.58), with this version not yet on the 2025
trial, see [Limitations](README.md#limitations).

**New in short**

- One project can bring the projects it needs, install packages only on some releases, and run a class after the
  installation
- Install from another branch; remove a single repository
- Fewer pulls that lose something: tables that would lose data are left out, drafts and changed objects need your go
- The main authorizations are checked before a real run or an uninstall changes anything; some SAP checks only while a
  step runs
- The result list starts with what is open, and earlier runs can be opened again

**How to update from 0.2**

1. Read the two lists "You must act" below. Each point starts with who it concerns.
2. Start the kit on the screen and press **Update kit**. A job does not update the kit.
3. Double click your project in **Installed projects**, then test run and real run – or start your job.

**You must act – if you install projects**

* [BREAKING] **Everyone who starts a real run, also the users of your jobs:** a real run needs `S_DEVELOP`
  (`OBJTYPE` = `DEVC`, `DEVCLASS` and `OBJNAME` = the root package, `ACTVT` = `02`). Make a test run with that user:
  it names what is missing (`NO_AUTH_DEV`)
* [BREAKING] **You uninstall, or run steps that change SAP tables directly:** you need more authorizations, for
  `S_TABU_DIS`, ICF services, service bindings, classes and launchpad content. The test run of the uninstall names
  them; list: [Authorizations](docs/install-a-project.md#authorizations-of-the-installing-user)
* [BREAKING] **You deploy at level Basis or My user:** the role now also gets the project's job catalogs with their
  authorizations – also a role that already has users. Read `ROLE_UPDATE` in the test run
* [BREAKING] **Your system holds content in a package for another release:** it is deleted only with
  `S_GO = RELEASE_OBJ`, no longer with **Run all steps** (`P_FULL`)
* [BREAKING] **abapGit has a repository of the project on another branch than the descriptor names (default
  `main`):** it is no longer pulled. The run offers the switch (`REPO_BRANCH`), and `P_FULL` switches it. To stay on
  the branch, pass `P_BRANCH`. When the pull after a switch would overwrite objects of the system, the run lists
  them and stops. Save the changes you need in Git: the next run with `P_FULL` overwrites them
* [BREAKING] **abapGit holds your root package for another repository:** an installation, update or repair stops
  (`REPO_FOREIGN`). Remove that registration in abapGit (*Remove*, **not** *Uninstall*: the objects stay)
* [BREAKING] **Your root package is a package of the project or lies below one:** every run stops
  (`ROOT_IN_DESC`). Choose the package above it
* [BREAKING] **You run a job for a private repository on a system without abapGit's user exit:** the job creates
  the exit and stops (`GIT_RESTART`). Start it a second time
* [BREAKING] **Your programs read the run log:** `VERDICT` can be `Y` where it was `G`, and `ZAIK_RUN_ITEM` also
  has heading and group rows. Take the counts from `ZAIK_RUN`
* [BREAKING] **You call the app deployer in your own jobs or `SUBMIT` calls:** `ZAFD_APP_DEPLOYER` (package
  `$ZAFD`) is now `ZFAD_APP_DEPLOYER` (`$ZFAD`); the update removes the old one. Change the name in your calls

**You must act – if your project has an installation descriptor**

* [BREAKING] **A package name of yours ends with `_` and a year:** the name no longer means "this release or
  newer". Without `stacks` the package is installed on every release. List it in `packages` with every release it
  is for, e.g. `"stacks": ["2025", "2026"]`; the repository needs folder logic FULL
* [BREAKING] **Your `dependsOn` entries form a cycle, or a repository name is longer than 40 characters:** the
  descriptor is rejected. Correct it
* [BREAKING] **A job catalog of yours has `su24`:** it now reaches the role, a clean-up job too. Check your
  `jobCatalogs`, see [What the role gets](docs/make-your-project-installable.md#what-the-role-gets)
* **Your users still have kit 0.2:** it rejects `stacks`, `references`, `branch`, `initClass` and the new names
  `AC` and `NAC` of the language versions. Use them only when your users have kit 0.4. The earlier names are still
  read

**Install and update**

* + Install from another branch (`P_BRANCH`, or `branch` in the descriptor)
* + Install the projects yours needs (`references`), run a class after the installation (`initClass`), install
  packages only on some releases (`stacks`)
* ! A pull no longer deletes and recreates a view or an app when one of its files is missing on GitHub
* ! A table whose field gets another data element is updated when the type stays the same and the field does not get
  shorter. A table that would lose data is left out and named in the test run (`REPO_DATALOSS`)
* ! An inactive draft no longer replaces the version just pulled. A pull that loses a draft needs your go
* ! An update no longer asks for a go because of objects nobody changed. The first update with this version can still
  ask once
* ! New translations are pulled, also when nothing else changed
* ! A table that cannot be activated keeps its data elements, and the run names the table and the reason
* ! Inactive classes, methods and programs are activated, too
* ! A released or unknown request stops a real run before any change; a failed pull names the locked objects and the
  request that locks them
* ! An update of an app reaches the browser: the UI5 app index is recalculated
* The launchpad caches are cleared once per run, and the test run announces it

**Role and launchpad**

* + Level Developer names installed apps that the business catalog or the role does not show yet (`LP_APP_HIDDEN`)
* ! An app on a service binding outside the project, and several apps on one binding, get their tiles

**Result list and run log**

* The list has three parts: prerequisites, the run by round, the result with the open points first. A step that is
  done says what was done
* The run is no longer green when a repository could not be read on GitHub, an app has no published service, ATC
  could not run, or a step of the app deployer was skipped
* + **Show result** and **Last real run** open the list of an earlier run as it was; new fields in `ZAIK_RUN_ITEM`,
  see [Read the run log](docs/install-a-project.md#read-the-run-log)

**Uninstall**

* + Remove any repository alone; the ones that depend on it go as well. The role stays and, at
  level Basis or My user, loses their entries
* + **Also uninstall referenced projects no other project uses** (`P_UNREF`, default off)
* + Packages that abapGit holds for another repository, and packages in a namespace the system only receives (e.g.
  `/DMO/`) unless it is the project's own, are not moved, changed or deleted
* ! A pull no longer deletes packages; an empty one is offered for deletion (`PKG_OBSOLETE`)
* ! The run says that the open request of the uninstall blocks an installation with another request

**Kit update**

* ! The kit checks the new version for syntax errors before it replaces itself, and keeps the installed one if there
  are any. A version that brings new objects is not checked
* ! No short dump after an update that changes the run log tables

**Tools**

* ! `tools/abapgit-files` writes sources, descriptions and language versions as abapGit does, and handles an object
  that exists once per release

## v0.2.0 (Beta) – 2026-12-10

**Install and update**
* [BREAKING] The kit is an abapGit repository: `ZABAPGIT` → New Online → this repository, local package `$ZAIK`.
  A 0.1 report pasted into `$TMP` moves there with its next run; `installer/zaik_install_and_repair.abap` stays a copy
* [BREAKING] The kit updates only with the new button **Update kit**; an outdated kit locks the screen, a job or
  `SUBMIT` runs on with `KIT_OUTDATED`. A project run installs only a missing tool (`KIT_UPDATE`)
* Repositories are pulled after the ones they depend on (`dependsOn`), the uninstall goes the reverse way; the
  entry repository is pulled at the commit its descriptor was read from. `P_URL` may be a raw descriptor URL

**Root package and descriptor**
* [BREAKING] You choose the root package (`P_ALL`), required for a new installation; for an installed project the
  kit proposes its root. The kit never creates or changes it: `ROOT_MISSING`, `ROOT_LANG` and the new `ROOT_LOCAL`
  (local root with a request) stop the run, `ROOT_PARENTS` warns
* [BREAKING] `rootPackage` is no longer part of the descriptor: ignored with the hint `DESC_ROOT`; a package whose
  parent is that old name is rejected – write `ROOT`. A descriptor without `rootPackage` needs kit 0.2
+ Descriptor key `version`, shown in Installed projects (kit 0.1 rejects it)
* The root package is only the parent: uninstall, `FIORI_AUTH`, `PKG_OBSOLETE` and repairs act only on the
  packages the descriptor names

**Uninstall**
* Required repositories are always removed; one that depends on a removed one goes as well (`UNINST_ADDED`); all
  blockers (`NO_REQUEST`, `UNINST_LOCKED`, `UNINST_USED`, `UNINST_ROUTE`) show at once, nothing is deleted
* [BREAKING] Categories renamed: `UNINST_AUTH_KEPT` → `UNINST_AUTH`, `LOCK_FOREIGN` → `LOCKED_IN_REQ`
! The confirmation popup also appears when the report was started from SE38/SA38

**Screen and result list**
+ **Installed projects** at the bottom of the screen: state, root, installed and GitHub version; double click fills
  the settings of
  the last installation. Kit block with version, GitHub state, **Update kit**, **Last run** and **Show result**
+ [BREAKING] **Customizing request for roles** (`P_RLTRK`) for the Fiori levels Basis and My user, required when
  the client records customizing changes (`NO_ROLE_REQ`)
+ F4 for the workbench request, the customizing request and the SM59 destination
* Fields stay read-only until **Load**; the SM59 destination field appears only for private repositories
* Result list in reading order: headline `PLAN_WHAT`, `TEST RUN (nothing changed)` / `REAL RUN` with the next
  action, findings, then what is in place; fine rows of one topic grouped
* A dialog run stopped by the time limit is completed by the next run (`RUN_STALE`)
* Unit tests and ATC only for the selected repositories; a missing ATC default variant is a row, not a dump

**Without the screen and run log**
+ The run exports its `RUN_ID` to memory ID `ZAIK_INSTALL_AND_REPAIR`; `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )`;
  run log fields `PARENT_ID`, `ROOT_PACKAGE`, `REPOS`, `GIT_DEST`, `VERSION`
+ `ZAIK_REGRESSION`: install, uninstall or reinstall a project as a job; test run by default, real modes with a
  go; installing needs `P_ALL`
! A `SUBMIT` or job is no longer stopped by the screen's questions; they come back as rows (e.g. `NO_REQUEST`)

**Other**
* [BREAKING] Private repositories: abapGit's user exit holds no destination any more, each run passes it. An exit
  from before 0.2 is reported: delete `ZCL_ABAPGIT_USER_EXIT` in SE24, the next run with a destination recreates it
- [BREAKING] Package `ZAIK` (from `main` between 2026-11-30 and 2026-12-03) is no longer used: uninstall it if no
  own code uses `ZIF_AIK_*` or enhancement spot `ZAIK_DEPLOYMENT_DESCRIPTORS`
! No false `KIT_OUTDATED` right after a push; no short dump for findings of 71 to 85 characters

## v0.1.0 (Beta) – 2026-12-08 (c7b2afe, not tagged)

First version with a version number (`c_version` in the report, shown in the result list). Its report
shows `1.0.0`: the versions were renamed to 0.x Beta afterwards.

+ Descriptor key `uninstallable` (`false`: the screen offers no uninstall)
+ `UNINST_COLLECT`: objects locked in another open request of your own are merged into `P_TRKORR` (SE09 function,
  CRITICAL), when that request holds nothing outside the project
+ `REPO_SYNTAX`: after a pull every class, interface and program of the repository is syntax checked
+ Run log written during the run (head at the start, rows after every round); `ZAIK_RUN_ITEM-DURATION_MS` per
  executed step
+ An orphaned directory entry of the former package `ZAIK` is removed (`ORPHAN_TADIR`)
+ abaplint configuration and GitHub Action
* [BREAKING] `P_URL` has no default any more: enter the entry repository of the project (a `SUBMIT` must pass it)
* Uninstall: `UNINST_LOCKED` (other users' requests), `UNINST_ROUTE` and `UNINST_USED` are errors and the uninstall
  deletes nothing at all; a repository still installed at the end is an error
* Result list: plan rows neutral and short ("to be installed"), details in EXPLAIN; `NOT_FINISHED` and the summary
  say what to do and name the first red row; no unit tests is "0 unit tests", green
* A test run shows the complete plan (takeovers and object checks also while package repairs are open)
* Package changes (`PKG_ATTR`, `PKG_LANG`, `PKG_TEXT`, `PKG_PARENT`) use one robust package API sequence and flag only
  what changes
* `FIORI_AUTH` / `FAC_MISSING` leave objects a repository delivers itself where they are
! `NOT_FINISHED` no longer flags a run that reached its goal, or a step whose finding still changes
! `PKG_TEXT` repeated in every round when the logon language differed from the package's original language
! Uninstall without a request in packages that record changes stops before anything is deleted (`NO_REQUEST`);
  before, abapGit kept an object lock and the next round failed with "MSAG … is open or being edited by a user"
! The first run that updates the run log tables (`KIT_UPDATE`) no longer dumps when it saves its log
  (`DDIC_TYPELENG_INCONSISTENT`): that run keeps its rows out of the log, the next run writes them
! The uninstall finds objects locked in other open requests (`UNINST_LOCKED`, `UNINST_COLLECT`): the lock
  check never matched the padded CTS lock key; a request counts as yours only when you own the request
! A test run without a request shows `NO_REQUEST` as a warning and plans on, like the real run would stop
! A syntax error found after a pull (`REPO_SYNTAX`) no longer counts as resolved when a later round
  pulls nothing: the run checks those repositories again at the end
! The uninstall purge of a repository without objects checks that its packages and registration are
  gone: a package locked in another request is an error with the request, not 15 rounds of "removed"
! `REPO_TAKEOVER` says "differs in the system (last changed by …)" instead of "changed in the system by …"
! The uninstall removes the directory entry (`R3TR DEVC`) of a deleted package that records no changes;
  before, it was left over and the next run saw an orphan
! `REPO_TAKEOVER` no longer lists new objects or plain updates as "would overwrite"; only objects the pull
  replaces need the go
! The summary row always fits the run log (255 characters): verdict, counts and object delta; request and
  repositories moved to the new row `SUMMARY_MORE` above it
! The uninstall row no longer says "0 object(s) deleted" after a purge
! Content and deployment data are read again after a round that pulled
! Static SQL in `set_language_version`; quoted names in `delete_object_tables`
- Unreachable repository popup (`popup_select`)
