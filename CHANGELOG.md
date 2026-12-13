# Changelog

Legend: `+` added, `*` changed, `!` fixed, `-` removed, `[BREAKING]` you must act.

## Unreleased (0.3.0 Beta)

Tested on the SAP ABAP Platform 2025 developer trial (`SAP_BASIS` 8.16) only. Not tested in this beta: SAP S/4HANA
and ABAP Platform 2023 (`SAP_BASIS` 7.58) – including the stack value `"2023"` of `packages[].stacks`.

**Authorizations**
* [BREAKING] A real run, and a step started with a click in the result list, needs `S_DEVELOP` (`OBJTYPE` `DEVC`,
  `DEVCLASS` and `OBJNAME` = the root package, `ACTVT` `02`), else it stops before any change to the project (not
  covered: the kit's own update and tools in `$ZAIK` and `$ZFAD`, and the abapGit user exit when a real run creates
  it). A real uninstall,
  every step that changes SAP tables directly, a click on an uninstall row (`UNINST_*`) and `REPO_MISSING` before
  it deletes empty subpackages also need
  `S_TABU_DIS` (`ACTVT` `02`, the groups of `TADIR`, `DD02L` and `DDDDLSRC` from `TDDAT` – on a standard system
  `STRW` – and `&NC&`); an uninstall without it stops before any change. A test run names what is missing
  (`NO_AUTH_DEV`). Existing jobs and `SUBMIT` callers without these authorizations now stop: grant them to the user
  that runs the kit. This beta has been tested only with a user who has these authorizations; a run without them
  has been checked by code review only
* A referenced project's child run (`REF_PROJECT`, `UNINST_REF`) needs `S_DEVELOP` for the root package that
  project is installed in (not installed yet: yours) as well: without it a `REF_PROJECT` child run stops before any
  change to that project (red row), and `P_UNREF` keeps the reference with a warning (`UNINST_REFKEPT`), checked
  before anything is deleted

**Install and update**
+ `P_BRANCH` (`SUBMIT`, job, `ZAIK_REGRESSION`): install the project from another branch, e.g. to test a change
  before it is merged – the descriptor is read from it, every repository is registered and pulled on it where it
  exists, else on its branch in the descriptor (default `main`). New critical step `REPO_BRANCH` switches an
  installed repository to the branch of the run, only with a go
* [BREAKING] Content of a package for another release is a warning (`RELEASE_OBJ`), deleted only with the go
  `S_GO = RELEASE_OBJ` (was: a critical step of "Run all steps"): a job that relied on `P_FULL` for it must add
  `S_GO = RELEASE_OBJ`
! A reinstall below a root package without change recording no longer fails on abapGit's "Mix of transportable and
  non-transportable packages" when empty subpackages with change recording block the registration: in the safe
  step `REPO_MISSING` the kit deletes them, each with its empty subpackages – only when the repository package
  records no changes and every one of them can go; its test run names them at the start of its row – in your request
  (`P_TRKORR`, through abapGit and CTS; never the repository package itself), registers the repository again; the
  pull (or `PKG_RECORD`) creates again those that are folders of the repository, a later round (`PKG_MISSING`)
  those that are packages of the descriptor; others do not come back. When one of them must stay (an object entry
  in it or below it, also one with the deletion flag of an open request, or it, a package below it or one above it
  up to the root package is in a namespace this system only receives, held by another abapGit repository or one
  abapGit cannot say who holds), nothing is deleted: the row names the subpackages that must stay and asks you to
  align the change recording (SE21). When the repository package records changes, nothing is deleted: the row asks
  you to give its subpackages the same change recording (SE21). Without `S_TABU_DIS` nothing is deleted either and
  the row says so (or align the change recording). The first deletion that fails stops the deletions (the rest
  stays) and the repository is not registered: the row asks you to align the change recording (SE21), names the
  subpackages already deleted (they stay deleted in your request; take them out of the open request, SE01) and ends
  with the failure. If every deletion works but the registration still fails, the row names the deleted
  subpackages and asks you to align the change recording (SE21) or take their names out of the open request (SE01).
  The deletion runs at most once per repository package in a run: in both cases a later round of the same run
  creates the deleted packages of the descriptor again (`PKG_MISSING`) and deletes nothing again; when abapGit
  still refuses, the row says that deleting was already tried in this run and asks you to align the change
  recording of the repository package, its subpackages and the root (SE21), then run again; it also names the packages deleted earlier in the run that
  were not created again (take them out of the open request, SE01). Deleted folders of the
  repository come back with the pull once the registration works. When neither the repository package nor a
  subpackage records changes: give the repository package, its subpackages and the root the same change recording
  (SE21). abapGit's own text comes last. `PKG_RECORD` is a red row instead of a step when the tree records no
  changes and the repository is not registered yet: register it first (`REPO_MISSING`), then run again
