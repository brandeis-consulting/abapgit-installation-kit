# Changelog

Legend: `+` added, `*` changed, `!` fixed, `-` removed, `[BREAKING]` you must act.

## v0.2.0 (Beta) – unreleased

* [BREAKING] The kit is installed as abapGit repository: `ZABAPGIT` → New Online →
  `https://github.com/brandeis-consulting/abapgit-installation-kit`, package `$ZAIK`. The report lives in
  `src/` (#79); every run pulls it first (`KIT_UPDATE`), `KIT_OUTDATED` says when a new version came in. A
  report pasted into `$TMP` (0.1 Beta) is moved into `$ZAIK` by its next run; `installer/zaik_install_and_repair.abap`
  stays a copy for these systems

* `ROOT_LANG`: a root package with another language version stops the run with a clear message - the kit never
  creates or changes the root package (#92 K20)
! Uninstall of all repositories: locks on Fiori and authorization content outside the repository trees
  (root tree) are found before anything is deleted (`UNINST_LOCKED`, `UNINST_COLLECT`)
+ `ZAIK_REGRESSION`: regression run of a project (install, uninstall, reinstall) as background job, test run
  by default, real modes only with a go; kit runs logged with it as parent (#67)
* Source in parts (#88, first slice): installation descriptor, run log and abapGit access are the global
  classes `ZCL_AIK_DESCRIPTOR`, `ZCL_AIK_RUN_LOG` and `ZCL_AIK_ABAPGIT` in `$ZAIK` - the report no longer runs
  without its repository
* [BREAKING] Category `UNINST_AUTH_KEPT` is now `UNINST_AUTH`: the run log keeps 14 characters and stored it
  cut as `UNINST_AUTH_KE` - match on `UNINST_AUTH` (#92 K16)
! `uninstallable` false: the screen offers no uninstall and a call with `P_UNINST` stops with `NO_UNINSTALL` (#86,
  #92 K17); a descriptor with `rootPackage` `$TMP` is read like any other (no special rule, #92 K20)
! The root package is only the parent of the project's packages: an uninstall of all repositories, `FIORI_AUTH`,
  `PKG_OBSOLETE`, activation and deletion-flag repairs act only on the packages the installation descriptor names;
  objects directly in the root package and other packages below it stay untouched (#92 K20)
* New field "Customizing request for roles" (`P_RLTRK`) for the Fiori steps Basis and My user: creating,
  changing and deleting the role is recorded in it; required for a real run when the client records customizing
  changes (`NO_ROLE_REQ`). The business catalog stays local in the client, as before (#92 K21)
! Version check of the kit (`KIT_CHECK`): when raw.githubusercontent.com is not reachable (SSL), the report is
  read through abapGit from `src/` - the fallback looked in `installer/` and always failed (#92 K19)
* `P_URL` may be a raw file URL of the descriptor: without HTTPS to raw.githubusercontent.com it is read through
  abapGit from its repository, branch and folder (#92 K19)
* `VERIFY_ATC`: a missing or broken system default check variant leaves ATC out with a row that names it -
  SAP's ATC API reads the default for every run and ends with a short dump otherwise (#92 K22, K33)
* Title and summary start with `TEST RUN (nothing changed)` or `REAL RUN`; the counts cover every row
  (`Rows: … plan, … done, …`); `SUMMARY_MORE` names the requests used or why none was needed; after a real run
  the screen offers a test run again (#92 K22)
* The field for the SM59 destination of private repositories sits right below the URL and appears only when
  needed: filled, or the descriptor could not be read (#92 K23)
! Uninstall: the repository check boxes follow the installed state (a repository installed after the screen
  got its defaults is checked); F8 with none checked stops with a message; `UNINST_NONE` no longer says
  "empty = all" for the dialog. The list title keeps its 70 characters: short verdict first (#92 K24)
! Before Load (or Enter) - and after the URL or the destination changed - only URL and destination can be
  entered and Execute is not offered; F8 stops with "Press Load first". SUBMIT and jobs are not affected (#92 K25)
* The Finding column of the result list holds a short verdict (e.g. "MAHERMANNS: OK"); the full text with
  authorization, object and check lists is in the row details and in the run log (#92 K26)
! Checks after an installation (VERIFY_UNIT, VERIFY_ATC) run only for the repositories selected for the run.
  ATC: priority 1 findings in Standard ABAP objects (cloud rules that do not apply there) are shown but no longer
  warn. Unit tests: "skipped or tolerable" is now "skipped by the test itself", with the reasons in the details (#92 K27)
! KIT_CHECK: no false KIT_OUTDATED right after a push - raw.githubusercontent.com caches up to 5 minutes, so a
  difference is confirmed against the branch head through abapGit (#92 K28)
! After Load the Execute button is offered again (it stayed hidden, #92 K30)
* Value help (F4) for the workbench request and the customizing request for roles: your modifiable requests
  with their descriptions, from the transport organizer (#92 K31)
! Load of a repository without installation descriptor (e.g. a test repository of a project): a short hint to
  enter the entry repository instead of the technical error, and no destination field for it (#92 K32)
* `RUN_STALE`: runs a short dump or a cancel ended (no end time in `ZAIK_RUN`) are marked as stopped by the next run,
  which holds the kit's lock (#92 K33)
! A change of URL or destination after Load locks the fields again and F8 stops with "Press Load first" - the
  screen no longer read the new URL on its own at the next screen round trip (#92 K34)
! The result list no longer ends with a short dump for a finding of 71 to 85 characters without separator (#92 K35)
* `SUMMARY_MORE` says how the descriptor was read (HTTPS, or abapGit with the login through the destination or
  abapGit's user exit); in a test run it names the requests a real run would use, and a customizing request that
  the client does not need. The window title of the list fits its 70 characters (#92 K36)
! Uninstall: the required repositories are the project and are always removed (checked, read-only); only optional
  ones can be left out, and a repository that depends on a removed one goes as well (`UNINST_ADDED`). To remove only
  e.g. the demos, uninstall the demo repository with its own URL (if it has a descriptor). The customizing request for roles is shown
  only in a client that records customizing changes (#92 K37)
! Private repositories: abapGit's user exit `ZCL_ABAPGIT_USER_EXIT` holds no destination and no repository list any
  more - a run of the kit passes both in its ABAP memory, so the exit routes only that run. The destination field is a
  real input per run; without it a private repository stops with a clear row (#92 K39).
  **If you installed a private project from `main` before 0.2:** that exit has the destination fixed in the class
  (`C_DESTINATION`) and routes its repositories for every abapGit user. The kit shows a warning: delete the class
  in SE24, the next run with a destination creates the current one.
- Result list: a headline row `PLAN_WHAT` says what the run installs or deletes (repositories with their number of
  objects, apps, catalogs, business catalog, role with user assignments); the summary row starts with the next
  action (and names what the CRITICAL steps do), the row counts moved to its details; rows about the kit itself come
  last; plan rows that the run changes show no info icon (#92 K38)
- Result list for "nothing to do" (#92 K41): the summary row comes first; three or more fine rows of one category
  become one row (details list them); a test run without steps shows no `NO_REQUEST` warning; `REPO_I18N` is
  information, not a green check; `LOCK_FOREIGN` is now `LOCKED_IN_REQ` and says "your request" for the own one;
  a repository left out says that it stays as it is
- The kit no longer knows package `ZAIK` (`UNINST_AIK`, `KIT_WAITING`, the `ORPHAN_TADIR` check for it).
  **If you installed from `main` between 2026-11-30 and 2026-12-03:** that state installed package `ZAIK` (BAdI
  contract, enhancement spot `ZAIK_DEPLOYMENT_DESCRIPTORS`, interfaces `ZIF_AIK_*`). Nothing uses it any more: uninstall
  it in abapGit (or delete the package with its objects in SE80) after checking that no own code implements the spot
  or refers to `ZIF_AIK_*`.
- Selection screen (#92 K42): the kit line names the new version (or "changed" with the branch); back from the
  result list the URL is loaded again, so Execute is offered; repositories show their installed state in install
  mode too, installed ones are preselected; no doubled "required/optional" in the labels; Fiori apps "up to level"
- Selection screen (#92 K42): a first block **abapGit Installation Kit** with the installed version, the GitHub state
  and **Update kit**. An outdated kit locks the screen until it is updated (no run on an old kit from the screen); a
  failed update names the reason and the way by hand. The product name is "abapGit Installation Kit" everywhere
  (report title, list header, object descriptions)
- Real runs in the dialog (#92 K43): a progress message per step (it also resets the dialog time limit); the
  uninstall confirmation names the number of objects. A kit-update-only run says so in its summary
- Kit check (#92 K44): falls back to abapGit when raw.githubusercontent.com is not reachable (e.g. no trusted
  certificate) before it says "not checked", and names the reason in the status bar; "Update kit anyway" then; after
  Update kit always a message: updated from X to Y and restarted, already up to date, or failed with the reason
- Uninstall confirmation (#92 K45): it did not appear when the report was started from SE38/SA38 or restarted by
  Update kit (SY-CALLD set); now every real uninstall started from the screen asks, as do the other screen checks
- Result of a real run (#92 K46): the headline says what the run did ("Deleted: 599 objects of Core, …, business
  catalog …") and what is still open; uninstall plan rows say "gone"/"removed"; an uninstall step finished in a later
  round reads "Deleted in a later round"; no abapGit message row when every object is gone; the business catalog
  counts only when it exists, deleted application logs are counted; the list has no ALV sort any more (it pushed the
  summary row down and the kit's rows up) - the kit orders the rows itself
- After Update kit the kit block says "updated just now" (#92 K47); F4 on the SM59 destination lists the HTTP
  destinations to external servers (type G) with host and description, GitHub first (#92 K48)
- Load with another repository URL clears the SM59 destination of the previous repository: a public repository hides
  the field again, a private one asks for it (#92 K49)
- A fresh installation reads as a plan (#92 K50): missing packages and repositories show the create icon without the
  warning color ("not there yet - will be created", "will be registered and pulled"); a repository after another one
  says "installed after Core in the same run" instead of "then run again"; no "Possible after ..." in a test run
- The kit block has a line "Last run" (time, mode, user, job, running or verdict - Enter refreshes) in user words:
  "Kit update", "Install, real", "Uninstall, test" (#92 K51, K52)
- Another URL or destination after a Load clears the previous project at the next screen action, Enter included
  (root package, Fiori names, repository rows); Enter loads the new URL, every other action needs Load (#92 K53)
- The root package field (display only) has no F4 button any more
- "Update kit" pulls again (#92 K56): the kit-only run it starts checked the kit itself, found it outdated and
  stopped before the pull - the button changed nothing. A run that leaves no result now says "Kit not updated"
- Selectable root package (#92 K54, incompatible): `rootPackage` of the descriptor is the default; a re-run, repair or
  uninstall proposes the root the project is installed below. Checks: exists, language version (ROOT_LANG), not local
  with a request (ROOT_LOCAL, new), installed below another root (ROOT_PARENTS, warning: the run moves the
  repositories). A descriptor package may not name the root package as parent - write `ROOT`
- `rootPackage` is no longer part of the descriptor (#92 K57, incompatible): the user chooses the root package
  (`P_ALL`, required for a new installation; ZAIK_REGRESSION has `P_ALL` too). An older descriptor with the key is
  read, the key ignored with the hint `DESC_ROOT`; `rootLanguageVersion` is the requirement on the chosen root
- An uninstall with safe steps whose critical steps wait for the go ends yellow and says so ("N critical step(s)
  wait for your go"), not red with "the rows say why" (#92 K65)
- The line "Last run" fits next to "Show result": "Last run 10.12. 14:05 Uninstall, real, job: fine" - the user
  only when it is someone else (#92 K64)
- "Show result" next to the line "Last run": the result list of the last run from the run log, also of a run
  scheduled as a job (#92 K62)
- "Update kit" is no longer stopped by the project field checks ("Press Load first") when no project is loaded
  (#92 K63)
- Run log REPOS: the repositories of the run (S_REPO, dependsOn) also for a SUBMIT - a fresh install
  with the optional repository wrote it as not chosen (#92 K76)
- Installed projects: the project name first; a run a blocker stopped before any change no longer marks a
  project red; the root of projects installed before 0.2 from abapGit; installed optional repositories stay
  checked; the list title fits; the kit line says "blocked" instead of "steps open" (#92 K75)
- Uninstall: a repository used by one that waits now waits as well - Base was removed before UX test,
  which still used it; docs for callers without screen: P_GITDST in the example, the throwaway unit test,
  P_SAFE or P_FULL, SUMMARY_MORE (#92 K74)
- Repositories are pulled after the ones they depend on (dependsOn), whatever the descriptor order; the
  uninstall goes the reverse way. The entry repository is pulled at the commit its installation descriptor
  was read from, so a push during a run no longer mixes an old descriptor with new sources (#92 K73)
- An optional repository that is not chosen gets no empty package any more; the row "Previous run" (RUN_STALE)
  stays in the list of a real run with several rounds (#92 K72)
- A SUBMIT without screen (P_NODISP) or a job is no longer stopped by the screen's questions (request, Load):
  an E message there ended the caller; the run reports them as rows (NO_REQUEST) instead (#92 K71)
- Call without the screen documented (#92 K70): SUBMIT example, parameter table (P_ALL required for a new
  installation, P_TEST / P_SAFE / P_FULL, S_GO, SM59 destination), and the run exports its `RUN_ID` to memory ID
  `ZAIK_INSTALL_AND_REPAIR` (with `ISSUES`) so a caller reads its own run
- Result list after a fresh installation (#92 K69): a package created as parent of another names it ("Parent X: Created
  ... - then Y: Created ...") instead of two results that read like a wrong language version; the parent's own row
  says "Created in this run" instead of "Package exists"; a finding repeated over rounds shows once; a deployer step
  that reported nothing no longer says "Exists already"; abapGit errors of a pull a later round completed say so;
  five or more done steps of one kind (package texts, SU24 values, moved service bindings) are one row; the GitHub
  versions of the installed projects are read within about 5 s together
- **Installed projects** (#92 K68): a list on top of the screen (docking container, not in jobs or calls without
  screen) of the projects installed with the kit (run log): state, root package, installed version, version on
  GitHub, last real run; a double click fills the screen with the settings of its last installation (test run,
  mode Install). For callers without screen: `ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS( )`. New optional descriptor key
  `version` (older kits reject it); new run log fields ROOT_PACKAGE, REPOS, GIT_DEST, VERSION
- A real run without a request in packages that record changes is stopped at F8 with the cursor on the request
  field, before the run starts; inside a real uninstall NO_REQUEST no longer hides the other blockers (used
  outside, locks, routes) - all show at once, nothing is deleted (#92 K67)
- No background from the screen (#92 K66, replaces the background offer of K43/K51/K58 and the own job of K60): a
  run in the dialog that hits the time limit is completed by the next run, which says so (RUN_STALE: "stopped
  before the end - this run completes what it left"). F9 is not offered; jobs and SUBMIT callers (ZAIK_REGRESSION)
  work as before
- Back from the result list the kit is checked again; a locked screen always shows "update first" in the kit
  block (#92 K61)
- Result list as a story (#92 K59): verdict, what needs attention, then what is in place (repositories, apps, job
  catalogs, catalog, authorizations, launchpad), unit tests, ATC, translations, the kit, run details. A readable
  column Topic replaces the technical category (still in the layout and the run log); green only for what the run
  changed, "already there" is neutral; the root package is no longer repeated in the object column; translation
  rows are one row with counts; run details are short rows; empty Action and Result columns are hidden
- Unit tests and ATC after a real installation show a progress line with the start time (#92 K58)
- F8 and Execute check the kit against GitHub again and stop when a newer kit is there (#92 K55); a project
  run from the screen has no KIT_OUTDATED / outdated-tool rows any more (the kit block shows it); "Kit part ..." instead
  of "Tool ... of the kit"; the outdated lock greys out every input, radio buttons included
- Selection screen: the kit compares itself with GitHub when the screen opens (5 s timeout, never blocking) and shows
  "A newer kit is available"; the button **Update kit** pulls the kit and its tools and restarts it. A project run
  no longer updates the kit as a step: an outdated kit or tool is a warning, only a missing tool is installed (#92 K40)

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
