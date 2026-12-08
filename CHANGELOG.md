# Changelog

Legend: `+` added, `*` changed, `!` fixed, `-` removed, `[BREAKING]` you must act.

## v1.0.0 – unreleased

First version with a version number (`c_version` in the report, shown in the result list).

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
* `ROOT_LANG`: a root package with another language version no longer stops the run - a CRITICAL step sets it
  (package API, recorded in `P_TRKORR`, only with a go)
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
! The uninstall row no longer says "0 object(s) deleted" after a purge
! Content and deployment data are read again after a round that pulled
! Static SQL in `set_language_version`; quoted names in `delete_object_tables`
- Unreachable repository popup (`popup_select`)