! With an empty root package, a re-run, repair or uninstall takes the first package above the project's own
  packages as root, also when a repository package sits below an entry of `packages` (was: that entry, a package
  of the project itself); `ROOT_PARENTS` no longer warns for such a repository package
! A whole-project uninstall never purges the root package with abapGit: a registration on the root belongs to
  another repository, and its purge would have deleted that whole repository. The objects of the project's
  packages below the root are deleted with the abapGit API without a purge, and the empty packages go afterwards
  (`UNINST_PKG`): the packages the descriptor names with every package below them (one in a namespace this system
  only receives or held by another abapGit repository stops the uninstall, `REPO_NAMESPACE`). The root, objects
  directly in it and other packages below the root stay
! A root package that is, or lies below, a package of the descriptor (an entry of `packages`, a repository package
  or a `fioriAuthContent` package) or the run's `P_FAC`/`P_FACNAC` stops every installation, update, repair and
  uninstall, the test run too, before anything is changed (`ROOT_IN_DESC`): give the package above the project's
  packages as root, or for a re-run, repair or uninstall leave the field empty (the kit then finds the root); when
  the row names `P_FAC` or `P_FACNAC` (set by a `SUBMIT` caller), in every mode: if it is the package the project's
  content is or was installed in, give a root above it (an uninstall can also leave the root `P_ALL` empty), otherwise
  give that parameter a package below the root (installation) or leave it empty (uninstall – it would delete that
  package);
  was, for an installation: the test run passed, the real run created packages and then failed (`PKG_PARENT`)
* The kit asks the app deployer to clear the launchpad caches once per project in a real run, after its last
  launchpad change (row `LP_CACHE` says what was cleared; a partial clearing is a warning) – was: after every single
  launchpad step, up to about 15 times in a run with 12 apps. A step clicked in the result asks right after it.
  Needs the app deployer of this kit version (`KIT_UPDATE`); an older one gives a warning to run `/UI2/INVAL_CACHES`

**Screen and result**
* The result on the screen is a tree: the verdict (node **Result**), stops and errors, the steps of the run, notes
  and what is in place, each by repository; steps and stops open, the rest closed. After a stop the group of what is in
  place becomes **Not checked – the run stopped before** (state `not checked`). A background job keeps the flat list. The verdict points to the details of a step and the
  column **Action (click)** instead of the column `EXPLAIN` and red rows
+ **Installed projects:** a click on **Last real run** opens the result of exactly that run, for reading
* A run with exactly one warning names it in the verdict (was: `done, 1 warning(s) - see the yellow rows`); the
  verdict points to the column **Action (click)** and to the open steps or warnings instead of `column ACTION`
  and the yellow rows
+ A referenced project's run (`REF_PROJECT`) follows **Run init classes** (`P_INIT`) of your run
! A result opened from the run log (**Show result**, **Last real run**) no longer runs a clicked step with the
  settings of the current screen (another project's request or descriptor): to run its open steps, load the project
  and start a new test run

**Descriptor**
+ Key `repositories[].initClass`: a class of the repository (`IF_OO_ADT_CLASSRUN`) that a real run which
  installs, pulls or takes over the repository – or a later one, until it has run since that change – calls once after the pulls and before the checks, e.g. for sample data (critical step `REPO_INITCLASS`:
  it runs with **Run all steps** or a click in a real run's result; its output becomes the row's result, an exception an error row,
  with the open database LUW rolled back – what the class already committed stays). A test run names it without checking it;
  `P_INIT` (**Run init classes**, default on) switches it off for a run; once it ran after the last change of the
  repository it is not needed (green row); `S_GO` `REPO_INITCLASS` runs it anyway (without the screen). It runs code of the repository with your user and authorizations: read the class
  first, or switch **Run init classes** off. Kit 0.2 rejects the key
+ Key `packages[].stacks` (e.g. `["2023", "2025"]`; or `CLOUD`): a package only for these releases, matched
  exactly; on other releases it is not created and its folder is not pulled (`REPO_RELEASE`; on a first
  installation `REPO_MISSING`, whose test-run row says it excludes their folders, after any subpackages it may
  delete; the real run excludes only the folders it finds in that repository). Needs folder logic
  FULL in the repository and works on the releases the kit maps (`SAP_BASIS` 7.55 to 7.58, 8.16, 8.17); on others
  every package is installed (kit 0.2 rejects the key)
* Language versions `AC` and `NAC` (values and keys); the earlier `abapCloud` / `standardAbap` are still read with
  the hint `DESC_OLDNAMES` (kit 0.2 rejects the new names)
* [BREAKING] A `dependsOn` cycle between repositories is rejected and the run stops (kit 0.2 accepted it):
  remove one dependency
* [BREAKING] Repository names longer than 40 characters are rejected: shorten them (reference names, new in 0.3,
  have the same limit)
! An optional repository with a name of 31 to 40 characters can be selected (was: cut to 30)
+ Key `references[]`: another project with its own descriptor, installed by its own kit run (`REF_PROJECT`,
  critical: its go runs all steps of that project, its required repositories at the Fiori level Developer) from
  `references[].branch`; a reference cycle stops with a red `REF_PROJECT` row. Key `repositories[].branch`;
  `packages[].parent` `NONE` for a top package (e.g. `/DMO/FLIGHT`). Kit 0.2 rejects `references` and `branch` and
  reads `NONE` as a package name
! An app on a service binding outside the project (e.g. an SAP demo service) gets its launchpad content when the
  project delivers its BSP application (`launchpadApp.bsp`); it goes on uninstall with the BSP's repository. Its
  `su24` is ignored: the binding's SU24 values stay with its owner (was: the app was skipped)
! Several `apps[]` entries on one service binding (e.g. a list report and a custom page) each get their launchpad
  content (was: only the first); the binding's `su24` is read from its first entry only
+ A repository package that abapGit holds for another repository (other URL or owner, offline ZIP) is skipped,
  never registered twice or deleted (`REPO_FOREIGN`), never created or moved also when `packages` lists it (no
  `PKG_PARENT` or `PKG_REPARENT`), and left out of Fiori content moves, object checks, unit tests and ATC. The kit
  asks abapGit this for every package, not only for repository packages: an entry of `packages`, a
  `fioriAuthContent` package or a subpackage that abapGit holds for a repository other than the descriptor's
  repository for that package, or as an offline repository, is someone else's – an entry of `packages` held so
  is never created or moved, and no package held so, nor any package below it,
  gets `PKG_ATTR`, `PKG_LANG` or `PKG_TEXT`; no package held so is deleted by an uninstall. An entry of `packages`
  that is not a repository package and lies below a package held so or in a namespace this system only receives
  (in the system, or by its direct `parent` in the descriptor) is not the project's either: never created, moved,
  changed, emptied by `FIORI_AUTH` or deleted (was: repaired, emptied and deleted as the project's). The root
  package itself never counts for this: the project's packages directly below it (entries with `parent` `ROOT`,
  the `fioriAuthContent` packages) are the project's: installed there also when the root is in a namespace this
  system only receives, and deleted by a whole-project uninstall in that case and also when abapGit holds the root
  for another repository (an installation, update or repair then stops, `REPO_FOREIGN`, see below; the uninstall
  never purges the root itself); only the packages between the
  root and an entry count. A repository
  package stays the project's by its abapGit registration wherever it lies: registered, pulled and purged by an
  uninstall. One not listed in `packages` is also moved below its parent (`PKG_REPARENT`); one listed in
  `packages` that lies below, or has as `parent`, a package held so or in a namespace this system only receives
  (or a package below one) is left where it is: no `PKG_REPARENT`, `PKG_ATTR`, `PKG_LANG` or `PKG_TEXT`, and not
  part of the root package's tree. A package below a repository package that is not the project's stops the
  uninstall (`REPO_NAMESPACE`). `PKG_OBSOLETE` does not list an empty
  package with a package below it that another abapGit repository holds or that is in a namespace this system only
  receives (was: deleted with it). When abapGit cannot answer for a package (an error), the kit treats it as not
  the project's for that run: an installation skips it (`REPO_FOREIGN`: not pulled, not registered, not moved), so
  a passing abapGit error can make it skip a repository. An uninstall stops before any change when it is a
  selected repository's package (error `REPO_FOREIGN`, a blocker: nothing is uninstalled, no referenced project
  either (`P_UNREF`), no repository counts as removed), and, when the whole project goes, when it is an existing
  `fioriAuthContent` package or entry of `packages`, or a package above it (same error); an unselected repository
  abapGit cannot answer
  for counts as installed, so the uninstall is partial and keeps the project's launchpad and authorization
  content and its references – run again when abapGit answers
+ A `fioriAuthContent` package (`P_FAC`, `P_FACNAC`) that another abapGit repository holds (or abapGit cannot say
  who holds), that is in a namespace this system only receives and not the project's own, or that lies below
  such a package stops an installation before any change, the test run too (error `REPO_FOREIGN`, the row names
  the reason): choose another package or move it (SE21), then run again; when abapGit could not say who holds
  it, just run again (was: the project's packages, catalogs and apps could still be put into it)
* [BREAKING] An installation, update or repair stops before any change, the test run too, when abapGit holds the
  root package (`P_ALL`) for another repository or cannot say who holds it (error `REPO_FOREIGN`): an installed
  project below a root another abapGit repository holds can no longer be updated or repaired until that
  registration is removed: remove it in abapGit (*Remove*, not *Uninstall* – the objects stay) and run again –
  for an installed project the only way; a new installation can also choose another root package. If abapGit
  could not say who holds the root, just run again. Only the root's own registration counts: a root in a
  namespace this system only receives is fine (a vendor's own, a reference below its parent's root), packages
  above the root are not checked, and an uninstall does not check the root's registration: it removes only the
  project's own packages
+ An existing package in a namespace this system only receives (role C in `TRNSPACE`, e.g. SAP's `/DMO/FLIGHT`)
  that is not the project's own is never moved below the root or another parent (no `PKG_PARENT` or
  `PKG_REPARENT`) and gets no `PKG_ATTR`, `PKG_LANG` or `PKG_TEXT`. As a repository package that abapGit holds for
  no repository it is still registered (`REPO_MISSING`) and pulled into; overwriting its objects needs a go
  (`REPO_TAKEOVER`)

**Tools**
* [BREAKING] The app deployer is now `ZFAD_APP_DEPLOYER` in the local package `$ZFAD` (was `ZAFD_APP_DEPLOYER` in
  `$ZAFD`). The kit's tool update (`KIT_UPDATE`, also **Update kit**) uninstalls `$ZAFD`: change your own jobs,
  variants or `SUBMIT` calls of the deployer to `ZFAD_APP_DEPLOYER`
! `tools/abapgit-files`: the descriptor's language versions `AC` and `NAC` are read (were taken as Standard ABAP,
  so a new ABAP Cloud package got no ABAP Cloud language version)
! `tools/abapgit-files`: new DCLS, DDLX, SRVD and BDEF sources are written without a final line break, as abapGit
  serializes them (was: every pull of such an object showed "file(s) differ", `REPO_TAKEOVER`); an existing file
  keeps its ending
! `tools/abapgit-files`: the command line (`serialize`, `deserialize`) finds the package of the starting folder of
  a `FOLDER_LOGIC` `FULL` repository from the descriptor like the MCP server (was: "package … not found"), unless
  `--root-package` or `--descriptor` is given
! `tools/abapgit-files`: the description of a class or interface follows its ABAP Doc
  `<p class="shorttext synchronized">` above the definition when the input has its `source` (whole or by
  `edits`), in the XML and in the `.po` entry – an existing description changes even without `description`
  (`WARN`); a different
  `description` is replaced with a `WARN`; a shorttext over 60 characters gets a `WARN` too (was: such a
  description differed from every pull)
* The kit reads its own descriptor from the branch its repository in `$ZAIK` is on; its tools follow that branch
  where their repository has it, else `main`

**Checks and uninstall**
* Unit tests run for every installed repository of the project, ATC for the selected ones
* ATC left out for a missing default check variant: the `VERIFY_ATC` row says `ATC NOT VERIFIED` – the run is
  yellow, not green
* The object count in the summary covers the project's packages, not everything below the root package
* The uninstall test run's next action names the later rounds ("further rounds remove the rest listed in
  PLAN_WHAT") instead of single clicks
* Uninstall: any repository can be left out, so an optional one can go alone; dependents follow (`UNINST_ADDED`).
  The project stays in **Installed projects** with the repositories that are left, also after several partial
  uninstalls (every uninstall since the installation that ends `all fine` or `done, N warning(s)` removes its
  checked repositories, unless a row `UNINST_JOB_RUN` says one stayed; such an uninstall, or one with steps open or
  errors, removes nothing, so the project stays listed with its repositories until a clean uninstall or a new
  installation; a repository whose package stays with `REPO_FOREIGN` or `REPO_NAMESPACE` is not the project's:
  a clean uninstall takes it off the list, checked or not, so it never keeps the project listed or counting as a
  user of its references for `P_UNREF`; one whose package abapGit could not say who holds is never taken off so:
  unselected, it stays listed). The installation shown is the newest one a blocker did not stop
+ Uninstall never deletes a repository whose package is in a namespace this system only receives (role C in
  `TRNSPACE`, e.g. SAP's `/DMO/`), unless the package of the project's entry repository (the repository of
  `P_URL`) is in that namespace – the root package does not count, and with a raw descriptor URL or `P_DESC` no
  such namespace is the project's own: warning `REPO_NAMESPACE`, also when no abapGit repository holds the package; it
  does not make
  the run red (`NOT_FINISHED`). Its plan row says `namespace /<NS>/ - kept (REPO_NAMESPACE)` and `PLAN_WHAT` does
  not name it; left unchecked, it does not make the uninstall partial (like one another abapGit repository holds). An
  entry of
  `packages` in such a namespace (e.g. `/DMO/FLIGHT`) stays too, and so does a subpackage of the project's
  packages in such a namespace or held by another abapGit repository, with every package below it: the project's
  root content never takes them, in no round. When a selected repository's package has such a subpackage, the
  uninstall deletes nothing at all, no referenced project either (`P_UNREF`), since abapGit's purge and the root
  content would delete the subpackage with it: error `REPO_NAMESPACE` names the subpackage (also when another
  abapGit repository holds it); move it out of the repository package (SE21) and run again. An uninstall of the
  whole project stops the same way when another package of its root content (an entry of `packages`, a
  `fioriAuthContent` package or a package below them) has such a subpackage: error `REPO_NAMESPACE` names both
  packages; move it out (SE21) and run again. Each `REPO_NAMESPACE` error row names, per subpackage, why it is
  not known to be the project's (`received namespace /<NS>/`, the abapGit registration, or that abapGit could
  not say who holds it); where abapGit could not say, just run again. A repository whose own package the kit keeps
  (`REPO_FOREIGN`,
  `REPO_NAMESPACE`) runs no uninstall blocker check (`UNINST_LOCKED`, `UNINST_ROUTE`, `UNINST_USED`,
  `UNINST_COLLECT`). `P_UNREF` takes a reference as installed only through a
  repository package outside such a namespace
+ Uninstall option **Also uninstall referenced projects no other project uses** (`P_UNREF`, default off): an
  uninstall of the whole project also uninstalls each referenced project by its own child run after the project
  is gone (`UNINST_REF`, critical), at the run's Fiori level, with all its installed repositories (optional ones
  too) – only when no other installed project names it in its `repositories` or `references`, its descriptor does
  not say `"uninstallable": false` and you have `S_DEVELOP` for its root package (else `UNINST_REFKEPT`; a project
  an uninstall removed only in part counts as installed, an unreadable descriptor counts as naming it while that
  project is listed in **Installed projects**). The child run gets no `S_GO`: usages outside stop it
  (`UNINST_USED`). The test run's `PLAN_WHAT` names the referenced projects that go; the confirmation adds "if the
  whole project goes, also referenced projects no other uses". Without the option the references stay, as before
! F3 in the result list of **Show result** returns to the screen (was: an empty SAP GUI)
+ Uninstall despite usages outside the project: the go `S_GO = UNINST_USED` (`ZAIK_REGRESSION`: `P_USEGO`) now
  names the objects that break, as the where-used index lists them (`UNINST_IGNORED`)
! A test run without root package no longer dumps (`DBSQL_STMNT_TOO_LARGE`)
! A real run with inactive sub-objects (e.g. BSP pages) and a request in `P_TRKORR` no longer dumps when it
  records the inactive objects in the request before activating them (`SAPSQL_DATA_LOSS`, also in 0.2.0); it now
  records the main object of such a sub-object (e.g. the BSP application), which was not recorded before
! **Installed projects**: the last real run shows `warnings` after a run that ended `done, N warning(s)` (was:
  `fine`), so an uninstall with a warning is visible
* `UNINST_USED` also names users of users (up to three steps) and says that it relies on the where-used index
! `UNINST_COLLECT` also checks the sub-object entries (`LIMU`) of the other request: it merges only when every
  entry belongs to the project
! A repository pulled completely in this run (no error, nothing skipped for data loss, no package without change
  recording) whose same files still differ from GitHub is a warning (`REPO_DIFFSTAYS`, double-click for the
  files) and the run goes on (was: pulled again every round until the round limit, the launchpad steps never
  ran, `NOT_FINISHED`); a pull with errors is pulled again in the next round as before
! A pull of objects locked in another open request stops with a red row that names the request (was: a dump in
  abapGit)
+ `KIT_RUNNING` names a background run that died without releasing the kit's lock (system restart) and how to clear
  it (SM12: table `RSTABLE`, argument `ZAIK_INSTALL_AND_REPAIR`)
+ "Installed projects" shows the branch and commit next to the installed version; run log `ZAIK_RUN` and
  `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )`: new fields `BRANCH`, `COMMIT_SHA`
! Uninstall: the catalogs, the business catalog, the role and the packages for Fiori and authorization content go
  also when the repositories left unchecked are not installed or their package belongs to another abapGit
  repository (`REPO_FOREIGN`) – was: only when every repository was checked, and a foreign one kept them
! Authorization objects directly in the root package no longer stop a whole-project uninstall from deleting the
  project's Fiori and authorization content: they no longer count as the project's objects kept for roles
  (`UNINST_AUTH`)

**Without the screen**
! A `SUBMIT` or job that passes `P_RLTRK` in a client without customizing recording now records the role in
  it (was: cleared, so the role stayed out of the transport). The screen hides the field in such a client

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
