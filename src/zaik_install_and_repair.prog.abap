*&---------------------------------------------------------------------*
*& Report ZAIK_INSTALL_AND_REPAIR
*&---------------------------------------------------------------------*
*& abapGit Installation Kit (github.com/brandeis-consulting/
*& abapgit-installation-kit)
*&
*& Installs, updates, repairs and uninstalls a set of abapGit
*& repositories via the abapGit API (no popups) and repairs what partial
*& or failed pulls leave behind. Everything project-specific comes from
*& the installation descriptor of the project
*& (installer/installation-descriptor.json in its repository).
*&
*& Installation descriptor: installer/installation-descriptor.json in
*& the entry repository (P_URL), read via HTTPS from
*& raw.githubusercontent.com (branch main or P_BRANCH), else through
*& abapGit. It names the packages for Fiori and authorization
*& content, optional template packages, the package structure with the ABAP language version
*& of every package, the repositories (order = installation order,
*& optional or required, dependencies), the launchpad catalogs, role
*& and business catalog, and the deployment data of apps and job
*& catalogs (keys apps and jobCatalogs). The project's object names come
*& from the file lists of the repositories (abapGit), not from the
*& descriptor. P_DESC (SUBMIT only) passes the descriptor as JSON instead.
*& P_BRANCH (SUBMIT only): a feature branch - the descriptor is read from
*& it, and every repository is registered and pulled on it where GitHub
*& has it, else on the branch the descriptor names for it, else main (REPO_BRANCH switches an installed repository).
*&
*& Modes: "Install / update / repair" (one engine: an installation is a
*& repair of an empty system) or "Uninstall". A single app without Git:
*& report ZFAD_APP_DEPLOYER (see below). Visible settings: entry
*& repository, root package, repositories, request, execution mode.
*& All other settings are not on the screen (SUBMIT only, values from the
*& descriptor); F1 on every field explains what happens.
*&
*& Flow: the kit always checks everything (read only). Dialog: the
*& repositories are check boxes (install: required ones always included;
*& uninstall: any, dependents follow), a real
*& run executes the SAFE steps (P_SAFE) or all steps (P_FULL); CRITICAL
*& ones otherwise only with a click on the row. SUBMIT/background: S_REPO
*& (repository names, empty = required ones; uninstall: all), P_SAFE or
*& P_FULL, S_GO (CRITICAL categories with an explicit go). Detection and repair
*& repeat in rounds (up to 16) while there is progress, so one run
*& installs everything.
*&
*& Safety and transport (rules of the kit - also for a customer's main
*& development system):
*&  - SAFE repairs use official APIs only (abapGit API, package API
*&    IF_PACKAGE, TR_TADIR_INTERFACE, RS_CORR_INSERT, worklist API) and
*&    record every changed object in request P_TRKORR, so that a
*&    transport landscape receives the same state. A normal installation
*&    consists of SAFE steps only.
*&  - CRITICAL repairs (column RISK) change tables directly where SAP
*&    offers no API, delete data, or uninstall. They run only when they
*&    have an explicit go (P_FULL, click on the row, S_GO).
*&    Without that they stay open with result "GO NEEDED". Column
*&    EXPLAIN states for every step category what is done, how it reaches a
*&    transport system, the long-term effect and whether it is
*&    reversible - read it in the test run before giving the go.
*&  - Execution mode (radio buttons): P_TEST test run (default), P_SAFE
*&    SAFE steps, P_FULL all steps incl. CRITICAL ones.
*&  - Every run starts as test run (P_TEST = X): nothing is changed
*&    except the run log (ZAIK_RUN); the list shows what every step
*&    would do (status TESTED).
*&
*& Priorities (a lower priority is checked only when the higher ones
*& have no open repair - repairing objects in wrong packages is useless):
*& Prio 0 - precondition:
*&  RUN_STALE     earlier runs without end time (dialog time limit, dump,
*&                cancel): marked as stopped, this run completes them;
*&                no background job from the screen; this
*&                run holds the lock
*&  KIT_RUNNING   another run of the kit is active on the system (any
*&                user, dialog or job): two runs disturb each other (one
*&                pulls what the other purges) - the run stops at once,
*&                start it again when the other has ended (SM37, SM12)
*&  GIT_DEST      private repositories (P_GITDST): the SM59 destination is
*&                missing or GitHub refuses it (token invalid, expired or
*&                without read access to the entry repository)
*&  GIT_RESTART   the run created that exit: it stops there, start again -
*&                abapGit looks for its exit only once per session
*&  GIT_EXIT      private repositories (P_GITDST): abapGit needs its user
*&                exit ZCL_ABAPGIT_USER_EXIT to send requests to github.com
*&                through the destination - created by the kit in $TMP
*&                when there is none. It holds no token and no destination:
*&                a kit run passes the destination name and the repository
*&                URLs (ABAP memory ZAIK_GIT_LOGIN; the token stays in
*&                SM59) - without them it does nothing (a foreign exit:
*&                warning)
*&  NO_DESCRIPTOR installation descriptor not readable or invalid
*&  NO_UNINSTALL  uninstall requested, but the descriptor says
*&                uninstallable false: stop, nothing changed
*&  ROOT_MISSING  root package P_ALL does not exist (the customer creates
*&                it with the descriptor's rootLanguageVersion; new
*&                packages take its
*&                software component and transport layer)
*&  ROOT_LOCAL    root package P_ALL is local ($...) but P_TRKORR is set:
*&                stop (the root is selectable)
*&  DESC_OLDNAMES the descriptor uses the old names abapCloud /
*&                standardAbap: read as AC / NAC, hint to rename
*&  ROOT_LANG     root package has another ABAP language version than
*&                rootLanguageVersion of the descriptor (default AC):
*&                stop - the kit never changes the root package
*&  ROOT_IN_DESC  root package is or lies below a package of the
*&                descriptor or P_FAC / P_FACNAC: stop, in every mode
*&  ABAPGIT_ABSENT abapGit developer version not installed
*&  PRE_*         what is fine before the first change (abapGit, GitHub,
*&                authorization, request)
*& Rows of the list only, no findings: PART_* headings, RUN_ROUND one
*& row per round, RUN_CHECKS init classes, unit tests and ATC
*&  NO_REQUEST    real run (also uninstall) without P_TRKORR, but a package of the root
*&                tree records changes (new packages inherit the root's
*&                recording), or P_TRKORR is released or unknown: stop before
*&                anything is changed
*&  REQUEST_SHARED test run: optional repositories would be recorded in
*&                the same request as the required ones (hint)
*&  NO_ROLE_REQ   Basis steps (P_LPBAS/P_LPUSR) with a role P_ROLE, the client
*&                records customizing changes (T000) and no customizing
*&                request P_RLTRK - or P_RLTRK is no modifiable customizing
*&                request: stop before anything is changed
*&  FAC_MISSING   Fiori and authorization content (G4BA, SUSH, ...) in a
*&                repository tree and no package for it in the descriptor
*&                (fioriAuthContent): abapGit would delete it on the next
*&                pull, the deletion fails and the whole pull stops
*& Prio 1 - packages (only the tree below the root package):
*&  PKG_MISSING   package of the descriptor structure missing: created
*&                via CL_PACKAGE_FACTORY with the language version of the
*&                descriptor, recorded in P_TRKORR
*&  PKG_PARENT    package of the descriptor structure (e.g. a repository
*&                package created by abapGit) without parent: moved below
*&                its parent with component and transport layer by rule
*&                (package API, recorded in P_TRKORR); PKG_REPARENT, when
*&                it has another parent: the same, CRITICAL
*&  PKG_ATTR      software component, transport layer and change
*&                recording differ from the template of the same language
*&                version (P_TPLAC / P_TPLNAC, they differ per system;
*&                without template: the root package);
*&                Standard ABAP needs a component that allows it
*&                (ABAP_LANGU_SWCMP), else HOME. Set via
*&                IF_PACKAGE->SET_ALL_ATTRIBUTES, recorded in P_TRKORR
*&  PKG_TEXT      short text differs from package.devc.xml of the
*&                repository (branch of the run): set via package API.
*&                Never for a root (P_ALL, or a top package without
*&                parent) the kit did not create, nor for the packages
*&                of the kit's tools: they keep their text, the pull
*&                leaves them out
*&  PKG_LANG      language version differs from the descriptor: set via
*&                IF_PACKAGE->SET_ALL_ATTRIBUTES (sign PACKKIND),
*&                recorded in P_TRKORR. Packages not in the
*&                descriptor take the language version of the nearest
*&                parent that is; the root has rootLanguageVersion
*&  FIORI_AUTH    Fiori and authorization content (service group, SU22
*&                values, technical catalog, launchpad app, object types:
*&                G4BA SUSH UIAC UIAD NONT RONT) elsewhere in the
*&                packages of the descriptor: move to P_FAC / P_FACNAC - in a repository tree
*&                abapGit tries to delete it on every pull (UIAD only from
*&                outside the repositories)
*&  PKG_OBSOLETE  empty package of the descriptor's packages nothing asks for
*&                (descriptor, repository, content package), e.g. of an
*&                earlier name: delete (CRITICAL, abapGit API, recorded;
*&                TADIR entries with deletion flag of an open request
*&                directly where TR_TADIR_INTERFACE is refused)
*& Prio 2 - installation (order of the descriptor; a repository waits
*& for the repositories it depends on):
*&  REPO_MISSING  no abapGit repository for the package: register it
*&                (branch: P_BRANCH where the repository has it, else
*&                repositories[].branch of the descriptor, else main;
*&                folder logic FULL, language version any; may delete
*&                empty subpackages with change recording, see its help)
*&  REPO_PINNED   the entry repository is still fixed to a commit (left by a
*&                stopped run of the kit): follow its branch again; any
*&                other repository: warning only
*&  REPO_BRANCH   the repository is on another branch than the run wants
*&                (P_BRANCH where it exists, else repositories[].branch
*&                of the descriptor, else main): switch it
*&                (CRITICAL, abapGit API)
*&  REPO_STAYS    P_BRANCH is given, the installed repository does not have
*&                that branch and the descriptor names none for it: it
*&                stays on its branch (hint)
*&  TADIR_DELFLAG object exists, but its TADIR entry has the deletion flag
*&                (deleted, request cleaned up, pulled again): abapGit
*&                sees it as missing - clear the flag
*&  (P_UNINST)    uninstall instead: repositories in reverse order, one
*&                step per round - UNINST_LP launchpad content and SU24
*&                values of the repository (with P_LPBAS/P_LPUSR also the steps
*&                My user and Basis of the app deployer) first, then
*&                UNINST_JOB scheduled jobs that run its code (application
*&                jobs of its job catalogs, jobs with a step of its
*&                programs; running ones: UNINST_JOB_RUN, the repository
*&                waits), UNINST_APPLOG application logs of its log
*&                objects (this client),
*&                UNINST_OBJ abapGit purge (rest via the
*&                delete passes, ghosts incl. APIS/AUTH removed), UNINST_PKG
*&                empty packages bottom-up (TADIR deletion flags of the open
*&                request removed first), UNINST_REPO registration; with all
*&                repositories also the descriptor's other packages (the
*&                root package and packages it does not name stay)
*&  UNINST_LOCKED objects of the repository are locked in an open request
*&                of another user (or of yours without P_TRKORR): error,
*&                the uninstall does nothing at all; the row says which
*&                request to release or merge (SE09), names duplicates
*&  REPO_SYNTAX   after a pull: class, interface or program of the
*&                repository with a syntax error (error, names the line)
*&  UNINST_COLLECT objects locked in your own other open request: it is
*&                merged into P_TRKORR (SE09 API TR_MERGE_REQUESTS, only
*&                when it holds nothing outside the project)
*&  UNINST_USED   objects outside the project use the repository (CDS,
*&                ABAP types): error, the uninstall does nothing at all -
*&                uninstall the other product first (go only by
*&                S_GO = UNINST_USED)
*&  UNINST_IGNORED with that go: the uninstall goes on and names every
*&                object outside the project that breaks (warning)
*&  ACT_FOREIGN   a pull could not activate an object outside the project
*&                that uses a missing object of it: names the object, its
*&                package and the missing entities (warning)
*&  NOT_FINISHED  a real run stopped without reaching its goal (no progress,
*&                round limit) or ran the same step in 3+ rounds: error,
*&                summary red; names the step and what still differs (for a
*&                pull: the files) or the steps still open
*&  UNINST_ROUTE  packages of the repository record into another route
*&                than P_TRKORR (local vs. transportable): error, the
*&                uninstall does nothing at all; the row says which request
*&                fits
*&  UNINST_INACT  objects with an inactive version of another user: one
*&                that was never active may survive the uninstall (warning)
*&  UNINST_REQUEST end of a real uninstall: release its request, a new
*&                installation is blocked by it; names the entries that
*&                can stop the release
*&  UNINST_AUTH   authorization objects (and their fields) that a role
*&                or SU24 values outside the repositories still use: they
*&                stay, the rest of the repository is gone
*&  REPO_I18N     translation files (.i18n.*) that still differ after the
*&                pull: abapGit does not import every type on every
*&                release (hint)
*&  REPO_RELEASE  the repository contains packages for other releases
*&                (key stacks of the installation descriptor; the
*&                name does not matter): exclude their folders in the local
*&                abapGit settings (exclude_remote_paths) before the pull
*&  TRANSPORT_MIX packages of one repository record into different routes
*&                (local and transportable) or do not match the request
*&                P_TRKORR: abapGit takes one request per pull, CTS would
*&                ask with a popup (dump in background) - align the
*&                transport layer of the templates first, no pull
*&  REPO_PULL     files differ from GitHub (named): pull without popups
*&                (data loss no, request P_TRKORR); stops when the pull
*&                would overwrite objects changed in the system or take
*&                objects from other packages (then REPO_TAKEOVER)
*&  REPO_TAKEOVER the pull would overwrite objects changed in the system
*&                or move same-named objects from other packages into
*&                the project (listed): CRITICAL, only with a go; an object
*&                that misses a file on GitHub is updated in place
*&  REPO_DATALOSS a table loses a field or gets a type that does not hold
*&                its values: hint, the table stays out of the pull
*&  REPO_WAITING  the step waits for an earlier step (hint)
*&  REPO_ERROR    abapGit error, e.g. private repository (SM59 destination
*&                with a GitHub token in P_GITDST, see GIT_DEST)
*&  INACTIVE_OTHER inactive objects in repositories not selected: hint,
*&                not activated, they do not stop the run
*&  INACTIVE      inactive objects below the root: mass activation in up
*&                to 5 passes while the number decreases (without packages
*&                of a newer release); objects not yet recorded are put
*&                into P_TRKORR first (otherwise: "not locked in a
*&                transport request")
*&  RELEASE_OBJ objects (any type, active or only a draft) in packages
*&                of another release: a warning, never deleted by
*&                a run - only with the go S_GO = RELEASE_OBJ (SUBMIT,
*&                job) they are deleted via the abapGit API (dependency
*&                order), the empty package stays; the folder is
*&                excluded (REPO_RELEASE)
*&  NO_AUTH_DEV   real run without S_DEVELOP 02 for the root package:
*&                stops before any change (test run: names it); direct
*&                table steps need S_TABU_DIS 02 for the tables' groups
*&                (TADIR STRW, others &NC&) as well
*&  REPO_TWICE    abapGit has the same repository for another package as
*&                well: warning only
*&  REPO_FOREIGN  the repository's package is held in abapGit for another
*&                repository (other URL or owner, offline ZIP): skipped,
*&                never registered twice, pulled or deleted. An error that
*&                stops the run before any change: an installation whose
*&                root P_ALL is held so or abapGit cannot say who holds
*&                it, or whose P_FAC / P_FACNAC is not
*&                the project's (held, received namespace, below such a
*&                package); an uninstall when abapGit cannot say who holds
*&                a selected repository's package or, in a whole-project
*&                uninstall, a P_FAC / P_FACNAC / packages entry or a
*&                package above it - run again when it answers
*&  REPO_NAMESPACE uninstall: the package is in a namespace the system only
*&                receives (TRNSPACE role C) - kept; an error when such a
*&                package (or a foreign one) lies below a repository
*&                package or, in a whole-project uninstall, below another
*&                package of the project: the uninstall stops, nothing
*&                changed (move it out, SE21; where abapGit could not say
*&                who holds it, run again)
*&  REF_PROJECT   another project of references[] (own descriptor):
*&                installed or updated by its own kit run as a child of
*&                this run (P_PARENT); CRITICAL - its go runs all steps of
*&                the other project, the critical ones too
*&  PKG_RECORD    subpackage abapGit could not create (CTS demands change
*&                recording): created with recording once its repository
*&                is registered; an error before (abapGit refuses a tree
*&                that mixes recording and local packages)
*&  UNINST_ADDED  a repository the selection did not name goes too: it
*&                depends on a removed one
*&  packages[].stacks: a package only for these ABAP releases (exact year,
*&                e.g. "2025") or CLOUD; elsewhere not created, folder
*&                excluded (REPO_RELEASE)
*& Prio 3 - objects: all checks below.
*&
*& Check after a real installation (P_VERIFY, changes nothing), per
*& repository:
*&  REPO_INITCLASS init class of a repository (initClass, IF_OO_ADT_CLASSRUN)
*&                run after the pulls, before the checks (P_INIT)
*&  VERIFY_UNIT   ABAP Unit tests (risk level harmless); failures = error
*&  VERIFY_ATC    ATC with the system default check variant; priority 1
*&                findings = warning (e.g. Standard ABAP objects checked
*&                with an ABAP Cloud variant report by design)
*&
*& Parts: this report and the classes ZCL_AIK_DESCRIPTOR (installation
*& descriptor), ZCL_AIK_RUN_LOG (run log) and ZCL_AIK_ABAPGIT (abapGit
*& access) in package $ZAIK, installed as one abapGit repository. The
*& abapGit API is called from a subroutine pool generated at runtime, so
*& the kit has no static dependency on abapGit or on the installed
*& repositories - and the installed repositories none on the kit.
*&
*& The kit itself (prio 0, every run):
*&  KIT_OUTDATED  this report differs from src/
*&                zaik_install_and_repair.prog.abap on GitHub (P_KITSRC):
*&                warning; the selection screen checks it when it opens
*&                and offers "Update kit" (pull, restart)
*&                (P_KITCHK = space: no check)
*&  KIT_UPDATE    its tools are the repositories of the kit's own
*&                installation descriptor (installer/ of P_KITURL), each
*&                in a local package below $TMP: the kit's repository
*&                (/src: this report and the run log ZAIK_RUN/_ITEM) in
*&                P_KITPKG ($ZAIK) and the app deployer
*&                (abap-fiori-deployer) in $ZFAD. A copy of this report
*&                in another local package ($TMP) is moved by the pull.
*&                Created, registered and pulled first (P_KITUPD;
*&                P_KITONL: only that). Not transported, no project
*&                depends on them
*&  KIT_DESCRIPTOR the kit's own descriptor is not readable: only the
*&                kit's repository is updated (warning)
*&
*& Deployment data (launchpad app, SU24 values) comes only from the
*& installation descriptor, keys apps (per service binding) and
*& jobCatalogs (per application job catalog); productive code does not
*& depend on the kit. Checking, creating and deleting this content is done by the app
*& deployer ZFAD_APP_DEPLOYER (repository brandeis-consulting/
*& abap-fiori-deployer, a stand-alone tool). It comes with
*& KIT_UPDATE; the kit calls it with the content as
*& JSON, the packages, requests and - with P_LPBAS/P_LPUSR - role, business
*& catalog and user; its findings appear in the kit's list. Its steps,
*& parameters and authorizations: README and docs of the deployer.
*&
*& Git problems (caused by partial or failed pulls):
*&  ORPHAN_TADIR  TADIR entry without object (SMIM without MIME folder,
*&                DCLS without source, package without TDEVC, SOTR
*&                without OTR texts, ...); locked in an open request (the
*&                request records the deletion): hint, removed after release
*&  DRAFT_NOTADIR source without TADIR (e.g. MDE that ADT cannot delete)
*&  NO_PACKAGE    TADIR entry without valid package
*&  LANG_DASH     ABAP language version '-' (abapGit setting "Ignore")
*&  WORKLIST      entry in the inactive worklist without TADIR
*&  G4BA_NOHASH   service group from a table copy: no USOBHASH
*&  LOCK_ORPHAN   lock (TLOCK) without entry in the request
*& Follow-up tasks (after the installation):
*&  SRVB_NO_G4BA  service binding not activated (no service group)
*&  G4BA_NOPUBL   service group not published (/IWFND/V4_ADMIN)
*&  SU24_EMPTY    application registered, but no SU24 values
*&  APP_AUTH      per application (service group, job catalog): which
*&                authorizations it needs (S_START for the app, SU24
*&                proposals) and whether P_USER has them - read only
*&  AUTH_REQUEST  ready-to-send request for the role administration
*&                (Basis) when P_USER lacks authorizations
*& Content abapGit cannot deliver (defined by the installation
*& descriptor: apps - launchpad app and SU24 of a service binding;
*& jobCatalogs - SU24 of a job catalog; launchpad.catalogs - technical
*& catalogs; created with SAP's own APIs by the app deployer, in
*& P_TRKORR):
*&  LP_CATALOG    technical launchpad catalog (UIAC) missing
*&  LP_APP        launchpad app descriptor item (UIAD) missing
*&  LP_APP_HIDDEN level Developer: apps the existing business catalog or
*&                role does not show yet (hint: level Basis adds them)
*&  ROLE_NEXT     level Developer and no role yet: what comes next (hint)
*&  GW_CACHE      after a pull/uninstall: gateway cache and UI5 app
*&                index refreshed (done automatically; the gateway cache
*&                cleanup is system-wide: all models, all users; a test
*&                run announces it)
*&  LP_CACHE      after a launchpad change: launchpad caches cleared, of
*&                all users if authorized (a test run announces it)
*&  LP_BROKEN_REF business catalogs point to apps of the technical
*&                catalog that no longer exist (hint)
*&  SU24_MISSING  SU24 default values of an application missing
*&  SU24_UPDATE   objects or values of the descriptor missing in SU24:
*&                added, nothing is removed or replaced
*&  SU24_DIFFERS  SU24 has another check indicator or proposes values
*&                the descriptor does not: stays (hint)
*&  SU24_WAITING  application not registered yet (activate the binding)
*&  CONTENT       which objects have deployment data (every run)
*&  CONTENT_ERROR content that cannot be created (e.g. an app in a
*&                catalog the descriptor does not name; app deployer)
*& Basis steps (optional: P_LPBAS or P_LPUSR): the app deployer runs
*& its steps Basis and My user as well (uninstall: UNINST_LP reverses
*& them - assignment, the role if the deployer created it,
*& else the catalogs in its menu, the references of the apps in P_BCAT):
*&  ROLE_UPDATE   role P_ROLE (also an existing one) with the technical
*&                catalog(s) and the job catalogs (jobCatalogs) of the
*&                project, SU24 authorizations merged (no *) and
*&                generated profile (PFCG APIs, recorded in P_RLTRK)
*&  ROLE_OPEN     fields without a default value stay open (hint)
*&  ROLE_STALE    the active profile does not match the authorization
*&                data of the role: generate it in PFCG (hint)
*&  ROLE_SURPLUS  the role holds values SU24 no longer proposes: they
*&                stay until it is merged again in PFCG (hint)
*&  ROLE_WAITING  the technical catalog does not exist yet (hint)
*&  ROLE_FOREIGN  P_ROLE is an SAP role (SAP_*): never changed
*&  BCAT_UPDATE   business catalog P_BCAT references all apps of the
*&                technical catalog(s) - LOCAL: customizing of this
*&                client, not transported (repeat in every client)
*&  BCAT_FOREIGN  P_BCAT is cross-client (configuration): not changed
*&  USER_ASSIGN   P_ROLE assigned to P_USER (added, others stay)
*&  USER_WAITING  the role does not exist yet (hint)
*&  NO_AUTH       the user lacks authorizations of SAP's APIs for a
*&                step of the deployer: step skipped (hint)
*& Tool (P_WL):
*&  TO_WORKLIST   puts CDS/RAP objects into the inactive worklist so that
*&                one mass activation activates them (e.g. views that
*&                have errors but are not inactive)
*&
*& After the run: action per row by click (test run and confirmation
*& first; the confirmation is the go for a critical row). The last row of
*& every run (SUMMARY) counts what was done, what is open, what needs a
*& go and what failed.
*&
*& Run log (tables of the kit's package, written only if they exist):
*& ZAIK_RUN one row per run (system, repository, mode INSTALL/UNINSTALL/
*& KIT_UPDATE, Fiori stage, test run, start, end, VERDICT G/Y/R, errors,
*& warnings, open steps, summary, user, job, request, PARENT_ID = P_PARENT
*& of a caller), ZAIK_RUN_ITEM one row per finding (STATUS
*& OPEN/HINT/TESTED/DONE/ERROR/WARNING, KIND, CATEGORY, object, package,
*& INFO = what is wrong and why it matters, ACTION = the repair the
*& report offers, RESULT = result of test run or repair, DURATION_MS =
*& run time of an executed step). The rows are the ones of the list:
*& LIST_PART and SEQ = place in the list (SEQ 0: only in the log, PARENT_NO =
*& LINE_NO of the row that shows it), ROUND, SHORT_TEXT and FULL_TEXT as
*& shown; rows of the list only (PART_*, RUN_*, rows that stand for
*& several) have no object. Written during the run: the head at
*& the start, the rows after every round - a run without FINISHED_AT
*& that no longer runs stopped there (dump). Evaluated by
*& SQL, e.g. by an AI assistant. The findings are also exported to memory ID
*& ZAIK_INSTALL_AND_REPAIR (IMPORT issues ... after SUBMIT).
*& P_NODISP runs without ALV (for SUBMIT from tests).
*&
*& Dialog: the repositories are check boxes on the screen (from the
*& descriptor of P_URL; in uninstall mode with their state - installed,
*& number of objects - read from their packages), a real run executes the
*& SAFE steps (P_SAFE); P_FULL ("run all steps") is the go for all CRITICAL
*& steps, otherwise they stay open (GO NEEDED, click on the row). The only
*& popup: a real uninstall asks for confirmation (dialog only, not in jobs
*& or SUBMIT). Uninstall removes the Fiori content up to the last step
*& (role and assignment too) unless a lower step is chosen.
*&---------------------------------------------------------------------*
REPORT zaik_install_and_repair.

TABLES: tadir, tdevc, sscrfields.
DATA gv_category TYPE c LENGTH 14.    " for S_GO
DATA gv_repo     TYPE c LENGTH 40.    " for S_REPO (repository names of the installation descriptor)
DATA gv_desc_url TYPE string.         " repository whose descriptor defaults are on the screen
DATA gv_desc_dest TYPE rfcdest.       " destination with which it was loaded (a change needs Load again)
DATA gv_repo_key TYPE string.         " mode and URL for which the repository check boxes got defaults
DATA gt_repo_state TYPE string_table. " per check box: mode, URL and installed state of its last default
DATA gv_load     TYPE abap_bool.      " descriptor requested on the screen ("Load" or Enter)
DATA gv_fill_repos TYPE c LENGTH 8.   " repository check boxes of a project chosen in "Installed projects"
DATA gv_proj_row   TYPE i.            " row of "Installed projects" the user clicked
DATA gv_proj_read  TYPE abap_bool.    " the list needs a new read (screen start, after a run)
DATA gv_mode_click TYPE abap_bool.    " the user switched the mode: the Fiori level gets the mode's default
DATA gv_kit_state TYPE c LENGTH 1.    " kit checked at the screen start: C current, O outdated, E not checked
DATA gv_started TYPE abap_bool.       " the screen had its first PBO in this program run
DATA gv_kit_reason TYPE string.       " why the kit version was not checked (status bar)
DATA gv_lock_said TYPE abap_bool.     " the status bar said once why the screen is locked

" All labels are set in INITIALIZATION (no text pool).
" Order on the screen: the kit (version, GitHub, Update kit), project (entry repository, Load,
" repositories), mode, execution.
" the kit compares itself with GitHub when the screen opens, before anything else - a newer one is
" pulled only with the button; an outdated kit locks the screen until it is updated: a hint alone
" let the user go on into an error. The kit version has its own block with the button
SELECTION-SCREEN BEGIN OF BLOCK bk WITH FRAME TITLE t_bk.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(79) t_kitins MODIF ID kit.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(57) t_kitnew MODIF ID kit.
    SELECTION-SCREEN PUSHBUTTON 59(20) b_kitupd USER-COMMAND kitupd MODIF ID kup.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(57) t_kitrun MODIF ID kit.    " the last run of the kit
    " its result list, also of a background run
    SELECTION-SCREEN PUSHBUTTON 59(20) b_kitres USER-COMMAND kitres MODIF ID kit.
  SELECTION-SCREEN END OF LINE.

SELECTION-SCREEN END OF BLOCK bk.
SELECTION-SCREEN BEGIN OF BLOCK b0 WITH FRAME TITLE t_b00.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_url FOR FIELD p_url.
    " no default: the kit installs any project - the entry repository is the user's choice
    PARAMETERS p_url TYPE c LENGTH 132 VISIBLE LENGTH 38 LOWER CASE.
    " reads the installation descriptor of the entry repository again (repositories, defaults)
    SELECTION-SCREEN PUSHBUTTON 73(10) b_load USER-COMMAND load.
  SELECTION-SCREEN END OF LINE.
  " private repositories only: an SM59 destination (type G, github.com) holds the GitHub token in the
  " secure store - no token on the screen, in a variant or in the kit (GIT_DEST, GIT_EXIT). Shown
  " right below the URL, and only when needed: filled, or the descriptor could not be read
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_gitdst FOR FIELD p_gitdst MODIF ID git.
    PARAMETERS p_gitdst TYPE rfcdest MODIF ID git.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_all FOR FIELD p_all.
    " chosen by the user; a re-run, repair or uninstall proposes where the project is installed
    PARAMETERS p_all TYPE devclass.
  SELECTION-SCREEN END OF LINE.
  " repositories of the installation descriptor, one check box each - only after Load or Enter
  " (labels and visibility from the descriptor of P_URL; in install mode the required ones are
  " always set). Without dialog: S_REPO
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_r1 AS CHECKBOX.
    SELECTION-SCREEN COMMENT 3(75) t_r1 FOR FIELD p_r1.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_r2 AS CHECKBOX.
    SELECTION-SCREEN COMMENT 3(75) t_r2 FOR FIELD p_r2.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_r3 AS CHECKBOX.
    SELECTION-SCREEN COMMENT 3(75) t_r3 FOR FIELD p_r3.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_r4 AS CHECKBOX.
    SELECTION-SCREEN COMMENT 3(75) t_r4 FOR FIELD p_r4.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_r5 AS CHECKBOX.
    SELECTION-SCREEN COMMENT 3(75) t_r5 FOR FIELD p_r5.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_r6 AS CHECKBOX.
    SELECTION-SCREEN COMMENT 3(75) t_r6 FOR FIELD p_r6.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_r7 AS CHECKBOX.
    SELECTION-SCREEN COMMENT 3(75) t_r7 FOR FIELD p_r7.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_r8 AS CHECKBOX.
    SELECTION-SCREEN COMMENT 3(75) t_r8 FOR FIELD p_r8.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b0.

SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE t_b01.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_inst RADIOBUTTON GROUP mode DEFAULT 'X' USER-COMMAND mode.
    SELECTION-SCREEN COMMENT 3(60) t_inst FOR FIELD p_inst.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_uninst RADIOBUTTON GROUP mode.
    SELECTION-SCREEN COMMENT 3(60) t_uninst FOR FIELD p_uninst.
  SELECTION-SCREEN END OF LINE.
  " uninstall: also the referenced projects (references[]) that no other installed project uses
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN POSITION 3.
    PARAMETERS p_unref AS CHECKBOX MODIF ID unr.
    SELECTION-SCREEN COMMENT 5(70) t_unref FOR FIELD p_unref MODIF ID unr.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b1.

SELECTION-SCREEN BEGIN OF BLOCK b2 WITH FRAME TITLE t_b02.
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_trkorr FOR FIELD p_trkorr.
    PARAMETERS p_trkorr TYPE trkorr.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_test RADIOBUTTON GROUP exe DEFAULT 'X'.
    SELECTION-SCREEN COMMENT 3(70) t_test FOR FIELD p_test.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_safe RADIOBUTTON GROUP exe.
    SELECTION-SCREEN COMMENT 3(70) t_safe FOR FIELD p_safe.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_full RADIOBUTTON GROUP exe.
    SELECTION-SCREEN COMMENT 3(70) t_full FOR FIELD p_full.
  SELECTION-SCREEN END OF LINE.
  " init classes of the repositories (descriptor key initClass): run after the pulls, before the checks
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_init AS CHECKBOX DEFAULT 'X'.
    SELECTION-SCREEN COMMENT 3(70) t_init FOR FIELD p_init.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b2.

" Fiori apps of the installation descriptor: up to which step of the app deployer (for all apps)
SELECTION-SCREEN BEGIN OF BLOCK b3 WITH FRAME TITLE t_b03.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_lpdev RADIOBUTTON GROUP lp DEFAULT 'X' USER-COMMAND lp.
    SELECTION-SCREEN COMMENT 3(75) t_lpdev FOR FIELD p_lpdev.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_lpbas RADIOBUTTON GROUP lp.
    SELECTION-SCREEN COMMENT 3(75) t_lpbas FOR FIELD p_lpbas.
  SELECTION-SCREEN END OF LINE.
  SELECTION-SCREEN BEGIN OF LINE.
    PARAMETERS p_lpusr RADIOBUTTON GROUP lp.
    SELECTION-SCREEN COMMENT 3(75) t_lpusr FOR FIELD p_lpusr.
  SELECTION-SCREEN END OF LINE.
  " roles are client customizing: their changes go into a customizing request (shown for Basis and My
  " user; the business catalog stays local in this client, no request)
  SELECTION-SCREEN BEGIN OF LINE.
    SELECTION-SCREEN COMMENT 1(31) t_rltrk FOR FIELD p_rltrk MODIF ID rlt.
    PARAMETERS p_rltrk TYPE trkorr MODIF ID rlt.
  SELECTION-SCREEN END OF LINE.
SELECTION-SCREEN END OF BLOCK b3.

" Not on the screen - SUBMIT and jobs only (the dialog takes the values of the installation
" descriptor; P_FULL is the go for critical steps). F1 texts: method SHOW_HELP and the header.
" repositories by name (dialog: check boxes); go for single CRITICAL categories; no list and no popups
SELECT-OPTIONS s_repo FOR gv_repo NO INTERVALS LOWER CASE NO-DISPLAY.
SELECT-OPTIONS s_go FOR gv_category NO INTERVALS NO-DISPLAY.
PARAMETERS p_nodisp TYPE abap_bool NO-DISPLAY.
" packages and object set (defaults from the installation descriptor)
PARAMETERS p_tplac TYPE devclass NO-DISPLAY.
PARAMETERS p_tplnac TYPE devclass NO-DISPLAY.
PARAMETERS p_fac TYPE devclass NO-DISPLAY.
PARAMETERS p_facnac TYPE devclass NO-DISPLAY.
SELECT-OPTIONS s_root FOR tdevc-devclass NO INTERVALS NO-DISPLAY.
SELECT-OPTIONS s_pref FOR tadir-obj_name NO INTERVALS NO-DISPLAY.
" Basis steps (optional, usually the role administration does them): passed to the app deployer, its
" steps Basis (role, business catalog - local in this client only) and My user; role and business
" catalog: proposals of the descriptor, empty = none
PARAMETERS p_user TYPE xubname DEFAULT sy-uname NO-DISPLAY.
PARAMETERS p_role TYPE agr_name NO-DISPLAY.
PARAMETERS p_rolds TYPE c LENGTH 80 LOWER CASE NO-DISPLAY.
PARAMETERS p_bcat TYPE c LENGTH 35 NO-DISPLAY.
" values of single repairs, the worklist tool (TO_WORKLIST) and the check after the installation
" (VERIFY_UNIT, VERIFY_ATC)
PARAMETERS p_target TYPE devclass NO-DISPLAY.
PARAMETERS p_langv TYPE c LENGTH 1 DEFAULT '5' NO-DISPLAY.
PARAMETERS p_wl TYPE abap_bool NO-DISPLAY.
PARAMETERS p_verify TYPE abap_bool DEFAULT abap_true NO-DISPLAY.

" installation descriptor as JSON instead of reading it from GitHub (SUBMIT only: tests, projects
" without a descriptor on GitHub)
PARAMETERS p_desc TYPE string NO-DISPLAY.
" a feature branch: the descriptor of the entry repository is read from it, and every
" repository is registered and pulled on it where GitHub has it, else on the descriptor's branch for it, else main. Empty: the descriptor's branches (SUBMIT
" only: tests of a branch state before the merge)
PARAMETERS p_branch TYPE c LENGTH 100 LOWER CASE NO-DISPLAY.
" the kit itself (KIT_CHECK, KIT_UPDATE): this report is part of the kit's repository (src/, package
" P_KITPKG); its tools are the repositories of the kit's own descriptor (installer/ of P_KITURL) in
" local packages: the kit's repository P_KITURL in P_KITPKG, the app deployer in the package the
" descriptor names. P_KITCHK: compare this report with P_KITSRC (raw URL, empty = the branch the kit's
" repository is registered on in abapGit for P_KITPKG, else main) and warn when it differs. P_KITUPD: register and pull P_KITPKG first. P_KITONL: only
" that (e.g. a scheduled agent before its runs). P_PARENT: run of a caller this run belongs to
PARAMETERS p_kitchk TYPE abap_bool DEFAULT abap_true NO-DISPLAY.
PARAMETERS p_kitupd TYPE abap_bool DEFAULT abap_true NO-DISPLAY.
PARAMETERS p_kitonl TYPE abap_bool NO-DISPLAY.
PARAMETERS p_kiturl TYPE string NO-DISPLAY.
PARAMETERS p_kitpkg TYPE devclass DEFAULT '$ZAIK' NO-DISPLAY.
PARAMETERS p_kitsrc TYPE string NO-DISPLAY.
PARAMETERS p_parent TYPE sysuuid_x16 NO-DISPLAY.
" P_SHWRUN: only show the result of this run ("Last real run" in "Installed projects" submits it)
PARAMETERS p_shwrun TYPE sysuuid_x16 NO-DISPLAY.

" result list in the dialog: the list above (one row per finding, what it is about), the details of
" the chosen row below. A selection screen is only the frame for the two controls - the kit is one
" report without own dynpros
SELECTION-SCREEN BEGIN OF SCREEN 2000 TITLE t_list.
  SELECTION-SCREEN COMMENT /1(1) t_dummy.
SELECTION-SCREEN END OF SCREEN 2000.



" ABAP Unit results of one run (VERIFY_UNIT): number of test methods and failures, first texts
CLASS lcl_aunit_listener DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES if_aunit_listener.
    " every test method counts once: passed + skipped + failed = MV_METHODS
    DATA mv_methods  TYPE i READ-ONLY.
    DATA mv_failures TYPE i READ-ONLY.
    " severity low: the test skipped itself (a prerequisite is missing, e.g. a feature of a newer
    " release) - not a failure
    DATA mv_skipped  TYPE i READ-ONLY.
    DATA mv_passed   TYPE i READ-ONLY.
    DATA mt_texts    TYPE string_table READ-ONLY.
    "! The counting rules without ABAP Unit's objects: a test method starts, reports, ends. A report
    "! outside of a method comes from SETUP: ABAP Unit then never starts the method
    METHODS begin_method IMPORTING i_name TYPE csequence.
    METHODS report IMPORTING i_skip TYPE abap_bool i_text TYPE csequence.
    METHODS end_method.
    "! The reasons of the skipped tests, each once with its number: the row has 255 characters
    METHODS skip_text RETURNING VALUE(r) TYPE string.
  PRIVATE SECTION.
    TYPES: BEGIN OF ty_reason,
             text  TYPE string,
             first TYPE string,
             count TYPE i,
           END OF ty_reason.
    DATA mt_reasons   TYPE STANDARD TABLE OF ty_reason WITH EMPTY KEY.
    DATA mv_class     TYPE string.
    DATA mv_method    TYPE string.
    DATA mv_in_method TYPE abap_bool.
    DATA mv_failed_now  TYPE abap_bool.
    DATA mv_skipped_now TYPE abap_bool.
    METHODS add_failure IMPORTING i_failure TYPE REF TO if_aunit_info_failure.
ENDCLASS.


CLASS lcl_aunit_listener IMPLEMENTATION.
  METHOD if_aunit_listener~task_start.
  ENDMETHOD.
  METHOD if_aunit_listener~task_end.
  ENDMETHOD.
  METHOD if_aunit_listener~class_start.
    mv_class = info->name.
  ENDMETHOD.
  METHOD if_aunit_listener~class_end.
  ENDMETHOD.
  METHOD if_aunit_listener~method_start.
    begin_method( info->name ).
  ENDMETHOD.
  METHOD if_aunit_listener~method_end.
    end_method( ).
  ENDMETHOD.
  METHOD if_aunit_listener~assert_failure.
    add_failure( failure ).
  ENDMETHOD.
  METHOD if_aunit_listener~warning.
  ENDMETHOD.
  METHOD if_aunit_listener~cx_failure.
    add_failure( failure ).
  ENDMETHOD.
  METHOD if_aunit_listener~rt_failure.
    add_failure( failure ).
  ENDMETHOD.
  METHOD if_aunit_listener~program_start.
  ENDMETHOD.
  METHOD if_aunit_listener~program_end.
  ENDMETHOD.
  METHOD if_aunit_listener~execution_event.
  ENDMETHOD.
  METHOD add_failure.
    DATA(ls_header) = i_failure->get_header_description( ).
    report( i_skip = xsdbool( i_failure->get_level( ) = '0' )    " IF_ABAP_UNIT_CONSTANT=>SEVERITY-LOW
            i_text = concat_lines_of( table = ls_header-params sep = ` ` ) ).
  ENDMETHOD.
  METHOD begin_method.
    mv_method = i_name.
    mv_methods += 1.
    mv_in_method = abap_true.
    CLEAR: mv_failed_now, mv_skipped_now.
  ENDMETHOD.
  METHOD report.
    DATA(lv_where) = COND string( WHEN mv_in_method = abap_true THEN |{ mv_class }->{ mv_method }| ELSE mv_class ).
    IF i_skip = abap_false.
      mv_failures += 1.
      mv_failed_now = mv_in_method.
      IF lines( mt_texts ) < 3.
        APPEND |{ lv_where }: { i_text }| TO mt_texts.
      ENDIF.
      RETURN.
    ENDIF.
    ASSIGN mt_reasons[ text = i_text ] TO FIELD-SYMBOL(<ls_reason>).
    IF sy-subrc = 0.
      <ls_reason>-count += 1.
    ELSE.
      APPEND VALUE #( text = i_text first = lv_where count = 1 ) TO mt_reasons.
    ENDIF.
    IF mv_in_method = abap_true.
      mv_skipped_now = abap_true.
    ELSE.
      " skipped in SETUP: a test method that never started
      mv_methods += 1.
      mv_skipped += 1.
    ENDIF.
  ENDMETHOD.
  METHOD end_method.
    CHECK mv_in_method = abap_true.
    mv_in_method = abap_false.
    IF mv_failed_now = abap_true.
      RETURN.
    ELSEIF mv_skipped_now = abap_true.
      mv_skipped += 1.
    ELSE.
      mv_passed += 1.
    ENDIF.
  ENDMETHOD.
  METHOD skip_text.
    r = concat_lines_of( sep = ` / ` table = VALUE string_table( FOR ls_reason IN mt_reasons
          ( |{ ls_reason-count }x { ls_reason-text } ({ ls_reason-first }{ COND string( WHEN ls_reason-count > 1 THEN `, ...` ) })| ) ) ).
  ENDMETHOD.
ENDCLASS.


" output of an init class (REPO_INITCLASS): what it writes with OUT->WRITE, as text for the result
CLASS lcl_classrun_out DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun_out.
    METHODS text RETURNING VALUE(r) TYPE string.
  PRIVATE SECTION.
    DATA mv_text TYPE string.
ENDCLASS.

CLASS lcl_classrun_out IMPLEMENTATION.
  METHOD if_oo_adt_classrun_out~write.
    DATA(lv_part) = ``.
    DATA(lo_type) = cl_abap_typedescr=>describe_by_data( data ).
    IF lo_type->kind = cl_abap_typedescr=>kind_elem.
      lv_part = |{ data }|.
    ELSE.
      " structures and tables as JSON
      TRY.
          DATA(lo_writer) = cl_sxml_string_writer=>create( type = if_sxml=>co_xt_json ).
          CALL TRANSFORMATION id SOURCE data = data RESULT XML lo_writer.
          lv_part = cl_abap_codepage=>convert_from( lo_writer->get_output( ) ).
        CATCH cx_root.
          lv_part = `(output not readable as text)`.
      ENDTRY.
    ENDIF.
    mv_text = |{ mv_text }{ COND string( WHEN mv_text IS NOT INITIAL THEN ` | ` ) }| &&
              |{ COND string( WHEN name IS NOT INITIAL THEN |{ name }: | ) }{ lv_part }|.
    output = me.
  ENDMETHOD.
  METHOD if_oo_adt_classrun_out~get.
    IF data IS SUPPLIED.
      if_oo_adt_classrun_out~write( data = data name = name ).
    ENDIF.
    output = mv_text.
  ENDMETHOD.
  METHOD text.
    r = mv_text.
  ENDMETHOD.
ENDCLASS.


"! abapGit as the kit uses it. The tests replace it by a double
INTERFACE lif_git.
    METHODS repo_offline
      IMPORTING i_package TYPE devclass
      CHANGING  c_found   TYPE abap_bool
                c_error   TYPE string.
    METHODS repo_info
      IMPORTING i_package TYPE devclass
      CHANGING  c_found   TYPE abap_bool
                c_url     TYPE string
                c_branch  TYPE string
                c_error   TYPE string.
    METHODS repo_register
      IMPORTING i_package TYPE devclass
                i_url     TYPE string
                i_user    TYPE string
                i_token   TYPE string
      CHANGING  c_error   TYPE string.
    METHODS repo_exclude
      IMPORTING i_package  TYPE devclass
                it_sub     TYPE string_table
                i_apply    TYPE abap_bool
      CHANGING  ct_missing TYPE string_table
                c_error    TYPE string.
    METHODS objects_delete
      IMPORTING it_objects  TYPE string_table
                i_trkorr    TYPE trkorr
      CHANGING  ct_messages TYPE string_table
                c_error     TYPE string.
    METHODS repo_changes
      IMPORTING i_package TYPE devclass
                i_user    TYPE string
                i_token   TYPE string
                i_keep    TYPE abap_bool
      CHANGING  c_count   TYPE i
                c_i18n    TYPE i
                c_error   TYPE string
                ct_files  TYPE string_table
                ct_local  TYPE string_table
                ct_unread TYPE string_table
                ct_i18n   TYPE string_table.
    METHODS repo_package_parent
      IMPORTING i_package TYPE devclass
                i_sub     TYPE devclass
                i_user    TYPE string
                i_token   TYPE string
      CHANGING  c_parent  TYPE devclass.
    METHODS repo_tables_held
      IMPORTING i_package TYPE devclass
                i_user    TYPE string
                i_token   TYPE string
      CHANGING  ct_names  TYPE string_table
                ct_files  TYPE string_table
                ct_texts  TYPE string_table
                c_error   TYPE string.
    METHODS repo_pull
      IMPORTING i_package   TYPE devclass
                i_trkorr    TYPE trkorr
                i_user      TYPE string
                i_token     TYPE string
                i_takeover  TYPE abap_bool
                i_keep      TYPE abap_bool
                it_own      TYPE string_table
                it_drafts   TYPE string_table
      CHANGING  ct_messages TYPE string_table
                c_status    TYPE sy-msgty
                c_error     TYPE string
                ct_own      TYPE string_table
                c_own       TYPE abap_bool.
    METHODS repo_takeover
      IMPORTING i_package TYPE devclass
                i_user    TYPE string
                i_token   TYPE string
                i_keep    TYPE abap_bool
                it_own    TYPE string_table
                it_drafts TYPE string_table
      CHANGING  ct_items  TYPE string_table
                ct_kept   TYPE string_table
                c_error   TYPE string.
    METHODS repo_purge
      IMPORTING i_package   TYPE devclass
                i_trkorr    TYPE trkorr
      CHANGING  ct_messages TYPE string_table
                c_error     TYPE string.
    METHODS repo_object_names
      IMPORTING i_package TYPE devclass
                i_user    TYPE string
                i_token   TYPE string
      CHANGING  ct_names  TYPE string_table
                ct_keys   TYPE string_table.
    METHODS repo_delete
      IMPORTING i_package TYPE devclass
      CHANGING  c_error   TYPE string.
    METHODS repo_pinned
      IMPORTING i_package TYPE devclass
      CHANGING  c_sha     TYPE string.
    METHODS repo_pin
      IMPORTING i_package TYPE devclass
                i_sha     TYPE string
      CHANGING  c_error   TYPE string.
    METHODS remote_branch_head
      IMPORTING i_url    TYPE string
                i_branch TYPE string
      CHANGING  c_sha    TYPE string
                c_error  TYPE string.
    METHODS repo_url_branch
      IMPORTING i_url     TYPE string
                i_package TYPE devclass
      CHANGING  c_branch  TYPE string.
    METHODS repo_url_packages
      IMPORTING i_url       TYPE string
                i_package   TYPE devclass
      CHANGING  ct_packages TYPE string_table.
    METHODS repo_register_branch
      IMPORTING i_package TYPE devclass
                i_url     TYPE string
                i_user    TYPE string
                i_token   TYPE string
                i_branch  TYPE string
      CHANGING  c_error   TYPE string.
    METHODS repo_switch_branch
      IMPORTING i_package TYPE devclass
                i_branch  TYPE string
      CHANGING  c_error   TYPE string.
    METHODS repo_exclude_remote_names
      IMPORTING i_package  TYPE devclass
                i_user     TYPE string
                i_token    TYPE string
                it_names   TYPE string_table
                i_apply    TYPE abap_bool
      CHANGING  ct_missing TYPE string_table
                c_error    TYPE string.
ENDINTERFACE.


"! abapGit through the subroutine pool of ZCL_AIK_ABAPGIT
CLASS lcl_git DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES lif_git.
    METHODS constructor IMPORTING i_pool TYPE program.
  PRIVATE SECTION.
    DATA mv_pool TYPE program.
ENDCLASS.


CLASS lcl_git IMPLEMENTATION.
  METHOD constructor.
    mv_pool = i_pool.
  ENDMETHOD.

  METHOD lif_git~repo_offline.
    PERFORM repo_offline IN PROGRAM (mv_pool)
      USING i_package
      CHANGING c_found c_error.
  ENDMETHOD.

  METHOD lif_git~repo_info.
    PERFORM repo_info IN PROGRAM (mv_pool)
      USING i_package
      CHANGING c_found c_url c_branch c_error.
  ENDMETHOD.

  METHOD lif_git~repo_register.
    PERFORM repo_register IN PROGRAM (mv_pool)
      USING i_package i_url i_user i_token
      CHANGING c_error.
  ENDMETHOD.

  METHOD lif_git~repo_exclude.
    PERFORM repo_exclude IN PROGRAM (mv_pool)
      USING i_package it_sub i_apply
      CHANGING ct_missing c_error.
  ENDMETHOD.

  METHOD lif_git~objects_delete.
    PERFORM objects_delete IN PROGRAM (mv_pool)
      USING it_objects i_trkorr
      CHANGING ct_messages c_error.
  ENDMETHOD.

  METHOD lif_git~repo_changes.
    PERFORM repo_changes IN PROGRAM (mv_pool)
      USING i_package i_user i_token i_keep
      CHANGING c_count c_i18n c_error ct_files ct_local ct_unread ct_i18n.
  ENDMETHOD.

  METHOD lif_git~repo_package_parent.
    PERFORM repo_package_parent IN PROGRAM (mv_pool)
      USING i_package i_sub i_user i_token
      CHANGING c_parent.
  ENDMETHOD.

  METHOD lif_git~repo_tables_held.
    PERFORM repo_tables_held IN PROGRAM (mv_pool)
      USING i_package i_user i_token
      CHANGING ct_names ct_files ct_texts c_error.
  ENDMETHOD.

  METHOD lif_git~repo_pull.
    PERFORM repo_pull IN PROGRAM (mv_pool)
      USING i_package i_trkorr i_user i_token i_takeover i_keep it_own it_drafts
      CHANGING ct_messages c_status c_error ct_own c_own.
  ENDMETHOD.

  METHOD lif_git~repo_takeover.
    PERFORM repo_takeover IN PROGRAM (mv_pool)
      USING i_package i_user i_token i_keep it_own it_drafts
      CHANGING ct_items ct_kept c_error.
  ENDMETHOD.

  METHOD lif_git~repo_purge.
    PERFORM repo_purge IN PROGRAM (mv_pool)
      USING i_package i_trkorr
      CHANGING ct_messages c_error.
  ENDMETHOD.

  METHOD lif_git~repo_object_names.
    PERFORM repo_object_names IN PROGRAM (mv_pool)
      USING i_package i_user i_token
      CHANGING ct_names ct_keys.
  ENDMETHOD.

  METHOD lif_git~repo_delete.
    PERFORM repo_delete IN PROGRAM (mv_pool)
      USING i_package
      CHANGING c_error.
  ENDMETHOD.

  METHOD lif_git~repo_pinned.
    PERFORM repo_pinned IN PROGRAM (mv_pool)
      USING i_package
      CHANGING c_sha.
  ENDMETHOD.

  METHOD lif_git~repo_pin.
    PERFORM repo_pin IN PROGRAM (mv_pool)
      USING i_package i_sha
      CHANGING c_error.
  ENDMETHOD.

  METHOD lif_git~remote_branch_head.
    PERFORM remote_branch_head IN PROGRAM (mv_pool)
      USING i_url i_branch
      CHANGING c_sha c_error.
  ENDMETHOD.

  METHOD lif_git~repo_url_branch.
    PERFORM repo_url_branch IN PROGRAM (mv_pool)
      USING i_url i_package
      CHANGING c_branch.
  ENDMETHOD.

  METHOD lif_git~repo_url_packages.
    PERFORM repo_url_packages IN PROGRAM (mv_pool)
      USING i_url i_package
      CHANGING ct_packages.
  ENDMETHOD.

  METHOD lif_git~repo_register_branch.
    PERFORM repo_register_branch IN PROGRAM (mv_pool)
      USING i_package i_url i_user i_token i_branch
      CHANGING c_error.
  ENDMETHOD.

  METHOD lif_git~repo_switch_branch.
    PERFORM repo_switch_branch IN PROGRAM (mv_pool)
      USING i_package i_branch
      CHANGING c_error.
  ENDMETHOD.

  METHOD lif_git~repo_exclude_remote_names.
    PERFORM repo_exclude_remote_names IN PROGRAM (mv_pool)
      USING i_package i_user i_token it_names i_apply
      CHANGING ct_missing c_error.
  ENDMETHOD.
ENDCLASS.


CLASS lcl_kit DEFINITION FINAL.
  PUBLIC SECTION.
    "! Rule of foreign_namespace without database: the namespace of the package when its role is C
    "! (received) and no repository of the entry URL has its package in it
    CLASS-METHODS namespace_verdict IMPORTING i_package   TYPE csequence
                                              i_role      TYPE csequence
                                              i_entry_url TYPE csequence
                                              it_own      TYPE zcl_aik_descriptor=>ty_descriptor-repositories
                                    RETURNING VALUE(r)    TYPE string.
    TYPES: BEGIN OF ty_issue,
             prio     TYPE i,
             status   TYPE c LENGTH 4,
             kind     TYPE c LENGTH 12,
             category TYPE c LENGTH 14,
             object   TYPE trobjtype,
             obj_name TYPE sobj_name,
             devclass TYPE devclass,
             info     TYPE c LENGTH 255,
             action   TYPE c LENGTH 30,
             result   TYPE c LENGTH 255,
             risk     TYPE c LENGTH 8,      " SAFE / CRITICAL (only with an action)
             explain  TYPE string,          " what, transport, long-term effect, reversible
           END OF ty_issue,
           tt_issue TYPE STANDARD TABLE OF ty_issue WITH EMPTY KEY,
           BEGIN OF ty_act_failed,
             package TYPE devclass,
             text    TYPE string,
           END OF ty_act_failed,
           tt_act_failed TYPE SORTED TABLE OF ty_act_failed WITH UNIQUE KEY package.
    "! Rules of the init class without database: needed when the run installs, pulls or takes over
    "! the repository (a row REPO_MISSING, REPO_PULL or REPO_TAKEOVER of its package), when it is still
    "! pending from an earlier run (I_PENDING, from the run log), when forced, or when the repository waits
    "! for its first installation (I_FIRST)
    CLASS-METHODS init_class_needed IMPORTING it_issues  TYPE tt_issue
                                              i_package  TYPE csequence
                                              i_forced   TYPE abap_bool
                                              i_pending  TYPE abap_bool DEFAULT abap_false
                                              i_first    TYPE abap_bool DEFAULT abap_false
                                    RETURNING VALUE(r)   TYPE abap_bool.
    "! Verdict of the init class gate from the facts (no database): foreign I, stop W, open steps O (the
    "! row stays a step), repository not complete W, not own class or not runnable E - in this order, so
    "! a class that only comes with an open step (e.g. a branch switch) is not judged before it
    CLASS-METHODS init_class_verdict IMPORTING it_issues  TYPE tt_issue
                                               i_package  TYPE csequence
                                               i_class    TYPE csequence
                                               i_foreign  TYPE abap_bool
                                               i_complete TYPE abap_bool
                                               i_own      TYPE abap_bool
                                               i_runnable TYPE abap_bool
                                     EXPORTING e_reason   TYPE string
                                               e_level    TYPE char1.
    "! Test run text of a branch switch: the switch, and (F1) the folders of packages for other releases
    "! that the real run excludes after the switch, before the pull - the test run reads only the old branch
    "! The go of this run does not cover a takeover: this run switched the branch, so no test run could
    "! list the objects (#221). A click counts: the list is on the screen
    CLASS-METHODS takeover_unseen IMPORTING i_category TYPE csequence i_package TYPE csequence
                                            it_switched TYPE string_table i_click TYPE abap_bool
                                  RETURNING VALUE(r) TYPE abap_bool.
    CLASS-METHODS branch_switch_text IMPORTING i_repo   TYPE csequence
                                               i_branch TYPE csequence
                                               it_other TYPE string_table
                                     RETURNING VALUE(r) TYPE string.
    "! Installation: this run creates the launchpad catalog
    "! @parameter i_used | an app that is in the system belongs to it
    "! @parameter i_all | every repository is selected
    "! @parameter i_new | a selected repository is not installed yet: its apps are not known before the pull
    CLASS-METHODS catalog_comes IMPORTING i_used TYPE abap_bool i_all TYPE abap_bool i_new TYPE abap_bool
                                RETURNING VALUE(r) TYPE abap_bool.
    "! the object of an abapGit file is named in one of the lines ("overwrite CLAS ZCL_X - ...", "CLAS ZCL_X")
    CLASS-METHODS file_listed IMPORTING i_file TYPE csequence it_lines TYPE string_table RETURNING VALUE(r) TYPE abap_bool.
    "! headline of the plan when no object is missing: a pull that is still open is not "everything is there"
    "! the last pull or takeover row of the repository is not done (open, only tested or failed)
    CLASS-METHODS pull_open IMPORTING it_issues TYPE tt_issue i_package TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    CLASS-METHODS nothing_to_install IMPORTING it_issues TYPE tt_issue RETURNING VALUE(r) TYPE string.
    "! another step of the run (priority 1-2, with an action, not done) that is still open; empty = none.
    "! An empty package that waits for its go (PKG_OBSOLETE) holds nothing up
    CLASS-METHODS init_class_waits IMPORTING it_issues TYPE tt_issue RETURNING VALUE(r) TYPE string.
    "! repository URL as the exit compares it: https://github.com/owner/name, lower case
    CLASS-METHODS git_url IMPORTING i_url TYPE csequence RETURNING VALUE(r) TYPE string.
    "! Rule of BRANCH_FOR without abapGit: the wanted branch where GitHub has it, else the one of the
    "! descriptor, else the one the repository is installed on, else main
    CLASS-METHODS branch_choice IMPORTING i_want         TYPE csequence
                                          i_has          TYPE abap_bool
                                          i_named        TYPE csequence
                                          i_installed    TYPE csequence
                                RETURNING VALUE(r)       TYPE string.
    "! only translation files differ (I_FILES: other ones): pull for them, unless this GitHub state was
    "! already pulled in this run (I_PULLED) or an earlier one (I_KNOWN)
    CLASS-METHODS i18n_pull_needed IMPORTING i_files TYPE i i_i18n TYPE i i_known TYPE abap_bool i_pulled TYPE abap_bool
                                   RETURNING VALUE(r) TYPE abap_bool.
    "! row of the translation files left after a pull; its start is read again for the row of all repositories
    CLASS-METHODS i18n_text IMPORTING i_repo TYPE string it_files TYPE string_table RETURNING VALUE(r) TYPE string.
    "! detail row of a file that stays different after a pull (REPO_DIFFSTAYS), with the commit of the
    "! branch: DIFF_KNOWN finds it again in a later run. No file: the start of the row
    CLASS-METHODS diff_text IMPORTING i_sha TYPE string i_file TYPE string OPTIONAL RETURNING VALUE(r) TYPE string.
    "! A failed pull or takeover of an earlier round is resolved only when the last round compared the same
    "! repository. With tables left out it also takes a later pull that worked
    CLASS-METHODS pull_resolved IMPORTING i_package TYPE csequence it_compared TYPE string_table it_left_out TYPE string_table
                                          it_later TYPE tt_issue
                                RETURNING VALUE(r) TYPE abap_bool.
    "! a failed dictionary activation stays an error of the run, also when a later round pulled the rest
    CLASS-METHODS activation_stays IMPORTING it_failed TYPE tt_act_failed CHANGING ct_issues TYPE tt_issue.
    "! only types that cannot be read hold these tables back, no field that goes or gets shorter
    CLASS-METHODS types_unknown IMPORTING it_texts TYPE string_table RETURNING VALUE(r) TYPE abap_bool.
    "! a finished pull settles a failed activation - unless it left that table out
    "! @parameter i_failed | text of the failed activation, names the table
    CLASS-METHODS activation_settled IMPORTING i_failed TYPE string it_messages TYPE string_table
                                     RETURNING VALUE(r) TYPE abap_bool.
    "! run log rows of a finished pull: the files the system writes differently from GitHub, with their hash.
    "! The first row counts them - it is there without any such file, too, and makes the rows of older pulls void
    "! @parameter i_at | UTC time of the pull, 14 digits
    "! @parameter it_files | "hash file" of the subroutine pool
    CLASS-METHODS own_rows IMPORTING i_at TYPE csequence it_files TYPE string_table RETURNING VALUE(r) TYPE string_table.
    "! "hash file" of the newest pull in these run log rows
    CLASS-METHODS own_read IMPORTING it_rows TYPE string_table RETURNING VALUE(r) TYPE string_table.
    "! the abapGit error looks like a missing login (HTTP 401, 403, 404): only then a private repository
    "! is a likely cause
    "! Whether content fills a role: launchpad catalogs, or - in a project without any - job catalogs
    "! @parameter i_catalogs | catalogs of the content
    "! @parameter i_jobs | job catalogs of the content
    "! @parameter i_project | catalogs the installation descriptor names
    "! @parameter i_others | job catalogs outside the content stay (uninstall of a part)
    "! What an uninstall does to the role: a part of the project only takes its entries out (#254)
    CLASS-METHODS role_goes_text IMPORTING i_role TYPE csequence i_request TYPE csequence i_part TYPE abap_bool
                                 RETURNING VALUE(r) TYPE string.
    CLASS-METHODS fills_role IMPORTING i_catalogs TYPE i
                                       i_jobs     TYPE i
                                       i_project  TYPE i
                                       i_others   TYPE abap_bool DEFAULT abap_false
                             RETURNING VALUE(r) TYPE abap_bool.
    "! Error of a call to GitHub; a certificate the system does not trust names the way out first
    CLASS-METHODS github_error IMPORTING i_error TYPE csequence RETURNING VALUE(r) TYPE string.
    "! First error of the dictionary logs abapGit wrote since then (DDPRH/DDPRS), with the object and the log name;
    "! empty = none. "Activation cancelled. Check the inactive objects." names neither, and no worklist shows them
    CLASS-METHODS ddic_error IMPORTING i_date TYPE d i_time TYPE t RETURNING VALUE(r) TYPE string.
    "! First error in the lines of a dictionary log, behind the heading of its object
    CLASS-METHODS ddic_error_text IMPORTING it_lines TYPE string_table RETURNING VALUE(r) TYPE string.
    "! Text of NO_DESCRIPTOR; I_ASK = the repository may be private (no destination set, not read without login)
    CLASS-METHODS no_descriptor_text IMPORTING i_error TYPE csequence i_ask TYPE abap_bool RETURNING VALUE(r) TYPE string.
    "! Packages of a descriptor that are not for the release of year I_YEAR: only key stacks decides
    CLASS-METHODS not_for_year IMPORTING it_packages TYPE zcl_aik_descriptor=>ty_descriptor-packages i_year TYPE csequence
                               RETURNING VALUE(rt) TYPE string_table.
    "! uninstall step of a repository that a later round follows with the deletion of its objects: the test
    "! run only sees this one, the real run clears the gateway cache (#251)
    CLASS-METHODS before_repo_delete IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! Action text for the 30 characters of the field: whole words, never a cut name
    CLASS-METHODS short_action IMPORTING i_action TYPE csequence RETURNING VALUE(r) TYPE string.
    "! value of the authorization field ABP_LNG_VS as the administrator enters it
    CLASS-METHODS language_version_value IMPORTING i_version TYPE csequence RETURNING VALUE(r) TYPE string.
    "! A step that ends with a cleared gateway cache: pulls and uninstalls, and what a pull follows
    CLASS-METHODS clears_gw_cache IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! A step that changes the launchpad: the kit clears the launchpad caches once after it
    CLASS-METHODS clears_lp_cache IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! Names for a row: the first three and how many more
    CLASS-METHODS first_names IMPORTING it_names TYPE string_table RETURNING VALUE(r) TYPE string.
    "! Repositories a run could not compare with GitHub, for verdict and title (empty for 0)
    CLASS-METHODS not_compared IMPORTING i_count TYPE i RETURNING VALUE(r) TYPE string.
    CLASS-METHODS login_error IMPORTING i_error TYPE string RETURNING VALUE(r) TYPE abap_bool.
    "! state of a plan row in neutral words
    "! no step deletes the business catalog: other apps may be in it, roles may use it
    CLASS-METHODS bcat_stays_text IMPORTING i_bcat TYPE csequence i_shared TYPE abap_bool RETURNING VALUE(r) TYPE string.
    "! plan entry of a catalog that only comes when an app of the selected repositories uses it, and back
    CLASS-METHODS catalog_maybe IMPORTING i_id TYPE csequence RETURNING VALUE(r) TYPE string.
    CLASS-METHODS plan_entry IMPORTING i_text TYPE csequence RETURNING VALUE(r) TYPE string.
    CLASS-METHODS plan_word IMPORTING i_exists TYPE abap_bool i_want TYPE abap_bool i_noun TYPE csequence
                                      i_verb TYPE csequence i_uninst TYPE abap_bool RETURNING VALUE(r) TYPE string.
    "! what to do about objects locked in other requests: I_OTHERS requests, the first one I_FIRST;
    "! the entered request I_OWN holds I_HERE objects itself
    CLASS-METHODS lock_way_out IMPORTING i_others TYPE i
                                         i_first  TYPE csequence
                                         i_own    TYPE csequence
                                         i_here   TYPE i
                               RETURNING VALUE(r) TYPE string.
    "! source for the syntax check of the kit before its own update: the report with the kit's classes of
    "! the same files as local classes; empty = no report in the files
    CLASS-METHODS kit_check_source IMPORTING it_files  TYPE zcl_aik_descriptor=>tt_git_file
                                   RETURNING VALUE(rt) TYPE string_table.
    "! the first object of the kit's source on GitHub that this system does not have yet; empty = none
    CLASS-METHODS kit_new_object IMPORTING it_files TYPE zcl_aik_descriptor=>tt_git_file
                                 RETURNING VALUE(r) TYPE string.

    CLASS-METHODS set_texts.
    " selection screen: defaults from the installation descriptor, fields of the mode, F1, request check
    CLASS-METHODS apply_defaults IMPORTING i_proposals TYPE abap_bool.
    "! the parent of the installed repository packages (TDEVC): the root the project was installed
    "! below - the most frequent one when they differ (ROOT_PARENTS warns), empty when none is installed
    CLASS-METHODS installed_root RETURNING VALUE(r) TYPE devclass.
    "! The first package above I_PACKAGE that is none of the descriptor's own packages (packages[],
    "! repository packages, fioriAuthContent) - the root a project is installed in
    CLASS-METHODS above_project IMPORTING i_package TYPE devclass
                                          is_desc   TYPE zcl_aik_descriptor=>ty_descriptor
                                RETURNING VALUE(r)  TYPE devclass.
    CLASS-METHODS screen_output.
    CLASS-METHODS show_last_run IMPORTING i_run_id TYPE sysuuid_x16 OPTIONAL.
    CLASS-METHODS screen_check.
    CLASS-METHODS screen_ready RETURNING VALUE(r) TYPE abap_bool.
    "! the kit against GitHub at the screen start, short timeout, never blocking
    CLASS-METHODS kit_screen.
    "! the line "Last run" of the kit block: also a background run started from here
    CLASS-METHODS screen_last_run.
    "! button "Update kit": the kit-only run (KIT_UPDATE), then the report again on the new version
    CLASS-METHODS kit_update_restart.
    "! active version of the run log tables (date and time of their activation): a kit update that changes
    "! it needs a new start of the report, no restart in the same session
    CLASS-METHODS log_tables_version RETURNING VALUE(r) TYPE string.
    "! restarted by "Update kit" of an older kit, in a session that still holds the old run log tables:
    "! say so and end, instead of a dump at the first access
    CLASS-METHODS restart_check.
    CLASS-METHODS descriptor_missing RETURNING VALUE(r) TYPE abap_bool.
    CLASS-METHODS descriptor_read RETURNING VALUE(r) TYPE string.
    CLASS-METHODS repo_box_ref IMPORTING i_index TYPE i RETURNING VALUE(r) TYPE REF TO abap_bool.
    "! the repository check boxes as 8 characters (X checked, - not), for the run log
    CLASS-METHODS repo_flags IMPORTING it_sel TYPE string_table OPTIONAL RETURNING VALUE(r) TYPE char8.
    "! list row = run log row: a finding plus what the list shows of it. The findings table itself stays
    "! the contract for callers
    TYPES: BEGIN OF ty_row.
             INCLUDE TYPE ty_issue.
    TYPES:   part      TYPE c LENGTH 1,      " part of the list (C_PART_*), empty: only in the run log
             seq       TYPE i,               " place in the list, 0: not a row of its own
             round     TYPE i,               " round of a real run that executed the step
             line_no   TYPE i,               " number in the run log; findings: index in MT_ISSUES
             parent_no TYPE i,               " the row that shows this one
             short     TYPE c LENGTH 255,    " the finding as the list shows it
             icon      TYPE c LENGTH 4,      " from here on: derived from the fields above
             topic     TYPE c LENGTH 16,
             click     TYPE c LENGTH 30,
             shown     TYPE c LENGTH 255,    " the result as the list shows it
             about     TYPE c LENGTH 40,
             t_color   TYPE lvc_t_scol,
           END OF ty_row,
           tt_row TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY,
           tt_line_no TYPE SORTED TABLE OF i WITH UNIQUE KEY table_line,
           "! an executed step ("CATEGORY NAME"; the last execution counts): milliseconds and round
           BEGIN OF ty_duration,
             key      TYPE string,
             duration TYPE i,
             round    TYPE i,
           END OF ty_duration,
           tt_duration TYPE HASHED TABLE OF ty_duration WITH UNIQUE KEY key,
           "! the run a list belongs to - for a stored run not the one on the screen
           BEGIN OF ty_list_run,
             test     TYPE abap_bool,
             uninst   TYPE abap_bool,
             root     TYPE devclass,
             seconds  TYPE i,
             light    TYPE c LENGTH 1,       " G/Y/R
             warnings TYPE i,
           END OF ty_list_run.
    CONSTANTS: c_part_pre   TYPE c LENGTH 1 VALUE 'P',    " prerequisites
               c_part_run   TYPE c LENGTH 1 VALUE 'R',    " what the rounds achieved
               c_part_open  TYPE c LENGTH 1 VALUE 'O',    " result and open points
               c_part_done  TYPE c LENGTH 1 VALUE 'D',    " done and in place
               c_round_click TYPE i VALUE 99.             " a step run by a click in the list
    CONSTANTS c_su24 TYPE c LENGTH 30 VALUE 'Open SU24'.    " action of a row that only opens SU24
    "! The part of the list a finding belongs to
    CLASS-METHODS list_part IMPORTING is_issue TYPE ty_issue i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE ty_row-part.
    "! Order within the open points: errors, open steps, what was left out, warnings, hints
    CLASS-METHODS list_rank IMPORTING is_issue TYPE ty_issue RETURNING VALUE(r) TYPE i.
    "! What the user can do about a finding the kit cannot repair (shown as its result); empty: nothing to add
    CLASS-METHODS way_out IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE string.
    "! A critical step that every first installation has: its row says so
    CLASS-METHODS usual_step IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! Row ROLE_NEXT; empty: nothing to say (no role in the project, or it exists)
    CLASS-METHODS role_next_text IMPORTING i_role TYPE csequence i_exists TYPE abap_bool
                                 RETURNING VALUE(r) TYPE string.
    "! Row REQUEST_SHARED; empty: only one of the two kinds is installed now, or no request
    CLASS-METHODS shared_request_text IMPORTING it_required TYPE string_table it_optional TYPE string_table
                                                i_request TYPE csequence
                                      RETURNING VALUE(r) TYPE string.
    "! A stop that only asks for a new start: yellow, no error
    CLASS-METHODS is_restart IMPORTING is_issue TYPE ty_issue RETURNING VALUE(r) TYPE abap_bool.
    TYPES: BEGIN OF ty_judge_run,
             test    TYPE abap_bool,
             uninst  TYPE abap_bool,
             clicked TYPE abap_bool,    " a step was run by a click after the test run
           END OF ty_judge_run,
           BEGIN OF ty_verdict,
             light    TYPE c LENGTH 1,
             errors   TYPE i,
             warnings TYPE i,
             open     TYPE i,
             text     TYPE string,
             head     TYPE string,
           END OF ty_verdict.
    "! Traffic light, numbers and verdict of a run from its findings
    CLASS-METHODS verdict_of IMPORTING it_issues TYPE tt_issue is_run TYPE ty_judge_run
                             RETURNING VALUE(rs) TYPE ty_verdict.
    "! The findings of the last round, with the row NOT_FINISHED when the run did not reach its goal
    CLASS-METHODS rounds_end IMPORTING it_issues TYPE tt_issue it_history TYPE tt_issue
                                       i_finished TYPE abap_bool i_rounds TYPE i
                             RETURNING VALUE(rt) TYPE tt_issue.
    "! The rows of a list from its findings, in the order of the list
    CLASS-METHODS list_of IMPORTING it_issues TYPE tt_issue it_durations TYPE tt_duration OPTIONAL
                                    is_run TYPE ty_list_run
                          RETURNING VALUE(rt) TYPE tt_row.
    "! All rows of the run log, also those another row stands for
    CLASS-METHODS log_of IMPORTING it_issues TYPE tt_issue is_run TYPE ty_list_run
                         RETURNING VALUE(rt) TYPE tt_row.
    "! F4 on P_GITDST: HTTP destinations to an external server (type G), GitHub first
    CLASS-METHODS f4_git_destination.
    CLASS-METHODS f4_request IMPORTING i_functions TYPE csequence
                             CHANGING  c_request   TYPE trkorr.
    CLASS-METHODS role_request_problem RETURNING VALUE(r) TYPE string.
    CLASS-METHODS screen_repo_state IMPORTING i_package TYPE devclass
                                    EXPORTING e_exists  TYPE abap_bool
                                              e_objects TYPE i.
    CLASS-METHODS confirm_uninstall.
    "! objects of the checked repositories (uninstall) and checked repositories not installed yet
    CLASS-METHODS screen_plan_size EXPORTING e_objects TYPE i
                                             e_new     TYPE i
                                             et_names  TYPE string_table.
    CLASS-METHODS show_help IMPORTING i_field TYPE csequence.
    " result list (selection screen 2000): controls at PBO, control events at PAI
    CLASS-METHODS list_output.
    CLASS-METHODS list_input.
    METHODS run.
    " one run per system: lock E_TABLE on the report name (empty = locked, else the holder)
    METHODS lock_run RETURNING VALUE(r) TYPE string.
    METHODS stale_holder RETURNING VALUE(r) TYPE string.
    METHODS unlock_run.

  PRIVATE SECTION.
    TYPES: BEGIN OF ty_primary,
             object TYPE trobjtype,
             table  TYPE tabname,
             field  TYPE fieldname,
           END OF ty_primary,
           tt_primary TYPE STANDARD TABLE OF ty_primary WITH EMPTY KEY,
           BEGIN OF ty_tadir,
             object   TYPE trobjtype,
             obj_name TYPE sobj_name,
             devclass TYPE devclass,
           END OF ty_tadir,
           tt_tadir   TYPE SORTED TABLE OF ty_tadir WITH UNIQUE KEY object obj_name,
           tt_names   TYPE STANDARD TABLE OF sobj_name WITH EMPTY KEY,
           BEGIN OF ty_pkg,
             dlvunit      TYPE tdevc-dlvunit,
             package_kind TYPE tdevc-package_kind,
             pdevclass    TYPE tdevc-pdevclass,
           END OF ty_pkg,
           BEGIN OF ty_expected,
             devclass TYPE devclass,
             parentcl TYPE devclass,
             text_en  TYPE as4text,
             text_de  TYPE as4text,
           END OF ty_expected,
           tt_expected TYPE STANDARD TABLE OF ty_expected WITH EMPTY KEY,
           " short text of a package in package.devc.xml of its repository
           BEGIN OF ty_repo_text,
             devclass TYPE devclass,
             ctext    TYPE as4text,
             parentcl TYPE devclass,    " by the folders; initial = the repository package
             repo     TYPE devclass,
           END OF ty_repo_text,
           tt_repo_text TYPE SORTED TABLE OF ty_repo_text WITH UNIQUE KEY devclass,
           BEGIN OF ty_repo,
             step     TYPE i,
             name     TYPE string,
             selected TYPE abap_bool,
             depends  TYPE string_table,
             url      TYPE string,
             package  TYPE devclass,
             optional TYPE abap_bool,
             text     TYPE string,
             init_class TYPE seoclsname,
           END OF ty_repo,
           tt_repo     TYPE STANDARD TABLE OF ty_repo WITH EMPTY KEY,
           tt_inactive TYPE STANDARD TABLE OF dwinactiv WITH EMPTY KEY,
           tt_devclass TYPE STANDARD TABLE OF devclass WITH EMPTY KEY,
           " content beyond abapGit: launchpad catalogs (installation descriptor), apps and SU24 values
           " (installation descriptor, keys apps and jobCatalogs)
           BEGIN OF ty_c_text,
             langu    TYPE string,
             title    TYPE string,
             subtitle TYPE string,
           END OF ty_c_text,
           tt_c_text TYPE STANDARD TABLE OF ty_c_text WITH EMPTY KEY,
           BEGIN OF ty_c_catalog,
             id     TYPE string,
             titles TYPE tt_c_text,
           END OF ty_c_catalog,
           BEGIN OF ty_c_app,
             catalog         TYPE string,
             semantic_object TYPE string,
             action          TYPE string,
             ui5_app_id      TYPE string,
             bsp             TYPE string,
             texts           TYPE tt_c_text,
           END OF ty_c_app,
           BEGIN OF ty_c_field,
             field  TYPE string,
             values TYPE string_table,
           END OF ty_c_field,
           tt_c_field TYPE STANDARD TABLE OF ty_c_field WITH EMPTY KEY,
           BEGIN OF ty_c_auth,
             object TYPE string,
             okflag TYPE string,
             fields TYPE tt_c_field,
           END OF ty_c_auth,
           tt_c_auth TYPE STANDARD TABLE OF ty_c_auth WITH EMPTY KEY,
           BEGIN OF ty_c_su24,
             object         TYPE string,
             name           TYPE string,
             authorizations TYPE tt_c_auth,
           END OF ty_c_su24,
           BEGIN OF ty_content,
             catalogs TYPE STANDARD TABLE OF ty_c_catalog WITH EMPTY KEY,
             apps     TYPE STANDARD TABLE OF ty_c_app WITH EMPTY KEY,
             su24     TYPE STANDARD TABLE OF ty_c_su24 WITH EMPTY KEY,
           END OF ty_content,
           " deployment data of one object (installation descriptor: apps - launchpad app and SU24,
           " jobCatalogs - SU24), taken over by component names
           BEGIN OF ty_c_descriptor,
             launchpad_app TYPE ty_c_app,
             su24          TYPE ty_c_su24,
           END OF ty_c_descriptor,
           " deployment data of one service binding or job catalog of the installation
           BEGIN OF ty_c_object,
             object     TYPE trobjtype,
             obj_name   TYPE sobj_name,
             devclass   TYPE devclass,
             descriptor TYPE ty_c_descriptor,
           END OF ty_c_object,
           " choice in a selection popup (repositories, steps)
           BEGIN OF ty_choice,
             sel  TYPE c LENGTH 1,
             name TYPE c LENGTH 40,    " as S_REPO: a longer cut name was never selected
             kind TYPE c LENGTH 12,
             info TYPE c LENGTH 250,
           END OF ty_choice,
           tt_choice TYPE STANDARD TABLE OF ty_choice WITH EMPTY KEY,
           ty_category TYPE c LENGTH 14,
           ty_devclass_range TYPE RANGE OF devclass.

    CONSTANTS: c_git     TYPE string VALUE `Git problem`,
               c_install TYPE string VALUE `Installation`,
               c_uninst  TYPE string VALUE `Uninstall`,
               c_struct  TYPE string VALUE `Package`,
               c_follow  TYPE string VALUE `Follow-up`,
               c_tool    TYPE string VALUE `Tool`,
               " version of the kit (CHANGELOG.md, Git tag vX.Y.Z), shown in the result list
               c_version TYPE string VALUE `0.4.0`,
               c_stage   TYPE string VALUE `Beta`,      " shown after the version, empty for a final release
               c_memory  TYPE c LENGTH 30 VALUE 'ZAIK_INSTALL_AND_REPAIR',
               c_restart_memory TYPE c LENGTH 30 VALUE 'ZAIK_KIT_RESTART',   " Update kit -> new report
               c_open    TYPE c LENGTH 4 VALUE '@5C@',
               c_done    TYPE c LENGTH 4 VALUE '@5B@',
               c_tested  TYPE c LENGTH 4 VALUE '@5D@',
               c_failed  TYPE c LENGTH 4 VALUE '@03@',    " repair failed: set by FAIL( ), never read from the result text
               c_hint    TYPE c LENGTH 4 VALUE '@0S@',    " information, nothing to do
               c_plan    TYPE c LENGTH 4 VALUE '@0Y@',    " ICON_CREATE, list only: a planned step of a fresh installation
               c_ok      TYPE c LENGTH 4 VALUE '@01@',    " checked and fine (a hint without anything to do)
               c_warn    TYPE c LENGTH 4 VALUE '@AH@',    " works, but a function fails until someone acts (outside the kit)
               c_green   TYPE c LENGTH 4 VALUE '@08@',    " summary: nothing open, no error
               c_yellow  TYPE c LENGTH 4 VALUE '@09@',    " summary: steps open or need an explicit go
               c_red     TYPE c LENGTH 4 VALUE '@0A@',    " summary: errors
               c_waiting TYPE c LENGTH 4 VALUE '@5D@'.    " ICON_LED_YELLOW, list only: an open step waits
    " result prefix of an error of an earlier round whose finding the last round no longer has
    " PLAN_WHAT: the descriptor does not say which repository a catalog belongs to
    CONSTANTS c_maybe TYPE string VALUE ` (only if a selected repository uses it)`.
    CONSTANTS c_resolved TYPE string VALUE `Resolved in a later round - was:`.

    DATA mt_issues   TYPE tt_issue.
    " a result read from the run log (Show result, Last real run): for reading - its steps would run
    " with the settings of the current screen, not those of that run
    DATA mv_read_only TYPE abap_bool.
    " one log: PREPARE_LIST builds all rows once, SAVE stores them, the list shows those with a place
    DATA mt_log      TYPE tt_row.
    DATA mt_rows     TYPE tt_row.
    DATA ms_list     TYPE ty_list_run.
    DATA mv_round    TYPE i.          " the round of a real run that executes steps now
    DATA mv_clicked  TYPE abap_bool.  " a step of the list was run by a click
    DATA mv_verdict  TYPE string.
    DATA mv_head     TYPE string.    " short verdict for the list title (70 characters)
    DATA mt_pkg_created TYPE SORTED TABLE OF devclass WITH UNIQUE KEY table_line.  " created by this run
    CONSTANTS c_own_row TYPE string VALUE `state after the pull `.
    CONSTANTS c_no_report TYPE string VALUE `Not reported by the app deployer - checked again in the next round`.
    DATA mv_obj_start TYPE i.    " objects in the root package tree when the run started (inventory)
    " counts of the summary row for the run log (ZAIK_RUN): verdict G/Y/R
    DATA mv_light    TYPE c LENGTH 1.
    DATA mv_errors   TYPE i.
    DATA mv_warnings TYPE i.
    DATA mv_open     TYPE i.
    DATA mo_alv      TYPE REF TO cl_salv_table.
    DATA mt_repo_added TYPE string_table.    " uninstall: repositories added to the selection
    DATA mr_packages TYPE RANGE OF devclass.
    DATA mv_pool       TYPE program.
    DATA mv_pool_error TYPE string.
    DATA mv_desc_sha   TYPE string.  " commit of the entry repository the descriptor was read from
    DATA mv_desc_branch TYPE string. " its branch (shown in "Installed projects")
    DATA mt_branch     TYPE string_table.  " cache of BRANCH_FOR: <repository URL>|<X = has P_BRANCH>|<installed branch>
    DATA mt_foreign    TYPE string_table.  " cache of REPO_FOREIGN: <package>|<reason or empty>
    DATA mt_ref        TYPE string_table.  " references of this run: <NAME>|TEST or DONE|<status>|<text>
    DATA mv_critical   TYPE abap_bool.   " a critical repair with go is running
    DATA mv_failed     TYPE abap_bool.   " a repair of the running FIX( ) failed (set by FAIL( ))
    " repository packages whose mixed-recording deletion ran in this run: never again in a later round
    DATA mt_mix_tried  TYPE SORTED TABLE OF devclass WITH UNIQUE KEY table_line.
    " the packages it deleted: a later row of the run still names those that did not come back
    DATA mt_mix_deleted TYPE string_table.
    DATA ms_content       TYPE ty_content.
    DATA mv_content_read  TYPE abap_bool.
    DATA mv_content_error TYPE string.
    " the app deployer skipped the chosen step Basis (NO_AUTH): role and business catalog not checked
    DATA mv_basis_skipped TYPE abap_bool.
    DATA mv_content_sources TYPE string.
    " deployment data of the whole installation, read once per run (before anything is deleted)
    DATA mt_descriptors    TYPE STANDARD TABLE OF ty_c_object WITH EMPTY KEY.
    DATA mv_desc_read      TYPE abap_bool.
    " selected repositories (names in upper case)
    DATA mt_repo_sel TYPE string_table.
    " execution: SAFE steps (P_SAFE, P_FULL), explicit go for CRITICAL categories (S_GO,
    " P_FULL, click on the row)
    DATA mv_safe     TYPE abap_bool.
    DATA mr_go       TYPE RANGE OF ty_category.
    DATA mv_executed TYPE abap_bool.
    " subpackages a pull could not create without change recording: "package|repository package"
    DATA mt_record_pkgs TYPE string_table.
    " a pull or purge ran: service groups may be new, the gateway hub cache is outdated
    DATA mv_gw_cache TYPE abap_bool.
    " LP_APP failed: the app can exist without a UI5 app index of its own files (the deployer says so),
    " and the next round has no finding for it any more
    DATA mv_app_index TYPE abap_bool.

    METHODS detect.
    METHODS fix_all.
    METHODS count_status IMPORTING i_status TYPE csequence i_open_only TYPE abap_bool DEFAULT abap_false
                         RETURNING VALUE(r) TYPE i.
    METHODS resolve_packages.
    METHODS root_tree RETURNING VALUE(rt) TYPE tt_devclass.
    METHODS subtree IMPORTING i_root TYPE devclass RETURNING VALUE(rt) TYPE tt_devclass.
    "! REPOS of the run log: the chosen repositories; an uninstall adds the ones it keeps as not the
    "! project's (REPO_FOREIGN, REPO_NAMESPACE), so they never keep the project in Installed projects
    METHODS run_repo_flags RETURNING VALUE(r) TYPE char8.
    " release-dependent packages (key stacks of the descriptor) and transport routes
    METHODS system_release RETURNING VALUE(r) TYPE i.
    " year of the ABAP Platform release of this system (2023, 2025, ...), empty when unknown
    METHODS system_year RETURNING VALUE(r) TYPE string.
    " packages of the descriptor that name other releases (key stacks)
    METHODS other_release_packages RETURNING VALUE(rt) TYPE string_table.
    " 'for 2025 only' - why a package does not fit this system
    METHODS release_reason IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE string.
    METHODS release_packages IMPORTING i_root TYPE devclass RETURNING VALUE(rt) TYPE string_table.
    METHODS release_tree RETURNING VALUE(rt) TYPE tt_devclass.
    METHODS transport_mix IMPORTING i_root TYPE devclass RETURNING VALUE(r) TYPE string.
    METHODS exclude_release_remote IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                                   RETURNING VALUE(r) TYPE string.
    METHODS exclude_release IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.
    METHODS release_content IMPORTING i_package TYPE devclass RETURNING VALUE(rt) TYPE string_table.
    "! names of the first objects of a RELEASE_CONTENT list, for a message
    METHODS content_names IMPORTING it_content TYPE string_table RETURNING VALUE(r) TYPE string.
    METHODS delete_release_content IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                                   RETURNING VALUE(r) TYPE string.
    METHODS record_objects IMPORTING it_objects TYPE tt_inactive RETURNING VALUE(r) TYPE string.
    METHODS remove_ghosts IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE i.
    METHODS delete_unused_otr IMPORTING i_package TYPE devclass i_long TYPE abap_bool.
    METHODS in_set IMPORTING i_name TYPE csequence i_devclass TYPE devclass OPTIONAL
                   RETURNING VALUE(r) TYPE abap_bool.
    METHODS select_tadir IMPORTING i_object TYPE trobjtype
                         RETURNING VALUE(rt) TYPE tt_tadir.
    METHODS primary_tables RETURNING VALUE(rt) TYPE tt_primary.
    METHODS object_exists IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name
                                    i_table  TYPE tabname   i_field TYPE fieldname
                          RETURNING VALUE(r) TYPE abap_bool.
    METHODS tadir_exists IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name
                         RETURNING VALUE(r) TYPE abap_bool.
    METHODS table_names IMPORTING i_table TYPE tabname i_field TYPE fieldname i_extra TYPE string OPTIONAL
                        RETURNING VALUE(rt) TYPE tt_names.
    METHODS has_blocking RETURNING VALUE(r) TYPE abap_bool.
    METHODS check_root.
    "! P_TRKORR filled, but released or unknown: nothing can be recorded in it (row NO_REQUEST)
    METHODS find_closed_request IMPORTING i_kind TYPE string.
    METHODS request_open RETURNING VALUE(r) TYPE abap_bool.
    "! Installation: root package held in abapGit for another repository
    METHODS check_root_foreign.
    "! Which package of the installation descriptor the root package is or lies below (empty: none)
    METHODS root_own_kind RETURNING VALUE(r) TYPE string.
    METHODS short_finding IMPORTING is_issue TYPE ty_issue RETURNING VALUE(r) TYPE string.
    "! Finding of a step that is done: what was done, not the problem it solved; empty for every other row
    METHODS done_finding IMPORTING is_issue TYPE ty_issue RETURNING VALUE(r) TYPE string.
    "! Result as the list shows it: no technical hash, that one stays in the details of the row
    CLASS-METHODS without_hash IMPORTING i_text TYPE csequence RETURNING VALUE(r) TYPE string.
    METHODS requests_used RETURNING VALUE(r) TYPE string.
    METHODS find_role_request.
    METHODS find_fac_missing.
    METHODS add IMPORTING i_prio     TYPE i DEFAULT 3
                          i_kind     TYPE string
                          i_category TYPE csequence
                          i_object   TYPE trobjtype
                          i_name     TYPE sobj_name
                          i_devclass TYPE devclass OPTIONAL
                          i_info     TYPE csequence
                          i_action   TYPE csequence OPTIONAL
                          i_ok       TYPE abap_bool DEFAULT abap_false
                          i_warn     TYPE abap_bool DEFAULT abap_false
                          i_error    TYPE abap_bool DEFAULT abap_false.

    " git problems
    METHODS find_orphan_tadir.
    METHODS find_drafts_without_tadir.
    METHODS find_no_package.
    METHODS find_language_dash.
    METHODS find_worklist.
    METHODS find_g4ba_without_hash.
    METHODS find_orphan_locks.
    " follow-up tasks and tool
    METHODS find_srvb_without_g4ba.
    METHODS find_g4ba_not_published.
    METHODS find_su24_empty.
    METHODS find_app_auth.
    " content from the installation descriptor (keys apps, jobCatalogs): launchpad and SU24
    METHODS read_descriptors.
    METHODS content_root RETURNING VALUE(r) TYPE devclass.
    METHODS content RETURNING VALUE(rs) TYPE ty_content.
    METHODS content_of IMPORTING i_root     TYPE devclass
                       EXPORTING es_content TYPE ty_content
                                 e_sources  TYPE string
                                 e_error    TYPE string.
    " uninstall: launchpad content and SU24 values of a repository, before its purge
    METHODS lp_leftovers IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE string.
    " SU24 applications (USOBHASH name) of the content of a package tree that have SU24 values
    METHODS su24_leftovers IMPORTING i_package TYPE devclass RETURNING VALUE(rt) TYPE usobkey_t.
    " authorization objects (and their fields) of a package tree that roles or SU24 values still use
    METHODS auth_in_use IMPORTING i_package TYPE devclass
                        EXPORTING et_objects TYPE string_table
                                  e_users    TYPE string.
    METHODS delete_lp IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    " uninstall: scheduled jobs and application logs of a repository, before its purge
    TYPES: BEGIN OF ty_tree_job,
             jobname  TYPE btcjob,
             jobcount TYPE btcjobcnt,
             status   TYPE btcstatus,
             apj      TYPE abap_bool,
           END OF ty_tree_job,
           tt_tree_job   TYPE STANDARD TABLE OF ty_tree_job WITH EMPTY KEY,
           tt_log_object TYPE RANGE OF balobj_d.
    METHODS tree_jobs IMPORTING i_package TYPE devclass RETURNING VALUE(rt) TYPE tt_tree_job.
    METHODS tree_log_objects IMPORTING i_package TYPE devclass RETURNING VALUE(rt) TYPE tt_log_object.
    METHODS delete_jobs IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    METHODS delete_app_logs IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    METHODS find_content.
    " the authority check of /IWFND/R_MED_CACHE_CLEANUP before it runs: that report ends with MESSAGE
    " TYPE E on a missing authorization, which cancels a background job - empty = allowed
    METHODS gw_cache_denied RETURNING VALUE(r) TYPE string.
    METHODS refresh_caches IMPORTING i_index_only TYPE abap_bool DEFAULT abap_false
                           RETURNING VALUE(r) TYPE string.
    "! business catalog in the configuration layer (cross-client): the app deployer does not change it
    METHODS bcat_shared IMPORTING i_bcat TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! @parameter i_without | leave out this business catalog: the run removes its references itself
    METHODS catalog_references IMPORTING i_catalog TYPE string i_broken TYPE abap_bool i_without TYPE csequence OPTIONAL
                               RETURNING VALUE(r) TYPE string.
    " app deployer (report ZFAD_APP_DEPLOYER, a tool of the kit's descriptor): checks, creates and deletes launchpad
    " catalogs, launchpad apps and SU24 values; the kit passes the content as JSON and reads its findings
    TYPES: ty_d_step TYPE c LENGTH 3,
           BEGIN OF ty_d_row,           " contract: TY_ROW of ZFAD_APP_DEPLOYER
             category TYPE c LENGTH 14,
             object   TYPE trobjtype,
             obj_name TYPE sobj_name,
             info     TYPE string,
             action   TYPE string,
             follow   TYPE abap_bool,
             result   TYPE string,
             failed   TYPE abap_bool,   " the action failed (explicit, not read from RESULT)
             step     TYPE ty_d_step,   " DEV, BAS, USR: step of the finding
           END OF ty_d_row,
           tt_d_row  TYPE STANDARD TABLE OF ty_d_row WITH EMPTY KEY,
           ty_d_line TYPE c LENGTH 255,
           tt_d_line TYPE STANDARD TABLE OF ty_d_line WITH EMPTY KEY.
    CONSTANTS: c_deployer TYPE c LENGTH 17 VALUE 'ZFAD_APP_DEPLOYER',
               c_kit      TYPE c LENGTH 23 VALUE 'ZAIK_INSTALL_AND_REPAIR',
               c_kit_repo TYPE string VALUE `https://github.com/brandeis-consulting/abapgit-installation-kit`,
               c_kit_url  TYPE string
                 VALUE `https://raw.githubusercontent.com/brandeis-consulting/abapgit-installation-kit/main/src/zaik_install_and_repair.prog.abap`,
               " abapGit calls exactly this class as its user exit (one per system)
               c_git_exit TYPE seoclsname VALUE 'ZCL_ABAPGIT_USER_EXIT',
               " ABAP memory of a run: destination and private repositories for the exit - set only
               " by the kit's run, so the exit does nothing for every other user and program
               c_git_memory TYPE c LENGTH 14 VALUE 'ZAIK_GIT_LOGIN'.
    DATA mt_kit_src   TYPE tt_d_line.
    DATA mv_kit_read  TYPE abap_bool.
    DATA mv_kit_git   TYPE abap_bool.    " the kit source was compared with the branch head via abapGit
    DATA mv_kit_error TYPE string.
    DATA mv_started   TYPE timestampl.
    DATA mt_durations TYPE tt_duration.    " for the run log
    DATA mv_run_id    TYPE sysuuid_x16.
    METHODS role_steps IMPORTING is_content TYPE ty_content
                                 i_uninst   TYPE abap_bool
                       RETURNING VALUE(r) TYPE abap_bool.
    METHODS deployer IMPORTING is_content TYPE ty_content
                               i_uninst   TYPE abap_bool DEFAULT abap_false
                               i_item     TYPE string OPTIONAL
                               i_test     TYPE abap_bool
                     EXPORTING et_rows    TYPE tt_d_row
                               e_error    TYPE string.
    METHODS deployer_item IMPORTING i_category TYPE csequence i_object TYPE trobjtype i_name TYPE sobj_name
                                    i_test TYPE abap_bool
                          RETURNING VALUE(r) TYPE string.
    METHODS find_deployer IMPORTING i_kind TYPE string.
    " the kit itself: this report against GitHub, its package P_KITPKG (abapGit repository P_KITURL)
    METHODS kit_state RETURNING VALUE(r) TYPE string.
    DATA mv_kit_quick TYPE abap_bool.    " screen start: short timeout, no abapGit fallback
    DATA mv_step_no    TYPE i.           " progress of a real dialog run: step count of the round
    DATA mv_step_total TYPE i.
    DATA mt_plan_what  TYPE string_table.   " what the plan headline names (ADD_PLAN)
    DATA mt_what_start TYPE string_table.   " ... at the start of a real run: what it then did
    METHODS kit_url RETURNING VALUE(r) TYPE string.
    "! raw URL of this report on GitHub: P_KITSRC, else on the branch P_KITPKG is registered with
    "! in abapGit (KIT_CHECK compares with what KIT_UPDATE pulls), else on main
    METHODS kit_src_url RETURNING VALUE(r) TYPE string.
    DATA mv_kit_src_url TYPE string.
    METHODS find_kit.
    " the kit's tools: repositories of its own descriptor (KIT_UPDATE), each in a local package
    TYPES tt_tool TYPE STANDARD TABLE OF zcl_aik_descriptor=>ty_repository WITH EMPTY KEY.
    DATA mt_tools       TYPE tt_tool.
    DATA mv_tools_read  TYPE abap_bool.
    DATA mv_tools_error TYPE string.
    METHODS kit_tools RETURNING VALUE(rt) TYPE tt_tool.
    METHODS same_repo IMPORTING i_url1 TYPE csequence i_url2 TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! the entry repository is at the state the descriptor was read from: no open registration,
    "! branch switch or pull of it in this run
    METHODS entry_current RETURNING VALUE(r) TYPE abap_bool.
    "! NO_AUTH_DEV: the user may change the root package (S_DEVELOP 02) - checked before a real run
    METHODS developer_allowed IMPORTING i_package TYPE devclass OPTIONAL RETURNING VALUE(r) TYPE abap_bool.
    "! NO_AUTH_DEV: direct changes of SAP tables (TADIR, DD02L, DDDDLSRC, object tables) need
    "! S_TABU_DIS 02 for table class SS
    METHODS direct_tables_allowed RETURNING VALUE(r) TYPE abap_bool.
    "! NO_AUTH_DEV: the authorizations the app deployer misses for the launchpad part of an uninstall -
    "! its own advance checks (NO_AUTH rows of a test run), not a second check in the kit
    METHODS lp_auth_missing RETURNING VALUE(r) TYPE string.
    "! NO_AUTH_DEV: authorizations SAP's delete APIs check for objects of the root tree that the kit
    "! deletes itself (abapGit uninstall) - classes of a restricted language version, SICF, service bindings
    METHODS uninst_auth_missing RETURNING VALUE(r) TYPE string.
    METHODS direct_table_step IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! syntax error of the kit's report on GitHub, checked together with the kit's classes of the same
    "! state; empty = none, or not readable (then the pull says why)
    METHODS kit_syntax_error IMPORTING i_url TYPE string i_branch TYPE string RETURNING VALUE(r) TYPE string.
    METHODS tool_package_state IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE string.
    "! Local package where released kit 0.2 put this tool and abapGit still holds it there: removed
    METHODS tool_old_package IMPORTING is_tool TYPE zcl_aik_descriptor=>ty_repository RETURNING VALUE(r) TYPE devclass.
    "! Branch the kit's package P_KITPKG is registered with in abapGit (main when not registered)
    METHODS kit_branch RETURNING VALUE(r) TYPE string.
    "! Branch for a tool of the kit: the kit's branch where the tool's repository has it, else main
    METHODS tool_branch IMPORTING i_url TYPE csequence RETURNING VALUE(r) TYPE string.
    DATA mv_kit_branch TYPE string.
    METHODS update_tool_package IMPORTING i_package TYPE devclass i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    METHODS exception_text IMPORTING ix TYPE REF TO cx_root RETURNING VALUE(r) TYPE string.
    METHODS user_has IMPORTING i_user   TYPE xubname
                               i_object TYPE ust12-objct
                               i_field1 TYPE ust12-field OPTIONAL
                               i_value1 TYPE ust12-von   OPTIONAL
                               i_field2 TYPE ust12-field OPTIONAL
                               i_value2 TYPE ust12-von   OPTIONAL
                     RETURNING VALUE(r) TYPE abap_bool.
    METHODS find_to_worklist.
    " package structure and attributes
    METHODS find_missing_packages.
    METHODS find_package_attributes.
    METHODS find_fiori_auth.
    METHODS find_obsolete_packages.
    " packages the installation asks for: root, descriptor (incl. derived ones), repository trees
    METHODS known_packages RETURNING VALUE(rt) TYPE tt_devclass.
    " package for Fiori and authorization content of the language version of the given package
    METHODS fac_target IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE devclass.
    METHODS move_object IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_target TYPE devclass
                                  i_test   TYPE abap_bool
                        RETURNING VALUE(r) TYPE string.
    METHODS expected_packages RETURNING VALUE(rt) TYPE tt_expected.
    METHODS package_exists IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE abap_bool.
    " ABAP language version by the installation descriptor ('5' ABAP Cloud, ' ' Standard ABAP)
    METHODS language_of IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE char1.
    METHODS is_standard IMPORTING i_devclass TYPE devclass RETURNING VALUE(r) TYPE abap_bool.
    METHODS target_attributes IMPORTING i_devclass TYPE devclass
                                        i_like     TYPE devclass OPTIONAL
                              EXPORTING e_source   TYPE string
                                        es_attr    TYPE ty_pkg.
    " change recording of the whole tree (abapGit refuses a repository mixing recording and local)
    METHODS tree_recording RETURNING VALUE(r) TYPE tdevc-korrflag.
    METHODS create_package IMPORTING i_name  TYPE sobj_name
                                     i_test  TYPE abap_bool
                                     i_depth TYPE i DEFAULT 0
                           RETURNING VALUE(r) TYPE string.
    METHODS set_package_parent IMPORTING i_name TYPE sobj_name i_parent TYPE devclass i_test TYPE abap_bool
                               RETURNING VALUE(r) TYPE string.
    METHODS find_record_packages.
    METHODS create_record_package IMPORTING i_name TYPE sobj_name i_repo TYPE devclass i_test TYPE abap_bool
                                  RETURNING VALUE(r) TYPE string.
    METHODS copy_package_attributes IMPORTING i_name   TYPE sobj_name
                                              i_test   TYPE abap_bool
                                    RETURNING VALUE(r) TYPE string.
    " short texts of the packages in the repositories (package.devc.xml), read once per run
    DATA mt_repo_texts      TYPE tt_repo_text.
    DATA mv_repo_texts_read TYPE abap_bool.
    METHODS repo_texts RETURNING VALUE(rt) TYPE tt_repo_text.
    METHODS set_package_text IMPORTING i_name   TYPE sobj_name
                                       i_test   TYPE abap_bool
                             RETURNING VALUE(r) TYPE string.
    "! a root package (P_ALL, or a top package without parent) the kit did not create: its short text and
    "! attributes stay as they are
    METHODS keep_package IMPORTING i_package TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    METHODS set_package_language IMPORTING i_name   TYPE sobj_name
                                           i_test   TYPE abap_bool
                                 RETURNING VALUE(r) TYPE string.
    METHODS save_package_attributes IMPORTING i_devclass TYPE devclass
                                              is_attr    TYPE ty_pkg
                                    RETURNING VALUE(r)   TYPE string.
    METHODS record_object IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name
                          RETURNING VALUE(r) TYPE string.
    " risk and explanation per category: SAFE (official API, recorded in P_TRKORR) or CRITICAL
    " (direct table change, data loss, uninstall - only with an explicit go)
    METHODS is_critical IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    METHODS explain IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE string.
    METHODS may_execute IMPORTING i_category TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    " dialog: repositories from the check boxes of the screen (no popups)
    METHODS start_dialog RETURNING VALUE(r) TYPE abap_bool.
    METHODS select_repositories IMPORTING i_dialog TYPE abap_bool RETURNING VALUE(r) TYPE abap_bool.
    METHODS repo_installed IMPORTING i_name TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    METHODS all_selected RETURNING VALUE(r) TYPE abap_bool.
    METHODS add_summary.
    TYPES: BEGIN OF ty_sum,
             light TYPE c LENGTH 4,
             plan  TYPE i,
             log   TYPE i,
             done  TYPE i,
             open  TYPE i,
             go    TYPE i,
             crit  TYPE i,
             error TYPE i,
             warn  TYPE i,
             ok    TYPE i,
             hint  TYPE i,
           END OF ty_sum.
    METHODS judge IMPORTING is_run TYPE ty_judge_run RETURNING VALUE(rs) TYPE ty_sum.
    " plan block at the top (read only): repositories, catalogs, apps and job catalogs with their state
    METHODS add_plan.
    " installation via the abapGit API
    METHODS repo_catalog RETURNING VALUE(rt) TYPE tt_repo.
    " the catalog in installation order: a repository after those it depends on
    METHODS repo_install_order RETURNING VALUE(rt) TYPE tt_repo.
    " reads the descriptor and the commit it was read from (MV_DESC_SHA)
    METHODS load_pinned RETURNING VALUE(r) TYPE abap_bool.
    " the project's object names from the file lists of the registered repositories (S_PREF)
    METHODS derive_object_names IMPORTING i_keys_only TYPE abap_bool DEFAULT abap_false.
    "! the object is in the file list of a registered repository
    METHODS repo_delivers IMPORTING i_object TYPE csequence i_name TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    " type and name ("SUSH ZNAME") of every object the registered repositories deliver, sorted
    DATA mt_repo_keys      TYPE string_table.
    DATA mv_repo_keys_read TYPE abap_bool.
    " files of a repository that differed before its pull in this run (REPO_DIFFSTAYS)
    TYPES: BEGIN OF ty_pull_seen,
             package TYPE devclass,
             files   TYPE string,
             pulled  TYPE abap_bool,
             logged  TYPE abap_bool,
           END OF ty_pull_seen.
    DATA mt_pull_seen TYPE SORTED TABLE OF ty_pull_seen WITH UNIQUE KEY package.
    " pulls of this run whose dictionary activation failed, with table and reason
    DATA mt_act_failed TYPE tt_act_failed.
    " repositories the last detection compared with GitHub, and those of them with tables left out
    DATA mt_compared TYPE string_table.
    " repositories pulled in this run: what is inactive there now comes from the pull
    DATA mt_pulled TYPE string_table.
    DATA mt_left_out TYPE string_table.
    " objects ("TYPE NAME") whose draft an open takeover or branch switch may lose: not activated before that is decided
    DATA mt_held_drafts TYPE string_table.
    " repositories this run switched to another branch: nobody has seen yet what their pull overwrites
    DATA mt_switched TYPE string_table.
    " check after a real installation (P_VERIFY): unit tests and ATC per repository
    " init classes of the repositories (descriptor key initClass, P_INIT): after the pulls, before VERIFY
    METHODS run_init_classes.
    " run log: the repository changed in a real run after the class last ran successfully (DONE)
    METHODS init_class_pending IMPORTING i_class TYPE sobj_name i_package TYPE devclass RETURNING VALUE(r) TYPE abap_bool.
    METHODS init_class_run IMPORTING i_class TYPE sobj_name i_package TYPE devclass i_test TYPE abap_bool
                           RETURNING VALUE(r) TYPE string.
    " gates of an init class: empty E_REASON = may run; E_LEVEL E error, W warning, I note, O other
    " steps of the run still open (the row stays a step: a click runs it once they are done)
    METHODS init_class_gate IMPORTING i_class TYPE sobj_name i_package TYPE devclass
                            EXPORTING e_reason TYPE string e_level TYPE char1.
    "! Real run: the launchpad caches cleared once, after the last launchpad change of the run (the app
    "! deployer skips its own clearing in every single step, P_NOCACH) - row LP_CACHE
    "! I_CLICK: a step clicked in the result list (also of a test run)
    METHODS lp_cache_once IMPORTING i_click TYPE abap_bool DEFAULT abap_false.
    "! The cache-only run of the app deployer; a test run returns what it would clear
    METHODS lp_cache_row IMPORTING i_test TYPE abap_bool RETURNING VALUE(rs) TYPE ty_d_row.
    "! Test run: the caches the real run clears for all users (GW_CACHE, LP_CACHE)
    METHODS cache_preview.
    "! Level Developer: apps the existing business catalog or role does not show (LP_APP_HIDDEN)
    METHODS find_hidden_apps.
    "! Level Developer without a role: what comes next (ROLE_NEXT)
    METHODS find_role_next.
    "! Test run: optional repositories that would share the request of the required ones (REQUEST_SHARED)
    METHODS find_shared_request.
    "! The run installs this repository for the first time: REPO_MISSING, or REPO_WAITING for an earlier
    "! one and not registered yet (a waiting repository that is registered may need nothing)
    METHODS first_install IMPORTING i_package TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! Test run: a repository that is not registered yet is read on GitHub, so a wrong URL, a missing
    "! branch or a missing login shows before the real run (REPO_ERROR)
    METHODS check_remote IMPORTING is_repo TYPE ty_repo i_pool TYPE csequence.
    METHODS verify.
    METHODS verify_unit IMPORTING is_repo TYPE ty_repo.
    METHODS verify_atc IMPORTING is_repo TYPE ty_repo.
    METHODS verify_progress IMPORTING i_text TYPE string.
    " I_RUN_ID: this run (the last real run of a project in "Installed projects"), else the newest
    TYPES: BEGIN OF ty_project_row,
             name      TYPE c LENGTH 40,    " the entry repository's name
             state     TYPE c LENGTH 80,
             url       TYPE c LENGTH 132,
             root      TYPE devclass,
             installed TYPE c LENGTH 60,    " version, branch and commit
             github    TYPE c LENGTH 30,
             last_run  TYPE c LENGTH 60,
           END OF ty_project_row,
           tt_project_row TYPE STANDARD TABLE OF ty_project_row WITH EMPTY KEY,
           BEGIN OF ty_github,
             url     TYPE string,
             version TYPE string,
             error   TYPE string,
           END OF ty_github.
    CLASS-DATA gt_projects  TYPE zcl_aik_run_log=>tt_project.
    CLASS-DATA gt_proj_rows TYPE tt_project_row.
    CLASS-DATA gt_github    TYPE HASHED TABLE OF ty_github WITH UNIQUE KEY url.
    CLASS-DATA go_proj_dock TYPE REF TO cl_gui_docking_container.
    CLASS-DATA go_proj_alv  TYPE REF TO cl_salv_table.
    "! the installed projects at the bottom of the screen (docking container, not in batch or SUBMIT without
    "! screen) - version, GitHub version, last run; a double click or the project link fills the
    "! screen with the settings of its last installation, nothing runs by itself. The data:
    "! ZCL_AIK_RUN_LOG=>INSTALLED_PROJECTS, also for callers without screen
    CLASS-METHODS screen_projects.
    CLASS-METHODS project_rows.
    CLASS-METHODS fill_project IMPORTING i_row TYPE i.
    CLASS-METHODS on_project_click FOR EVENT double_click OF cl_salv_events_table IMPORTING row column.
    CLASS-METHODS on_project_link FOR EVENT link_click OF cl_salv_events_table IMPORTING row column.
    METHODS topic IMPORTING i_category TYPE ty_issue-category RETURNING VALUE(r) TYPE string.
    METHODS story_rank IMPORTING is_issue TYPE ty_issue RETURNING VALUE(r) TYPE i.
    CLASS-METHODS clean_text IMPORTING i_text TYPE string RETURNING VALUE(r) TYPE string.
    METHODS repo_selected RETURNING VALUE(r) TYPE abap_bool.
    METHODS abapgit_installed RETURNING VALUE(r) TYPE abap_bool.
    METHODS git_credentials EXPORTING e_user TYPE string e_token TYPE string.
    "! private repositories (P_GITDST): destination usable (GIT_DEST), abapGit exit routes to it (GIT_EXIT)
    METHODS find_git_login IMPORTING it_urls     TYPE string_table
                                     i_dest_test TYPE abap_bool DEFAULT abap_true.
    " all these files stayed different after an earlier pull of the same commit: no pull changes them
    METHODS diff_known IMPORTING i_package TYPE devclass i_sha TYPE string it_files TYPE string_table
                       RETURNING VALUE(r) TYPE abap_bool.
    " the files as the last pull of this package left them ("hash file"): of this run, else of the run log
    METHODS own_files IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE string_table.
    TYPES: BEGIN OF ty_own_files,
             package TYPE devclass,
             files   TYPE string_table,
           END OF ty_own_files.
    DATA mt_own_files TYPE SORTED TABLE OF ty_own_files WITH UNIQUE KEY package.
    " start of the newest run with a step DONE for this object; I_WHERE: condition on r (run) and i (item)
    METHODS last_done IMPORTING i_name TYPE csequence i_where TYPE string RETURNING VALUE(r) TYPE timestampl.
    " the branch a repository is registered and pulled on: P_BRANCH where GitHub has it, else the one
    " of the descriptor, else (only with P_BRANCH) the one it is installed on, else main
    METHODS branch_for IMPORTING i_url TYPE csequence RETURNING VALUE(r) TYPE string.
    " the branch the descriptor names for a repository or a referenced project; empty = none
    METHODS branch_named IMPORTING i_url TYPE csequence RETURNING VALUE(r) TYPE string.
    " the branch an installed repository is on, while GitHub still has it; empty = not installed or gone
    METHODS branch_installed IMPORTING i_url TYPE csequence RETURNING VALUE(r) TYPE string.
    METHODS release_pin IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                        RETURNING VALUE(r) TYPE string.
    METHODS switch_branch IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                          RETURNING VALUE(r) TYPE string.
    "! repositories the kit's exit routes through the destination (loaded version of the class)
    METHODS git_exit_source RETURNING VALUE(rt) TYPE string_table.
    "! destination and private repositories of this run for the kit's exit (ABAP memory)
    CLASS-METHODS git_login_memory IMPORTING i_dest TYPE rfcdest it_urls TYPE string_table.
    METHODS create_git_exit IMPORTING i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    "! private repositories of this run (entry repository, then those of the descriptor)
    DATA mt_git_urls TYPE string_table.
    METHODS git_pool RETURNING VALUE(r) TYPE program.
    METHODS git RETURNING VALUE(ro) TYPE REF TO lif_git.
    DATA mo_git TYPE REF TO lif_git.
    METHODS find_repositories.
    "! Prio 2 - other projects with their own descriptor (references[]): one run of the kit each
    METHODS find_references.
    "! Root package of a referenced project: where it is installed, else P_ALL
    METHODS reference_root IMPORTING is_ref TYPE zcl_aik_descriptor=>ty_reference RETURNING VALUE(r) TYPE devclass.
    "! One run of the kit for a referenced project without dialog: <status>|<summary text>
    METHODS reference_run IMPORTING is_ref TYPE zcl_aik_descriptor=>ty_reference i_root TYPE devclass
                                    i_test TYPE abap_bool i_uninst TYPE abap_bool DEFAULT abap_false
                          RETURNING VALUE(r) TYPE string.
    "! Step REF_PROJECT: installs or updates the referenced project I_NAME; UNINST_REF (I_UNINST): uninstalls it
    METHODS install_reference IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                                        i_uninst TYPE abap_bool DEFAULT abap_false RETURNING VALUE(r) TYPE string.
    "! Option P_UNREF: the references of the descriptor go after the project (UNINST_REF), unless used elsewhere
    METHODS find_reference_uninstall.
    "! Installed projects other than this one and I_URL whose descriptor names I_URL (empty: none)
    METHODS reference_users IMPORTING i_url TYPE csequence RETURNING VALUE(r) TYPE string.
    METHODS find_inactive.
    "! tables, data elements and domains with an inactive version that the worklist does not know
    "! (left by a failed dictionary activation)
    METHODS inactive_ddic RETURNING VALUE(rt) TYPE tt_inactive.
    "! packages of the repositories not selected in this run (without a selected repository below them)
    METHODS unselected_tree RETURNING VALUE(rt) TYPE tt_devclass.
    " IT_PACKAGES: these packages instead of the installation tree (the kit's own tool packages)
    METHODS inactive_objects IMPORTING i_stale     TYPE abap_bool DEFAULT abap_false
                                       it_packages TYPE tt_devclass OPTIONAL
                             RETURNING VALUE(rt) TYPE tt_inactive.
    "! the repository cannot be compared yet: its drafts wait until the takeover list can name them
    METHODS hold_drafts IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE i.
    "! inactive objects the run activates: without the drafts that wait for a go
    METHODS to_activate RETURNING VALUE(rt) TYPE tt_inactive.
    METHODS register_repo IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                          RETURNING VALUE(r) TYPE string.
    METHODS pull_repo IMPORTING i_name     TYPE sobj_name
                                i_test     TYPE abap_bool
                                i_takeover TYPE abap_bool DEFAULT abap_false
                      RETURNING VALUE(r) TYPE string.
    METHODS pull_locks IMPORTING i_package TYPE devclass
                                 i_pool    TYPE program
                       RETURNING VALUE(r) TYPE string.
    METHODS activate_inactive IMPORTING i_test TYPE abap_bool RETURNING VALUE(r) TYPE string.
    " uninstallation (P_UNINST): reverse catalog order, content -> packages -> abapGit registration
    METHODS detect_uninstall.
    "! other packages the same repository is registered for in abapGit, as text; empty = none
    METHODS repo_elsewhere IMPORTING is_repo TYPE ty_repo RETURNING VALUE(r) TYPE string.
    METHODS repo_registered IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE abap_bool.
    "! Repository package of the descriptor that abapGit holds for another repository (another URL,
    "! or an offline repository): the reason, empty when the package is the project's or free
    METHODS repo_foreign IMPORTING i_package TYPE csequence RETURNING VALUE(r) TYPE string.
    "! Namespace of the package if this system only receives it (TRNSPACE role C, e.g. SAP's /DMO/) and
    "! the entry repository does not live in it: never deleted by an uninstall; empty = not such
    CLASS-METHODS foreign_namespace IMPORTING i_package TYPE csequence RETURNING VALUE(r) TYPE string.
    "! A package above it (TDEVC parents) is not the project's: held by another abapGit repository or in a
    "! received namespace - then the package belongs to that tree, not to the project
    METHODS foreign_above IMPORTING i_package TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    METHODS purge_repo IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                       RETURNING VALUE(r) TYPE string.
    METHODS delete_packages IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.
    METHODS unregister_repo IMPORTING i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.

    METHODS fix IMPORTING i_test TYPE abap_bool CHANGING cs_issue TYPE ty_issue.
    METHODS delete_tadir IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                         RETURNING VALUE(r) TYPE string.
    METHODS remove_flagged_tadir IMPORTING it_tree TYPE ty_devclass_range RETURNING VALUE(r) TYPE i.
    METHODS find_deletion_flag.
    METHODS find_foreign_locks.
    "! syntax check of the classes, interfaces and programs of a repository after its pull
    METHODS repo_syntax IMPORTING i_package TYPE devclass.
    "! object directory entry of a row of the worklist (method, include, ... -> its class, program, ...)
    CLASS-METHODS main_object IMPORTING is_row TYPE dwinactiv RETURNING VALUE(rs) TYPE tadir.
    "! inactive drafts below the package, "TYPE NAME users": a pull of the object loses them. Without what a pull
    "! of this run left inactive itself (classes and interfaces: only a real inactive source counts)
    METHODS drafts IMPORTING i_package TYPE devclass RETURNING VALUE(rt) TYPE string_table.
    METHODS tree_locks IMPORTING i_package TYPE devclass
                                 it_skip   TYPE ty_devclass_range OPTIONAL
                                 i_keep_root TYPE abap_bool DEFAULT abap_false
                       EXPORTING et_own     TYPE string_table
                                 e_foreign  TYPE abap_bool
                                 e_way_out  TYPE string    " what to release or enter, for UNINST_LOCKED
                       RETURNING VALUE(r)   TYPE string.
    "! UNINST_COLLECT: merge an own open request into P_TRKORR (SE09 API)
    METHODS merge_own_request IMPORTING i_request TYPE sobj_name i_test TYPE abap_bool
                              RETURNING VALUE(r)  TYPE string.
    METHODS used_outside IMPORTING i_package TYPE devclass
                                   i_all     TYPE abap_bool DEFAULT abap_false
                         RETURNING VALUE(r)  TYPE string.
    METHODS foreign_blockers IMPORTING it_messages TYPE string_table
                                       i_repo      TYPE string
                                       i_name      TYPE sobj_name.
    METHODS add_log IMPORTING i_prio     TYPE i
                              i_kind     TYPE string
                              i_category TYPE csequence
                              i_name     TYPE sobj_name
                              it_lines   TYPE string_table.
    METHODS log_summary IMPORTING it_lines TYPE string_table RETURNING VALUE(r) TYPE string.
    METHODS clear_deletion_flag IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                                RETURNING VALUE(r) TYPE string.
    METHODS delete_object_tables IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                                 RETURNING VALUE(r) TYPE string.
    METHODS delete_worklist IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.
    "! worklist entries whose object is gone (also sub-objects, also of other users); returns the number removed
    METHODS clean_worklist IMPORTING it_rows TYPE tt_inactive RETURNING VALUE(r) TYPE i.
    METHODS insert_worklist IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                            RETURNING VALUE(r) TYPE string.
    METHODS move_package IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                         RETURNING VALUE(r) TYPE string.
    METHODS set_language_version IMPORTING i_object TYPE trobjtype i_name TYPE sobj_name i_test TYPE abap_bool
                                 RETURNING VALUE(r) TYPE string.
    METHODS last_message RETURNING VALUE(r) TYPE string.
    METHODS status_text IMPORTING is_issue TYPE ty_issue RETURNING VALUE(r) TYPE string.
    " the row reports an error that is still there (not one a later round resolved)
    METHODS is_error IMPORTING is_issue TYPE ty_issue RETURNING VALUE(r) TYPE abap_bool.
    METHODS fail IMPORTING i_text TYPE csequence RETURNING VALUE(r) TYPE string.
    "! Run log. I_RUNNING: written during the run (head at the start, rows after every round), so a
    "! run that dumps leaves a record - FINISHED_AT stays empty until the end
    METHODS save IMPORTING it_before TYPE tt_issue OPTIONAL
                           i_running TYPE abap_bool DEFAULT abap_false
                           i_round   TYPE i DEFAULT 0.

    METHODS display.
    "! MT_LOG (every row) and MT_ROWS (the list) from MT_ISSUES
    METHODS prepare_list.
    METHODS combine_rows.
    METHODS add_headings.
    METHODS order_rows.
    METHODS row_look CHANGING cs_row TYPE ty_row.
    METHODS round_text IMPORTING i_round TYPE i EXPORTING e_text TYPE string e_failed TYPE i e_details TYPE string.
    "! a heading or a row that stands for the rows IT_LINES
    METHODS add_parent IMPORTING is_row TYPE ty_row it_lines TYPE tt_line_no OPTIONAL.
    METHODS list_title RETURNING VALUE(r) TYPE string.
    "! what was fine before the first change, as rows of the part Prerequisites
    METHODS add_prerequisites.
    METHODS on_link_click FOR EVENT link_click OF cl_salv_events_table IMPORTING row column.
    METHODS on_double_click FOR EVENT double_click OF cl_salv_events_table IMPORTING row column.
    METHODS build_list IMPORTING io_parent TYPE REF TO cl_gui_container OPTIONAL.
    METHODS show_detail IMPORTING i_row TYPE i.
    " a step clicked in the result: test it, confirm, run it, show the new state
    METHODS run_step IMPORTING i_row TYPE i.
    " SU24 of the application a row is about - reading, no step of the kit
    METHODS open_su24 IMPORTING is_row TYPE ty_row.
    "! the repository a package belongs to (its package or below, by TDEVC), else the package itself
    METHODS repo_label IMPORTING i_package TYPE devclass RETURNING VALUE(r) TYPE string.
    CLASS-DATA go_list TYPE REF TO lcl_kit.    " the run whose result list is on screen 2000
    DATA mo_dock TYPE REF TO cl_gui_docking_container.
    DATA mo_html TYPE REF TO cl_gui_html_viewer.
    METHODS not_finished IMPORTING i_finished TYPE abap_bool i_rounds TYPE i it_history TYPE tt_issue.
    "! Real uninstall: a selected repository that is still installed at the end is an error
    METHODS uninstall_left.
    METHODS uninstall_request.
    "! Package API change (load, lock, flagged attributes, save in P_TRKORR, unlock); returns the error
    "! text or nothing. Robust against a package an earlier step left changed or locked in the buffer
    METHODS package_api_change IMPORTING i_pack TYPE devclass is_data TYPE scompkdtln is_sign TYPE scompksign
                               RETURNING VALUE(r) TYPE string.
    METHODS count_objects RETURNING VALUE(r) TYPE i.
    TYPES: BEGIN OF ty_level,
             step    TYPE c LENGTH 3,
             missing TYPE string,
           END OF ty_level,
           tt_level TYPE HASHED TABLE OF ty_level WITH UNIQUE KEY step.
    "! which levels (Developer, Basis, My user) the user cannot run: from the deployer's NO_AUTH rows
    METHODS keep_levels IMPORTING it_rows TYPE tt_d_row.
    CLASS-METHODS level_text IMPORTING i_step TYPE csequence i_text TYPE string RETURNING VALUE(r) TYPE string.
    "! object types of the given abapGit files the user may not display (S_DEVELOP 03), comma-separated
    CLASS-METHODS display_missing IMPORTING it_files TYPE string_table RETURNING VALUE(r) TYPE string.
    CLASS-METHODS file_list IMPORTING it_files TYPE string_table RETURNING VALUE(r) TYPE string.
ENDCLASS.


CLASS lcl_kit IMPLEMENTATION.

  METHOD set_texts.
    " labels say what happens when the field is set (F1 explains the details)
    " fields without a label are not on the screen (SUBMIT only, F1 text in SHOW_HELP)
    t_bk     = 'abapGit Installation Kit'.
    t_kitins = |Installed: { c_version } { c_stage }|.
    t_kitnew = 'GitHub: not checked yet'.
    t_b00    = 'Project'.
    t_url    = 'Entry repository (GitHub)'.
    b_load   = '@42@Load'.
    b_kitupd = '@2L@Update kit'.
    b_kitres = '@16@Show result'.

    t_all    = 'Root package (all below)'.
    t_b01    = 'Mode'.
    t_inst   = 'Install, update or repair'.
    t_uninst = 'Uninstall (deletes objects and data)'.
    t_unref  = 'Also uninstall referenced projects no other project uses'.
    t_b02    = 'Execution'.
    t_trkorr = 'Record changes in request'.
    t_rltrk  = 'Customizing request for roles'.
    t_test   = 'Test run - change nothing'.
    t_safe   = 'Run safe steps - critical ones wait for your click'.
    t_full   = 'Run all steps - including critical ones'.
    t_init   = 'Run init classes'.
    t_b03    = 'Fiori apps: deploy up to level (app deployer, all apps)'.
    t_lpdev  = 'Developer: catalog, launchpad app, SU24 values'.
    t_lpbas  = '... and Basis: role with the catalogs, business catalog'.
    t_lpusr  = '... and My user: assign the role to the user'.
    t_gitdst = 'Private repo: SM59 destination'.
  ENDMETHOD.


  METHOD installed_root.
    TYPES: BEGIN OF ty_parent,
             parentcl TYPE devclass,
             count    TYPE i,
           END OF ty_parent.
    DATA lt_parent TYPE SORTED TABLE OF ty_parent WITH UNIQUE KEY parentcl.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      DATA(lv_package) = CONV devclass( to_upper( condense( ls_repo-package ) ) ).
      DATA(lv_parent) = above_project( i_package = lv_package is_desc = zcl_aik_descriptor=>gs ).
      CHECK lv_parent IS NOT INITIAL.
      READ TABLE lt_parent ASSIGNING FIELD-SYMBOL(<ls_parent>) WITH KEY parentcl = lv_parent.
      IF sy-subrc = 0.
        <ls_parent>-count += 1.
      ELSE.
        INSERT VALUE #( parentcl = lv_parent count = 1 ) INTO TABLE lt_parent.
      ENDIF.
    ENDLOOP.
    DATA(lv_max) = 0.
    LOOP AT lt_parent INTO DATA(ls_parent) WHERE count > lv_max.
      r = ls_parent-parentcl.
      lv_max = ls_parent-count.
    ENDLOOP.
  ENDMETHOD.


  METHOD apply_defaults.
    " empty settings take the values of the installation descriptor. Role and business catalog are
    " proposals: on the screen they are filled once, an emptied field means "no such step"
    DATA(ls_desc) = zcl_aik_descriptor=>gs.
    " the root: where the project is installed (re-run, repair, uninstall); for a new installation the
    " user chooses it - the descriptor names none
    IF p_all IS INITIAL.
      p_all = installed_root( ).
    ENDIF.
    IF p_tplac IS INITIAL.
      p_tplac = ls_desc-templates-abap_cloud.
    ENDIF.
    IF p_tplnac IS INITIAL.
      p_tplnac = ls_desc-templates-standard_abap.
    ENDIF.
    IF p_fac IS INITIAL.
      p_fac = ls_desc-fiori_auth_content-abap_cloud.
    ENDIF.
    IF p_facnac IS INITIAL.
      p_facnac = ls_desc-fiori_auth_content-standard_abap.
    ENDIF.
    IF i_proposals = abap_true.
      IF p_role IS INITIAL.
        p_role = ls_desc-launchpad-role.
      ENDIF.
      IF p_rolds IS INITIAL.
        p_rolds = ls_desc-launchpad-role_description.
      ENDIF.
      IF p_bcat IS INITIAL.
        p_bcat = ls_desc-launchpad-business_catalog.
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD screen_output.
    " the installation descriptor of the entry repository gives the defaults - read once per URL, and
    " only when requested ("Load" or Enter): the screen starts without repositories
    " after a real run the screen offers a test run again
    DATA lv_real_run TYPE abap_bool.
    IMPORT real_run = lv_real_run FROM MEMORY ID 'ZAIK_REAL_RUN'.
    IF lv_real_run = abap_true.
      FREE MEMORY ID 'ZAIK_REAL_RUN'.
      p_test = abap_true.
      p_safe = abap_false.
      p_full = abap_false.
      MESSAGE `Back on "Test run" after the real run - choose the mode again for the next one` TYPE 'S'.
    ENDIF.
    " back from the result list or restarted by "Update kit", the screen keeps the URL but not the read
    " descriptor: the first PBO reads it again, as Load would - otherwise the screen looks loaded and
    " offers no Execute
    kit_screen( ).    " first: an outdated kit locks the screen
    " a locked screen always says why, in the kit block and in the status bar (it was locked
    " after the result list while the block said "up to date")
    IF gv_kit_state = 'O' AND t_kitnew NS 'update first'.
      t_kitnew = '@AH@ GitHub: changed - update first'.
    ENDIF.
    " the greyed fields alone did not say why (back from the result list after a push to the branch)
    " once: on every PBO it overwrote messages of the user's action (e.g. why "Update kit" failed)
    IF gv_kit_state = 'O' AND gv_lock_said = abap_false.
      gv_lock_said = abap_true.
      MESSAGE `A newer kit is on GitHub: fields locked until "Update kit" (it keeps repository, destination, root, request)`
              TYPE 'S' DISPLAY LIKE 'W'.
    ENDIF.
    screen_last_run( ).
    screen_projects( ).
    IF gv_started = abap_false.
      gv_started = abap_true.
      " the result of "Update kit" that restarted the report, else why the check failed
      DATA lv_old_version TYPE string.
      IMPORT old_version = lv_old_version FROM MEMORY ID c_restart_memory.
      IF sy-subrc = 0.
        FREE MEMORY ID c_restart_memory.
        " also in the kit block: a status message can be overwritten by abapGit's own
        t_kitins = |Installed: { c_version } { c_stage } - updated just now{ COND string( WHEN lv_old_version <> c_version THEN | from { lv_old_version }| ) }|.
        MESSAGE COND string( WHEN lv_old_version <> c_version
                             THEN |Kit updated from { lv_old_version } to { c_version } and restarted|
                             ELSE |Kit updated (newer state of { c_version }) and restarted| ) TYPE 'S'.
      ELSEIF gv_kit_reason IS NOT INITIAL.
        MESSAGE gv_kit_reason TYPE 'S' DISPLAY LIKE 'W'.
      ENDIF.
      IF p_url IS NOT INITIAL AND gv_kit_state <> 'O'.
        gv_load = abap_true.
      ENDIF.
    ENDIF.
    IF gv_load = abap_true AND ( gv_desc_url <> p_url OR gv_desc_dest <> p_gitdst ).
      gv_desc_url = p_url.
      gv_desc_dest = p_gitdst.
      git_login_memory( i_dest = p_gitdst it_urls = VALUE #( ( CONV #( p_url ) ) ) ).
      " the screen: P_BRANCH as given (SUBMIT only, normally empty); the run checks it per repository
      IF zcl_aik_descriptor=>load( i_url = p_url i_json = p_desc
                                   i_branch = COND #( WHEN p_branch IS INITIAL THEN `main`
                                                      ELSE condense( CONV string( p_branch ) ) ) ) = abap_true.
        apply_defaults( abap_true ).
      ELSEIF descriptor_missing( ) = abap_true.
        " the repository was readable, the file is not in it: another repository of a project (e.g. a
        " test repository) - a short hint what to enter; F1 on the URL explains the entry repository
        MESSAGE `No installation descriptor in this repository - enter the entry repository of the project ` &&
                `(it holds installer/installation-descriptor.json)` TYPE 'S' DISPLAY LIKE 'W'.
      ELSE.
        MESSAGE lcl_kit=>github_error( zcl_aik_descriptor=>gv_error ) TYPE 'S' DISPLAY LIKE 'W'.
      ENDIF.
    ENDIF.
    " a project that is not uninstalled with the kit (descriptor uninstallable false): install mode only
    DATA(lv_no_uninstall) = zcl_aik_descriptor=>gv_no_uninstall.
    IF lv_no_uninstall = abap_true AND p_uninst = abap_true.
      p_uninst = abap_false.
      p_inst   = abap_true.
    ENDIF.
    " Fiori block: install deploys up to a step, uninstall removes up to a step - by default
    " everything (role and assignment too); set when the user switches the mode, not for SUBMIT
    IF p_uninst = abap_true.
      t_b03   = 'Fiori apps: remove up to level (app deployer, all apps)'.
      t_lpdev = 'Developer: catalog, launchpad app, SU24 values'.
      t_lpbas = '... and Basis: role and business catalog (if created by the kit)'.
      t_lpusr = '... and My user: role assignment - everything (default)'.
    ELSE.
      t_b03   = 'Fiori apps: deploy up to level (app deployer, all apps)'.
      t_lpdev = 'Developer: catalog, launchpad app, SU24 values'.
      t_lpbas = '... and Basis: role with the catalogs, business catalog'.
      t_lpusr = '... and My user: assign the role to the user'.
    ENDIF.
    t_lpdev = level_text( i_step = 'DEV' i_text = CONV #( t_lpdev ) ).
    t_lpbas = level_text( i_step = 'BAS' i_text = CONV #( t_lpbas ) ).
    t_lpusr = level_text( i_step = 'USR' i_text = CONV #( t_lpusr ) ).
    IF gv_mode_click = abap_true.
      gv_mode_click = abap_false.
      p_lpdev = xsdbool( p_uninst = abap_false ).
      p_lpbas = abap_false.
      p_lpusr = p_uninst.
      " uninstall deletes data: always start it as test run
      IF p_uninst = abap_true.
        p_test = abap_true.
        p_safe = abap_false.
        p_full = abap_false.
      ENDIF.
    ENDIF.
    " repositories of the descriptor as check boxes: defaults once per mode and URL (install: the
    " required and the installed ones; uninstall: the installed ones), the labels every time - with
    " the state read from the repository's package tree
    DATA(lt_repos) = COND #( WHEN gv_load = abap_true THEN zcl_aik_descriptor=>gs-repositories ).
    DATA(lv_repo_key) = |{ p_uninst }{ p_url }|.
    DO 8 TIMES.
      DATA(lv_index) = sy-index.
      FIELD-SYMBOLS: <lv_check> TYPE any, <lv_label> TYPE any.
      UNASSIGN: <lv_check>, <lv_label>.
      DATA(lv_check_name) = |P_R{ lv_index }|.
      DATA(lv_label_name) = |T_R{ lv_index }|.
      ASSIGN (lv_check_name) TO <lv_check>.
      ASSIGN (lv_label_name) TO <lv_label>.
      CHECK <lv_check> IS ASSIGNED AND <lv_label> IS ASSIGNED.
      IF lv_index > lines( lt_repos ).
        CLEAR: <lv_check>, <lv_label>.
        CONTINUE.
      ENDIF.
      DATA(ls_repo) = lt_repos[ lv_index ].
      DATA lv_exists  TYPE abap_bool.
      DATA lv_objects TYPE i.
      CLEAR: lv_exists, lv_objects.
      " the installed state in both modes (an installed repository left unchecked is not updated)
      screen_repo_state( EXPORTING i_package = CONV #( to_upper( condense( ls_repo-package ) ) )
                         IMPORTING e_exists  = lv_exists
                                   e_objects = lv_objects ).
      DATA(lv_repo_state) = COND string( WHEN lv_objects > 0 THEN |{ lv_objects } object(s) in the system|
                                         WHEN lv_exists = abap_true THEN `only empty packages`
                                         ELSE `not installed` ).
      IF p_uninst = abap_true.
        " a repository others depend on goes after them
        DATA(lv_needed) = abap_false.
        LOOP AT lt_repos INTO DATA(ls_other).
          LOOP AT ls_other-depends_on INTO DATA(lv_dep).
            IF to_upper( condense( lv_dep ) ) = to_upper( condense( ls_repo-name ) ).
              lv_needed = abap_true.
            ENDIF.
          ENDLOOP.
        ENDLOOP.
        <lv_label> = |{ ls_repo-name }: { lv_repo_state }| &&
                     COND string( WHEN lv_needed = abap_true AND lv_exists = abap_true THEN ` (uninstalled last)` ) &&
                     | - { ls_repo-description }|.
      ELSE.
        " "required"/"optional" only when the description does not say it already
        DATA(lv_kind) = COND string( WHEN ls_repo-optional = abap_true THEN `optional` ELSE `required` ).
        <lv_label> = |{ ls_repo-name }{ COND string( WHEN to_lower( condense( ls_repo-description ) ) NP |{ lv_kind }*|
                                                    THEN | ({ lv_kind })| ) }: { lv_repo_state } - | &&
                     |{ ls_repo-description }|.
      ENDIF.
      " the comment holds 75 characters: the description is shortened, never name and state
      " ("... 3 package levels, on" was cut off)
      IF strlen( <lv_label> ) > 75.
        <lv_label> = |{ substring( val = <lv_label> len = 72 ) }...|.
      ENDIF.
      " the default again when mode, URL or (uninstall) the installed state changed - a repository
      " installed after the screen got its defaults is checked for the uninstall
      DATA(lv_state) = |{ lv_repo_key }{ lv_exists }|.
      WHILE lines( gt_repo_state ) < lv_index.
        APPEND `` TO gt_repo_state.
      ENDWHILE.
      IF gv_repo_key <> lv_repo_key OR gt_repo_state[ lv_index ] <> lv_state.
        gt_repo_state[ lv_index ] = lv_state.
        <lv_check> = xsdbool( lv_exists = abap_true OR ( p_uninst = abap_false AND ls_repo-optional = abap_false ) ).
      ELSEIF p_inst = abap_true AND ls_repo-optional = abap_false.
        <lv_check> = abap_true.
      ENDIF.
    ENDDO.
    " a project chosen in "Installed projects": the optional repositories of its last installation
    IF gv_fill_repos IS NOT INITIAL AND lt_repos IS NOT INITIAL.
      DO lines( lt_repos ) TIMES.
        DATA(lr_fill) = repo_box_ref( sy-index ).
        IF lr_fill IS BOUND AND sy-index <= 8.
          " checked when the last installation had it - an installed one stays checked (the default):
          " Demos was installed but unchecked after the double click
          IF gv_fill_repos+0(1) IS NOT INITIAL.
            lr_fill->* = abap_true.
          ENDIF.
          SHIFT gv_fill_repos BY 1 PLACES.
        ENDIF.
      ENDDO.
      CLEAR gv_fill_repos.
    ENDIF.
    " install: required repositories are the project - checked and read-only. Uninstall: every
    " repository can be left out, so an optional one goes alone (an optional repository could
    " not be uninstalled without the project); what depends on a removed one goes with it (UNINST_ADDED)
    LOOP AT lt_repos INTO DATA(ls_req) WHERE optional = abap_false.
      CHECK p_inst = abap_true.
      DATA(lr_req) = repo_box_ref( sy-tabix ).
      IF lr_req IS BOUND.
        lr_req->* = abap_true.
      ENDIF.
    ENDLOOP.
    IF lt_repos IS NOT INITIAL.
      gv_repo_key = lv_repo_key.
    ENDIF.
    " before Load only URL and destination can be entered, and Execute is not offered
    " the status is set at every PBO - an exclusion stays until the next one, so after Load the empty
    " list brings Execute back (Execute stayed hidden after Load)
    DATA(lv_ready) = screen_ready( ).
    DATA lt_exclude TYPE STANDARD TABLE OF sy-ucomm WITH EMPTY KEY.
    " no background job from the screen: a stopped dialog run is repaired by the next one - a run that hits the
    " dialog time limit is completed by the next run (RUN_STALE); jobs and SUBMIT callers stay possible
    lt_exclude = COND #( WHEN lv_ready = abap_false OR gv_kit_state = 'O' THEN VALUE #( ( 'ONLI' ) ( 'SJOB' ) ( 'PRIN' ) )
                         ELSE VALUE #( ( 'SJOB' ) ( 'PRIN' ) ) ).
    CALL FUNCTION 'RS_SET_SELSCREEN_STATUS'
      EXPORTING
        p_status  = sy-pfkey
      TABLES
        p_exclude = lt_exclude.
    SELECT SINGLE cccoractiv FROM t000 WHERE mandt = @sy-mandt INTO @DATA(lv_cccoractiv).
    DATA(lv_cust_rec) = xsdbool( lv_cccoractiv = '1' ).
    " no automatic recording: an entered request is still used (role_request_problem) - never cleared
    " here, this event also runs for a SUBMIT or a job
    LOOP AT SCREEN INTO DATA(ls_screen).
      IF lv_ready = abap_false AND ls_screen-input = 1 AND ls_screen-name <> 'P_URL' AND ls_screen-name <> 'B_LOAD'
         AND ls_screen-name <> 'B_KITUPD' AND ls_screen-name <> 'B_KITRES' AND ls_screen-group1 <> 'GIT'.
        ls_screen-input = 0.
        MODIFY SCREEN FROM ls_screen.
      ENDIF.
      " repository lines: only as many as the descriptor has; required ones cannot be deselected
      " when installing
      IF ( ls_screen-name CP 'P_R+' OR ls_screen-name CP 'T_R+' ) AND ls_screen-name+3(1) CA '12345678'.
        DATA(lv_line) = CONV i( ls_screen-name+3(1) ).
        IF lv_line > lines( lt_repos ).
          ls_screen-active = 0.
        ELSEIF ls_screen-name(1) = 'P' AND ( ( lt_repos[ lv_line ]-optional = abap_false AND p_inst = abap_true )
                                             OR lines( lt_repos ) = 1 ).
          " install: required ones read-only; a single repository is the project in both modes
          ls_screen-input = 0.
        ENDIF.
        MODIFY SCREEN FROM ls_screen.
      ENDIF.
      " GitHub destination: only for a private repository - filled, or the descriptor was not readable
      " (not when abapGit read the repository and the file is simply not in it: public, no descriptor)
      IF ls_screen-group1 = 'GIT' AND p_gitdst IS INITIAL
         AND NOT ( gv_desc_url IS NOT INITIAL AND zcl_aik_descriptor=>gv_error IS NOT INITIAL
                   AND descriptor_missing( ) = abap_false ).
        ls_screen-active = 0.
        MODIFY SCREEN FROM ls_screen.
      ENDIF.
      " customizing request for roles: only for the steps Basis and My user
      " - and only when the client records customizing changes (T000)
      " option for the references: only in uninstall mode
      IF ls_screen-group1 = 'UNR' AND p_uninst = abap_false.
        ls_screen-active = 0.
        MODIFY SCREEN FROM ls_screen.
      ENDIF.
      IF ls_screen-group1 = 'RLT' AND ( p_lpdev = abap_true OR lv_cust_rec = abap_false ).
        ls_screen-active = 0.
        MODIFY SCREEN FROM ls_screen.
      ENDIF.
      " uninstall mode: hidden when the descriptor says the project is not uninstalled with the kit
      IF lv_no_uninstall = abap_true AND ( ls_screen-name = 'P_UNINST' OR ls_screen-name = 'T_UNINST' ).
        ls_screen-active = 0.
        MODIFY SCREEN FROM ls_screen.
      ENDIF.
    ENDLOOP.
    " the kit block last: Update kit only when there is a newer kit; an outdated kit locks the rest
    LOOP AT SCREEN INTO ls_screen.
      IF ls_screen-group1 = 'KUP'.
        ls_screen-input = COND #( WHEN gv_kit_state = 'O' OR gv_kit_state = 'E' THEN 1 ELSE 0 ).
        MODIFY SCREEN FROM ls_screen.
      " every input, radio buttons included (they looked active while locked)
      ELSEIF gv_kit_state = 'O' AND ls_screen-group1 <> 'KIT'.
        ls_screen-input = 0.
        MODIFY SCREEN FROM ls_screen.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD screen_check.
    " the kit-only run that "Update kit" submits has no project: no project field check may stop it
    " before the pull ("Press Load first" stopped it)
    CHECK p_kitonl = abap_false.
    CHECK p_shwrun IS INITIAL.    " only a result to show: no field check may stop it
    " the result of the last run: always, also while the kit is outdated
    " the last real run of a project clicked in "Installed projects": its result, like "Show result"
    IF sscrfields-ucomm = 'KITPRS' AND sy-batch = abap_false.
      DATA(lv_prs_ucomm) = sscrfields-ucomm.
      " in its own internal session: the list called from the click on the container of screen 1000
      " left an empty screen after F3 (Marcel, I8 on 2023) - SUBMIT AND RETURN comes back to this screen
      " as it was
      IF gv_proj_row > 0 AND gv_proj_row <= lines( gt_projects ) AND gt_projects[ gv_proj_row ]-last_run_id IS NOT INITIAL.
        DATA(lv_show_run) = gt_projects[ gv_proj_row ]-last_run_id.    " SUBMIT WITH takes no table expression
        SUBMIT (sy-repid) WITH p_shwrun = lv_show_run AND RETURN.
      ENDIF.
      sscrfields-ucomm = lv_prs_ucomm.
      RETURN.
    ENDIF.
    IF sscrfields-ucomm = 'KITRES' AND sy-batch = abap_false.
      " the result list is selection screen 2000 inside this event: F3 there left its function code in
      " SSCRFIELDS, which screen 1000 then took as its own - back to an empty SAP GUI instead of here.
      " Restored after the list
      DATA(lv_ucomm) = sscrfields-ucomm.
      show_last_run( ).
      sscrfields-ucomm = lv_ucomm.
      RETURN.
    ENDIF.
    " a project clicked in "Installed projects": its settings on the screen (needs an up-to-date kit)
    IF sscrfields-ucomm = 'KITPRJ' AND sy-batch = abap_false.
      IF gv_kit_state = 'O'.
        MESSAGE `This kit is outdated - press "Update kit" first` TYPE 'E'.
      ENDIF.
      fill_project( gv_proj_row ).
      RETURN.
    ENDIF.
    " "Load": read the descriptor again and give the repository check boxes their defaults (PBO)
    " the settings that came from the previous descriptor go as well (another project, other packages)
    " URL or destination changed since the last Load: not loaded any more - otherwise the next PBO read
    " the new URL on its own (GV_LOAD stayed set) and F8 ran without Load. Enter
    " still counts as Load
    IF gv_kit_state = 'O' AND sy-batch = abap_false AND p_kitonl = abap_false.
      IF sscrfields-ucomm = 'KITUPD'.
        kit_update_restart( ).    " back here only when the update failed - the screen stays locked
        RETURN.
      ENDIF.
      MESSAGE `This kit is outdated - press "Update kit" first` TYPE 'E'.
    ENDIF.
    " a run checks the kit again at F8, not only at the report start: GitHub may have a newer kit
    " since the screen opened
    IF ( sscrfields-ucomm = 'ONLI' OR sscrfields-ucomm = 'SJOB' ) AND sy-batch = abap_false
       AND p_kitonl = abap_false AND p_nodisp = abap_false AND p_kitchk = abap_true.
      CLEAR gv_kit_state.
      kit_screen( ).
      IF gv_kit_state = 'O'.
        MESSAGE `A newer kit is on GitHub - press "Update kit" first, then run again` TYPE 'E'.
      ENDIF.
    ENDIF.
    " URL or destination changed after a Load: whatever the user pressed (Enter included), nothing of
    " the previous project stays on the screen - root package, Fiori names, repository rows (a
    " project stayed on the screen with another URL). Not when nothing was loaded before: a
    " caller or the restart passes URL and destination together
    DATA(lv_changed) = xsdbool( gv_desc_url IS NOT INITIAL AND ( p_url <> gv_desc_url OR p_gitdst <> gv_desc_dest ) ).
    IF lv_changed = abap_true OR sscrfields-ucomm = 'LOAD'.
      " another repository: the destination belonged to the previous one - a public repository needs none,
      " a private one fails to load and shows the field again (the destination field stayed after
      " switching from a private to a public repository)
      IF gv_desc_url IS NOT INITIAL AND gv_desc_url <> p_url AND p_gitdst = gv_desc_dest.
        CLEAR p_gitdst.
      ENDIF.
      CLEAR: gv_desc_url, gv_desc_dest, gv_repo_key, p_all, p_tplac, p_tplnac, p_fac, p_facnac, p_role, p_rolds, p_bcat, s_pref[].
      " no repository rows of the previous project: a load without URL clears the descriptor (its error
      " "Enter the URL ..." keeps the screen not ready until the next Load)
      zcl_aik_descriptor=>load( i_url = `` i_json = `` ).
      gv_load = xsdbool( sscrfields-ucomm = 'LOAD' OR sscrfields-ucomm IS INITIAL ).
    ENDIF.
    IF sscrfields-ucomm = 'LOAD'.
      gv_load = abap_true.
      RETURN.
    ELSEIF sscrfields-ucomm = 'MODE'.
      gv_mode_click = abap_true.    " PBO sets the Fiori step of the new mode
      RETURN.
    ELSEIF sscrfields-ucomm = 'KITUPD'.
      kit_update_restart( ).    " back here only when the update failed
      RETURN.
    ELSEIF sscrfields-ucomm = 'LP'.
      RETURN.    " Fiori step changed: PBO shows or hides the customizing request for roles
    ELSEIF sscrfields-ucomm IS INITIAL.
      gv_load = abap_true.    " Enter
    ENDIF.
    " a run needs the repositories of the descriptor on the screen
    " (SUBMIT and jobs pass S_REPO instead). Load again after the URL or the destination changed,
    " and only a readable descriptor allows a run
    IF ( sscrfields-ucomm = 'ONLI' OR sscrfields-ucomm = 'SJOB' ) AND screen_ready( ) = abap_false
       AND sy-batch = abap_false AND p_nodisp = abap_false.
      MESSAGE `Press Load first: it reads the installation descriptor of the URL and fills the fields` TYPE 'E'.
    ENDIF.
    " the checks below are questions to a user on the screen: a SUBMIT without screen (P_NODISP, also
    " from a dialog work process) and a job get them as rows of the run instead - an E message here
    " ended the caller (a unit test that called the kit dumped)
    CHECK sscrfields-ucomm = 'ONLI' OR sscrfields-ucomm = 'SJOB'.
    CHECK sy-batch = abap_false AND p_nodisp = abap_false.
    " the role changes of the Basis steps need a customizing request; the request for the
    " packages: below (the whole project tree, with the cursor on the field)
    IF p_test = abap_false.
      DATA(lv_role_request) = role_request_problem( ).
      IF lv_role_request IS NOT INITIAL.
        MESSAGE |{ lv_role_request } (or start a test run)| TYPE 'E'.
      ENDIF.
    ENDIF.
    " uninstall in the dialog: at least one repository checked
    IF p_uninst = abap_true AND sy-batch = abap_false AND p_nodisp = abap_false
       AND p_r1 = abap_false AND p_r2 = abap_false AND p_r3 = abap_false AND p_r4 = abap_false
       AND p_r5 = abap_false AND p_r6 = abap_false AND p_r7 = abap_false AND p_r8 = abap_false.
      MESSAGE `Uninstall: check the repositories to remove` TYPE 'E'.
    ENDIF.
    " a real run in packages that record changes needs a request: asked at F8 with the field, before the
    " run starts - not as the only red row of a run, found only after the other checks. The run
    " itself still checks it (jobs, SUBMIT)
    IF sscrfields-ucomm = 'ONLI' AND p_test = abap_false AND p_trkorr IS INITIAL
       AND p_nodisp = abap_false AND sy-batch = abap_false.
      DATA lr_recording TYPE RANGE OF devclass.
      lr_recording = VALUE #( FOR lv_tree IN NEW lcl_kit( )->root_tree( ) WHERE ( table_line IS NOT INITIAL )
                              ( sign = 'I' option = 'EQ' low = lv_tree ) ).
      IF lr_recording IS NOT INITIAL.
        SELECT devclass FROM tdevc WHERE devclass IN @lr_recording AND korrflag = @abap_true
          INTO TABLE @DATA(lt_recording) UP TO 1 ROWS.
        IF lt_recording IS NOT INITIAL.
          SET CURSOR FIELD 'P_TRKORR'.
          MESSAGE |Package { lt_recording[ 1 ]-devclass } records changes: enter a workbench request in | &&
                  |"Record changes in request" - a test run lists all blockers at once| TYPE 'E'.
        ENDIF.
      ENDIF.
    ENDIF.
    " a real uninstall in the dialog: one confirmation (jobs and SUBMIT pass their parameters). Not
    " SY-CALLD: the restart after "Update kit" (SUBMIT VIA SELECTION-SCREEN) and SA38 set it, and the
    " confirmation popup did not come - a SUBMIT
    " without the screen has no function code and ends at the CHECK above
    IF p_uninst = abap_true AND p_test = abap_false AND p_nodisp = abap_false
       AND sy-batch = abap_false.
      confirm_uninstall( ).
    ENDIF.
  ENDMETHOD.


  METHOD show_last_run.
    " the result list of the newest run (the one of the line "Last run") from the run log - the same
    " list as after a run in the dialog, also for a background run
    DATA lr_run TYPE RANGE OF sysuuid_x16.
    IF i_run_id IS NOT INITIAL.
      lr_run = VALUE #( ( sign = 'I' option = 'EQ' low = i_run_id ) ).
    ENDIF.
    " the run log is read dynamically everywhere in this report: a kit update may change its tables while
    " this session holds the old ones, a static access then dumps (LOAD_PROGRAM_TABLE_MISMATCH)
    DATA lt_runs TYPE STANDARD TABLE OF zcl_aik_run_log=>ty_run WITH EMPTY KEY.
    SELECT run_id, started_at, finished_at, summary, verdict, errors, warnings, open_steps, test_run, run_mode, repo_url, root_package
      FROM (zcl_aik_run_log=>c_run_tab)
      WHERE run_id IN @lr_run
      ORDER BY started_at DESCENDING
      INTO CORRESPONDING FIELDS OF TABLE @lt_runs UP TO 1 ROWS.
    DATA(ls_run) = VALUE zcl_aik_run_log=>ty_run( lt_runs[ 1 ] OPTIONAL ).
    IF lt_runs IS INITIAL AND i_run_id IS NOT INITIAL.
      MESSAGE `This run is no longer in the run log` TYPE 'S'.
      RETURN.
    ELSEIF lt_runs IS INITIAL.
      MESSAGE `No run yet` TYPE 'S'.
      RETURN.
    ENDIF.
    CONVERT TIME STAMP ls_run-started_at TIME ZONE sy-zonlo INTO DATE DATA(lv_date) TIME DATA(lv_time).
    IF ls_run-finished_at IS INITIAL.
      MESSAGE |The run started { lv_date DATE = USER } { lv_time TIME = USER } is still running - | &&
              |press "Show result" again when the line "Last run" shows its verdict (Enter refreshes)| TYPE 'S'.
      RETURN.
    ENDIF.
    DATA lt_items TYPE zcl_aik_run_log=>tt_run_item.
    SELECT * FROM (zcl_aik_run_log=>c_item_tab) WHERE run_id = @ls_run-run_id ORDER BY line_no
      INTO CORRESPONDING FIELDS OF TABLE @lt_items.
    DATA(lo_list) = NEW lcl_kit( ).
    LOOP AT lt_items INTO DATA(ls_item).
      " the run log keeps the status as a word (STATUS_TEXT): back to the icon the list compares
      DATA(lv_status) = SWITCH char4( ls_item-status
                                      WHEN `DONE`    THEN c_done
                                      WHEN `TESTED`  THEN c_tested
                                      WHEN `ERROR`   THEN c_failed
                                      WHEN `HINT`    THEN c_hint
                                      WHEN `OK`      THEN c_ok
                                      WHEN `WARNING` THEN c_warn
                                      WHEN `SUMMARY` THEN SWITCH #( ls_run-verdict WHEN 'R' THEN c_red
                                                                                   WHEN 'Y' THEN c_yellow
                                                                                   ELSE c_green )
                                      ELSE c_open ).
      DATA(ls_row) = VALUE ty_row(
        prio = ls_item-prio status = lv_status kind = ls_item-kind category = ls_item-category
        object = ls_item-object obj_name = ls_item-obj_name devclass = ls_item-devclass
        info = clean_text( CONV #( ls_item-info ) ) action = ls_item-action
        result = clean_text( CONV #( ls_item-result_text ) ) risk = ls_item-risk
        explain = COND #( WHEN ls_item-full_text IS NOT INITIAL     THEN ls_item-full_text
                          WHEN ls_item-category = 'SUMMARY'      THEN clean_text( CONV #( ls_run-summary ) )
                          WHEN ls_item-category = 'SUMMARY_MORE' THEN clean_text( CONV #( ls_item-info ) )
                          ELSE lo_list->explain( ls_item-category ) )
        part = ls_item-list_part seq = ls_item-seq round = ls_item-round line_no = ls_item-line_no
        parent_no = ls_item-parent_no short = ls_item-short_text ).
      APPEND ls_row TO lo_list->mt_log.
      APPEND CORRESPONDING #( ls_row ) TO lo_list->mt_issues.
    ENDLOOP.
    lo_list->mv_read_only = abap_true.
    lo_list->ms_list = VALUE #( test = ls_run-test_run uninst = xsdbool( ls_run-run_mode = 'UNINSTALL' ) root = ls_run-root_package
                                light = ls_run-verdict warnings = ls_run-warnings
                                seconds = CONV i( cl_abap_tstmp=>subtract( tstmp1 = ls_run-finished_at tstmp2 = ls_run-started_at ) ) ).
    " runs saved before 4754559 keep the old verdict text: shown without it; the title is the verdict
    " without the row counts that follow it
    lo_list->mv_verdict = clean_text( CONV #( ls_run-summary ) ).
    lo_list->mv_head = segment( val = lo_list->mv_verdict sep = `. ` index = 1 ).
    " the rows as the run showed them; a run of kit 0.3 or older has no places: prepared now
    DATA(lt_shown) = lo_list->mt_log.
    DELETE lt_shown WHERE seq = 0.
    IF lt_shown IS INITIAL.
      lo_list->prepare_list( ).
    ELSE.
      SORT lt_shown BY seq.
      LOOP AT lt_shown INTO ls_row.
        lo_list->row_look( CHANGING cs_row = ls_row ).
        APPEND ls_row TO lo_list->mt_rows.
      ENDLOOP.
      lo_list->mv_head = VALUE #( lt_shown[ category = 'SUMMARY' ]-short DEFAULT lo_list->mv_head ).
    ENDIF.
    lo_list->mv_head = |{ lv_date DATE = USER } { lv_time TIME = USER } { lo_list->mv_head }|.
    lo_list->display( ).
  ENDMETHOD.


  METHOD run_repo_flags.
    r = repo_flags( mt_repo_sel ).
    CHECK p_uninst = abap_true.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      DATA(lv_at) = sy-tabix - 1.
      CHECK lv_at < 8.
      " (abapGit could not say who holds it: not known to be gone - stays as it was chosen)
      IF ( repo_foreign( ls_repo-package ) IS NOT INITIAL AND NOT repo_foreign( ls_repo-package ) CS `abapGit could not say` )
         OR foreign_namespace( ls_repo-package ) IS NOT INITIAL.
        r+lv_at(1) = 'X'.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD repo_flags.
    " the repositories of the run once they are chosen (S_REPO, the popup, dependsOn) - the check
    " boxes of the screen are empty for a SUBMIT: a fresh install with Extra wrote XX-
    IF it_sel IS NOT INITIAL.
      r = `--------`.
      LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo).
        DATA(lv_at) = sy-tabix - 1.
        CHECK lv_at < 8.
        IF line_exists( it_sel[ table_line = to_upper( condense( ls_repo-name ) ) ] ).
          r+lv_at(1) = 'X'.
        ENDIF.
      ENDLOOP.
      RETURN.
    ENDIF.
    DO 8 TIMES.
      DATA(lr_box) = repo_box_ref( sy-index ).
      DATA(lv_pos) = sy-index - 1.
      IF lr_box IS BOUND AND lr_box->* = abap_true.
        r+lv_pos(1) = 'X'.
      ELSE.
        r+lv_pos(1) = '-'.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD screen_projects.
    " only a screen a user sees: no container in batch, for SUBMIT without screen or the kit-only run
    CHECK sy-batch = abap_false AND p_nodisp = abap_false AND p_kitonl = abap_false.
    IF go_proj_dock IS NOT BOUND.
      gv_proj_read = abap_true.
    ENDIF.
    CHECK gv_proj_read = abap_true.
    gv_proj_read = abap_false.
    gt_projects = zcl_aik_run_log=>installed_projects( ).
    project_rows( ).
    IF go_proj_dock IS BOUND.
      go_proj_dock->set_visible( xsdbool( gt_proj_rows IS NOT INITIAL ) ).
      IF go_proj_alv IS BOUND.
        go_proj_alv->refresh( ).
      ENDIF.
      RETURN.
    ENDIF.
    CHECK gt_proj_rows IS NOT INITIAL.    " nothing installed yet: the screen stays as it was
    TRY.
        go_proj_dock = NEW #( repid     = sy-repid
                              dynnr     = '1000'
                              side      = cl_gui_docking_container=>dock_at_bottom
                              extension = 30 + 22 * nmin( val1 = lines( gt_proj_rows ) val2 = 5 ) ).
        cl_salv_table=>factory( EXPORTING r_container  = go_proj_dock
                                IMPORTING r_salv_table = go_proj_alv
                                CHANGING  t_table      = gt_proj_rows ).
        DATA(lo_columns) = go_proj_alv->get_columns( ).
        lo_columns->set_optimize( abap_true ).
        DATA(lt_texts) = VALUE string_table( ( `NAME|Project` ) ( `STATE|State` ) ( `URL|Entry repository (double click: update)` )
                                             ( `ROOT|Root package` ) ( `INSTALLED|Installed` )
                                             ( `GITHUB|On GitHub` ) ( `LAST_RUN|Last real run (click: result)` ) ).
        LOOP AT lt_texts INTO DATA(lv_text).
          SPLIT lv_text AT '|' INTO DATA(lv_column) DATA(lv_label).
          DATA(lo_column) = CAST cl_salv_column_table( lo_columns->get_column( CONV #( lv_column ) ) ).
          lo_column->set_long_text( CONV #( lv_label ) ).
          lo_column->set_medium_text( CONV #( lv_label ) ).
          lo_column->set_short_text( CONV #( lv_label ) ).
          IF lv_column = 'URL' OR lv_column = 'NAME' OR lv_column = 'LAST_RUN'.
            lo_column->set_cell_type( if_salv_c_cell_type=>hotspot ).
          ENDIF.
          IF lv_column = 'NAME'.
            lo_column->set_key( abap_true ).    " prominent: key colour, stays left when scrolling
          ENDIF.
        ENDLOOP.
        " at most 70 characters (LVC_TITLE): the longer text was cut
        go_proj_alv->get_display_settings( )->set_list_header( 'Installed projects - click to update, last real run: its result' ).
        DATA(lo_events) = go_proj_alv->get_event( ).
        SET HANDLER on_project_click FOR lo_events.
        SET HANDLER on_project_link FOR lo_events.
        go_proj_alv->display( ).
      CATCH cx_salv_error cx_sy_ref_is_initial.
        " no list (e.g. no SAP GUI controls): the screen works without it
        CLEAR: go_proj_dock, go_proj_alv.
    ENDTRY.
  ENDMETHOD.


  METHOD project_rows.
    " the version on GitHub: the descriptor key "version", once per program run, at most about 5 s
    " for all projects together - the rest says "not checked"
    CLEAR gt_proj_rows.
    GET RUN TIME FIELD DATA(lv_start).
    LOOP AT gt_projects INTO DATA(ls_project).
      DATA(lv_url) = CONV string( ls_project-repo_url ).
      IF NOT line_exists( gt_github[ url = lv_url ] ).
        DATA ls_github TYPE ty_github.
        DATA lv_json   TYPE string.
        CLEAR: ls_github, lv_json.
        ls_github-url = lv_url.
        GET RUN TIME FIELD DATA(lv_now).
        DATA(lv_left) = 5 - ( lv_now - lv_start ) DIV 1000000.
        IF lv_left < 1.
          ls_github-error = `time limit of the screen start`.
        ELSE.
          " always the public way first: the destination of the last run may serve only other
          " repositories of the descriptor (a public repository showed "private repository")
          zcl_aik_descriptor=>fetch( EXPORTING i_url     = zcl_aik_descriptor=>raw_url( lv_url )
                                               i_timeout = lv_left
                                     IMPORTING e_json    = lv_json
                                               e_error   = ls_github-error ).
          " no HTTPS to raw.githubusercontent.com (e.g. the certificate chain is missing in STRUST):
          " through abapGit, as reading the descriptor does - within the same time budget
          " only a project installed without a destination: for a private one abapGit without a login
          " opens its logon popup (routing it through the kit's exit did not take effect in the list)
          GET RUN TIME FIELD lv_now.
          DATA(lv_https_error) = ls_github-error.
          IF ls_github-error IS NOT INITIAL AND ( lv_now - lv_start ) DIV 1000000 < 5
             AND ls_project-git_dest IS INITIAL.
            zcl_aik_descriptor=>fetch_abapgit( EXPORTING i_repo   = lv_url
                                                         i_branch = COND #( WHEN ls_project-branch IS NOT INITIAL
                                                                            THEN condense( CONV string( ls_project-branch ) )
                                                                            ELSE `main` )
                                               IMPORTING e_json   = lv_json
                                                         e_error  = ls_github-error ).
            " both failed: the certificate is what the user can fix
            IF ls_github-error IS NOT INITIAL AND lv_https_error CS `SSL`.
              ls_github-error = `SSL`.
            ENDIF.
          ENDIF.
          FIND PCRE `"version"\s*:\s*"([^"]*)"` IN lv_json SUBMATCHES ls_github-version.
          " with a destination the list cannot tell a private repository from a missing certificate
          IF ls_github-error IS NOT INITIAL AND ls_project-git_dest IS NOT INITIAL.
            ls_github-error = COND #( WHEN lv_https_error CS `SSL` THEN `private repository or SSL`
                                      ELSE `private repository` ).
          ENDIF.
        ENDIF.
        INSERT ls_github INTO TABLE gt_github.
      ENDIF.
      ls_github = gt_github[ url = lv_url ].
      CONVERT TIME STAMP ls_project-last_run_at TIME ZONE sy-zonlo INTO DATE DATA(lv_date) TIME DATA(lv_time).
      " the project's name: the entry repository's name from the URL, e.g. zproj-core, shown prominently
      " in the project list - no descriptor key
      DATA(lv_proj_name) = replace( val = condense( CONV string( ls_project-repo_url ) ) pcre = `(\.git)?/?$` with = `` ).
      FIND PCRE `([^/]+)$` IN lv_proj_name SUBMATCHES lv_proj_name.
      DATA(lv_blocked) = COND string( WHEN ls_project-blocked_mode IS NOT INITIAL
                                      THEN |, last { COND string( WHEN ls_project-blocked_mode = 'UNINSTALL'
                                                                  THEN `uninstall` ELSE `install` ) } blocked| ).
      APPEND VALUE #( name      = lv_proj_name
                      url       = ls_project-repo_url
                      root      = ls_project-root_package
                      " the release a user has: version, plus branch and commit where known
                      installed = condense( |{ COND string( WHEN ls_project-version IS NOT INITIAL
                                                            THEN condense( CONV string( ls_project-version ) ) ELSE `-` ) }| &&
                                            |{ COND string( WHEN ls_project-commit_sha IS NOT INITIAL
                                                            THEN | ({ condense( CONV string( ls_project-branch ) ) } | &&
                                                                 |{ substring( val = condense( CONV string( ls_project-commit_sha ) )
                                                                               len = nmin( val1 = 7 val2 = strlen( condense( CONV string( ls_project-commit_sha ) ) ) ) ) })| ) }| )
                      github    = COND #( WHEN ls_github-error IS NOT INITIAL THEN `not checked`
                                          WHEN ls_github-version IS INITIAL THEN `-`
                                          ELSE ls_github-version )
                      state     = COND #( WHEN ls_project-last_verdict = 'R' THEN `@5C@ last run had errors`
                                          " a short reason - the full error text did not fit the column
                                          " not checked is information (private, time limit); a warning only when
                                          " the descriptor cannot be read or the last run was blocked
                                          WHEN ls_github-error IS NOT INITIAL
                                            THEN |{ COND string( WHEN lv_blocked IS INITIAL
                                                                  AND ( ls_github-error CP `private repository*`
                                                                     OR ls_github-error CS `time limit` )
                                                                 THEN `@0S@` ELSE `@5D@` ) } GitHub not checked ({ COND string( WHEN ls_github-error = `private repository`
                                                                                            THEN `private repository`
                                                                                          WHEN ls_github-error = `private repository or SSL`
                                                                                            THEN `private repository - or SSL: STRUST`
                                                                                          WHEN ls_github-error CS `time limit`
                                                                                            THEN `time limit`
                                                                                          WHEN ls_github-error = `SSL`
                                                                                            THEN `SSL: import ISRG Root X1 into STRUST SSL client`
                                                                                          ELSE `descriptor not readable` ) }){ lv_blocked }|
                                          WHEN ls_github-version IS INITIAL
                                            THEN |{ COND string( WHEN lv_blocked IS INITIAL THEN `@5B@` ELSE `@5D@` ) } installed (no version){ lv_blocked }|
                                          WHEN ls_github-version = ls_project-version
                                            THEN |{ COND string( WHEN lv_blocked IS INITIAL THEN `@5B@` ELSE `@5D@` ) } up to date{ lv_blocked }|
                                          ELSE |@5D@ update available{ lv_blocked }| )
                      last_run  = |{ lv_date+6(2) }.{ lv_date+4(2) }.{ lv_date(4) } { lv_time(2) }:{ lv_time+2(2) } | &&
                                  |{ COND string( WHEN ls_project-last_mode = 'UNINSTALL' THEN `Uninstall` ELSE `Install` ) }: | &&
                                  |{ COND string( WHEN ls_project-last_verdict = 'R' THEN `errors`
                                                  WHEN ls_project-last_verdict = 'Y' THEN `steps open`
                                                  WHEN ls_project-last_warnings > 0 THEN `warnings` ELSE `fine` ) }| )
      TO gt_proj_rows.
    ENDLOOP.
  ENDMETHOD.


  METHOD on_project_click.
    gv_proj_row = row.
    " PAI of the selection screen: screen_check fills the screen, or shows the last run's result
    cl_gui_cfw=>set_new_ok_code( COND #( WHEN column = 'LAST_RUN' THEN 'KITPRS' ELSE 'KITPRJ' ) ).
  ENDMETHOD.


  METHOD on_project_link.
    gv_proj_row = row.
    cl_gui_cfw=>set_new_ok_code( COND #( WHEN column = 'LAST_RUN' THEN 'KITPRS' ELSE 'KITPRJ' ) ).
  ENDMETHOD.


  METHOD fill_project.
    CHECK i_row > 0 AND i_row <= lines( gt_projects ).
    DATA(ls_project) = gt_projects[ i_row ].
    " the screen as after a Load of this project, with the settings of its last installation: the
    " previous project's values go (as on a URL change), the user starts a test run or F8
    CLEAR: gv_desc_url, gv_desc_dest, gv_repo_key, p_tplac, p_tplnac, p_fac, p_facnac, p_role, p_rolds, p_bcat,
           s_pref[], gt_repo_state.
    zcl_aik_descriptor=>load( i_url = `` i_json = `` ).
    p_url    = ls_project-repo_url.
    p_gitdst = ls_project-git_dest.
    p_all    = ls_project-root_package.
    p_inst   = abap_true.
    p_uninst = abap_false.
    p_test   = abap_true.
    p_safe   = abap_false.
    p_full   = abap_false.
    p_lpdev  = xsdbool( ls_project-stage <> 'BAS' AND ls_project-stage <> 'USR' ).
    p_lpbas  = xsdbool( ls_project-stage = 'BAS' ).
    p_lpusr  = xsdbool( ls_project-stage = 'USR' ).
    " the request of the last installation only while it is still open
    CLEAR p_trkorr.
    IF ls_project-trkorr IS NOT INITIAL.
      SELECT SINGLE trkorr FROM e070
        WHERE trkorr = @ls_project-trkorr AND ( trstatus = 'D' OR trstatus = 'L' )
        INTO @p_trkorr.
    ENDIF.
    gv_fill_repos = translate( val = ls_project-repos from = `-` to = ` ` ).
    gv_load = abap_true.
    MESSAGE |Settings of the last installation of { ls_project-repo_url } on the screen - start a test run, then F8| TYPE 'S'.
  ENDMETHOD.


  METHOD screen_last_run.
    " every PBO (Enter refreshes): the newest run in this client - running or finished, its verdict, the
    " background job: after "Background" the way to the result
    DATA lt_runs TYPE STANDARD TABLE OF zcl_aik_run_log=>ty_run WITH EMPTY KEY.
    SELECT run_id, run_mode, test_run, started_at, finished_at, verdict, run_user, job_name, warnings
      FROM (zcl_aik_run_log=>c_run_tab)
      ORDER BY started_at DESCENDING
      INTO CORRESPONDING FIELDS OF TABLE @lt_runs UP TO 1 ROWS.
    DATA(ls_run) = VALUE zcl_aik_run_log=>ty_run( lt_runs[ 1 ] OPTIONAL ).
    IF lt_runs IS INITIAL.
      t_kitrun = 'Last run: none yet'.
      RETURN.
    ENDIF.
    " a blocker stopped it before any change (e.g. another run was active): say so, not "steps open"
    " (a kit update during another run showed "steps open")
    DATA(lv_blocker) = COND string( WHEN ls_run-finished_at IS NOT INITIAL AND ls_run-verdict <> 'G'
                                    THEN zcl_aik_run_log=>blocker( ls_run-run_id ) ).
    CONVERT TIME STAMP ls_run-started_at TIME ZONE sy-zonlo INTO DATE DATA(lv_date) TIME DATA(lv_time).
    t_kitrun = |{ COND string( WHEN ls_run-finished_at IS INITIAL THEN `@5D@`
                               WHEN ls_run-verdict = 'R' THEN `@5C@`
                               WHEN ls_run-verdict = 'Y' OR ls_run-warnings > 0 THEN `@5D@`
                               ELSE `@5B@` ) }| &&
               " the line holds 57 characters next to "Show result": day and minute in local
               " time, the user only when it is someone else, "background" for the kit's own job
               |Last run { lv_date+6(2) }.{ lv_date+4(2) }. { lv_time(2) }:{ lv_time+2(2) } | &&
               " user words, not the run mode of the log
               |{ SWITCH string( ls_run-run_mode WHEN 'KIT_UPDATE' THEN `Kit update`
                                                 WHEN 'UNINSTALL'  THEN `Uninstall`
                                                 ELSE `Install` ) }| &&
               |{ COND string( WHEN ls_run-run_mode = 'KIT_UPDATE' THEN ``
                               WHEN ls_run-test_run = abap_true THEN `, test` ELSE `, real` ) }| &&
               |{ COND string( WHEN ls_run-run_user <> sy-uname THEN |, { ls_run-run_user }| ) }: | &&
               |{ COND string( WHEN ls_run-finished_at IS INITIAL THEN `running (Enter)`
                               WHEN lv_blocker = 'KIT_RUNNING' THEN `blocked: another run`
                               WHEN lv_blocker = 'GIT_RESTART' THEN `exit created, run again`
                               WHEN lv_blocker IS NOT INITIAL THEN |blocked ({ lv_blocker })|
                               WHEN ls_run-verdict = 'R' THEN `errors`
                               WHEN ls_run-verdict = 'Y' THEN `steps open`
                               WHEN ls_run-warnings > 0 THEN |{ ls_run-warnings } warning(s)|
                               ELSE `fine` ) }|.
    " the job last, its name only when it fits: a long name cut off the verdict ("job ZTMP_QA_UN")
    IF ls_run-job_name IS NOT INITIAL.
      DATA(lv_job) = COND string( WHEN ls_run-job_name = sy-cprog THEN `, job` ELSE |, job { ls_run-job_name }| ).
      t_kitrun = COND #( WHEN strlen( t_kitrun ) + strlen( lv_job ) <= 57 THEN t_kitrun && lv_job
                         ELSE t_kitrun && `, job` ).
    ENDIF.
  ENDMETHOD.


  METHOD screen_plan_size.
    CLEAR: e_objects, e_new, et_names.
    DATA(lt_repos) = zcl_aik_descriptor=>gs-repositories.
    LOOP AT lt_repos INTO DATA(ls_repo).
      DATA(lr_check) = repo_box_ref( sy-tabix ).
      CHECK lr_check IS BOUND AND lr_check->* = abap_true.
      " an uninstall keeps a received namespace (REPO_NAMESPACE): not counted
      CHECK p_uninst = abap_false OR lcl_kit=>foreign_namespace( to_upper( condense( ls_repo-package ) ) ) IS INITIAL.
      screen_repo_state( EXPORTING i_package = CONV #( to_upper( condense( ls_repo-package ) ) )
                         IMPORTING e_objects = DATA(lv_objects) ).
      e_objects += lv_objects.
      IF lv_objects = 0.
        e_new += 1.
        APPEND condense( ls_repo-name ) TO et_names.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD f4_request.
    " value help of the transport organizer (SE09): the user's modifiable requests of the given types
    " with their descriptions - K/S workbench, W customizing
    DATA lv_request TYPE trkorr.
    CALL FUNCTION 'TR_F4_REQUESTS'
      EXPORTING
        iv_username             = sy-uname
        iv_trfunctions          = CONV char10( i_functions )
        iv_trstatus             = 'DL'
        iv_via_selection_screen = space
      IMPORTING
        ev_selected_request     = lv_request.
    IF lv_request IS NOT INITIAL.
      c_request = lv_request.
    ENDIF.
  ENDMETHOD.


  METHOD repo_box_ref.
    FIELD-SYMBOLS <lv_box> TYPE abap_bool.
    DATA(lv_name) = |P_R{ i_index }|.
    ASSIGN (lv_name) TO <lv_box>.
    IF sy-subrc = 0.
      r = REF #( <lv_box> ).
    ENDIF.
  ENDMETHOD.


  METHOD descriptor_read.
    " how the descriptor (and so the repositories) was read - a private repository needs a login
    " (a private repository was read without the destination field)
    DATA(lv_source) = zcl_aik_descriptor=>gv_source.
    IF zcl_aik_descriptor=>gv_error IS NOT INITIAL.
      r = `descriptor not read`.    " no "read via" after a failed read
    ELSEIF lv_source CS `(abapGit`.
      r = |descriptor read via abapGit{ COND string( WHEN p_gitdst IS NOT INITIAL THEN |, destination { p_gitdst }|
                                                    ELSE `, without login` ) }|.
    ELSEIF lv_source IS INITIAL.
      r = `descriptor not read`.
    ELSE.
      r = |descriptor read via HTTPS (public)| &&
          COND string( WHEN p_gitdst IS NOT INITIAL THEN |, destination { p_gitdst } for the pulls| ).
    ENDIF.
  ENDMETHOD.


  METHOD descriptor_missing.
    " abapGit read the repository (no login needed) and the descriptor file is not in it
    r = xsdbool( zcl_aik_descriptor=>gv_error CS `installation-descriptor.json not in ` ).
  ENDMETHOD.


  METHOD kit_screen.
    " once per screen session, dialog only; offline or without SSL a hint and the screen goes on
    " not in the kit-only run that "Update kit" submits: it found the kit outdated, the lock
    " stopped it with an error before anything was pulled - "Update kit" changed nothing, forever
    CHECK gv_kit_state IS INITIAL AND sy-batch = abap_false AND p_kitchk = abap_true
          AND p_kitonl = abap_false AND p_nodisp = abap_false.
    DATA(lo_kit) = NEW lcl_kit( ).
    lo_kit->mv_kit_quick = abap_true.
    DATA(lv_state) = lo_kit->kit_state( ).
    IF lv_state IS NOT INITIAL.
      gv_kit_state = 'O'.
      " name what is new: the version, or the branch when only the state of a version changed
      DATA(lv_new) = ``.
      LOOP AT lo_kit->mt_kit_src INTO DATA(lv_line) WHERE table_line CS 'c_version TYPE string VALUE `'.
        lv_new = segment( val = CONV string( lv_line ) index = 2 sep = '`' ).
        EXIT.
      ENDLOOP.
      zcl_aik_descriptor=>split_raw_url( EXPORTING i_url    = lo_kit->kit_src_url( )
                                         IMPORTING e_branch = DATA(lv_branch) ).
      t_kitnew = |@AH@ GitHub{ COND string( WHEN lv_branch IS NOT INITIAL AND lv_branch <> `main` THEN | ({ lv_branch })| ) }: | &&
                 COND string( WHEN lv_new IS NOT INITIAL AND lv_new <> c_version THEN |{ lv_new } - update first|
                              ELSE `changed - update first` ).
    ELSEIF lo_kit->mv_kit_error IS NOT INITIAL.
      gv_kit_state = 'E'.
      " the line is short: the full technical reason goes to the status bar
      t_kitnew = |@0S@ GitHub: not checked - see status bar|.
      b_kitupd = '@2L@Update kit anyway'.
      gv_kit_reason = |Kit version not checked: { lcl_kit=>github_error( lo_kit->mv_kit_error ) }|.
    ELSE.
      gv_kit_state = 'C'.
      t_kitnew = '@01@ GitHub: up to date'.
    ENDIF.
  ENDMETHOD.


  METHOD log_tables_version.
    SELECT tabname, as4date, as4time FROM dd02l
      WHERE ( tabname = @zcl_aik_run_log=>c_run_tab OR tabname = @zcl_aik_run_log=>c_item_tab ) AND as4local = 'A'
      ORDER BY tabname
      INTO TABLE @DATA(lt_tables).
    r = REDUCE string( INIT s = `` FOR ls_table IN lt_tables
                       NEXT s = |{ s }{ ls_table-tabname } { ls_table-as4date } { ls_table-as4time };| ).
  ENDMETHOD.


  METHOD restart_check.
    DATA lv_old_version TYPE string.
    DATA lr_row  TYPE REF TO data.
    DATA ls_x030l TYPE x030l.
    IMPORT old_version = lv_old_version FROM MEMORY ID c_restart_memory.
    CHECK sy-subrc = 0.
    LOOP AT VALUE string_table( ( |{ zcl_aik_run_log=>c_run_tab }| ) ( |{ zcl_aik_run_log=>c_item_tab }| ) ) INTO DATA(lv_table).
      TRY.
          CREATE DATA lr_row TYPE (lv_table).
        CATCH cx_sy_create_data_error.
          CONTINUE.
      ENDTRY.
      ASSIGN lr_row->* TO FIELD-SYMBOL(<ls_row>).
      CALL FUNCTION 'DDIF_NAMETAB_GET'
        EXPORTING
          tabname   = CONV ddobjname( lv_table )
        IMPORTING
          x030l_wa  = ls_x030l
        EXCEPTIONS
          not_found = 1
          OTHERS    = 2.
      CHECK sy-subrc = 0 AND CONV i( ls_x030l-tablen ) <> cl_abap_typedescr=>describe_by_data( <ls_row> )->length.
      FREE MEMORY ID c_restart_memory.
      MESSAGE |Kit updated from { lv_old_version } to { c_version }. Its run log tables changed: please start { sy-repid } again| TYPE 'I'.
      LEAVE PROGRAM.
    ENDLOOP.
  ENDMETHOD.


  METHOD kit_update_restart.
    " the same as a run with KIT_UPDATE only (P_KITONL): the kit's packages are pulled (no request,
    " local), then the report starts again - the new version builds the screen
    DATA lt_issues TYPE tt_issue.
    DATA lt_before TYPE tt_d_line.
    DATA lt_after  TYPE tt_d_line.
    DATA(lv_prog) = CONV progname( sy-repid ).
    READ REPORT lv_prog INTO lt_before.
    DATA(lv_tables_before) = log_tables_version( ).
    " no result of an earlier run: a kit-only run that stops before its end leaves none
    FREE MEMORY ID c_memory.
    SUBMIT (sy-repid) WITH p_kitonl = abap_true
                      WITH p_test   = abap_false
                      WITH p_safe   = abap_true
                      WITH p_full   = abap_false
                      WITH p_nodisp = abap_true
                      AND RETURN.
    IMPORT issues = lt_issues FROM MEMORY ID c_memory.
    DATA(ls_summary) = VALUE ty_issue( lt_issues[ category = 'SUMMARY' ] OPTIONAL ).
    " the pull changed the run log tables: this session, also after a restart by SUBMIT, holds the old
    " ones and would dump. Whatever the result was: say it and end, the next start has a new session
    IF log_tables_version( ) <> lv_tables_before.
      MESSAGE |{ COND string( WHEN ls_summary IS INITIAL OR ls_summary-status = c_red
                              THEN |Kit update with errors, see "Show result"| ELSE `Kit updated` ) }. | &&
              |Its run log tables changed: please start { sy-repid } again| TYPE 'I'.
      LEAVE PROGRAM.
    ENDIF.
    IF ls_summary IS INITIAL OR ls_summary-status = c_red.
      " the screen stays locked; the way by hand first, the status bar may cut the reason
      MESSAGE |Kit not updated - by hand: abapGit, repository of package { p_kitpkg }, Pull. Reason: | &&
              |{ COND string( WHEN ls_summary IS INITIAL THEN `no result` ELSE CONV string( ls_summary-info ) ) } (run log ZAIK_RUN)|
              TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    " a message every time: updated and restarted, or nothing changed
    READ REPORT lv_prog INTO lt_after.
    IF lt_after = lt_before.
      MESSAGE |Kit is already up to date: the pull changed nothing in { lv_prog } (version { c_version })| TYPE 'S'.
      gv_kit_state = 'C'.    " the screen unlocks: GitHub had sent an older cached file
      t_kitnew = '@01@ GitHub: up to date (pulled)'.
      RETURN.
    ENDIF.
    EXPORT old_version = c_version TO MEMORY ID c_restart_memory.
    " the project fields stay: a private repository needs its destination again to load
    SUBMIT (sy-repid) VIA SELECTION-SCREEN WITH p_url = p_url WITH p_all = p_all
                                           WITH p_gitdst = p_gitdst WITH p_trkorr = p_trkorr.
  ENDMETHOD.


  METHOD screen_ready.
    " the descriptor of the URL on the screen was read (Load or Enter) with the current destination
    r = xsdbool( gv_load = abap_true AND gv_desc_url = p_url AND gv_desc_dest = p_gitdst AND p_url IS NOT INITIAL
                 AND zcl_aik_descriptor=>gv_error IS INITIAL ).
  ENDMETHOD.


  METHOD role_request_problem.
    " the Basis steps create, change or delete the role P_ROLE (PFCG, client customizing, no package):
    " when the client records customizing changes (T000-CCCORACTIV 1), they need a modifiable
    " customizing request P_RLTRK - otherwise the transport landscape would not get the same roles.
    " A client without automatic recording needs none (an entered request is still used)
    CHECK p_lpdev = abap_false AND p_role IS NOT INITIAL.
    IF p_rltrk IS INITIAL.
      SELECT SINGLE cccoractiv FROM t000 WHERE mandt = @sy-mandt INTO @DATA(lv_recording).
      IF lv_recording = '1'.
        r = |Client { sy-mandt } records customizing changes: enter a customizing request for role { p_role } | &&
            |(field "Customizing request for roles")|.
      ENDIF.
      RETURN.
    ENDIF.
    SELECT SINGLE trfunction, trstatus FROM e070 WHERE trkorr = @p_rltrk INTO @DATA(ls_request).
    IF sy-subrc <> 0.
      r = |Customizing request for roles { p_rltrk } does not exist|.
    ELSEIF ls_request-trfunction <> 'W'.
      r = |Request { p_rltrk } is no customizing request (type { ls_request-trfunction }) - roles need one|.
    ELSEIF ls_request-trstatus <> 'D' AND ls_request-trstatus <> 'L'.
      r = |Customizing request { p_rltrk } is not modifiable (status { ls_request-trstatus })|.
    ENDIF.
  ENDMETHOD.


  METHOD screen_repo_state.
    " state of a repository for the uninstall screen: package there, objects in its tree (without
    " packages and without objects already deleted in an open request) - as the uninstall counts
    CLEAR: e_exists, e_objects.
    SELECT SINGLE @abap_true FROM tdevc WHERE devclass = @i_package INTO @e_exists.
    CHECK e_exists = abap_true.
    DATA lr_tree TYPE RANGE OF devclass.
    DATA lt_tree TYPE STANDARD TABLE OF devclass WITH EMPTY KEY.
    lt_tree = VALUE #( ( i_package ) ).
    DATA(lv_index) = 1.
    WHILE lv_index <= lines( lt_tree ).
      DATA(lv_parent) = lt_tree[ lv_index ].
      SELECT devclass FROM tdevc WHERE parentcl = @lv_parent INTO TABLE @DATA(lt_sub).
      APPEND LINES OF lt_sub TO lt_tree.
      lv_index += 1.
    ENDWHILE.
    lr_tree = VALUE #( FOR lv_pkg IN lt_tree ( sign = 'I' option = 'EQ' low = lv_pkg ) ).
    SELECT COUNT(*) FROM tadir
      WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_tree AND delflag = @space
      INTO @e_objects.
  ENDMETHOD.


  METHOD confirm_uninstall.
    " what goes, in the user's words; the default answer is Cancel
    DATA lt_names TYPE string_table.
    DATA lv_answer TYPE c LENGTH 1.
    DATA(lt_repos) = zcl_aik_descriptor=>gs-repositories.
    DO 8 TIMES.
      DATA(lv_index) = sy-index.
      DATA(lv_check_name) = |P_R{ lv_index }|.
      ASSIGN (lv_check_name) TO FIELD-SYMBOL(<lv_check>).
      IF <lv_check> IS ASSIGNED AND <lv_check> = abap_true AND lv_index <= lines( lt_repos ).
        APPEND condense( lt_repos[ lv_index ]-name ) TO lt_names.
      ENDIF.
      UNASSIGN <lv_check>.
    ENDDO.
    screen_plan_size( IMPORTING e_objects = DATA(lv_objects) ).
    DATA(lv_question) = |Uninstall { COND string( WHEN lt_names IS INITIAL THEN `the selected repositories`
                                                  ELSE concat_lines_of( table = lt_names sep = `, ` ) ) }? | &&
                        |Deletes their { lv_objects } objects with all data, scheduled jobs, application logs and Fiori content| &&
                        COND string( WHEN p_lpdev = abap_false THEN ` incl. role` ) &&
                        COND string( WHEN p_unref = abap_true AND zcl_aik_descriptor=>gs-references IS NOT INITIAL
                                     THEN `; if the whole project goes, also referenced projects no other uses` ) &&
                        COND string( WHEN p_trkorr IS NOT INITIAL THEN |; recorded in request { p_trkorr }| ) &&
                        |. Not reversible.| &&
                        COND string( WHEN p_full = abap_false
                                     THEN ` With "Run safe steps" each CRITICAL step waits for a click in the result list.` ).
    CALL FUNCTION 'POPUP_TO_CONFIRM'
      EXPORTING
        titlebar              = 'Uninstall'
        text_question         = lv_question
        text_button_1         = 'Uninstall'
        icon_button_1         = 'ICON_DELETE'
        text_button_2         = 'Cancel'
        icon_button_2         = 'ICON_CANCEL'
        default_button        = '2'
        display_cancel_button = abap_false
      IMPORTING
        answer                = lv_answer
      EXCEPTIONS
        OTHERS                = 1.
    IF sy-subrc <> 0 OR lv_answer <> '1'.
      MESSAGE `Uninstall cancelled - nothing was changed` TYPE 'E'.
    ENDIF.
  ENDMETHOD.


  METHOD show_help.
    " F1 on a field: what happens, whether it is critical, reversible, transported
    DATA lv_what       TYPE string.
    DATA lv_critical   TYPE string VALUE `No.`.
    DATA lv_reversible TYPE string VALUE `Nothing to undo: the setting itself changes nothing.`.
    DATA lv_transport  TYPE string VALUE `Not applicable.`.
    CASE i_field.
      WHEN 'P_INST'.
        lv_what = `Checks the installation against the installation descriptor and the GitHub repositories, then ` &&
                  `installs what is missing, updates what differs (pull) and repairs what partial pulls left ` &&
                  `behind. An installation is a repair of an empty system. The repositories are the check ` &&
                  `boxes above (after Load); a real run executes the SAFE steps.`.
        lv_critical = `The mode itself no. CRITICAL steps (column RISK) run only with "Run all steps" (P_FULL) or a click on the row.`.
        lv_reversible = `Per step - in the details of each step of the result.`.
        lv_transport = `Changes to the project's objects and packages are recorded in the request (field "Record ` &&
                       `changes in request"); some are not (local kit tools, abapGit registration, business catalog, ` &&
                       `gateway cache) - in the details of each step.`.
      WHEN 'P_UNINST'.
        lv_what = `Removes the selected repositories in reverse order: launchpad content first, then all ` &&
                  `objects including table data (abapGit purge), the empty packages and the abapGit ` &&
                  `registration. The launchpad and SU24 content of the installation descriptor is deleted first ` &&
                  `- in the dialog by default up to the last Fiori level (role and assignment too; choose a lower ` &&
                  `step if you may not change roles). The root package stays. In uninstall mode the screen ` &&
                  `shows per repository whether it is installed (its package exists); the installed ones ` &&
                  `are selected. A real uninstall in the dialog asks for confirmation once. A package another abapGit ` &&
                  `repository holds (REPO_FOREIGN) or in a namespace the system only receives (REPO_NAMESPACE) ` &&
                  `always stays.`.
        lv_critical = `Yes: every uninstall step is CRITICAL and runs only with "Run all steps" (P_FULL) or a click on ` &&
                      `the row; objects other repositories still use (UNINST_USED) only with S_GO naming it.`.
        lv_reversible = `Only by a new installation (table data is lost).`.
        lv_transport = `The deletions are recorded in the request - a transport deletes them in the follow-on ` &&
                       `systems as well. The abapGit registration is local.`.
      WHEN 'P_URL'.
        lv_what = `Entry repository on GitHub. The kit reads installer/installation-descriptor.json on branch main (or P_BRANCH) via HTTPS ` &&
                  `(raw.githubusercontent.com, SSL setup as for abapGit; otherwise through abapGit). The descriptor ` &&
                  `names the package structure with language versions, repositories, references, ` &&
                  `launchpad catalogs, apps and job catalogs - the kit contains no project-specific values. ` &&
                  `Reading changes nothing. A single app without Git: report ZFAD_APP_DEPLOYER.`.
      WHEN 'P_ALL'.
        lv_what = `Root package of the installation: the packages of the repositories hang below it. You choose ` &&
                  `it for a new installation (F4); a re-run, repair or uninstall proposes the first package above the ` &&
                  `project's own packages (those the descriptor names). The descriptor names no root. The kit never creates or changes it; it ` &&
                  `must exist and may not be local ($) when a request is set; for an installation it may not be held ` &&
                  `in abapGit for another repository, nor one abapGit cannot answer for (REPO_FOREIGN); in every mode it may ` &&
                  `not be or lie below a package of the project (ROOT_IN_DESC). ` &&
                  `An installed project below another ` &&
                  `root is reported (warning ROOT_PARENTS); moving its packages (PKG_REPARENT) is CRITICAL and needs ` &&
                  `a go. The packages of the descriptor are created below it; the leftover checks also look at ` &&
                  `objects with the project's names elsewhere (S_ROOT, S_PREF). Create it beforehand ` &&
                  `with the ABAP language version the descriptor names (rootLanguageVersion, default ABAP for Cloud ` &&
                  `Development). Template packages (P_TPLAC, P_TPLNAC) are optional: empty, the packages take ` &&
                  `software component and transport layer from the root package.`.
      WHEN 'P_TRKORR'.
        lv_what = `Request in which the kit records every change (packages, pulls, activation, launchpad, SU24), ` &&
                  `so that a transport landscape receives the same state. Needed for a real run when a ` &&
                  `package of the project tree records changes; a local root package needs none. A local root with a ` &&
                  `project package that records changes below it cannot run either way (NO_REQUEST without, ROOT_LOCAL with a ` &&
                  `request): move or delete that package first (SE21).`.
        lv_transport = `Yes - this is the request that is transported.`.
      WHEN 'P_TEST'.
        lv_what = `Test run: the kit checks everything and shows for every step what it would do (status ` &&
                  `TESTED). Nothing is changed except the run log (ZAIK_RUN, ZAIK_RUN_ITEM). Default of the execution mode. Afterwards: run again with "Run ` &&
                  `safe steps" or "Run all steps", or click single steps (column Action (click)) in the result.`.
      WHEN 'S_REPO'.
        lv_what = `Repositories and references (names from the installation descriptor) for runs without dialog (SUBMIT, ` &&
                  `background). Empty: install = the required repositories, uninstall = all. Install: required ` &&
                  `repositories and the repositories a selected one depends on are always included. Uninstall: ` &&
                  `the named ones plus every repository that depends on one of them. In dialog ` &&
                  `the check boxes instead.`.
      WHEN 'P_SAFE'.
        lv_what = `Real run of the SAFE steps (official APIs; recorded in the request where SAP records them) in rounds until nothing ` &&
                  `is left - one run installs everything. CRITICAL steps (column RISK) stay open with GO NEEDED ` &&
                  `and run with a click on the row (dialog) or S_GO (without dialog).`.
        lv_reversible = `Per step - in the details of each step.`.
        lv_transport = `Changes to the project's objects and packages, in the request; what is not recorded: the details of each step.`.
      WHEN 'S_GO'.
        lv_what = `Runs without dialog: CRITICAL categories (column RISK, e.g. UNINST_OBJ, LANG_DASH; patterns ` &&
                  `like UNINST_* allowed) that may run. Critical steps change tables directly where SAP has no ` &&
                  `API, delete data or uninstall; without a go they stay open with GO NEEDED. Read column ` &&
                  `EXPLAIN in a test run first. In dialog: "Run all steps" (P_FULL) or a click on the row.`.
        lv_critical = `Yes - this field is the go.`.
        lv_reversible = `Per category - in the details of each step.`.
        lv_transport = `Per category - in the details of each step.`.
      WHEN 'P_NODISP'.
        lv_what = `No result list and no popups (for a SUBMIT from another program): the findings go to memory ID ` &&
                  `ZAIK_INSTALL_AND_REPAIR and to the run log ZAIK_RUN / ZAIK_RUN_ITEM (if it exists).`.
      WHEN 'P_TPLAC' OR 'P_TPLNAC'.
        lv_what = `Optional: package whose software component and transport layer the packages of this ` &&
                  `language version get (PKG_ATTR, package API). Empty (usual): new packages take them from the ` &&
                  `root package; Standard ABAP packages get component HOME if the root's component allows ABAP ` &&
                  `Cloud only. An installation descriptor may propose it (key templates, optional).`.
        lv_reversible = `Package attributes: in SE21/ADT.`.
        lv_transport = `Package changes are recorded in the request (R3TR DEVC).`.
      WHEN 'P_FAC' OR 'P_FACNAC'.
        lv_what = `Package for Fiori and authorization content, which is not part of a repository (service ` &&
                  `groups, SU22 values, technical catalogs, launchpad apps): the kit moves such objects there ` &&
                  `(FIORI_AUTH) and creates the launchpad content there. Default from the installation ` &&
                  `descriptor (key fioriAuthContent; the earlier key manualContent is still read). ` &&
                  `The Standard ABAP package receives the catalogs and the launchpad apps. Both packages lie below the ` &&
                  `root package (P_ALL): the root itself or a package above it stops the run (ROOT_IN_DESC); an ` &&
                  `uninstall of the whole project deletes them - only those it is given (the kit does not store them: ` &&
                  `give an uninstall the same values as the installation).`.
        lv_reversible = `Moved objects: move them back.`.
        lv_transport = `Moves and new content are recorded in the request.`.
      WHEN 'S_ROOT'.
        lv_what = `Packages (with subpackages) whose objects are checked; empty = the root package.`.
      WHEN 'S_PREF'.
        lv_what = `Names of the project's objects, to find them outside the package tree (objects without ` &&
                  `package, sources without TADIR entry, locks in other requests). Empty (usual): the names of ` &&
                  `all objects in the registered repositories (abapGit file list), read again every round. ` &&
                  `Patterns (e.g. ZMYPROJ*) only to override.`.
      WHEN 'P_LPDEV'.
        lv_what = `Fiori apps of the installation descriptor, step Developer of the app deployer only: technical ` &&
                  `catalog, launchpad app and SU24 values (P_FACNAC, P_TRKORR). Role, business catalog and user ` &&
                  `assignment are left to the role administration.`.
        lv_transport = `In the request P_TRKORR.`.
      WHEN 'P_LPBAS' OR 'P_LPUSR'.
        lv_what = `Fiori apps of the installation descriptor up to level Basis (P_LPBAS) or My user (P_LPUSR) of ` &&
                  `the app deployer, for all apps: after step Developer it creates or extends the role P_ROLE ` &&
                  `(proposal launchpad.role, description launchpad.roleDescription) with the technical catalog(s), ` &&
                  `the job catalogs (key jobCatalogs) and the SU24 authorizations of both, generates the ` &&
                  `profile, fills the business catalog P_BCAT ` &&
                  `(customizing of this client); P_LPUSR also assigns the role to P_USER. Uninstall: removes the ` &&
                  `assignment and the references of the apps in the business catalog, deletes the role if the ` &&
                  `deployer created it (else removes the project's entries from its menu).`.
        lv_critical = `Changes authorizations of users.`.
        lv_reversible = `In PFCG/SU01 and the Launchpad Content Manager.`.
        lv_transport = `Role: in the customizing request P_RLTRK (field "Customizing request for roles", required ` &&
                       `when the client records customizing changes). Business catalog: NOT transported, local in this ` &&
                       `client (repeat in every client).`.
      WHEN 'P_RLTRK'.
        lv_what = `Customizing request for the role P_ROLE of the steps Basis and My user: creating, changing and ` &&
                  `deleting the role (PFCG, client customizing without package) is recorded in it. Required for a real ` &&
                  `run when the client records customizing changes (SCC4); must be a modifiable customizing request. ` &&
                  `The business catalog P_BCAT is not recorded - it stays local in this client.`.
        lv_transport = `Yes - this request transports the role.`.
      WHEN 'P_USER'.
        lv_what = `User whose authorizations for the apps and job catalogs are checked (APP_AUTH, read only) and who gets the role ` &&
                  `with the Basis steps.`.
      WHEN 'P_ROLE'.
        lv_what = `Role of the Basis steps (proposal of the installation descriptor), no package. Empty = no role ` &&
                  `and no assignment. An existing role is extended (authorizations merged) and assigned; it is only ` &&
                  `deleted if the deployer created it. SAP roles (SAP_*) are never changed. Description: ` &&
                  `P_ROLDS (proposal: launchpad.roleDescription).`.
      WHEN 'P_BCAT'.
        lv_what = `Business catalog of the Basis steps (proposal of the installation descriptor), customizing of ` &&
                  `this client: no package, no request. Empty = no business catalog step.`.
      WHEN 'P_TARGET'.
        lv_what = `Package for objects without valid package (NO_PACKAGE); empty = no repair offered.`.
        lv_reversible = `Assign the objects back.`.
        lv_transport = `Not recorded by the kit.`.
      WHEN 'P_LANGV'.
        lv_what = `ABAP language version for objects with version '-' (LANG_DASH): 5 = ABAP for Cloud ` &&
                  `Development, blank = Standard ABAP.`.
        lv_critical = `The repair is CRITICAL (direct table change) and runs only with a go.`.
      WHEN 'P_WL'.
        lv_what = `Tool: puts the CDS/RAP objects of the installation into the inactive worklist, so that one ` &&
                  `mass activation activates them (e.g. views with errors that are not inactive).`.
        lv_reversible = `Remove them from the worklist.`.
        lv_transport = `Local only; the activation is recorded in a request.`.
      WHEN 'P_GITDST'.
        lv_what = `Only for private repositories: name of an SM59 destination of type G (HTTP connection to ` &&
                  `external server) - host github.com, port 443, SSL active (certificate ANONYM), basic ` &&
                  `authentication with your GitHub user and a token with read access to the repositories of ` &&
                  `the descriptor (fine-grained, read-only, with an expiry date) as password. The kit tests ` &&
                  `the destination (GIT_DEST) and makes abapGit use it for the repositories of the ` &&
                  `descriptor only: its user exit ZCL_ABAPGIT_USER_EXIT, created in $TMP if there is none ` &&
                  `(GIT_EXIT), holds no token and no destination - the run passes the destination name and ` &&
                  `the repository URLs in its ABAP memory (ID ZAIK_GIT_LOGIN; the token stays in SM59), so ` &&
                  `other users and sessions are not affected. The memory ID is not cleared ` &&
                  `at the end: a program calling the kit with SUBMIT AND RETURN keeps the routing for its own ` &&
                  `later abapGit calls to these repositories in the same session. An own exit: ` &&
                  `IMPORT destination = lv_dest repos = lt_repos FROM MEMORY ID 'ZAIK_GIT_LOGIN' in ` &&
                  `CREATE_HTTP_CLIENT. Public repositories need no destination.`.
        lv_critical = `No. The token stays in the SAP secure store of the destination (SM59), as for any ` &&
                      `destination - the kit does not read it back, show it or put it into a variant. The exit routes only the session of a ` &&
                      `kit run that passes a destination (and its SUBMIT AND RETURN caller); for everybody else ` &&
                      `abapGit works as without it.`.
        lv_reversible = `Yes: delete the class ZCL_ABAPGIT_USER_EXIT (SE24) and the destination (SM59).`.
        lv_transport = `Not transported: the exit is local ($TMP), destinations are maintained per system.`.
      WHEN 'P_UNREF'.
        lv_what = `Uninstall only, whole project: also uninstalls the projects the installation descriptor ` &&
                  `references (references[]), each by its own run of the kit after this project is gone - only when ` &&
                  `no other installed project names its entry repository in its repositories or references ` &&
                  `(installed: in the run log and a repository package of its descriptor exists, also after a ` &&
                  `partial uninstall; a descriptor that cannot be read, e.g. of a private project, counts as naming ` &&
                  `it while that project is in the installed projects). A reference stays (row UNINST_REFKEPT) ` &&
                  `when it is used elsewhere, its descriptor says uninstallable false, or the user lacks S_DEVELOP ` &&
                  `for its root package. The test run plans it (row UNINST_REF). Default off: references stay installed.`.
        lv_critical = `Yes - UNINST_REF is CRITICAL: the go runs every uninstall step of the other project.`.
        lv_reversible = `Only by a new installation of the referenced project.`.
        lv_transport = `Its deletions are recorded in P_TRKORR, like this project's; role changes in P_RLTRK.`.
      WHEN 'P_FULL'.
        lv_what = `Run all steps in one run, without questions: the SAFE steps and every CRITICAL ` &&
                  `category of the chosen mode, except UNINST_USED and RELEASE_OBJ (they need S_GO naming them). Uninstall: deletes the selected ` &&
                  `repositories with their data in one go. Start a test run first to see what will happen.`.
        lv_critical = `Yes - this is the explicit go for the CRITICAL steps (Risk and details of the step), except UNINST_USED ` &&
                      `and RELEASE_OBJ.`.
        lv_reversible = `Per step, see EXPLAIN; an uninstall only by a new installation.`.
        lv_transport = `Changes to the project's objects and packages in P_TRKORR; what is not recorded: the details of each step.`.
      WHEN 'P_REPOS'.
        lv_what = `Repositories of the installation descriptor (read when the entry repository is entered). ` &&
                  `Install: the required ones always, optional ones by choice, plus what they depend on. ` &&
                  `Uninstall: the checked ones (the installed ones by default) plus what depends on them. ` &&
                  `Without dialog: S_REPO.`.
        lv_reversible = `Install: uninstall; uninstall: new installation.`.
        lv_transport = `Changes to the project's objects and packages in P_TRKORR; what is not recorded: the details of each step.`.
      WHEN 'P_INIT'.
        lv_what = `Real installation: after the pulls and before the checks, the kit runs the init class each ` &&
                  `repository of this run names in the installation descriptor (key initClass) - a class of that ` &&
                  `repository that implements IF_OO_ADT_CLASSRUN (runnable with F9 in ADT, or from a report). What it ` &&
                  `does (e.g. start a translation, set up test data) is the repository's business; its output and ` &&
                  `errors go into the result (REPO_INITCLASS). A test run lists the classes that would run. Off: ` &&
                  `no init class runs. It runs when the run installs, pulls or takes over its repository, or when it ` &&
                  `has not run successfully since the repository last changed; S_GO REPO_INITCLASS runs it anyway. A class must be safe to run again.`.
        lv_critical = `Yes - REPO_INITCLASS is CRITICAL: code of the repository with your user. It runs with ` &&
                      `"Run all steps" or a click on its row; "Run safe steps" waits for your go. The test run names ` &&
                      `every class first.`.
        lv_reversible = `Depends on the class; an uninstall does not undo what it did outside the project's objects.`.
        lv_transport = `Depends on the class: the kit commits after each class; what it records is its own business.`.
      WHEN 'P_VERIFY'.
        lv_what = `After a real installation: ABAP Unit tests (risk level harmless) and ATC with the system ` &&
                  `default check variant (VERIFY_UNIT for every installed repository, VERIFY_ATC for the ` &&
                  `selected ones). Failed tests ` &&
                  `are errors, priority 1 findings warnings. Takes a few minutes per repository.`.
        lv_critical = `No - it only reads and checks; the ATC result is also kept in the ATC result list.`.
        lv_reversible = `Nothing to reverse.`.
        lv_transport = `Nothing is recorded.`.
      WHEN OTHERS.
        RETURN.
    ENDCASE.
    DATA(lv_html) =
      |<html><body style="font-family:Arial,sans-serif;font-size:10pt">| &&
      |<p><b>What happens:</b> { escape( val = lv_what format = cl_abap_format=>e_html_text ) }</p>| &&
      |<p><b>Critical:</b> { escape( val = lv_critical format = cl_abap_format=>e_html_text ) }</p>| &&
      |<p><b>Reversible:</b> { escape( val = lv_reversible format = cl_abap_format=>e_html_text ) }</p>| &&
      |<p><b>Transported:</b> { escape( val = lv_transport format = cl_abap_format=>e_html_text ) }</p>| &&
      |</body></html>|.
    cl_abap_browser=>show_html( title       = CONV #( i_field )
                                html_string = lv_html
                                size        = cl_abap_browser=>small ).
  ENDMETHOD.


  METHOD run.
    DATA lt_history TYPE tt_issue.
    DATA lv_last_signature TYPE string.
    DATA(lv_dialog) = xsdbool( sy-batch = abap_false AND p_nodisp = abap_false ).
    GET TIME STAMP FIELD mv_started.
    " load the kit's classes before KIT_UPDATE pulls new versions of them: the run goes on with the
    " loaded versions (a class loaded first after the pull may no longer fit this report)
    zcl_aik_descriptor=>raw_url( p_url ).
    zcl_aik_abapgit=>release_of_year( sy-saprl ).
    " inventory before anything happens - also for a run that stops early (blocker, restart)
    mv_obj_start = count_objects( ).
    " run log head right away: a run that dumps still leaves its record
    save( i_running = abap_true ).

    " one run at a time per system, test runs included (they read a state the other run changes)
    DATA(lv_holder) = lock_run( ).
    " a child run (P_PARENT, e.g. REF_PROJECT) runs inside its parent, which holds the lock: a
    " SUBMIT starts its own SAP LUW, so the lock server sees another owner of the same user. The parent
    " must be open in the run log and started by this user - then this run is part of it
    IF lv_holder = |user { sy-uname }| AND p_parent IS NOT INITIAL.
      DATA lt_parent TYPE STANDARD TABLE OF zcl_aik_run_log=>ty_run WITH EMPTY KEY.
      SELECT run_id FROM (zcl_aik_run_log=>c_run_tab)
        WHERE run_id = @p_parent AND run_user = @sy-uname AND finished_at IS INITIAL
        INTO CORRESPONDING FIELDS OF TABLE @lt_parent.
      IF lt_parent IS NOT INITIAL.
        CLEAR lv_holder.
      ENDIF.
    ENDIF.
    IF lv_holder IS NOT INITIAL.
      " a job that died without releasing the lock (system restart): named, nothing removed
      DATA(lv_dead_holder) = stale_holder( ).
      add( i_prio = 0 i_kind = c_install i_category = 'KIT_RUNNING' i_object = 'PROG' i_name = CONV #( c_kit )
           i_info = COND #( WHEN lv_dead_holder IS NOT INITIAL
                            THEN |The lock of { c_kit } is held ({ lv_holder }), but { lv_dead_holder } - | &&
                                 |probably ended by a system restart. Nothing checked or changed. Check the job in | &&
                                 |SM37 ("Check status"), delete the lock in SM12 (table RSTABLE, argument { c_kit }; needs S_ENQUE), start again|
                            ELSE |Another run of { c_kit } is active ({ lv_holder }): two runs at once disturb each other - | &&
                                 |nothing checked or changed; start again when it has ended (SM37 job; SM12: table RSTABLE, argument { c_kit })| ) ).
      add_summary( ).
      save( ).
      IF p_nodisp = abap_false.
        display( ).
      ENDIF.
      RETURN.
    ENDIF.
    " the lock is ours, so no other run is active: a run log head without end time belongs to a run
    " a dump or a cancel ended - marked as stopped, with a row that says so
    DATA(lv_stale) = zcl_aik_run_log=>close_stale( i_keep = mv_run_id i_parent = p_parent ).
    IF lv_stale > 0.
      " a hint, not "fine": the user sees that this run completes a stopped one
      add( i_kind = c_install i_category = 'RUN_STALE' i_object = 'TABL' i_name = 'ZAIK_RUN'
           i_info = |{ lv_stale } earlier run(s) stopped before the end (dialog time limit, dump or cancel) - this | &&
                    `run completes what it left; the run log ZAIK_RUN marks it as stopped (ST22 for a dump)` ).
    ENDIF.

    " only the kit's own package (P_KITONL): no project, no descriptor
    IF p_kitonl = abap_true.
      mv_safe = abap_true.
      find_kit( ).
      IF p_test = abap_false.
        mv_executed = abap_true.
      ENDIF.
      LOOP AT mt_issues ASSIGNING FIELD-SYMBOL(<ls_kit>) WHERE action IS NOT INITIAL.
        fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_kit> ).
      ENDLOOP.
      add_summary( ).
      save( ).
      IF p_nodisp = abap_false.
        display( ).
      ENDIF.
      RETURN.
    ENDIF.

    " execution mode: P_SAFE runs the SAFE steps (no step popup), P_FULL is the go for every
    " CRITICAL category as well - "run all steps"; P_TEST changes nothing
    mv_safe = xsdbool( p_safe = abap_true OR p_full = abap_true ).
    mr_go = CORRESPONDING #( s_go[] ).
    IF p_full = abap_true.
      APPEND VALUE #( sign = 'I' option = 'CP' low = '*' ) TO mr_go.
    ENDIF.

    " private repositories: the descriptor is read through abapGit, which needs the destination
    " and its exit first - both before anything else. Without P_GITDST the exit routes nothing
    git_login_memory( i_dest = p_gitdst it_urls = VALUE #( ) ).
    IF p_gitdst IS NOT INITIAL.
      find_git_login( VALUE #( ( CONV #( p_url ) ) ) ).
      LOOP AT mt_issues ASSIGNING FIELD-SYMBOL(<ls_git>) WHERE category = 'GIT_EXIT' AND action IS NOT INITIAL.
        IF p_test = abap_false.
          mv_executed = abap_true.
        ENDIF.
        fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_git> ).
      ENDLOOP.
      " a missing destination, a foreign exit or an exit not yet created (test run, no go): the
      " descriptor is not readable - show why instead of NO_DESCRIPTOR
      LOOP AT mt_issues TRANSPORTING NO FIELDS WHERE category CP 'GIT_*' AND status <> c_done.
        add_summary( ).
        save( ).
        IF p_nodisp = abap_false.
          display( ).
        ENDIF.
        RETURN.
      ENDLOOP.
      " created just now: ZCL_ABAPGIT_EXIT=>GET_INSTANCE looks for the exit once per session, and creating
      " the class already went through it - this session reads the private repositories without login
      IF line_exists( mt_issues[ category = 'GIT_EXIT' status = c_done ] ).
        add( i_prio = 0 i_kind = c_install i_category = 'GIT_RESTART' i_object = 'CLAS' i_name = CONV #( c_git_exit )
             i_info = |abapGit exit created, nothing else changed: start the kit again with the same settings - | &&
                      |abapGit looks for its exit only once per session, this run cannot read private repositories| ).
        add_summary( ).
        save( ).
        IF p_nodisp = abap_false.
          display( ).
        ENDIF.
        RETURN.
      ENDIF.
    ENDIF.

    " installation descriptor: read again for every run (the screen may show an older state)
    DATA(lv_loaded) = load_pinned( ).
    " the project declares that it is not uninstalled with the kit (uninstallable false): stop
    " before anything is checked or changed (the screen does not offer it, a SUBMIT still can) -
    " also for a descriptor of local tools ($ZAIK, $ZFAD), which is no project for the run
    IF p_uninst = abap_true AND zcl_aik_descriptor=>gv_no_uninstall = abap_true.
      add( i_prio = 0 i_kind = c_uninst i_category = 'NO_UNINSTALL' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Installation descriptor { zcl_aik_descriptor=>gv_source }: uninstallable false - | &&
                    |the project is not uninstalled with the kit, nothing was changed| ).
      add_summary( ).
      save( ).
      IF p_nodisp = abap_false.
        display( ).
      ENDIF.
      RETURN.
    ENDIF.
    IF lv_loaded = abap_false.
      " not readable without login: the next step first, also for a job
      add( i_prio = 0 i_kind = c_install i_category = 'NO_DESCRIPTOR' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = no_descriptor_text( i_error = zcl_aik_descriptor=>gv_error
                                        i_ask   = xsdbool( p_gitdst IS INITIAL AND descriptor_missing( ) = abap_false ) ) ).
      add_summary( ).
      save( ).
      IF p_nodisp = abap_false.
        display( ).
      ENDIF.
      RETURN.
    ENDIF.
    " role and business catalog are proposed here only when no screen proposed them
    apply_defaults( xsdbool( gv_desc_url IS INITIAL ) ).
    " authorization gate: the kit has no authorization object of its own -
    " a real run needs the developer authorization for the root package; a test run names it. Checked
    " here, where P_ALL is known also for a SUBMIT or job without it (installed root); before
    " this line only kit-owned or $TMP objects change (kit update, abapGit user exit)
    " no root package at all: not an authorization question - ROOT_MISSING says so (a test run gets it
    " from check_root, a real run stops here before any change)
    IF p_all IS INITIAL AND p_test = abap_false.
      add( i_prio = 0 i_kind = c_struct i_category = 'ROOT_MISSING' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |No root package chosen and none installed: enter the root package (P_ALL, F4) - | &&
                    |nothing checked or changed| ).
      add_summary( ).
      save( ).
      IF p_nodisp = abap_false.
        display( ).
      ENDIF.
      RETURN.
    ENDIF.
    IF p_all IS NOT INITIAL AND developer_allowed( ) = abap_false.
      add( i_prio = COND #( WHEN p_test = abap_true THEN 1 ELSE 0 ) i_kind = c_install i_category = 'NO_AUTH_DEV'
           i_object = 'DEVC' i_name = CONV #( p_all ) i_error = abap_true
           i_info = |No authorization S_DEVELOP (activity 02, object type DEVC) for the root package | &&
                    |{ p_all }: { COND string( WHEN p_test = abap_true THEN `a real run would stop here`
                                            ELSE `nothing checked or changed` ) }. | &&
                    |Hand this over to someone who has it| ).
      IF p_test = abap_false.
        add_summary( ).
        save( ).
        IF p_nodisp = abap_false.
          display( ).
        ENDIF.
        RETURN.
      ENDIF.
    ENDIF.
    " an uninstall deletes objects and packages through direct TADIR changes at its end: without
    " S_TABU_DIS it would stop half done (jobs, role, launchpad content gone) - so it stops before;
    " a test run names it and goes on (like S_DEVELOP above)
    IF p_uninst = abap_true AND direct_tables_allowed( ) = abap_false.
      add( i_prio = COND #( WHEN p_test = abap_true THEN 1 ELSE 0 ) i_kind = c_install i_category = 'NO_AUTH_DEV'
           i_object = 'DEVC' i_name = CONV #( p_all ) i_error = abap_true
           i_info = |An uninstall needs S_TABU_DIS (activity 02, for the groups of TADIR, DD02L, DDDDLSRC in TDDAT) for its last steps - | &&
                    |{ COND string( WHEN p_test = abap_true THEN `a real uninstall would stop here`
                                    ELSE `nothing checked or changed` ) }. Hand the uninstall over to someone who has it| ).
    ENDIF.
    " the same for the launchpad part: a real run of the deployer skips a step it lacks authorizations
    " for and runs the others - the catalog went, the app stayed (kit auth test A5, 2025). Its test run
    " names what is missing (NO_AUTH): the uninstall stops before any change
    DATA(lv_lp_missing) = COND string( WHEN p_uninst = abap_true THEN lp_auth_missing( ) ).
    DATA(lv_lp_denied) = xsdbool( lv_lp_missing IS NOT INITIAL ).
    " and for the objects the uninstall deletes itself: SAP's APIs check them per object - a missing one
    " left six objects of aik-ux-test after the others were gone (kit auth test A5c, 2025)
    DATA(lv_obj_missing) = COND string( WHEN p_uninst = abap_true THEN uninst_auth_missing( ) ).
    IF lv_obj_missing IS NOT INITIAL.
      lv_lp_denied = abap_true.
      add( i_prio = COND #( WHEN p_test = abap_true THEN 1 ELSE 0 ) i_kind = c_install i_category = 'NO_AUTH_DEV'
           i_object = 'DEVC' i_name = CONV #( p_all ) i_error = abap_true
           i_info = |Deleting the objects needs { lv_obj_missing } - | &&
                    |{ COND string( WHEN p_test = abap_true THEN `a real uninstall would stop here`
                                    ELSE `nothing checked or changed` ) }. Hand the uninstall over to someone who has it| ).
    ENDIF.
    IF lv_lp_missing IS NOT INITIAL.
      add( i_prio = COND #( WHEN p_test = abap_true THEN 1 ELSE 0 ) i_kind = c_install i_category = 'NO_AUTH_DEV'
           i_object = 'DEVC' i_name = CONV #( p_all ) i_error = abap_true
           i_info = |Removing the launchpad content (app deployer): { lv_lp_missing } - | &&
                    |{ COND string( WHEN p_test = abap_true THEN `a real uninstall would stop here`
                                    ELSE `nothing checked or changed` ) }. Hand the uninstall over to someone who has it| ).
    ENDIF.
    IF p_uninst = abap_true AND p_test = abap_false
       AND ( direct_tables_allowed( ) = abap_false OR lv_lp_denied = abap_true ).
      add_summary( ).
      save( ).
      IF p_nodisp = abap_false.
        display( ).
      ENDIF.
      RETURN.
    ENDIF.
    " root package only now known (from the descriptor): count again - nothing has changed yet
    IF mv_obj_start = 0.
      mv_obj_start = count_objects( ).
    ENDIF.
    " private repositories: every repository of the descriptor through the destination (the entry
    " repository was enough to read the descriptor)
    IF p_gitdst IS NOT INITIAL.
      find_git_login( it_urls     = VALUE #( FOR ls_git_repo IN zcl_aik_descriptor=>gs-repositories
                                             ( CONV #( ls_git_repo-url ) ) )
                      i_dest_test = abap_false ).
      LOOP AT mt_issues ASSIGNING <ls_git> WHERE category = 'GIT_EXIT' AND action IS NOT INITIAL
                                              AND status <> c_done.
        IF p_test = abap_false.
          mv_executed = abap_true.
        ENDIF.
        fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_git> ).
      ENDLOOP.
    ENDIF.
    IF lv_dialog = abap_true.
      IF start_dialog( ) = abap_false.
        RETURN.
      ENDIF.
    ELSE.
      select_repositories( abap_false ).
    ENDIF.

    " test run: one round, every step shows what it would do. Real run: detection and the chosen
    " steps repeat in rounds while there is progress; a new installation of four repositories needs
    " 8 rounds before the object checks run - the round limit is only a safety net
    DATA(lv_rounds) = COND i( WHEN p_test = abap_true THEN 1 ELSE 16 ).
    DATA(lv_derive_names) = xsdbool( s_pref[] IS INITIAL ).
    DATA(lv_round) = 0.
    DATA(lv_finished) = abap_false.    " the last detection found nothing open: the run reached its goal

    resolve_packages( ).
    " a real run: what is to do at the start, so the headline can say what was done
    IF p_test = abap_false AND p_kitonl = abap_false.
      add_plan( ).
      mt_what_start = mt_plan_what.
      DELETE mt_issues WHERE kind = 'Plan'.
    ENDIF.
    WHILE lv_round < lv_rounds.
      lv_round += 1.
      mv_round = lv_round.
      IF lv_round > 1.
        " keep what the previous round repaired or tried
        " RUN_STALE: found once before the first round, no result - it was lost with round 2
        LOOP AT mt_issues INTO DATA(ls_done)
             WHERE result IS NOT INITIAL OR category = 'PULL_LOG' OR category = 'UNINST_LOG' OR category = 'LOG_DETAIL'
                OR category = 'UNINST_LP_REF' OR category = 'REPO_SYNTAX' OR category = 'RUN_STALE'.
          APPEND ls_done TO lt_history.
        ENDLOOP.
        CLEAR mt_issues.
        CLEAR mv_repo_keys_read.
      ENDIF.
      " the project's object names (checks outside the package tree): from the repositories, every
      " round - a repository registered in the previous round counts from now on
      IF lv_derive_names = abap_true.
        derive_object_names( ).
      ENDIF.

      IF p_uninst = abap_true.
        detect_uninstall( ).
        find_reference_uninstall( ).
      ELSE.
        detect( ).
      ENDIF.
      IF count_status( i_status = c_open i_open_only = abap_true ) = 0.
        lv_finished = abap_true.
        EXIT.
      ENDIF.
      IF p_test = abap_true.
        fix_all( ).
        EXIT.
      ENDIF.
      IF mv_safe = abap_false AND mr_go IS INITIAL.
        EXIT.    " nothing to execute: check only
      ENDIF.
      mv_executed = abap_true.
      fix_all( ).
      save( it_before = lt_history i_running = abap_true i_round = lv_round ).
      " installation: a round that changed something (a pull brings service bindings and job
      " catalogs) - content and deployment data are read again in the next round, otherwise apps of
      " a repository pulled after round 1 are missed. An uninstall keeps what it read before
      " anything was deleted
      IF p_uninst = abap_false AND line_exists( mt_issues[ status = c_done ] ).
        CLEAR: mv_content_read, ms_content, mv_content_error, mv_content_sources, mv_desc_read, mt_descriptors.
      ENDIF.
      " no progress = nothing done AND the same open findings as in the previous round (a pull that
      " fails may create packages whose attributes the next detection repairs, e.g. Standard ABAP
      " subpackages created as ABAP Cloud like their parent)
      DATA(lv_signature) = ``.
      LOOP AT mt_issues INTO DATA(ls_open) WHERE action IS NOT INITIAL AND status <> c_done.
        lv_signature = |{ lv_signature }{ ls_open-category }:{ ls_open-obj_name };|.
      ENDLOOP.
      IF count_status( c_done ) = 0 AND lv_signature = lv_last_signature.
        EXIT.
      ENDIF.
      lv_last_signature = lv_signature.
    ENDWHILE.
    CLEAR mv_round.
    " a real run that stopped before the detection found nothing open (no progress, round limit) or
    " repeated the same step without lasting effect is not complete - say so instead of green
    IF mv_executed = abap_true.
      not_finished( i_finished = lv_finished i_rounds = lv_round it_history = lt_history ).
      IF p_uninst = abap_true.
        uninstall_left( ).
        uninstall_request( ).
      ENDIF.
    ENDIF.
    " after a pull or purge: the gateway hub still has the old service groups in its cache (apps
    " fail with "Failed to load UI5 component", gateway log: service alias cache outdated)
    " after a failed LP_APP the index is calculated once more: when it fails again, this row says so -
    " the LP_APP row counts as resolved as soon as the app exists
    IF mv_gw_cache = abap_true OR ( mv_app_index = abap_true AND p_uninst = abap_false ).
      add( i_kind = c_follow i_category = 'GW_CACHE' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = COND string( WHEN mv_gw_cache = abap_true
                                 THEN `Pull or uninstall ran: gateway cache and UI5 app index refreshed`
                                 ELSE `A launchpad app was not created completely: UI5 app index calculated again` )
           i_action = 'Refresh caches (SAP reports)' ).
      ASSIGN mt_issues[ lines( mt_issues ) ] TO FIELD-SYMBOL(<ls_cache>).
      CLEAR mv_failed.
      <ls_cache>-result = refresh_caches( i_index_only = xsdbool( mv_gw_cache = abap_false ) ).
      <ls_cache>-status = COND #( WHEN mv_failed = abap_true THEN c_failed ELSE c_done ).
    ENDIF.
    " REPO_SYNTAX comes from a pull only: a later round that pulls nothing does not check again, so
    " the error would count as resolved below although it is still there. Check those
    " repositories once more: an error is resolved only when it is gone
    IF mv_executed = abap_true.
      DATA lt_syn_pack TYPE SORTED TABLE OF devclass WITH UNIQUE KEY table_line.
      LOOP AT lt_history INTO DATA(ls_syn) WHERE category = 'REPO_SYNTAX' AND devclass IS NOT INITIAL.
        INSERT ls_syn-devclass INTO TABLE lt_syn_pack.
      ENDLOOP.
      LOOP AT lt_syn_pack INTO DATA(lv_syn_pack).
        CHECK NOT line_exists( mt_issues[ category = 'REPO_SYNTAX' devclass = lv_syn_pack ] ).
        repo_syntax( lv_syn_pack ).
      ENDLOOP.
    ENDIF.
    " earlier rounds among themselves: one row per finding (e.g. not REPO_PULL, ROLE_UPDATE,
    " USER_ASSIGN twice) - the last one, but a row that did something wins over one that reported nothing
    DATA lt_hist_seen TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    DATA(lv_hist) = lines( lt_history ).
    WHILE lv_hist > 0.
      ASSIGN lt_history[ lv_hist ] TO FIELD-SYMBOL(<ls_dup>).
      IF <ls_dup>-category <> 'PULL_LOG' AND <ls_dup>-category <> 'UNINST_LOG' AND <ls_dup>-category <> 'LOG_DETAIL'
         AND <ls_dup>-action IS NOT INITIAL.
        DATA(lv_dup_key) = |{ <ls_dup>-category } { <ls_dup>-obj_name }|.
        IF <ls_dup>-result = c_no_report AND line_exists( lt_history[ category = <ls_dup>-category
                                                                       obj_name = <ls_dup>-obj_name
                                                                       status   = c_done ] )
           AND lines( VALUE tt_issue( FOR ls_d IN lt_history WHERE ( category = <ls_dup>-category
                                                                    AND obj_name = <ls_dup>-obj_name ) ( ls_d ) ) ) > 1.
          DELETE lt_history INDEX lv_hist.
        ELSEIF line_exists( lt_hist_seen[ table_line = lv_dup_key ] ).
          DELETE lt_history INDEX lv_hist.
        ELSE.
          INSERT lv_dup_key INTO TABLE lt_hist_seen.
        ENDIF.
      ENDIF.
      lv_hist -= 1.
    ENDWHILE.
    " earlier rounds: kept unless the last round has a row for the same finding (no doubles). An
    " error of an earlier round whose finding the last round no longer has was resolved by a later
    " round (e.g. a pull that needed a package with change recording first): it no longer counts
    LOOP AT lt_history ASSIGNING FIELD-SYMBOL(<ls_hist>) WHERE category <> 'PULL_LOG' AND category <> 'UNINST_LOG'
                                                         AND category <> 'LOG_DETAIL'.
      DATA(lv_hist_index) = sy-tabix.
      IF line_exists( mt_issues[ category = <ls_hist>-category obj_name = <ls_hist>-obj_name ] ).
        DELETE lt_history.
      ELSEIF is_error( <ls_hist> ) = abap_true.
        " not compared any more (abapGit error, lock, a stop before) or left out is not resolved
        IF ( <ls_hist>-category = 'REPO_PULL' OR <ls_hist>-category = 'REPO_TAKEOVER' )
           AND pull_resolved( i_package = <ls_hist>-obj_name it_compared = mt_compared it_left_out = mt_left_out
                              it_later = VALUE #( FOR ls_later IN lt_history FROM lv_hist_index + 1 ( ls_later ) ) ) = abap_false.
          CONTINUE.
        ENDIF.
        " an uninstall step that left objects and a later round deleted them
        <ls_hist>-result = COND #( WHEN <ls_hist>-category CP 'UNINST_*'
                                   THEN |Deleted in a later round - the first try: { <ls_hist>-result }|
                                   ELSE |{ c_resolved } { <ls_hist>-result }| ).
        <ls_hist>-status = c_done.
      ENDIF.
    ENDLOOP.
    " a step the deployer reported nothing for, whose finding the last round no longer has: in place
    " at the end; abapGit errors of a pull a later round completed: say so
    LOOP AT lt_history ASSIGNING <ls_hist>.
      IF <ls_hist>-result = c_no_report.
        <ls_hist>-result = `In place at the end of the run (an earlier step of this run created it)`.
      ELSEIF <ls_hist>-category = 'PULL_LOG' AND <ls_hist>-info CS 'error(s)'
             AND line_exists( lt_history[ category = 'REPO_PULL' obj_name = <ls_hist>-obj_name ] ).
        DATA(lv_pull_result) = lt_history[ category = 'REPO_PULL' obj_name = <ls_hist>-obj_name ]-result.
        IF lv_pull_result CS c_resolved OR line_exists( mt_issues[ category = 'REPO_PULL' obj_name = <ls_hist>-obj_name
                                                                   status = c_done ] ).
          <ls_hist>-info = |Resolved by a later pull - { <ls_hist>-info }|.
        ENDIF.
      ENDIF.
    ENDLOOP.
    INSERT LINES OF lt_history INTO mt_issues INDEX 1.
    activation_stays( EXPORTING it_failed = mt_act_failed CHANGING ct_issues = mt_issues ).

    " log rows of several rounds: each message once
    DATA lt_seen TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    LOOP AT mt_issues INTO DATA(ls_log) WHERE category = 'PULL_LOG' OR category = 'UNINST_LOG' OR category = 'LOG_DETAIL'.
      INSERT |{ ls_log-category }{ ls_log-obj_name }{ ls_log-info }| INTO TABLE lt_seen.
      IF sy-subrc <> 0.
        DELETE mt_issues.
      ENDIF.
    ENDLOOP.

    lp_cache_once( ).
    cache_preview( ).
    find_hidden_apps( ).
    find_role_next( ).
    find_shared_request( ).
    run_init_classes( ).
    verify( ).
    add_plan( ).
    add_summary( ).
    save( ).
    IF p_nodisp = abap_false.
      display( ).
    ENDIF.
  ENDMETHOD.


  METHOD start_dialog.
    " abapGit developer version first: the kit calls its global classes (the standalone version keeps
    " them local to its program) - without it no registration, pull or purge
    IF abapgit_installed( ) = abap_false.
      MESSAGE |abapGit developer version missing (class ZCL_ABAPGIT_REPO_SRV) - the standalone version | &&
              |is not enough. In it: "New Online" https://github.com/abapGit/abapGit into a local package | &&
              |(e.g. $ABAPGIT), pull, then start the kit again.| TYPE 'I' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    " no popups: the repositories come from the check boxes of the screen, the Basis steps (role)
    " from P_LPBAS/P_LPUSR, the go for CRITICAL steps from P_FULL / S_GO
    IF s_repo[] IS INITIAL.
      DO lines( zcl_aik_descriptor=>gs-repositories ) TIMES.
        CHECK sy-index <= 8.
        DATA(lv_index) = sy-index.
        DATA(lv_check_name) = |P_R{ lv_index }|.
        ASSIGN (lv_check_name) TO FIELD-SYMBOL(<lv_check>).
        IF sy-subrc = 0 AND <lv_check> = abap_true.
          APPEND VALUE #( sign = 'I' option = 'EQ' low = zcl_aik_descriptor=>gs-repositories[ lv_index ]-name ) TO s_repo.
        ENDIF.
      ENDDO.
      " uninstall: none checked means none (S_REPO empty would mean all)
      IF s_repo[] IS INITIAL AND p_uninst = abap_true.
        APPEND VALUE #( sign = 'I' option = 'EQ' low = '-' ) TO s_repo.
      ENDIF.
    ENDIF.
    r = select_repositories( abap_false ).
  ENDMETHOD.


  METHOD repo_installed.
    " the repository's package exists (objects or not) - as the uninstall check boxes read it
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo).
      CHECK to_upper( condense( ls_repo-name ) ) = to_upper( condense( i_name ) ).
      r = package_exists( CONV #( to_upper( condense( ls_repo-package ) ) ) ).
      RETURN.
    ENDLOOP.
  ENDMETHOD.


  METHOD select_repositories.
    " install: required repositories always, optional ones by choice, plus what they depend on;
    " uninstall: every repository can be chosen. Without dialog S_REPO decides (empty: install =
    " required ones, uninstall = all)
    DATA lt_rows TYPE tt_choice.
    DATA(lr_names) = s_repo[].
    LOOP AT lr_names ASSIGNING FIELD-SYMBOL(<ls_name>).
      <ls_name>-low = to_upper( <ls_name>-low ).
    ENDLOOP.
    DELETE lr_names WHERE low IS INITIAL.
    DATA(lv_install) = xsdbool( p_uninst = abap_false ).
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo).
      DATA(lv_upper) = to_upper( ls_repo-name ).
      " install: required repositories always; uninstall: the chosen ones, dependents follow below
      DATA(lv_required) = xsdbool( ls_repo-optional = abap_false AND lv_install = abap_true ).
      DATA(lv_named) = xsdbool( lr_names IS NOT INITIAL AND lv_upper IN lr_names ).
      APPEND VALUE #( sel  = xsdbool( lv_required = abap_true OR lv_named = abap_true
                                      OR ( lr_names IS INITIAL AND lv_install = abap_false ) )
                      name = ls_repo-name
                      kind = COND #( WHEN ls_repo-optional = abap_true THEN 'Optional' ELSE 'Required' )
                      info = ls_repo-description ) TO lt_rows.
    ENDLOOP.
    " uninstall: what depends on a removed repository is added below (a row names only what is installed)
    CLEAR mt_repo_added.
    CLEAR mt_repo_sel.
    LOOP AT lt_rows INTO DATA(ls_row) WHERE sel = abap_true OR kind = 'Required'.
      CHECK ls_row-sel = abap_true OR lv_install = abap_true.
      APPEND to_upper( condense( ls_row-name ) ) TO mt_repo_sel.
    ENDLOOP.
    " uninstall: what depends on a removed repository goes as well
    IF lv_install = abap_false.
      DO lines( zcl_aik_descriptor=>gs-repositories ) TIMES.
        LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_dep_repo).
          CHECK NOT line_exists( mt_repo_sel[ table_line = to_upper( ls_dep_repo-name ) ] ).
          LOOP AT ls_dep_repo-depends_on INTO DATA(lv_on).
            IF line_exists( mt_repo_sel[ table_line = to_upper( lv_on ) ] ).
              APPEND to_upper( ls_dep_repo-name ) TO mt_repo_sel.
              IF repo_installed( ls_dep_repo-name ) = abap_true.
                APPEND |{ ls_dep_repo-name } (depends on { lv_on })| TO mt_repo_added.
              ENDIF.
              EXIT.
            ENDIF.
          ENDLOOP.
        ENDLOOP.
      ENDDO.
    ENDIF.
    IF lv_install = abap_true.
      DO lines( zcl_aik_descriptor=>gs-repositories ) TIMES.
        LOOP AT zcl_aik_descriptor=>gs-repositories INTO ls_repo.
          CHECK line_exists( mt_repo_sel[ table_line = to_upper( ls_repo-name ) ] ).
          LOOP AT ls_repo-depends_on INTO DATA(lv_depends).
            IF NOT line_exists( mt_repo_sel[ table_line = to_upper( lv_depends ) ] ).
              APPEND to_upper( lv_depends ) TO mt_repo_sel.
            ENDIF.
          ENDLOOP.
        ENDLOOP.
      ENDDO.
    ENDIF.
    r = abap_true.
  ENDMETHOD.


  METHOD all_selected.
    " an uninstall takes the whole project when every repository that stays unselected is not
    " installed: no package of its own, or a package held for another repository or in a received
    " namespace (never the project's, it keeps nothing of the root content)
    r = abap_true.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo).
      IF p_uninst = abap_true AND ls_repo-package IS NOT INITIAL
         AND ( package_exists( CONV #( to_upper( ls_repo-package ) ) ) = abap_false
               OR ( repo_foreign( to_upper( ls_repo-package ) ) IS NOT INITIAL
                    AND NOT repo_foreign( to_upper( ls_repo-package ) ) CS `abapGit could not say` )
               OR foreign_namespace( to_upper( ls_repo-package ) ) IS NOT INITIAL ).
        " (abapGit could not say who holds it: counted as installed - the project content stays)
        CONTINUE.
      ENDIF.
      IF NOT line_exists( mt_repo_sel[ table_line = to_upper( ls_repo-name ) ] ).
        r = abap_false.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD may_execute.
    " explicit go (S_GO, P_FULL, click on the row) for any category; otherwise SAFE steps only
    " (P_SAFE, P_FULL)
    IF mr_go IS NOT INITIAL AND i_category IN mr_go.
      r = abap_true.
      RETURN.
    ENDIF.
    r = xsdbool( is_critical( i_category ) = abap_false AND mv_safe = abap_true ).
  ENDMETHOD.


  METHOD add_summary.
    " last row: what happened in this run - for a human at a glance and for an AI via SQL. Again after a
    " step clicked in the list: the verdict follows the click
    DELETE mt_issues WHERE category = 'SUMMARY' OR category = 'SUMMARY_MORE' OR category CP 'PRE_*'.
    add_prerequisites( ).
    DATA(lv_obj_end) = count_objects( ).    " inventory at the end: start + what the run added
    DATA(ls_sum) = judge( VALUE #( test = p_test uninst = p_uninst clicked = mv_clicked ) ).
    " the next action first (the verdict), the numbers after it. The run log keeps 255
    " characters: verdict, counts and the object delta always fit (a long verdict is shortened, in
    " full in the row SUMMARY_MORE); request and repositories go into SUMMARY_MORE, the summary
    " stays the last row
    " a test run changes nothing, so no step says GO NEEDED yet: its CRITICAL steps are the ones that will
    DATA(lv_need_go) = COND i( WHEN p_test = abap_true THEN ls_sum-crit ELSE ls_sum-go ).
    DATA(lv_numbers) = |Rows: { ls_sum-plan } plan, { ls_sum-done } done, { ls_sum-open } open, { lv_need_go } need a go, | &&
                       |{ ls_sum-error } error(s), { ls_sum-warn } warning(s), { ls_sum-ok } OK, { ls_sum-hint } hint(s)| &&
                       COND string( WHEN ls_sum-log > 0 THEN |, { ls_sum-log } log| ) &&
                       COND string( WHEN p_all IS NOT INITIAL
                                    THEN |; objects of this project (packages of its descriptor below { p_all }): | &&
                                         |{ mv_obj_start } at start, { lv_obj_end } at end | &&
                                         |({ COND string( WHEN lv_obj_end >= mv_obj_start THEN `+` ) }| &&
                                         |{ lv_obj_end - mv_obj_start })| ).
    " the summary row holds the verdict only (the next action must not be cut off); the numbers,
    " request, repositories and the descriptor source are in its details and in the row SUMMARY_MORE
    DATA(lv_short) = COND string( WHEN strlen( mv_verdict ) <= 255 THEN mv_verdict
                                  ELSE |{ substring( val = mv_verdict len = 252 ) }...| ).
    " the descriptor source first: the run log keeps 255 characters
    " a kit update only (P_KITONL) has no project: no descriptor, request or repositories
    DATA(lv_more) = COND string( WHEN p_kitonl = abap_true
                                 THEN |Kit update only: package { p_kitpkg }, local (no request)|
                                 ELSE |{ descriptor_read( ) }; { requests_used( ) }; | &&
                                      |repositories { concat_lines_of( table = mt_repo_sel sep = `, ` ) }| &&
                                      COND string( WHEN p_branch IS NOT INITIAL
                                                   THEN |; branch { p_branch } where it exists| ) ).
    " kit housekeeping last: rows about the kit itself are no part of the project's plan
    DATA lt_kit TYPE tt_issue.
    LOOP AT mt_issues INTO DATA(ls_kit) WHERE category CP 'KIT_*' AND category <> 'KIT_RUNNING'.
      ls_kit-kind = 'Kit itself'.
      APPEND ls_kit TO lt_kit.
      DELETE mt_issues.
    ENDLOOP.
    APPEND LINES OF lt_kit TO mt_issues.
    APPEND VALUE #( prio = 9 status = c_hint kind = 'Summary' category = 'SUMMARY_MORE' object = 'DEVC' obj_name = p_all
                    info = COND #( WHEN strlen( lv_more ) > 255 THEN |{ substring( val = lv_more len = 252 ) }...|
                                   ELSE lv_more )
                    explain = |{ lv_more }. { lv_numbers }| )
           TO mt_issues.
    APPEND VALUE #( prio = 9 status = ls_sum-light kind = 'Summary' category = 'SUMMARY' object = 'DEVC' obj_name = p_all
                    info = lv_short
                    explain = |{ mv_verdict }. { lv_numbers }. { lv_more }| )
           TO mt_issues.
  ENDMETHOD.


  METHOD judge.
    " counts the rows and sets traffic light, verdict and title from them
    DATA(lv_done)  = 0.
    DATA(lv_open)  = 0.
    DATA(lv_go)    = 0.
    DATA(lv_error) = 0.
    DATA(lv_hint)  = 0.
    DATA(lv_ok)    = 0.
    DATA(lv_warn)  = 0.
    DATA(lv_warn_what) = ``.
    DATA(lv_unfinished) = abap_false.    " NOT_FINISHED: the run did not reach its goal
    DATA(lv_blocked) = abap_false.    " a blocker (priority 0) stopped the run
    DATA(lv_restart) = ``.            " a restart row: its finding becomes the verdict
    DATA lt_skipped TYPE string_table.    " what is missing although no step is left: never "done"
    DATA(lv_nopubl) = 0.
    DATA(lv_unread) = 0.     " REPO_ERROR: repositories not compared with GitHub
    DATA(lv_waiting) = 0.    " REPO_WAITING: not compared either
    DATA(lv_first) = ``.    " the first red row: the summary names it
    DATA(lv_steps) = 0.    " open rows with an action (test run: what a real run would do)
    DATA(lv_crit)  = 0.    " of them CRITICAL (they need "Run all steps" or a click)
    DATA lt_crit TYPE string_table.    " what the CRITICAL steps do, each once
    " every row of the list is counted once: plan rows and log rows separately, so that
    " the numbers add up to the rows above the summary
    " a test run without any step: the request a real run would need is no warning
    IF is_run-test = abap_true.
      LOOP AT mt_issues TRANSPORTING NO FIELDS WHERE action IS NOT INITIAL AND status <> c_done AND status <> c_ok
                                                 AND category <> 'NO_REQUEST'.
        EXIT.
      ENDLOOP.
      IF sy-subrc <> 0.
        DELETE mt_issues WHERE category = 'NO_REQUEST' AND status = c_warn.
      ENDIF.
    ENDIF.
    DATA(lv_plan)  = 0.
    DATA(lv_log)   = 0.
    LOOP AT mt_issues TRANSPORTING NO FIELDS WHERE category CP 'PLAN_*'.
      lv_plan += 1.
    ENDLOOP.
    LOOP AT mt_issues TRANSPORTING NO FIELDS
         WHERE category = 'PULL_LOG' OR category = 'UNINST_LOG' OR category = 'LOG_DETAIL'.
      lv_log += 1.
    ENDLOOP.
    LOOP AT mt_issues INTO DATA(ls_issue) WHERE category <> 'PULL_LOG' AND category <> 'UNINST_LOG' AND category <> 'LOG_DETAIL'
                                            AND category NP 'PLAN_*'.
      " traffic light and numbers from the same rows: red = at least one error, yellow = something open.
      " A blocker (priority 0) is an error; a restart (another run busy) is open
      IF is_restart( ls_issue ) = abap_true.
        lv_open += 1.
        lv_restart = ls_issue-info.
      ELSEIF ls_issue-category = 'NO_AUTH'.
        lv_open += 1.
        APPEND |{ ls_issue-info } - hand this step over to someone who has them| TO lt_skipped.
      ELSEIF ls_issue-category = 'REPO_OLDSRC'.
        lv_open += 1.
        APPEND |sources in { ls_issue-obj_name } still differ after the pull - see REPO_OLDSRC| TO lt_skipped.
      ELSEIF ls_issue-category = 'REPO_DATALOSS'.
        lv_open += 1.
        APPEND |tables in { ls_issue-obj_name } not pulled to protect their data - see REPO_DATALOSS| TO lt_skipped.
      ELSEIF ls_issue-category = 'REPO_ERROR' AND ls_issue-status = c_warn.
        " never "all fine": nobody knows whether there is something to do
        lv_open += 1.
        lv_unread += COND i( WHEN ls_issue-obj_name = p_all THEN nmax( val1 = 1 val2 = lines( mt_repo_sel ) ) ELSE 1 ).
      ELSEIF ls_issue-category = 'G4BA_NOPUBL' AND ls_issue-status = c_warn.
        " an app of the project without a published service gets no data
        lv_open += 1.
        lv_nopubl += 1.
      ELSEIF ls_issue-prio = 0 AND ls_issue-status <> c_done AND ls_issue-status <> c_ok.
        lv_error += 1.
        lv_blocked = abap_true.
      ELSEIF ls_issue-result CS 'GO NEEDED'.
        lv_go += 1.
      ELSEIF is_error( ls_issue ) = abap_true.
        lv_error += 1.
        IF lv_first IS INITIAL OR ls_issue-category = 'NOT_FINISHED'.
          lv_first = |{ ls_issue-category } { ls_issue-obj_name }|.
        ENDIF.
        IF ls_issue-category = 'NOT_FINISHED'.
          lv_unfinished = abap_true.
        ENDIF.
      ELSEIF ls_issue-status = c_done.
        lv_done += 1.
      ELSEIF ls_issue-status = c_ok.
        lv_ok += 1.
      ELSEIF ls_issue-status = c_warn.
        lv_warn += 1.
        " one warning: the verdict names it ("done - 1 warning: ATC in Demos"), not a generic yellow
        lv_warn_what = repo_label( COND #( WHEN ls_issue-object = 'DEVC' THEN CONV devclass( ls_issue-obj_name )
                                           ELSE ls_issue-devclass ) ).
        IF lv_warn_what IS INITIAL.
          lv_warn_what = ls_issue-obj_name.    " no package: the object, e.g. the kit's report
        ENDIF.
        lv_warn_what = condense( |{ topic( ls_issue-category ) } { lv_warn_what }| ).
      ELSEIF ls_issue-status = c_hint.
        lv_hint += 1.
        IF ls_issue-category = 'REPO_WAITING'.
          lv_waiting += 1.
        ENDIF.
      ELSE.
        lv_open += 1.
        IF ls_issue-action IS NOT INITIAL.
          lv_steps += 1.
          IF is_critical( ls_issue-category ) = abap_true.
            lv_crit += 1.
            DATA(lv_crit_text) = to_lower( condense( CONV string( ls_issue-action ) ) ).
            IF NOT line_exists( lt_crit[ table_line = lv_crit_text ] ).
              APPEND lv_crit_text TO lt_crit.
            ENDIF.
          ENDIF.
        ENDIF.
      ENDIF.
    ENDLOOP.
    IF lv_nopubl > 0.
      APPEND |{ lv_nopubl } service(s) of the apps not published - publish them in /IWFND/V4_ADMIN| TO lt_skipped.
    ENDIF.
    " what waits for a repository that could not be read was not compared either
    DATA(lv_not_compared) = not_compared( COND #( WHEN lv_unread > 0 THEN lv_unread + lv_waiting ) ).
    IF lv_not_compared IS NOT INITIAL.
      APPEND |{ lv_not_compared } - see REPO_ERROR| TO lt_skipped.
    ENDIF.
    " traffic light and verdict for the list header: all fine is visible at a glance
    " ATC left out (no usable default check variant): the run is not verified - never green
    DATA(lv_no_atc) = xsdbool( line_exists( mt_issues[ category = 'VERIFY_ATC' status = c_warn ] )
                               AND REDUCE i( INIT n = 0 FOR ls_atc IN mt_issues
                                             WHERE ( category = 'VERIFY_ATC' AND info CS 'ATC NOT VERIFIED' )
                                             NEXT n = n + 1 ) > 0 ).
    DATA(lv_light) = COND #( WHEN lv_error > 0                              THEN c_red
                             WHEN lv_open > 0 OR lv_go > 0 OR lv_no_atc = abap_true THEN c_yellow
                             ELSE c_green ).
    mv_light    = COND #( WHEN lv_light = c_red THEN 'R' WHEN lv_light = c_yellow THEN 'Y' ELSE 'G' ).
    mv_errors   = lv_error.
    mv_warnings = lv_warn.
    mv_open     = lv_open + lv_go.
    " test or real run unmistakable at the start of title and summary
    mv_verdict = |{ COND string( WHEN is_run-test = abap_false THEN `REAL RUN`
                                 WHEN is_run-clicked = abap_true THEN `TEST RUN, then steps run by click`
                                 ELSE `TEST RUN (nothing changed)` ) }| &&
                 |{ COND string( WHEN is_run-uninst = abap_true THEN ` (uninstall)` ) }: | &&
                 COND string( WHEN lv_unfinished = abap_true
                                THEN `not complete - the row NOT_FINISHED says why` &&
                                     COND string( WHEN lv_error > 1 THEN |; { lv_error - 1 } more error(s)| )
                              WHEN lv_blocked = abap_true
                                THEN |blocked, { lv_error } error(s) - the error row says what to do first|
                              WHEN lv_error > 0 THEN |{ lv_error } error(s) - start with the error { lv_first }: | &&
                                                     |its details say what to do, then run again|
                              WHEN lv_restart IS NOT INITIAL THEN lv_restart
                              WHEN is_run-test = abap_true AND lv_steps > 0
                                " the next action first: what to choose, then what it does
                                THEN |next - run again with "{ COND string( WHEN lv_crit > 0 THEN `Run all steps`
                                                                             ELSE `Run safe steps` ) }" | &&
                                     |({ lv_steps } step(s)| &&
                                     COND string( WHEN lv_crit > 0
                                                  THEN |, { lv_crit } CRITICAL: { concat_lines_of( table = lt_crit sep = `, ` ) }| ) &&
                                     COND string( WHEN is_run-uninst = abap_true
                                                  THEN |; further rounds remove the rest listed in PLAN_WHAT)|
                                                  ELSE |) or click single steps (column Action (click))| )
                              WHEN lv_go > 0
                                THEN |{ lv_go } CRITICAL step(s) wait for your go - click in the column Action (click) | &&
                                     |or run again with "Run all steps"| &&
                                     COND string( WHEN lv_open > 0 THEN |; { lv_open } more open| )
                              WHEN lt_skipped IS NOT INITIAL
                                THEN |not everything done: { concat_lines_of( table = lt_skipped sep = `; ` ) }|
                              WHEN lv_open > 0
                                THEN |{ lv_open } step(s) open|
                              " warnings: done, but not "all fine"
                              WHEN lv_warn = 1 AND is_run-test = abap_true AND lv_done = 0
                                THEN |nothing to do, 1 warning: { lv_warn_what }|
                              WHEN lv_warn = 1
                                THEN |done, 1 warning: { lv_warn_what }|
                              WHEN lv_warn > 0 AND is_run-test = abap_true AND lv_done = 0
                                THEN |nothing to do, { lv_warn } warning(s)|
                              WHEN lv_warn > 0
                                THEN |done, { lv_warn } warning(s)|
                              WHEN is_run-test = abap_true AND lv_done = 0
                                THEN `all fine, nothing to do`
                              ELSE `all fine` ) &&
                 COND string( WHEN lv_warn > 0 AND ( lv_error > 0 OR lv_open > 0 OR lv_go > 0 OR lv_unfinished = abap_true
                                                     OR lv_blocked = abap_true OR lv_restart IS NOT INITIAL
                                                     OR ( is_run-test = abap_true AND lv_steps > 0 ) )
                                THEN |, { lv_warn } warning(s)| ) &&
                 COND string( WHEN lv_not_compared IS NOT INITIAL
                               AND ( lv_error > 0 OR lv_restart IS NOT INITIAL OR lv_go > 0
                                     OR ( is_run-test = abap_true AND lv_steps > 0 ) )
                                THEN |; { lv_not_compared }| ) &&
                 COND string( WHEN lv_no_atc = abap_true THEN `; ATC not verified (no usable default check variant)` ).
    " the list title keeps 70 characters: test or real run and the state in short
    mv_head = |{ COND string( WHEN is_run-test = abap_false THEN `REAL RUN`
                              WHEN is_run-clicked = abap_true THEN `TEST RUN + clicks` ELSE `TEST RUN` ) }| &&
              |{ COND string( WHEN is_run-uninst = abap_true THEN ` (uninstall)` ) }: | &&
              COND string( WHEN lv_unfinished = abap_true THEN `not complete`
                           WHEN lv_blocked = abap_true THEN |blocked, { lv_error } error(s)|
                           WHEN lv_error > 0 THEN |{ lv_error } error(s)|
                           WHEN lv_restart IS NOT INITIAL THEN `start again`
                           WHEN is_run-test = abap_true AND lv_steps > 0 THEN |{ lv_steps } step(s) would run|
                           WHEN lv_go > 0 THEN |{ lv_go } step(s) wait for your go|
                           WHEN lv_not_compared IS NOT INITIAL THEN lv_not_compared
                           WHEN lv_open > 0 THEN |{ lv_open } step(s) open|
                           WHEN lv_warn = 1 AND is_run-test = abap_true AND lv_done = 0 THEN |nothing to do, 1 warning: { lv_warn_what }|
                           WHEN lv_warn = 1 THEN |done, 1 warning: { lv_warn_what }|
                           WHEN lv_warn > 0 AND is_run-test = abap_true AND lv_done = 0 THEN |nothing to do, { lv_warn } warning(s)|
                           WHEN lv_warn > 0 THEN |done, { lv_warn } warning(s)|
                           WHEN is_run-test = abap_true AND lv_done = 0 THEN `all fine, nothing to do`
                           ELSE `all fine` ) &&
              COND string( WHEN lv_warn > 0 AND ( lv_error > 0 OR lv_open > 0 OR lv_go > 0 OR lv_unfinished = abap_true
                                                  OR lv_blocked = abap_true OR lv_restart IS NOT INITIAL
                                                  OR ( is_run-test = abap_true AND lv_steps > 0 ) )
                             THEN |, { lv_warn } warning(s)| ).
    rs = VALUE #( light = lv_light plan = lv_plan log = lv_log done = lv_done open = lv_open go = lv_go crit = lv_crit
                  error = lv_error warn = lv_warn ok = lv_ok hint = lv_hint ).
  ENDMETHOD.


  METHOD verdict_of.
    DATA(lo_run) = NEW lcl_kit( ).
    lo_run->mt_issues = it_issues.
    lo_run->judge( is_run ).
    rs = VALUE #( light = lo_run->mv_light errors = lo_run->mv_errors warnings = lo_run->mv_warnings
                  open = lo_run->mv_open text = lo_run->mv_verdict head = lo_run->mv_head ).
  ENDMETHOD.


  METHOD rounds_end.
    DATA(lo_run) = NEW lcl_kit( ).
    lo_run->mt_issues = it_issues.
    lo_run->not_finished( i_finished = i_finished i_rounds = i_rounds it_history = it_history ).
    rt = lo_run->mt_issues.
  ENDMETHOD.


  METHOD requests_used.
    " which requests the run used, or why none was needed - for the row SUMMARY_MORE; a test
    " run records nothing: it names what a real run would use
    IF p_trkorr IS NOT INITIAL.
      r = |{ COND string( WHEN p_test = abap_true THEN `Test run, nothing recorded - a real run would use: ` ) }| &&
          |Workbench request { p_trkorr }{ COND string( WHEN request_open( ) = abap_false THEN ` (not open)` ) }|.
    ELSEIF p_test = abap_true.
      r = `Workbench request: none (test run)`.
    ELSEIF tree_recording( ) = abap_true.
      r = `Workbench request: none - but the packages record changes`.
    ELSE.
      r = |Workbench request: none needed (packages of { p_all } record no changes)|.
    ENDIF.
    CHECK p_lpdev = abap_false AND p_role IS NOT INITIAL.
    IF mv_basis_skipped = abap_true.
      r = |{ r }; step Basis skipped (NO_AUTH): role { p_role } not created or changed|.
      RETURN.
    ENDIF.
    SELECT SINGLE cccoractiv FROM t000 WHERE mandt = @sy-mandt INTO @DATA(lv_recording).
    IF p_rltrk IS NOT INITIAL.
      " a request on the screen (entered or kept from earlier in the session) - not required when the
      " client records no customizing changes
      r = |{ r }; role { p_role } in customizing request { p_rltrk }| &&
          COND string( WHEN lv_recording <> '1' THEN | (not required: client { sy-mandt } records no customizing)| ).
    ELSE.
      r = |{ r }; role { p_role }: no customizing request| &&
          COND string( WHEN p_test = abap_true THEN ` (test run)`
                       WHEN lv_recording <> '1' THEN | needed (client { sy-mandt } records no customizing changes)| ).
    ENDIF.
    IF p_bcat IS NOT INITIAL.
      r = |{ r }; business catalog { p_bcat } local in client { sy-mandt } (never in a request)|.
    ENDIF.
  ENDMETHOD.


  METHOD catalog_maybe.
    r = |catalog { i_id }{ c_maybe }|.
  ENDMETHOD.


  METHOD plan_entry.
    r = replace( val = i_text sub = c_maybe with = `` ).
  ENDMETHOD.


  METHOD plan_word.
    " the state of a plan row in neutral words: there as wanted, or what the run does
    r = COND #( WHEN i_exists = abap_true AND i_want = abap_true   THEN i_noun
                WHEN i_exists = abap_false AND i_want = abap_true AND i_uninst = abap_false THEN |to be { i_verb }|
                WHEN i_exists = abap_false AND i_want = abap_true  THEN `not there`   " stays, an uninstall creates nothing
                WHEN i_exists = abap_true AND i_want = abap_false  THEN `to be removed`
                WHEN i_uninst = abap_true                          THEN `gone`
                ELSE `not there` ).
  ENDMETHOD.


  METHOD add_plan.
    " "found everything, this is what it is": repositories, catalogs, apps and job catalogs of the
    " installation with their state at the end of the run - green check = as the mode wants it
    " (install: there, uninstall: gone). Built at the end: a new installation has the service
    " bindings and job catalogs only after the pull; an uninstall read them before it deleted anything
    CHECK zcl_aik_descriptor=>gs-repositories IS NOT INITIAL.
    read_descriptors( ).
    DATA(lv_want) = xsdbool( p_uninst = abap_false ).
    " uninstall of a part: only the catalogs no app outside the part uses go (as CONTENT_OF decides), apps
    " and job catalogs only with the repository whose package holds them
    DATA(lv_part) = xsdbool( p_uninst = abap_true AND all_selected( ) = abap_false ).
    DATA lr_selected TYPE RANGE OF devclass.
    IF lv_part = abap_true.
      LOOP AT repo_catalog( ) INTO DATA(ls_sel_repo) WHERE selected = abap_true.
        lr_selected = VALUE #( BASE lr_selected FOR lv_sel_pkg IN subtree( ls_sel_repo-package )
                               ( sign = 'I' option = 'EQ' low = lv_sel_pkg ) ).
      ENDLOOP.
    ENDIF.
    DATA lt_plan TYPE tt_issue.
    " the headline, so the result is not overwhelming: what the run
    " installs or deletes, in one row above the plan
    DATA lt_what TYPE string_table.
    DATA lt_not_here TYPE string_table.    " catalogs nothing in this run creates
    DATA(lv_new_repo) = abap_false.
    LOOP AT repo_catalog( ) INTO DATA(ls_repo).
      " install: complete only with package and registration; uninstall: gone only without either
      DATA(lv_installed) = COND abap_bool( WHEN lv_want = abap_true
                                           THEN xsdbool( package_exists( ls_repo-package ) = abap_true
                                                         AND repo_registered( ls_repo-package ) = abap_true )
                                           ELSE xsdbool( package_exists( ls_repo-package ) = abap_true
                                                         OR repo_registered( ls_repo-package ) = abap_true ) ).
      " package and registration come before the pull: without its objects, or new in this run, the
      " repository is installed only after the pull (a repository of packages alone has no objects)
      IF lv_want = abap_true AND lv_installed = abap_true AND ls_repo-selected = abap_true
         AND pull_open( it_issues = mt_issues i_package = ls_repo-package ) = abap_true
         AND ( line_exists( mt_what_start[ table_line = |repository { ls_repo-name }| ] )
               OR release_content( ls_repo-package ) IS INITIAL ).
        lv_installed = abap_false.
      ENDIF.
      APPEND VALUE #( prio = -1 kind = 'Plan' category = 'PLAN_REPO' object = 'DEVC' obj_name = ls_repo-package
                      status = COND #( WHEN ls_repo-selected = abap_true AND lv_installed = lv_want THEN c_ok
                                       ELSE c_hint )
                      " an inventory, not an error: short and neutral, the URL in EXPLAIN
                      info = |{ ls_repo-name } ({ COND string( WHEN ls_repo-optional = abap_true THEN `optional`
                                                              ELSE `required` ) }): | &&
                             COND string( WHEN repo_foreign( ls_repo-package ) IS NOT INITIAL
                                          THEN |{ repo_foreign( ls_repo-package ) } - left as it is (REPO_FOREIGN)|
                                          WHEN lv_want = abap_false AND foreign_namespace( ls_repo-package ) IS NOT INITIAL
                                          THEN |namespace { foreign_namespace( ls_repo-package ) } - kept (REPO_NAMESPACE)|
                                          WHEN ls_repo-selected = abap_false
                                          THEN |not selected, { COND string( WHEN lv_installed = abap_true AND lv_want = abap_true
                                                                               THEN `installed - stays as it is, not updated`
                                                                             WHEN lv_installed = abap_true
                                                                               THEN `installed - stays installed`
                                                                             WHEN package_exists( ls_repo-package ) = abap_true
                                                                               THEN `not installed - leftovers without abapGit registration`
                                                                             WHEN repo_elsewhere( ls_repo ) IS NOT INITIAL
                                                                               THEN |not installed in { ls_repo-package }, but registered in abapGit for { repo_elsewhere( ls_repo ) }|
                                                                             ELSE `not installed` ) }|
                                          ELSE plan_word( i_uninst = p_uninst i_exists = lv_installed i_want = lv_want
                                                          i_noun = `installed` i_verb = `installed` ) )
                      explain = ls_repo-url ) TO lt_plan.
      IF ls_repo-selected = abap_true AND lv_installed = abap_false.
        lv_new_repo = abap_true.
      ENDIF.
      " a package another abapGit repository holds is left as it is: nothing to install or delete
      IF ls_repo-selected = abap_true AND lv_installed <> lv_want AND repo_foreign( ls_repo-package ) IS INITIAL
         AND ( lv_want = abap_true OR foreign_namespace( ls_repo-package ) IS INITIAL ).
        APPEND COND string( WHEN lv_want = abap_true THEN |repository { ls_repo-name }|
                            ELSE |{ lines( release_content( ls_repo-package ) ) } objects of { ls_repo-name }| ) TO lt_what.
      ENDIF.
    ENDLOOP.
    LOOP AT zcl_aik_descriptor=>gs-launchpad-catalogs INTO DATA(ls_catalog).
      SELECT SINGLE @abap_true FROM sui_tm_mm_cat WHERE id = @ls_catalog-id INTO @DATA(lv_catalog).
      DATA(lv_cat_exists) = xsdbool( sy-subrc = 0 ).
      DATA(lv_cat_want) = xsdbool( lv_want = abap_true OR lv_part = abap_true ).
      IF lv_part = abap_true AND lr_selected IS NOT INITIAL.
        DATA(lv_cat_part) = abap_false.
        DATA(lv_cat_rest) = abap_false.
        LOOP AT mt_descriptors INTO DATA(ls_cat_app) WHERE descriptor-launchpad_app-catalog = ls_catalog-id.
          IF ls_cat_app-devclass IN lr_selected.
            lv_cat_part = abap_true.
          ELSEIF package_exists( ls_cat_app-devclass ) = abap_true.
            lv_cat_rest = abap_true.
          ENDIF.
        ENDLOOP.
        lv_cat_want = xsdbool( lv_cat_part = abap_false OR lv_cat_rest = abap_true ).
      ENDIF.
      " installation without every repository: a catalog comes with its first app. No app of it here means
      " it belongs to a repository that is not selected (the descriptor does not say to which)
      DATA(lv_cat_other) = abap_false.
      DATA(lv_cat_maybe) = abap_false.
      IF lv_want = abap_true AND lv_cat_exists = abap_false.
        DATA(lv_cat_used) = abap_false.
        LOOP AT mt_descriptors TRANSPORTING NO FIELDS WHERE descriptor-launchpad_app-catalog = ls_catalog-id.
          lv_cat_used = abap_true.
          EXIT.
        ENDLOOP.
        IF catalog_comes( i_used = lv_cat_used i_all = all_selected( ) i_new = lv_new_repo ) = abap_false.
          lv_cat_other = abap_true.
          lv_cat_want = abap_false.
          APPEND |catalog { ls_catalog-id }| TO lt_not_here.
        ELSEIF lv_cat_used = abap_false AND all_selected( ) = abap_false.
          lv_cat_maybe = abap_true.
        ENDIF.
      ENDIF.
      APPEND VALUE #( prio = -1 kind = 'Plan' category = 'PLAN_CATALOG' object = 'UIAC' obj_name = ls_catalog-id
                      status = COND #( WHEN lv_cat_exists = lv_cat_want THEN c_ok ELSE c_hint )
                      info = |Catalog "{ VALUE #( ls_catalog-titles[ 1 ]-title OPTIONAL ) }": | &&
                             COND string( WHEN lv_cat_maybe = abap_true THEN `created only if a selected repository uses it`
                                          ELSE plan_word( i_uninst = p_uninst i_exists = lv_cat_exists i_want = lv_cat_want i_noun = `exists` i_verb = `created` ) ) &&
                             COND string( WHEN lv_cat_other = abap_true THEN ` - no app of the selected repositories uses it` )
                      explain = |Technical catalog { ls_catalog-id }| ) TO lt_plan.
      " an uninstall of a part keeps the catalog: missing is nothing it would delete
      IF lv_cat_exists <> lv_cat_want AND ( lv_want = abap_true OR lv_cat_exists = abap_true ).
        APPEND COND string( WHEN lv_cat_maybe = abap_true THEN catalog_maybe( ls_catalog-id ) ELSE |catalog { ls_catalog-id }| ) TO lt_what.
      ENDIF.
      CLEAR lv_catalog.
    ENDLOOP.
    LOOP AT mt_descriptors INTO DATA(ls_desc).
      DATA(lv_obj_want) = xsdbool( lv_want = abap_true
                                   OR ( lv_part = abap_true AND ( lr_selected IS INITIAL
                                                                  OR ls_desc-devclass NOT IN lr_selected ) ) ).
      DATA(ls_su24) = ls_desc-descriptor-su24.
      DATA(lv_objects) = concat_lines_of( table = VALUE string_table( FOR ls_auth IN ls_su24-authorizations
                                                                      ( ls_auth-object ) ) sep = `, ` ).
      SELECT SINGLE @abap_true FROM usobhash AS h
        INNER JOIN usobx_c AS x ON x~name = h~name AND x~type = h~type
        WHERE h~pgmid = 'R3TR' AND h~object = @ls_su24-object AND h~obj_name = @ls_su24-name
        INTO @DATA(lv_su24).
      DATA(lv_su24_exists) = xsdbool( sy-subrc = 0 ).
      DATA(lv_su24_text) = COND string( WHEN ls_su24-object IS INITIAL THEN `no SU24 values`
                                        ELSE |SU24 values { plan_word( i_uninst = p_uninst i_exists = lv_su24_exists i_want = lv_obj_want
                                                                       i_noun = `exist` i_verb = `maintained` ) }| ).
      " a later app on the same service binding: the binding's SU24 values come with its first app
      IF ls_su24-object IS INITIAL AND ls_desc-object = 'SRVB'.
        LOOP AT mt_descriptors INTO DATA(ls_same) WHERE object = 'SRVB' AND obj_name = ls_desc-obj_name.
          IF ls_same-descriptor-su24-object IS NOT INITIAL.
            lv_su24_text = `SU24 values with the first app of the binding`.
          ENDIF.
        ENDLOOP.
      ENDIF.
      DATA(lv_su24_ok) = xsdbool( ls_su24-object IS INITIAL OR lv_su24_exists = lv_obj_want ).
      DATA(ls_app) = ls_desc-descriptor-launchpad_app.
      IF ls_app-semantic_object IS NOT INITIAL.
        SELECT SINGLE @abap_true FROM sui_tm_mm_app
          WHERE cat_id = @ls_app-catalog AND sem_obj = @ls_app-semantic_object AND sem_act = @ls_app-action
          INTO @DATA(lv_app).
        DATA(lv_app_exists) = xsdbool( sy-subrc = 0 ).
        DATA(ls_text) = VALUE #( ls_app-texts[ langu = CONV string( sy-langu ) ]
                                 DEFAULT VALUE #( ls_app-texts[ 1 ] OPTIONAL ) ).
        APPEND VALUE #( prio = -1 kind = 'Plan' category = 'PLAN_APP' object = ls_desc-object obj_name = ls_desc-obj_name
                        status = COND #( WHEN lv_app_exists = lv_obj_want AND lv_su24_ok = abap_true THEN c_ok ELSE c_hint )
                        info = |App "{ ls_text-title }": launchpad app | &&
                               |{ plan_word( i_uninst = p_uninst i_exists = lv_app_exists i_want = lv_obj_want i_noun = `exists`
                                             i_verb = `deployed` ) }, { lv_su24_text }|
                        explain = |{ ls_app-ui5_app_id }: BSP { ls_app-bsp }, { ls_app-semantic_object }-| &&
                                  |{ ls_app-action } in catalog { ls_app-catalog }, SU24 { lv_objects }| ) TO lt_plan.
        IF lv_app_exists <> lv_obj_want AND ( lv_want = abap_true OR lv_app_exists = abap_true ).
          APPEND |launchpad app "{ ls_text-title }"| TO lt_what.
        ENDIF.
        CLEAR lv_app.
      ELSE.
        " a job catalog, or a service binding without launchpad app (SU24 only)
        APPEND VALUE #( prio = -1 kind = 'Plan'
                        category = COND #( WHEN ls_desc-object = 'SAJC' THEN 'PLAN_JOB' ELSE 'PLAN_APP' )
                        object = ls_desc-object obj_name = ls_desc-obj_name
                        status = COND #( WHEN lv_su24_ok = abap_true THEN c_ok ELSE c_hint )
                        info = |{ COND string( WHEN ls_desc-object = 'SAJC' THEN `Job catalog`
                                               ELSE `Service binding (no launchpad app)` ) } | &&
                               |{ ls_desc-obj_name }: { lv_su24_text }|
                        explain = COND #( WHEN lv_objects IS NOT INITIAL THEN |SU24 { lv_objects }| ) ) TO lt_plan.
      ENDIF.
      CLEAR lv_su24.
    ENDLOOP.
    IF mt_descriptors IS INITIAL.
      DATA(lv_listed) = lines( zcl_aik_descriptor=>gs-apps ) + lines( zcl_aik_descriptor=>gs-job_catalogs ).
      APPEND VALUE #( prio = -1 kind = 'Plan' category = 'PLAN_APP' object = 'DEVC' obj_name = p_all status = c_hint
                      info = COND #( WHEN lv_listed = 0
                                       THEN `Apps and job catalogs: none in the installation descriptor ` &&
                                            `(keys apps, jobCatalogs) - no launchpad or SU24 content`
                                     WHEN p_uninst = abap_true
                                       THEN |Apps and job catalogs: { lv_listed } in the installation descriptor, | &&
                                            |none of their service bindings or job catalogs found below { p_all }|
                                     ELSE |Apps and job catalogs: { lv_listed } in the installation descriptor - | &&
                                          |their service bindings and job catalogs come with the repositories | &&
                                          |(shown after the pull)| ) ) TO lt_plan.
    ENDIF.
    " the details of the row first, then what the category means
    LOOP AT lt_plan ASSIGNING FIELD-SYMBOL(<ls_plan>).
      <ls_plan>-explain = COND #( WHEN <ls_plan>-explain IS INITIAL THEN explain( <ls_plan>-category )
                                  ELSE |{ <ls_plan>-explain }. { explain( <ls_plan>-category ) }| ).
    ENDLOOP.
    " business catalog and role of the launchpad: they go with the whole project only (the deployer's
    " step Basis, not with the launchpad developer step P_LPDEV)
    IF lv_part = abap_false AND p_lpdev = abap_false.
      DATA(lv_bcat) = zcl_aik_descriptor=>gs-launchpad-business_catalog.
      IF lv_bcat IS NOT INITIAL.
        " local or cross-client, as the app deployer checks it (it was listed after it was deleted)
        DATA(lv_bcat_page) = |X-SAP-UI2-CATALOGPAGE:{ lv_bcat }|.
        SELECT SINGLE @abap_true FROM /ui2/pb_c_pagem WHERE id = @lv_bcat_page INTO @DATA(lv_bcat_exists).
        IF sy-subrc <> 0.
          SELECT SINGLE @abap_true FROM /ui2/pb_c_page WHERE id = @lv_bcat_page INTO @lv_bcat_exists.
        ENDIF.
        IF lv_bcat_exists = abap_false AND lv_want = abap_true.
          APPEND |business catalog { lv_bcat }| TO lt_what.
        ELSEIF lv_bcat_exists = abap_true AND lv_want = abap_false.
          DATA(lv_stays) = bcat_stays_text( i_bcat = lv_bcat i_shared = bcat_shared( lv_bcat ) ).
        ENDIF.
      ENDIF.
      IF p_role IS NOT INITIAL.
        SELECT SINGLE @abap_true FROM agr_define WHERE agr_name = @p_role INTO @DATA(lv_role).
        SELECT COUNT( * ) FROM agr_users WHERE agr_name = @p_role INTO @DATA(lv_users).
        IF lv_role <> lv_want.
          APPEND |role { p_role }{ COND string( WHEN lv_users > 0 THEN | (+{ lv_users } user assignment(s))| ) }| TO lt_what.
        ENDIF.
      ENDIF.
    ENDIF.
    DATA(lv_verb) = COND string( WHEN p_test = abap_true AND lv_want = abap_true THEN `Would install`
                                 WHEN p_test = abap_true THEN `Would delete`
                                 WHEN lv_want = abap_true THEN `Planned to install`
                                 ELSE `Planned to delete` ).
    " referenced projects the uninstall removes as well (option P_UNREF, rows UNINST_REF)
    LOOP AT mt_issues INTO DATA(ls_unref) WHERE category = 'UNINST_REF' AND status <> c_done.
      APPEND |referenced project { ls_unref-obj_name }| TO lt_what.
    ENDLOOP.
    DATA(lv_what) = COND string( WHEN lt_what IS INITIAL
                                   THEN COND #( WHEN lv_want = abap_true THEN nothing_to_install( mt_issues )
                                                ELSE `Nothing to delete: nothing of the project is installed` )
                                   ELSE |{ lv_verb }: { concat_lines_of( table = lt_what sep = `, ` ) }| ).
    mt_plan_what = lt_what.
    " after a real run: what it did, from the start of the run, and what is still open
    IF p_test = abap_false AND mt_what_start IS NOT INITIAL.
      DATA(lt_done) = VALUE string_table( FOR lv_start IN mt_what_start ( plan_entry( lv_start ) ) ).
      LOOP AT lt_what INTO DATA(lv_open).
        lv_open = plan_entry( lv_open ).
        DELETE lt_done WHERE table_line = lv_open.
      ENDLOOP.
      LOOP AT lt_not_here INTO lv_open.
        DELETE lt_done WHERE table_line = lv_open.
      ENDLOOP.
      " application logs deleted by UNINST_APPLOG ("Deleted N application log(s) ...")
      DATA(lv_logs_deleted) = 0.
      LOOP AT mt_issues INTO DATA(ls_applog) WHERE category = 'UNINST_APPLOG' AND status = c_done.
        FIND PCRE `(?-x)^Deleted (\d+) application log` IN ls_applog-result SUBMATCHES DATA(lv_logs_text).
        IF sy-subrc = 0.
          lv_logs_deleted += CONV i( lv_logs_text ).
        ENDIF.
      ENDLOOP.
      IF lv_logs_deleted > 0.
        APPEND |{ lv_logs_deleted } application logs| TO lt_done.
      ENDIF.
      lv_what = COND #( WHEN lt_done IS NOT INITIAL
                          THEN |{ COND string( WHEN lv_want = abap_true THEN `Installed` ELSE `Deleted` ) }: | &&
                               |{ concat_lines_of( table = lt_done sep = `, ` ) }| ) &&
                COND #( WHEN lt_what IS NOT INITIAL
                          THEN |{ COND string( WHEN lt_done IS NOT INITIAL THEN `; ` ) }still to | &&
                               |{ COND string( WHEN lv_want = abap_true THEN `install` ELSE `delete` ) }: | &&
                               |{ concat_lines_of( table = lt_what sep = `, ` ) }| ).
    ENDIF.
    IF lv_stays IS NOT INITIAL.
      lv_what = |{ lv_what }; { lv_stays }|.
    ENDIF.
    INSERT VALUE #( prio = -2 kind = 'Plan' category = 'PLAN_WHAT' object = 'DEVC' obj_name = p_all status = c_hint
                    info = COND #( WHEN strlen( lv_what ) > 255 THEN |{ substring( val = lv_what len = 252 ) }...|
                                   ELSE lv_what )
                    explain = |{ lv_what }. { explain( 'PLAN_WHAT' ) }| ) INTO lt_plan INDEX 1.
    INSERT LINES OF lt_plan INTO mt_issues INDEX 1.
  ENDMETHOD.


  METHOD detect.
    " Prio 0 - the kit itself: this report up to date (KIT_OUTDATED, warning), its tools (KIT_UPDATE)
    CLEAR: mt_compared, mt_left_out, mt_held_drafts.
    find_kit( ).
    IF p_kitonl = abap_true.
      RETURN.
    ENDIF.
    " Prio 0 - precondition: root package exists with rootLanguageVersion of the descriptor (+ abapGit)
    check_root( ).
    check_root_foreign( ).
    " the packages for Fiori and authorization content receive the project's content (packages, catalogs,
    " apps, moved objects): one that is not the project's stops an installation before any change
    IF p_uninst = abap_false.
      DATA(lt_fac_pkgs) = VALUE string_table( ( CONV string( p_fac ) ) ( CONV string( p_facnac ) ) ).
      LOOP AT lt_fac_pkgs INTO DATA(lv_fac_pkg) WHERE table_line IS NOT INITIAL.
        DATA(lv_fac_why) = COND string(
          WHEN foreign_namespace( lv_fac_pkg ) IS NOT INITIAL THEN |in the received namespace { foreign_namespace( lv_fac_pkg ) }|
          WHEN repo_foreign( lv_fac_pkg ) IS NOT INITIAL THEN repo_foreign( lv_fac_pkg )
          WHEN foreign_above( lv_fac_pkg ) = abap_true THEN `below a package that is not known to be the project's (held, ` &&
                                                            `received namespace, or abapGit could not say)` ).
        CHECK lv_fac_why IS NOT INITIAL.
        add( i_prio = 0 i_kind = c_struct i_category = 'REPO_FOREIGN' i_object = 'DEVC' i_name = CONV #( lv_fac_pkg )
             i_error = abap_true
             i_info = |Package { lv_fac_pkg } for Fiori and authorization content is not known to be the project's | &&
                      |({ lv_fac_why }) - nothing is changed. Choose another package (P_FAC, P_FACNAC) or move it | &&
                      |(SE21), then run again; if abapGit could not say who holds it, just run again| ).
      ENDLOOP.
    ENDIF.

    " Prio 1 - packages: structure and attributes (language version) before any object
    IF has_blocking( ) = abap_false.
      find_missing_packages( ).
      find_package_attributes( ).
      find_fiori_auth( ).
      find_obsolete_packages( ).
      find_record_packages( ).
    ENDIF.

    " Prio 2 - installation: repositories in the order of the descriptor, then activation. A test
    " run shows them also while package repairs are open: what a pull would take over and overwrite
    " is visible before the real run (only a stop, priority 0, hides them)
    IF has_blocking( ) = abap_false OR ( p_test = abap_true AND NOT line_exists( mt_issues[ prio = 0 ] ) ).
      find_foreign_locks( ).
      find_deletion_flag( ).
      find_references( ).
      find_repositories( ).
      find_inactive( ).
    ENDIF.

    " Prio 3 - objects: only when packages and installation are in order. A test run shows the
    " complete plan: the object checks on the current state as well - what a pull
    " brings is checked after it in the real run
    DATA(lv_plan_only) = xsdbool( has_blocking( ) = abap_true AND p_test = abap_true
                                  AND NOT line_exists( mt_issues[ prio = 0 ] ) ).
    IF has_blocking( ) = abap_false OR lv_plan_only = abap_true.
      IF lv_plan_only = abap_true.
        add( i_prio = 3 i_kind = c_struct i_category = 'POSTPONED' i_object = 'DEVC' i_name = CONV #( p_all )
             i_info = `Test run: object checks on the current state - what the pulls bring is checked after them` ).
      ENDIF.
      find_orphan_tadir( ).
      find_drafts_without_tadir( ).
      find_no_package( ).
      find_language_dash( ).
      find_worklist( ).
      find_g4ba_without_hash( ).
      find_orphan_locks( ).
      find_srvb_without_g4ba( ).
      find_g4ba_not_published( ).
      find_su24_empty( ).
      find_content( ).
      find_app_auth( ).
      IF p_wl = abap_true. find_to_worklist( ). ENDIF.
    ELSE.
      add( i_prio = 3 i_kind = c_struct i_category = 'POSTPONED' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = `Object checks follow once packages and installation are in order (a real run does that by itself)` ).
    ENDIF.

    " one row per finding - run-log details (one per file, REPO_DIFFSTAYS) share their key and all stay
    DATA(lt_detect_details) = VALUE tt_issue( FOR ls_d IN mt_issues WHERE ( category = 'LOG_DETAIL' ) ( ls_d ) ).
    DELETE mt_issues WHERE category = 'LOG_DETAIL'.
    SORT mt_issues BY prio kind category object obj_name.
    DELETE ADJACENT DUPLICATES FROM mt_issues COMPARING prio kind category object obj_name.
    APPEND LINES OF lt_detect_details TO mt_issues.
  ENDMETHOD.



  METHOD fix_all.
    " steps of this round for the progress message (dialog only, see FIX)
    CLEAR mv_step_no.
    mv_step_total = REDUCE i( INIT n = 0 FOR ls_open IN mt_issues
                              WHERE ( action IS NOT INITIAL AND status <> c_done ) NEXT n = n + 1 ).
    " the kit's package first: the launchpad and SU24 steps (install and uninstall) call its app deployer
    LOOP AT mt_issues ASSIGNING FIELD-SYMBOL(<ls_kit>)
         WHERE category = 'KIT_UPDATE' AND action IS NOT INITIAL.
      fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_kit> ).
    ENDLOOP.

    " uninstallation: repositories in reverse catalog order, then the rest of the root tree
    IF p_uninst = abap_true.
      DATA(lt_reverse) = repo_install_order( ).
      SORT lt_reverse BY step DESCENDING.
      LOOP AT lt_reverse INTO DATA(ls_reverse).
        LOOP AT mt_issues ASSIGNING FIELD-SYMBOL(<ls_uninst>)
             WHERE obj_name = ls_reverse-package AND action IS NOT INITIAL.
          fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_uninst> ).
          IF p_test = abap_false.
            COMMIT WORK.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
      " the rest once; a step that failed in this round keeps its error (no second call that would
      " overwrite it, e.g. with "Up to date" after a half-done first call) - the next round detects again
      LOOP AT mt_issues ASSIGNING <ls_uninst> WHERE action IS NOT INITIAL AND status <> c_failed.
        fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_uninst> ).   " skips what is done
      ENDLOOP.
      IF p_test = abap_false.
        COMMIT WORK.
      ENDIF.
      RETURN.
    ENDIF.

    " deterministic order: precondition, packages, repositories in catalog order (tools, core,
    " demos, tests), activation - then everything else
    DATA(lt_order) = VALUE string_table( ( `PKG_MISSING` ) ( `PKG_PARENT` ) ( `PKG_REPARENT` ) ( `PKG_TEXT` ) ( `PKG_LANG` ) ( `PKG_ATTR` ) ( `PKG_RECORD` ) ( `FIORI_AUTH` ) ( `PKG_OBSOLETE` )
                                         ( `TADIR_DELFLAG` ) ( `TADIR_STALE` ) ( `REF_PROJECT` ) ( `REPO_MISSING` ) ( `REPO_RELEASE` ) ( `RELEASE_OBJ` )
                                         ( `REPO_PULL` ) ( `REPO_TAKEOVER` ) ( `INACTIVE` ) ).
    LOOP AT lt_order INTO DATA(lv_category).
      IF lv_category CP 'REPO*'.
        LOOP AT repo_catalog( ) INTO DATA(ls_repo).
          LOOP AT mt_issues ASSIGNING FIELD-SYMBOL(<ls_issue>)
               WHERE category = lv_category AND obj_name = ls_repo-package.
            fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_issue> ).
          ENDLOOP.
        ENDLOOP.
      ELSE.
        LOOP AT mt_issues ASSIGNING <ls_issue> WHERE category = lv_category.
          fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_issue> ).
        ENDLOOP.
      ENDIF.
      IF p_test = abap_false.
        COMMIT WORK.
      ENDIF.
    ENDLOOP.

    " the rest once; a step that failed in this round keeps its error (see above)
    LOOP AT mt_issues ASSIGNING <ls_issue> WHERE action IS NOT INITIAL AND status <> c_failed.
      fix( EXPORTING i_test = p_test CHANGING cs_issue = <ls_issue> ).   " skips what is done
    ENDLOOP.
    IF p_test = abap_false.
      COMMIT WORK.
    ENDIF.
  ENDMETHOD.


  METHOD count_status.
    IF i_open_only = abap_true.
      LOOP AT mt_issues TRANSPORTING NO FIELDS WHERE action IS NOT INITIAL AND status = i_status.
        r += 1.
      ENDLOOP.
    ELSE.
      LOOP AT mt_issues TRANSPORTING NO FIELDS WHERE status = i_status.
        r += 1.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD resolve_packages.
    DATA lt_packages TYPE STANDARD TABLE OF devclass WITH EMPTY KEY.

    " object set: S_ROOT, empty = the project below the root package - the packages the installation
    " descriptor names (SUBTREE of P_ALL), never other packages below the root or objects directly in
    " it. The root stays in the set and is excluded again: the range is never empty (an
    " empty range would select every package of the system)
    IF s_root[] IS INITIAL.
      mr_packages = VALUE #( FOR p IN subtree( p_all ) ( sign = 'I' option = 'EQ' low = p ) ).
      APPEND VALUE #( sign = 'E' option = 'EQ' low = p_all ) TO mr_packages.
      RETURN.
    ENDIF.
    SELECT devclass FROM tdevc WHERE devclass IN @s_root INTO TABLE @lt_packages.
    DATA(lv_index) = 1.
    WHILE lv_index <= lines( lt_packages ).
      DATA(lv_parent) = lt_packages[ lv_index ].
      SELECT devclass FROM tdevc WHERE parentcl = @lv_parent INTO TABLE @DATA(lt_sub).
      APPEND LINES OF lt_sub TO lt_packages.
      lv_index += 1.
    ENDWHILE.
    mr_packages = VALUE #( FOR p IN lt_packages ( sign = 'I' option = 'EQ' low = p ) ).
  ENDMETHOD.


  METHOD in_set.
    IF s_pref[] IS NOT INITIAL AND i_name IN s_pref.
      r = abap_true.
    ELSEIF mr_packages IS NOT INITIAL AND i_devclass IS NOT INITIAL AND i_devclass IN mr_packages.
      r = abap_true.
    ENDIF.
  ENDMETHOD.


  METHOD select_tadir.
    " Object set = packages OR object names of the repositories (S_PREF)
    IF mr_packages IS NOT INITIAL.
      SELECT object, obj_name, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @i_object AND devclass IN @mr_packages AND delflag = @space
        INTO TABLE @DATA(lt_by_package).
      INSERT LINES OF lt_by_package INTO TABLE rt.
    ENDIF.
    IF s_pref[] IS NOT INITIAL.
      SELECT object, obj_name, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name IN @s_pref AND delflag = @space
        INTO TABLE @DATA(lt_by_name).
      LOOP AT lt_by_name INTO DATA(ls_row).
        INSERT ls_row INTO TABLE rt.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD primary_tables.
    rt = VALUE #(
      ( object = 'DEVC' table = 'TDEVC'            field = 'DEVCLASS' )
      ( object = 'DDLS' table = 'DDDDLSRC'         field = 'DDLNAME' )
      ( object = 'DCLS' table = 'ACMDCLSRC'        field = 'DCLNAME' )
      ( object = 'DDLX' table = 'DDLXSRC'          field = 'DDLXNAME' )
      ( object = 'SRVD' table = 'SRVDSRC'          field = 'SRVDNAME' )
      ( object = 'SRVB' table = 'SRVB_HEAD'        field = 'SRVB_NAME' )
      ( object = 'G4BA' table = '/IWBEP/I_V4_MSGR' field = 'GROUP_ID' )
      ( object = 'SMIM' table = 'SMIMLOIO'         field = 'LOIO_ID' )
      ( object = 'WAPA' table = 'O2APPL'           field = 'APPLNAME' )
      ( object = 'SICF' table = 'ICFSERVICE'       field = 'ICF_NAME' )
      ( object = 'CLAS' table = 'SEOCLASS'         field = 'CLSNAME' )
      ( object = 'INTF' table = 'SEOCLASS'         field = 'CLSNAME' )
      ( object = 'PROG' table = 'TRDIR'            field = 'NAME' )
      ( object = 'TABL' table = 'DD02L'            field = 'TABNAME' )
      ( object = 'DTEL' table = 'DD04L'            field = 'ROLLNAME' )
      ( object = 'DOMA' table = 'DD01L'            field = 'DOMNAME' )
      ( object = 'SUSH' table = 'USOBHASH'         field = 'NAME' )
      ( object = 'SUSO' table = 'TOBJ'             field = 'OBJCT' )
      ( object = 'BDEF' table = 'PROGDIR'          field = 'NAME' )
      ( object = 'ENHS' table = 'ENHSPOTHEADER'    field = 'ENHSPOT' )
      ( object = 'AUTH' table = 'AUTHX'            field = 'FIELDNAME' )
      ( object = 'SAJC' table = 'APJ_W_JCE_ROOT'   field = 'JOB_CATALOG_ENTRY_NAME' )
      ( object = 'SAJT' table = 'APJ_W_JT_ROOT'    field = 'JOB_TEMPLATE_NAME' )
      " application log object: locked in the run's own request it went, its directory entry stayed
      " and stopped the uninstall
      ( object = 'APLO' table = 'BALOBJ'           field = 'OBJECT' )
      " transport object of a maintenance view and authorization class: abapGit deletes the
      " object but can leave the directory entry (uninstall stops with objects left)
      ( object = 'TOBJ' table = 'OBJH'             field = 'OBJECTNAME' )
      ( object = 'SUSC' table = 'TOBC'             field = 'OCLSS' )
      " OTR texts: TADIR name = package. A pull into a Standard ABAP package can leave an
      " entry without texts that abapGit never deletes (uninstall stops with objects left)
      ( object = 'SOTR' table = 'SOTR_HEAD'        field = 'PAKET' )
      ( object = 'SOTU' table = 'SOTR_HEADU'       field = 'PAKET' ) ).
  ENDMETHOD.


  METHOD object_exists.
    DATA lv_count TYPE i.
    DATA(lv_name) = CONV string( i_name ).
    DATA(lv_where) = ``.

    CASE i_object.
      WHEN 'SICF'.
        " TADIR: ICF name (15) + GUID of the parent node (25)
        lv_where = |ICF_NAME = '{ i_name(15) }' AND ICFPARGUID = '{ i_name+15(25) }'|.
      WHEN 'SUSH'.
        " TADIR: hash (30) + type (2)
        lv_where = |NAME = '{ i_name(30) }' AND TYPE = '{ i_name+30(2) }'|.
      WHEN 'BDEF'.
        " source in an include: name padded with '=' to 30 characters + 'BD'
        DATA(lv_include) = condense( lv_name ).
        WHILE strlen( lv_include ) < 30.
          lv_include = lv_include && `=`.
        ENDWHILE.
        lv_where = |{ i_field } = '{ lv_include }BD'|.
      WHEN OTHERS.
        REPLACE ALL OCCURRENCES OF `'` IN lv_name WITH `''`.
        lv_where = |{ i_field } = '{ lv_name }'|.
    ENDCASE.

    TRY.
        SELECT COUNT(*) FROM (i_table) WHERE (lv_where) INTO @lv_count.
        r = boolc( lv_count > 0 ).
      CATCH cx_sy_dynamic_osql_error.
        " table does not exist on this release: no finding
        r = abap_true.
    ENDTRY.
  ENDMETHOD.


  METHOD tadir_exists.
    SELECT SINGLE @abap_true FROM tadir
      WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name
      INTO @r.
  ENDMETHOD.


  METHOD table_names.
    " names in a source table that are object names of the project (S_PREF)
    CHECK s_pref[] IS NOT INITIAL.
    DATA(lv_fields) = |DISTINCT { i_field }|.
    DATA(lv_where)  = |{ i_field } IN @s_pref{ i_extra }|.
    TRY.
        SELECT (lv_fields) FROM (i_table) WHERE (lv_where) INTO TABLE @rt.
      CATCH cx_sy_dynamic_osql_error.
        CLEAR rt.
    ENDTRY.
  ENDMETHOD.


  METHOD add.
    APPEND VALUE #( prio     = i_prio
                    status   = COND #( WHEN i_error = abap_true    THEN c_failed
                                       WHEN i_action IS NOT INITIAL THEN c_open
                                       WHEN i_warn = abap_true     THEN c_warn
                                       WHEN i_ok = abap_true       THEN c_ok
                                       " a stop (priority 0) without repair is an error - except a stop that only asks for a new start
                                       WHEN i_prio = 0 AND i_category <> 'KIT_RUNNING' AND i_category <> 'GIT_RESTART' THEN c_failed
                                       ELSE c_hint )
                    kind     = i_kind
                    category = i_category
                    object   = i_object
                    obj_name = i_name
                    devclass = i_devclass
                    info     = COND #( WHEN strlen( i_info ) > 255 THEN |{ substring( val = i_info len = 252 ) }...|
                                       ELSE i_info )
                    action   = short_action( i_action )
                    risk     = COND #( WHEN i_action IS INITIAL THEN space
                                       WHEN is_critical( i_category ) = abap_true THEN 'CRITICAL'
                                       ELSE 'SAFE' )
                    explain  = COND #( WHEN strlen( i_info ) > 255 THEN |Full text: { i_info }. { explain( i_category ) }|
                                       ELSE explain( i_category ) ) ) TO mt_issues.
  ENDMETHOD.


  METHOD is_critical.
    " critical = no official API for the change, data is deleted, or uninstall
    r = xsdbool( i_category = 'LANG_DASH' OR i_category = 'DRAFT_NOTADIR' OR i_category = 'G4BA_NOHASH'
              OR i_category = 'RELEASE_OBJ' OR i_category = 'TADIR_DELFLAG' OR i_category CP 'UNINST_*'
              OR i_category = 'PKG_OBSOLETE' OR i_category = 'PKG_REPARENT' OR i_category = 'REPO_TAKEOVER'
              OR i_category = 'REPO_BRANCH' OR i_category = 'REF_PROJECT'
              " code of the repository with the user's authorizations: its effect is not the kit's to judge
              OR i_category = 'REPO_INITCLASS'
              " authorizations of users: role, business catalog, role assignment
              OR i_category = 'ROLE_UPDATE' OR i_category = 'BCAT_UPDATE' OR i_category = 'USER_ASSIGN' ).
  ENDMETHOD.


  METHOD explain.
    " one text per category for human and AI alike: what the repair does, how it reaches a
    " transport landscape, its long-term effect and whether it can be undone
    r = SWITCH #( i_category
      WHEN 'PART_PRE' OR 'PRE_ABAPGIT' OR 'PRE_GITHUB' OR 'PRE_AUTH' OR 'PRE_REQUEST'
                            THEN `Prerequisites: checked before the first change. A red row stops the run there.`
      WHEN 'PART_RUN'       THEN `What the run did, one row per round. A round looks for open steps and runs them; the next ` &&
                                 `one starts from the new state, until nothing is left or a step waits for you.`
      WHEN 'RUN_ROUND'      THEN `One round of the run with the steps it executed.`
      WHEN 'RUN_CHECKS'     THEN `After the last round: init classes, unit tests and ATC of the installed repositories. What ` &&
                                 `they found has its own row.`
      WHEN 'PART_DONE'      THEN `Everything done by this run or already in place. Several rows of the same kind are one row; ` &&
                                 `the run log ZAIK_RUN_ITEM keeps each.`
      WHEN 'PLAN_WHAT'      THEN `Plan (read only): in one line what the run installs or deletes - repositories (with ` &&
                                 `their number of objects for an uninstall), launchpad apps and catalogs, business ` &&
                                 `catalog and role with their user assignments. The rows below show each part.`
      WHEN 'PLAN_REPO'      THEN `Plan (read only): a repository of the installation descriptor - URL, package, whether ` &&
                                 `it is selected and installed. Changes nothing.`
      WHEN 'PLAN_CATALOG'   THEN `Plan (read only): a technical launchpad catalog of the installation descriptor and ` &&
                                 `whether it exists. Changes nothing.`
      WHEN 'PLAN_APP'       THEN `Plan (read only): an app of the installation descriptor (key apps, per service ` &&
                                 `binding) - UI5 app, BSP, semantic object and action, catalog, SU24 objects - and whether launchpad app and ` &&
                                 `SU24 values exist. Changes nothing; the steps are LP_APP and SU24_MISSING (install) or ` &&
                                 `UNINST_LP (uninstall).`
      WHEN 'PLAN_JOB'       THEN `Plan (read only): a job catalog of the installation descriptor (key jobCatalogs) - ` &&
                                 `SU24 objects and whether the SU24 values exist. Changes nothing; the steps are SU24_MISSING and, at ` &&
                                 `level Basis or My user, ROLE_UPDATE (job catalog into the menu of the role P_ROLE).`
      WHEN 'UNINST_ADDED'   THEN `Information: a repository the selection did not name is uninstalled too - it depends ` &&
                                 `on a removed one and cannot stay. Nothing extra happens beyond removing that repository ` &&
                                 `like the others.`
      WHEN 'RUN_STALE'      THEN `Information: an earlier run of the kit stopped before its end - the time limit of a ` &&
                                 `dialog step (TIME_OUT), a short dump (ST22) or a cancel. This run holds the kit's lock, ` &&
                                 `so that run no longer runs: its row in ZAIK_RUN is marked as stopped. This run completes ` &&
                                 `what it left like any repair: inactive objects are activated, a repository whose files ` &&
                                 `still differ from GitHub is pulled again, missing steps run (no background job from ` &&
                                 `the screen - a stopped run is repaired by the next one).`
      WHEN 'NO_AUTH_DEV'    THEN `Stop: the kit has no authorization object of its own. A real run needs S_DEVELOP ` &&
                                 `(activity 02, object type DEVC) for the root package; steps that change SAP tables ` &&
                                 `directly where SAP has no API (TADIR deletion flags and ghost entries, DD02L/DDDDLSRC ` &&
                                 `language version, object tables of drafts) additionally need S_TABU_DIS (activity 02, ` &&
                                 `the tables' authorization groups: as TDDAT gives them, e.g. STRW for TADIR, &NC& for tables without group). A ` &&
                                 `test run names the missing authorization. Nothing is changed without it: run the ` &&
                                 `kit up to the level you have and hand this step over to someone who has it. Not checked: the kit update (local package $ZAIK) and the abapGit ` &&
                                 `user exit for private repositories (local class in $TMP).`
      WHEN 'KIT_RUNNING'    THEN `Hint only: another run of the kit holds the lock on ZAIK_INSTALL_AND_REPAIR ` &&
                                 `(SM12: table RSTABLE) - a job (SM37) or a dialog run. Two runs at once disturb each other, so this run ` &&
                                 `stopped before any check. Start it again when the other run has ended; a lock left by an ` &&
                                 `ended session disappears with it. After a system restart a lock can outlive its job: when ` &&
                                 `no open run's job is running, the row says so - check the job in SM37 (Check status), ` &&
                                 `delete the lock in SM12, start again. The kit never deletes the lock itself.`
      WHEN 'NO_DESCRIPTOR'  THEN `Stop: the installation descriptor (installer/installation-descriptor.json of the entry ` &&
                                 `repository, branch main or P_BRANCH) could not be read or is invalid - nothing was checked. ` &&
                                 `Check the repository URL, the SSL setup (STRUST, as for abapGit) or pass P_DESC.`
      WHEN 'NO_UNINSTALL'   THEN `Stop: the installation descriptor declares the project as not uninstallable with ` &&
                                 `the kit (uninstallable false) - the uninstall mode is not offered on the screen, a ` &&
                                 `SUBMIT with P_UNINST stops here. Nothing was checked or changed.`
      WHEN 'GIT_DEST'       THEN `Stop: private repositories go through the SM59 destination P_GITDST - type G, host ` &&
                                 `github.com, port 443, SSL active (certificate ANONYM), basic authentication with the ` &&
                                 `GitHub user and a token with read access (fine-grained, read-only, expiry date) as ` &&
                                 `password. The kit tests it with a read of the entry repository; fix the destination ` &&
                                 `in SM59 (or renew the token), then run again. Nothing is changed.`
      WHEN 'GIT_RESTART'    THEN `Hint only: this run created the abapGit user exit and stopped. abapGit looks for its exit once per ` &&
                                 `session, so it takes effect with the next start of the kit: same settings, job or dialog. Needed once per system.`
      WHEN 'GIT_EXIT'       THEN `Creates the abapGit user exit ZCL_ABAPGIT_USER_EXIT in $TMP (abapGit's own class API): ` &&
                                 `it holds no token and no destination. A run of the kit with P_GITDST passes the destination and ` &&
                                 `its private repositories in its ABAP memory (ID ZAIK_GIT_LOGIN): only these requests go ` &&
                                 `through the destination; every other user, session and repository works as without the ` &&
                                 `exit (a program calling the kit with SUBMIT AND RETURN keeps the routing in its session, ` &&
                                 `F1 of P_GITDST). Only when there is no exit yet - an exit of kit 0.1 with a fixed ` &&
                                 `destination or a foreign exit is never changed (warning). ` &&
                                 `Not transported; reversible: delete the class in SE24.`
      WHEN 'ROOT_LOCAL'     THEN `Stop: the chosen root package is local ($...) but a request is set - packages below a local ` &&
                                 `package cannot be transported. Choose a transportable root package, or run without request.`
      WHEN 'ROOT_IN_DESC' THEN `Stop, in every mode including uninstall: the chosen root package is, or lies below, a ` &&
                                 `package of the installation descriptor (packages, a repository package or ` &&
                                 `fioriAuthContent) or the run's P_FAC / P_FACNAC. The root is only the parent of ` &&
                                 `the project's packages; choose or create a package above them, or for an installed project leave ` &&
                                 `P_ALL empty. When the row names P_FAC / P_FACNAC: if it is the package the content is or was installed ` &&
                                 `in, give a root above it (or for an uninstall leave P_ALL empty); otherwise give it a package ` &&
                                 `below the root (installation) or leave it empty (uninstall: it would delete that package). ` &&
                                 `Nothing is changed.`
      WHEN 'ROOT_PARENTS'   THEN `Warning: repository packages of the project are installed below another root than the chosen ` &&
                                 `one. An installation moves them below the chosen root (PKG_REPARENT, CRITICAL). To keep them ` &&
                                 `where they are, choose their root (F4).`
      WHEN 'ROOT_LANG'      THEN `Stop: the root package has another ABAP language version than the rootLanguageVersion ` &&
                                 `of the installation descriptor (default AC). The root package is a precondition: ` &&
                                 `the kit never creates or changes it. Set its language version in ADT or SE21 (or use ` &&
                                 `another root package with the right one), then run the report again. Nothing was changed.`
      WHEN 'REF_PROJECT'    THEN `CRITICAL: installs or updates another project the installation descriptor references ` &&
                                 `(references[]: it has its own descriptor) by a run of the kit for its entry repository, ` &&
                                 `without dialog, all its steps (its critical ones too), below the root package it is ` &&
                                 `installed in, else below this root; request P_TRKORR. The child run is in the run log ` &&
                                 `(parent = this run). Its test run decides whether anything is to do. An uninstall of ` &&
                                 `this project removes it only with the option P_UNREF (UNINST_REF).`
      WHEN 'UNINST_REF'     THEN `CRITICAL: uninstalls a referenced project (references[], option P_UNREF) after this ` &&
                                 `project is gone, by a run of the kit for its entry repository: without dialog, all its ` &&
                                 `uninstall steps, at this run's Fiori level, request P_TRKORR (roles P_RLTRK); a child ` &&
                                 `run in the run log. Only when no other installed project names it, its descriptor allows ` &&
                                 `an uninstall and the user has S_DEVELOP for its root (else UNINST_REFKEPT). Reversible ` &&
                                 `only by a new installation.`
      WHEN 'UNINST_REFKEPT' THEN `The referenced project stays installed (option P_UNREF): another installed project ` &&
                                 `names its entry repository, its descriptor says uninstallable false, the user lacks ` &&
                                 `S_DEVELOP for its root package, or only a part of this project is uninstalled - the ` &&
                                 `row text names the reason.`
      WHEN 'REPO_TWICE'     THEN `Warning: abapGit has the same repository for another package than the project uses, for ` &&
                                 `example from an installation by hand. An object lies in one package only, so both ` &&
                                 `registrations claim the same objects. Decide which one stays and uninstall or remove the ` &&
                                 `other in abapGit. Nothing changed by the kit.`
      WHEN 'REPO_FOREIGN'   THEN `Warning: abapGit holds the repository's package for another repository (another URL, or ` &&
                                 `an offline ZIP import) - e.g. SAP demo content installed before. The kit leaves it as ` &&
                                 `it is: no pull, no second registration, no move, no deletion; an uninstall keeps it. ` &&
                                 `To let the kit manage it, remove that registration in abapGit ("Remove", the objects ` &&
                                 `stay) and run again: the kit registers the repository and pulls it. Changes nothing. The project ` &&
                                 `leaves the installed projects all the same: the package is not the project's. When abapGit could not ` &&
                                 `say who holds a package (an error), the package is treated as not the project's for that ` &&
                                 `run; an uninstall of a selected repository then stops before any change (error) - run ` &&
                                 `again when abapGit answers; an unselected one counts as installed (partial uninstall). ` &&
                                 `Also an error, stopping the run before any change: an installation whose root package (P_ALL) ` &&
                                 `abapGit holds for another repository or cannot answer for - if that registration is not needed, remove it in abapGit ` &&
                                 `(Remove, not Uninstall; a new installation can also choose another root), or run ` &&
                                 `again when abapGit answers; an installation whose package for ` &&
                                 `Fiori and authorization content (P_FAC, P_FACNAC) is held by another repository, in a ` &&
                                 `received namespace or below such a package - choose another package or move it (SE21) - ` &&
                                 `or that abapGit could not answer for - run again; ` &&
                                 `a whole-project uninstall when abapGit could not say who holds P_FAC, P_FACNAC, a ` &&
                                 `package of the descriptor's packages or a package above one - run again when abapGit answers.`
      WHEN 'REPO_NAMESPACE' THEN `Warning (uninstall): the repository's package is in a namespace this system only ` &&
                                 `receives (TRNSPACE role C, e.g. SAP's /DMO/ demo content) and the project's entry ` &&
                                 `repository does not live in it. An uninstall never deletes it, whether or not abapGit ` &&
                                 `still registers it - other projects or SAP content may use it. The project leaves the ` &&
                                 `installed projects all the same. To remove it, use abapGit (Uninstall) and SE80 ` &&
                                 `yourself. Changes nothing. As an error: such a package (or one another abapGit ` &&
                                 `repository holds) lies below a repository package of the project, or - when the whole ` &&
                                 `project goes - below another package of the project (packages, Fiori and authorization ` &&
                                 `content); the deletion would take it along, so the whole uninstall stops before any change; ` &&
                                 `move the package out (SE21) and run again; where the row says abapGit could not say who ` &&
                                 `holds it, just run again.`
      WHEN 'DESC_OLDNAMES'  THEN `Hint for the project's author: the installation descriptor uses the old names abapCloud / ` &&
                                 `standardAbap (values of rootLanguageVersion and packages[].languageVersion, keys of ` &&
                                 `templates and fioriAuthContent). Kit 0.3 reads them as AC / NAC; write AC / NAC once ` &&
                                 `the users have kit 0.3 or later (kit 0.2 rejects the new names). Changes nothing.`
      WHEN 'PKG_MISSING'    THEN `Creates the package via the package API with the language version of the installation ` &&
                                 `descriptor and component and transport layer of the template; recorded in ` &&
                                 `P_TRKORR. Long-term: the repositories are pulled into it. Reversible: delete the empty package.`
      WHEN 'NO_REQUEST' THEN `Stops the real run before anything changes: packages of the root tree record changes, ` &&
                                 `so every step needs a request. Without one the package API and abapGit fail late with ` &&
                                 `misleading messages ("already exists in the buffer") and abapGit creates missing ` &&
                                 `packages itself (without parent, component HOME); an uninstall leaves abapGit's object locks behind ` &&
                                 `("is open or being edited by a user"). Enter an open workbench request in P_TRKORR (a released ` &&
                                 `one stops the run as well). A test run shows it as a warning.`
      WHEN 'FAC_MISSING'    THEN `Stops the run: Fiori and authorization content (service group G4BA, SU22 values SUSH, ` &&
                                 `catalog, app) lies in a repository package, and the installation descriptor names no ` &&
                                 `package for it ("fioriAuthContent": {"AC": ..., "NAC": ...}). abapGit ` &&
                                 `would delete the content on the next pull; the deletion fails and the whole pull stops. ` &&
                                 `Add fioriAuthContent to the descriptor (packages outside the repositories) - the kit ` &&
                                 `then moves the content there (FIORI_AUTH). As warning (no stop): the repositories ` &&
                                 `contain service bindings, whose publishing creates such content.`
      WHEN 'PKG_PARENT'     THEN `Moves a package of the descriptor structure that has no parent (e.g. a repository ` &&
                                 `package abapGit created itself) below its parent via the package API, with component and ` &&
                                 `transport layer by rule (template, else the parent) and change recording as the root; ` &&
                                 `recorded in P_TRKORR. Long-term: ABAP Cloud objects of the project may use each other ` &&
                                 `(same component). Reversible in SE21/ADT. The language version: PKG_LANG.`
      WHEN 'PKG_REPARENT'   THEN `CRITICAL: like PKG_PARENT, but the package hangs below another parent today - it may ` &&
                                 `belong to something else. Moves it below the parent of the installation descriptor ` &&
                                 `(package API, recorded in P_TRKORR). Reversible in SE21/ADT.`
      WHEN 'PKG_ATTR'       THEN `Sets software component, transport layer and change recording via the package API ` &&
                                 `(IF_PACKAGE->SET_ALL_ATTRIBUTES); recorded in P_TRKORR, so the follow-on systems get ` &&
                                 `the same attributes. Long-term: decides where changes are transported. Reversible in ` &&
                                 `SE21/ADT; SAP refuses changes that do not fit the content.`
      WHEN 'PKG_TEXT'       THEN `Sets the short text of the package to the one in package.devc.xml of its repository ` &&
                                 `(package API, recorded in P_TRKORR). Reason: abapGit deserializes a package on pull when ` &&
                                 `that file differs from the system (e.g. only the short text) and resets it to Standard ` &&
                                 `ABAP, component HOME, no parent. Reversible in SE21/ADT; the next pull sets the text anyway.`
      WHEN 'PKG_LANG'       THEN `Sets the ABAP language version of the package as the installation descriptor gives it ` &&
                                 `(package API IF_PACKAGE->SET_ALL_ATTRIBUTES with the sign PACKKIND, as abapGit does); ` &&
                                 `recorded in P_TRKORR. Typical cause: a pull reset the package (abapGit deserializes ` &&
                                 `package.devc.xml when it differs from the system). Reversible in SE21/ADT; ` &&
                                 `SAP refuses a version that does not fit the content.`
      WHEN 'FIORI_AUTH'     THEN `Moves the object to the package for Fiori and authorization content (TR_TADIR_INTERFACE) and records it ` &&
                                 `in P_TRKORR. Long-term: abapGit no longer tries to delete it on every pull. Reversible: move back.`
      WHEN 'PKG_OBSOLETE'   THEN `CRITICAL: deletes an empty package of the root tree (with its empty subpackages, abapGit ` &&
                                 `API, recorded in P_TRKORR) that nothing asks for any more: not in the installation ` &&
                                 `descriptor, no repository, no package for Fiori and authorization content - e.g. the ` &&
                                 `packages of an earlier name after FIORI_AUTH moved their content. Directory entries with ` &&
                                 `deletion flag of an open request block the deletion: TR_TADIR_INTERFACE first, if CTS ` &&
                                 `refuses, the entry is deleted directly (the request keeps the deletion). A transport ` &&
                                 `deletes the packages in the follow-on systems as well. Reversible: create the package again.`
      WHEN 'PKG_RECORD'     THEN `Creates a subpackage of a repository that abapGit could not create ("Change recording ` &&
                                 `must be activated") via the package API with change recording, parent from the ` &&
                                 `repository folders, recorded in P_TRKORR; the next pull fills it. Reversible: delete it.`
      WHEN 'TADIR_STALE'    THEN `Deletes a TADIR entry with deletion flag whose object is gone and that is in no open ` &&
                                 `request (the request was released or deleted) via TR_TADIR_INTERFACE. Otherwise CTS ` &&
                                 `still treats the name as recorded: a new package demands change recording, a new ` &&
                                 `object finds no task. Not recorded (nothing to transport). Reversible: not needed.`
      WHEN 'REPO_SYNTAX'    THEN `Error after a pull: a class, interface or program of the repository has a syntax ` &&
                                 `error although abapGit reported it as imported. The kit checks every class, ` &&
                                 `interface and program of the repository after its pull (as the editor does). Fix ` &&
                                 `the source in the repository (Git), then pull again. If the row names an inactive draft, the error ` &&
                                 `may be in the draft: correct and activate it, or go back to the active version. Changes nothing.`
      WHEN 'UNINST_COLLECT' THEN `CRITICAL: objects of the repository are locked in another open request of your own. ` &&
                                 `CTS records an object in one request only, so their deletion could not be recorded ` &&
                                 `in P_TRKORR. The step merges that request into P_TRKORR with the SE09 function ` &&
                                 `(TR_MERGE_REQUESTS, like Request/Task > Merge): its tasks and objects move into ` &&
                                 `P_TRKORR, the merged request is gone. Only when it holds nothing outside the project ` &&
                                 `- otherwise an error that names the object. The deletion follows in the next round, ` &&
                                 `recorded in P_TRKORR. Reversible: no (split the request by hand in SE09).`
      WHEN 'UNINST_LOCKED'  THEN `Error - the uninstall did nothing at all (no repository of the project): objects of it are ` &&
                                 `locked in an open request of another user (or in one of yours while P_TRKORR is ` &&
                                 `empty), and CTS would refuse to record their deletion in P_TRKORR: CTS records an ` &&
                                 `object in one request only. Are the objects in several requests, entering one of them is not ` &&
                                 `enough: release all but one. Release that request in SE09, or enter a request as ` &&
                                 `P_TRKORR (your own requests are then merged into it, UNINST_COLLECT), then start the uninstall again. ` &&
                                 `Duplicate entries in a request block the merge: sort and compress it first (SE09, ` &&
                                 `Utilities). The repositories it uses wait for it. Changes nothing.`
      WHEN 'UNINST_INACT'   THEN `Warning: another user has inactive versions of these objects. An object that was never ` &&
                                 `active cannot always be deleted through abapGit. Best before the uninstall: that user ` &&
                                 `activates or deletes them. If some stay, the result names them: delete them in ADT.`
      WHEN 'UNINST_REQUEST' THEN `The deletions are recorded in this open request. CTS records an object in one request ` &&
                                 `only, so a new installation with another request is blocked until this one is released ` &&
                                 `(SE09). Entries without directory entry or with an inactive version left can stop the ` &&
                                 `release: delete the left version (ADT), or remove the entry from the request (SE09). For deleted objects SE09 ` &&
                                 `may ask whether to release although they have no directory entry: confirm it. ADT can refuse the release ` &&
                                 `without asking, so use SE09.`
      WHEN 'UNINST_IGNORED' THEN `Warning - objects outside the project use this repository, and the uninstall deletes it ` &&
                                 `anyway because the run got the deliberate go S_GO = UNINST_USED (SUBMIT or job, never ` &&
                                 `"Run all steps"). The row names every such object: after the uninstall they cannot be ` &&
                                 `activated, and a new installation of the project re-activates them. Use it only when ` &&
                                 `you may not change those objects and will reinstall the project. Not reversible ` &&
                                 `except by installing the project again.`
      WHEN 'UNINST_USED'    THEN `Error - the uninstall did nothing at all (no repository of the project): objects outside ` &&
                                 `the project use it (CDS select from, association or value help; ABAP types). After ` &&
                                 `the uninstall they could not be activated, and a new installation of the project ` &&
                                 `would fail on them. Uninstall the product they belong to first, then this project; ` &&
                                 `install them again in the reverse order. Deliberate go (SUBMIT, job): S_GO = ` &&
                                 `UNINST_USED - "Run all steps" is no go for it. Changes nothing. The list comes from ` &&
                                 `the where-used index: users the index does not hold (not indexed yet, dynamic calls) ` &&
                                 `are missing - SAPRSEQB rebuilds the index.`
      WHEN 'ACT_FOREIGN'    THEN `Warning: an object outside the project could not be activated during the pull. It uses ` &&
                                 `an object of the project that is not there (yet) - typically another product built on ` &&
                                 `this one, while the repository with the used object is not installed yet. Its ` &&
                                 `activation error stops the activation of the pulled repository. Uninstall the other ` &&
                                 `product first and install it again after this project. Changes nothing.`
      WHEN 'UNINST_ROUTE'   THEN `Error - the uninstall did nothing at all (no repository of the project): its packages ` &&
                                 `record changes into another route than P_TRKORR (local packages need a local ` &&
                                 `request, packages with a transport layer a request with that target). CTS would ` &&
                                 `refuse every deletion. Enter a fitting request and start the uninstall again. Changes nothing.`
      WHEN 'NOT_FINISHED'   THEN `Error of the run itself: it stopped before its last check found nothing open (no ` &&
                                 `progress, round limit), or the same step ran in 3 or more rounds because every ` &&
                                 `round found the same difference again. The installation is not complete although ` &&
                                 `the rows of the steps are green. The row names the repeated step with what was ` &&
                                 `still different after its last run (for a pull: the files), or the steps still ` &&
                                 `open. A CRITICAL step that waits for a go is no error (GO NEEDED, yellow). ` &&
                                 `Changes nothing; fix the cause and start again.`
      WHEN 'LOG_DETAIL'     THEN `Single abapGit message behind a summary row (PULL_LOG, UNINST_LOG), or one file that ` &&
                                 `still differs after a pull (REPO_DIFFSTAYS). Saved with the ` &&
                                 `run (ZAIK_RUN_ITEM), not shown in the result list: double-click the summary row. ` &&
                                 `Changes nothing.`
      WHEN 'LOCKED_IN_REQ'  THEN `Hint only: objects of the installation are locked in another open request than ` &&
                                 `P_TRKORR. CTS records their deletion (uninstall) or new version (pull) only there and ` &&
                                 `refuses P_TRKORR ("No task for editing objects", "Change recording must be activated"). ` &&
                                 `Release the request or merge it into P_TRKORR (SE09) - the owner decides.`
      WHEN 'TADIR_DELFLAG'  THEN `CRITICAL: clears the deletion flag of an existing object directly in TADIR (the API ` &&
                                 `ignores the flag for entries locked in an open request) and records the object in ` &&
                                 `P_TRKORR, so a transport carries the object instead of its deletion. Long-term: abapGit ` &&
                                 `no longer treats it as missing. Reversible: delete the object.`
      ELSE `` ).
    " (split into several SWITCH statements: one statement this long is too long for abaplint)
    CHECK r IS INITIAL.
    r = SWITCH #( i_category
      WHEN 'REPO_MISSING'   THEN `Registers the GitHub repository in abapGit (local setting, not transported) and ` &&
                                 `excludes the folders of the descriptor's packages for other releases. When abapGit refuses a package tree that mixes packages with ` &&
                                 `and without change recording, deletes the empty subpackages with recording (abapGit API, ` &&
                                 `in P_TRKORR; no direct table change; gated by S_TABU_DIS activity 02 for the groups of TADIR, DD02L ` &&
                                 `and DDDDLSRC like the kit's direct table changes; once per repository package in a run) and registers again; the pull (or PKG_RECORD) creates ` &&
                                 `again those that are folders of the repository. Only when every one can go and the repository package ` &&
                                 `records no changes: one with objects (also deleted ones of an open request) in or below it, one ` &&
                                 `that is, or has below or above it, a package that is not the project's, or no S_TABU_DIS - nothing ` &&
                                 `is deleted, the row says what to align (SE21). The test run names the candidates. A deletion that ` &&
                                 `fails stops the deletions: no retry, the row names the deleted ones (take them ` &&
                                 `out of the open request, SE01) and the failure. Long-term: the package is synchronized with GitHub. ` &&
                                 `Reversible: remove the repository in abapGit (objects stay); deleted empty subpackages that are ` &&
                                 `folders of the repository come back with the pull once the registration works, packages of the ` &&
                                 `descriptor in a later round (PKG_MISSING); others do not.`
      WHEN 'REPO_RELEASE'   THEN `Excludes folders for another release (key ` &&
                                 `stacks of the installation descriptor) in the local abapGit settings (not transported, ` &&
                                 `the repository is unchanged). Reversible in the abapGit repository settings.`
      WHEN 'RELEASE_OBJ'    THEN `Warning: objects in a package for another release (a newer one, or not listed in key ` &&
                                 `stacks of the installation descriptor) - they may not work here, but something may ` &&
                                 `still use them, so a run never deletes them. Delete them yourself if unused. Deliberate ` &&
                                 `go (SUBMIT, job): S_GO = RELEASE_OBJ - then CRITICAL: deleted via the abapGit API; ` &&
                                 `the deletion is recorded in P_TRKORR. Directory entries left behind in the ` &&
                                 `open request get the deletion flag directly (no API). A new installation does not need ` &&
                                 `this: the folders are excluded before the first pull. Reversible on a newer release by a pull.`
      WHEN 'REPO_PULL'      THEN `Pulls the repository via the abapGit API: data loss no; all changes are recorded in ` &&
                                 `P_TRKORR (transport). Objects changed in the system or found in another package are never ` &&
                                 `overwritten here - the pull stops and REPO_TAKEOVER lists them. An object that only looks changed, ` &&
                                 `because this system writes it differently from GitHub, counts as unchanged as long as it is ` &&
                                 `exactly as the last pull of the kit left it (run log). Long-term: the system has ` &&
                                 `the GitHub state. Reversible only by pulling an older state.`
      WHEN 'REPO_PINNED'    THEN `abapGit holds the repository at one commit instead of the head of its branch. The kit does ` &&
                                 `that for the entry repository while it pulls, so that descriptor and sources fit together, ` &&
                                 `and releases it afterwards; a stopped run can leave it. The step releases it (abapGit API, ` &&
                                 `no object changes); the next pull takes the head of the branch. A commit you chose yourself ` &&
                                 `for the entry repository is released as well.`
      WHEN 'REPO_STAYS'     THEN `This run asks for a branch (P_BRANCH) the repository does not have, and the descriptor names ` &&
                                 `none for it: the repository stays on the branch it is installed on and is updated from there.`
      WHEN 'REPO_BRANCH'    THEN `Critical: the abapGit repository is on another branch than this run wants (P_BRANCH ` &&
                                 `where GitHub has it, else the branch the descriptor names for it, else main; with P_BRANCH an ` &&
                                 `installed repository without that branch stays where it is). With your go the kit switches it via the abapGit ` &&
                                 `API; the pull after it brings that branch's state into the system, recorded in ` &&
                                 `P_TRKORR. Inactive drafts are not activated before the switch, so the list below can name them. When that pull would overwrite, move or delete objects of this system, the run lists them and stops there ` &&
                                 `(REPO_TAKEOVER needs a new go). Without the go the pull stays on the current branch. Long-term: abapGit and ` &&
                                 `every later run follow the new branch. Reversible by switching back and pulling.`
      WHEN 'REPO_TAKEOVER'  THEN `Critical: the pull would overwrite the listed objects - changed in this system since the ` &&
                                 `last pull, or same-named objects in another package that abapGit would move into the ` &&
                                 `project package. With your go the kit pulls and overwrites them (abapGit API, recorded ` &&
                                 `in P_TRKORR). Local changes are lost; moved objects leave their package. An object that misses a file on ` &&
                                 `GitHub is updated in place, never deleted and created again; that part of it can stay in the system. An inactive ` &&
                                 `draft of a listed object is discarded, else it would be activated over the pulled version; until your go the run ` &&
                                 `does not activate it. Check the whole ` &&
                                 `list first (double-click the row). Reversible only from version management or by restoring the objects.`
      WHEN 'REPO_DATALOSS'  THEN `Warning: GitHub removes a field of these tables or gives it a type that does not hold ` &&
                                 `every old value, so a pull could lose data. The kit leaves these tables as they are and ` &&
                                 `pulls the rest; programs that need the new fields may not work until then. What to do: ` &&
                                 `save the data you need, then pull only these tables in abapGit yourself and confirm the ` &&
                                 `data loss there - or have the field restored on GitHub. Another data element of the same type ` &&
                                 `is pulled without this warning. Nothing changed by the kit.`
      WHEN 'REPO_I18N'      THEN `Information: the repository was pulled at this GitHub state, but these translation files still ` &&
                                 `differ - abapGit does not import translations of every object type on every release. The texts ` &&
                                 `stay as they were: the original language, or an older translation. Programs are not affected. ` &&
                                 `What to do: maintain the texts in the system (SE63), or pull again after an update of abapGit. ` &&
                                 `The files are in the run log. Nothing changed by the kit.`
      WHEN 'REPO_UNREAD'    THEN `Warning: abapGit reported errors while it read these objects from the system, so they look ` &&
                                 `missing or changed. Typical causes: a lost database connection, an object with errors. Run ` &&
                                 `the test again; if the row stays, check the objects. Nothing changed.`
      WHEN 'REPO_OLDSRC'    THEN `The repository was pulled in this run, but the listed sources in the system still differ ` &&
                                 `from GitHub, and abapGit counts them as changed in the system only - the next pull would ` &&
                                 `leave them out. Compare them in abapGit; if the old source is active, activate the object ` &&
                                 `again or restore the file from GitHub there. Nothing changed by the kit.`
      WHEN 'REPO_LOCAL'     THEN `Warning: the listed sources were changed in this system, not on GitHub. A pull does not touch ` &&
                                 `them. Wanted (your own change): push them or leave them. Not wanted: compare them in abapGit ` &&
                                 `and restore them there. Nothing changed by the kit.`
      WHEN 'REPO_DIFFSTAYS' THEN `Warning: the repository was pulled in this or an earlier run, but the same files still differ from ` &&
                                 `GitHub - abapGit writes them differently from the files in Git (for example a final ` &&
                                 `line break or an attribute the system sets). Another pull would change nothing, so the ` &&
                                 `run goes on with the next steps; later runs do not pull because of these files until GitHub has a new state. ` &&
                                 `Changed one of them in this system since? Compare it in abapGit. Each file is in the run log (double-click). Fix: ` &&
                                 `bring the files in the repository in line with what abapGit writes. Nothing changed.`
      WHEN 'INACTIVE_OTHER' THEN `Hint: these objects belong to a repository you did not select. The run neither activates ` &&
                                 `them nor waits for them. Select the repository to activate them, or ask the user named.`
      WHEN 'INACTIVE'       THEN `Records inactive objects in P_TRKORR (RS_CORR_INSERT) and activates them in passes. ` &&
                                 `Long-term: the objects run. Reversible: version management. A warning for one table, data element or domain: ` &&
                                 `its activation failed, SAP kept the new version beside the active one. The check in SE11 names the reason. ` &&
                                 `Correct it on GitHub and pull again; activate it yourself only if no field you need goes.`
      WHEN 'ORPHAN_TADIR'   THEN `Removes the object directory entry of an object that no longer exists ` &&
                                 `(TR_TADIR_INTERFACE). No object, so nothing to transport; blocks new imports otherwise. Not needed to undo.`
      WHEN 'NO_PACKAGE'     THEN `Assigns the object to P_TARGET via TR_TADIR_INTERFACE. Long-term: the object belongs ` &&
                                 `to that package and its transport route. Reversible: assign back.`
      WHEN 'WORKLIST'       THEN `Removes a worklist entry without object or without inactive version via the worklist API. ` &&
                                 `The active version stays as it is. Local only, nothing to transport.`
      WHEN 'SRVB_NO_G4BA'   THEN `Puts the binding into the inactive worklist (API) so that a mass activation takes it. ` &&
                                 `Local only; the activation itself is recorded in a request.`
      WHEN 'TO_WORKLIST'    THEN `Puts the object into the inactive worklist (API) so that a mass activation takes it. ` &&
                                 `Local only; the activation itself is recorded in a request.`
      WHEN 'SU24_EMPTY'     THEN `Hint only: maintain SU24 default values (SU22/SU24 are not part of the repositories).`
      WHEN 'REPO_ERROR'     THEN `abapGit could not read or compare the repository: nobody knows whether there is something ` &&
                                 `to install or update, so the run is not green. Remove the cause in the row and start again. A ` &&
                                 `certificate that is not trusted (CERT_UNTRUSTED): import ISRG Root X1, the root of GitHub's certificates, in ` &&
                                 `STRUST into the SSL client (Anonymous). A private repository: SM59 destination with a GitHub token in P_GITDST.`
      WHEN 'APP_AUTH'       THEN `Read only: lists what the application needs (S_START R3TR G4BA/SAJC <name> - the ` &&
                                 `start check of OData V4 services on S/4 -, SU24 proposals per activity) and checks P_USER with the standard check ` &&
                                 `AUTHORITY_CHECK (another user than yourself needs S_RFC for SU_RAUTH_CHECK_FOR_USER). ` &&
                                 `Changes nothing: the kit changes only the role P_ROLE, at level Basis or My user (ROLE_UPDATE); all ` &&
                                 `other roles belong to the role administration (PFCG).`
      WHEN 'AUTH_REQUEST'   THEN `Hint only: send this text to the role administration (Basis). With SU24 proposals ` &&
                                 `PFCG proposes the values when the service or job catalog is added to the role menu. The Fiori level ` &&
                                 `Basis puts the project's apps and job catalogs into the role P_ROLE, My user also assigns it to P_USER.`
      WHEN 'DEPLOYER'       THEN `Hint only: the app deployer ZFAD_APP_DEPLOYER is missing. It is a tool of the kit's own ` &&
                                 `descriptor and comes with step KIT_UPDATE (local package $ZFAD); the launchpad and SU24 ` &&
                                 `steps run in it.`
      WHEN 'KIT_OUTDATED'   THEN `Warning: this report differs from src/zaik_install_and_repair.prog.abap on GitHub ` &&
                                 `(the branch its repository $ZAIK is registered on, or P_KITSRC). The selection screen checks this when it opens and offers the button ` &&
                                 `"Update kit": it pulls the kit's repository ($ZAIK) and its tools and starts the kit again` &&
                                 `. A run on the old version goes on as it is - no step of the project. Switch off: ` &&
                                 `P_KITCHK = space.`
      WHEN 'KIT_CHECK'      THEN `Warning: the version of the kit on GitHub could not be read - this report was not ` &&
                                 `compared and runs as it is.`
      WHEN 'KIT_UPDATE'     THEN `One row per tool of the kit's own descriptor (installer/installation-descriptor.json of ` &&
                                 `P_KITURL): creates its local package below $TMP if missing, registers its repository ` &&
                                 `(the kit's repository on the branch it is registered on, else main; every other tool on that ` &&
                                 `branch where its repository has it, else main) in abapGit for it and pulls it - the kit's repository in P_KITPKG ($ZAIK: this ` &&
                                 `report and the run log tables ZAIK_RUN and ZAIK_RUN_ITEM; a pasted copy of the report in ` &&
                                 `$TMP is moved there), the app deployer ZFAD_APP_DEPLOYER in $ZFAD. A project run creates ` &&
                                 `a missing tool first (P_KITUPD); an outdated one is only a warning - "Update kit" on the ` &&
                                 `selection screen pulls it. Local objects: not transported, nothing of the installed ` &&
                                 `projects depends on them; an uninstall of a project does not touch them. Reversible: ` &&
                                 `abapGit uninstall of the package (for $ZAIK it deletes the run log).`
      WHEN 'KIT_DESCRIPTOR' THEN `Warning: the kit's own descriptor could not be read, or a tool in it has no URL or no ` &&
                                 `local package ($...). Only the kit's repository is updated; without the app deployer the ` &&
                                 `launchpad and SU24 steps wait (DEPLOYER).`
      WHEN 'LP_CATALOG'     THEN `Via the app deployer (ZFAD_APP_DEPLOYER): ` &&
                                 `creates the technical catalog (UIAC) with SAP's launchpad API CL_SUI_TM_CAT_WRITER ` &&
                                 `in the Standard ABAP package for Fiori and authorization content (P_FACNAC), recorded in P_TRKORR - a ` &&
                                 `transport brings it to the follow-on systems. Never overwrites. Business catalogs, spaces ` &&
                                 `and roles stay with the role administration (client-dependent). Reversible: delete the UIAC.`
      WHEN 'LP_CACHE'       THEN `Via the app deployer (ZFAD_APP_DEPLOYER), once per real run after the launchpad changes of the run ` &&
                                 `(a test run only announces it; there is no option to leave it out): ` &&
                                 `clears the launchpad caches (SAP's report /UI2/INVALIDATE_GLOBAL_CACHES if authorized, else the ` &&
                                 `caches of the own user and P_USER), so users see the new catalogs, apps and roles. No request, no ` &&
                                 `object change; nothing to reverse. If it is not done: transaction /UI2/INVAL_CACHES.`
      WHEN 'LP_APP'         THEN `Via the app deployer (ZFAD_APP_DEPLOYER): creates the launchpad app descriptor item (UIAD: target mapping and tile) with SAP's ` &&
                                 `launchpad API CL_SUI_TM_APP_WRITER in P_FACNAC, recorded in P_TRKORR. Only when the BSP ` &&
                                 `exists; never overwrites (found by catalog, semantic object and action). App and tile ` &&
                                 `ID are derived from catalog, semantic object and action (MD5), so a new installation ` &&
                                 `gets the same IDs and business catalogs keep working. Clear the ` &&
                                 `launchpad caches afterwards (/UI2/INVALIDATE_GLOBAL_CACHES). Reversible: delete the UIAD.`
      WHEN 'SU24_MISSING'   THEN `Via the app deployer (ZFAD_APP_DEPLOYER): writes the SU24 default values of the application (from the installation descriptor) with ` &&
                                 `SAP's SU24 API CL_SU2X_API incl. its consistency check, recorded in P_TRKORR. Only when ` &&
                                 `no SU24 values exist yet. Long-term: PFCG proposes these values for every role that ` &&
                                 `contains the application. If the request does not take the entry, the step fails and SU24 stays unchanged. ` &&
                                 `Reversible: SU24, delete the values.`
      WHEN 'SU24_UPDATE'    THEN `Via the app deployer: objects or values of the installation descriptor are missing in ` &&
                                 `SU24 - added (CL_SU2X_API, recorded in P_TRKORR). Nothing is removed or replaced: your own ` &&
                                 `objects, values and check indicators stay. A value you deleted in SU24 on purpose is added ` &&
                                 `again. Values that are in no request (deployer versions before 0.3 did not record them) are only recorded, ` &&
                                 `not changed. If the request does not take the entry, the step fails and SU24 stays unchanged. ` &&
                                 `Roles take new values with their next merge. Reversible: SU24.`
      WHEN 'SU24_DIFFERS'   THEN `Hint only (app deployer): for an authorization object of the installation descriptor, ` &&
                                 `SU24 proposes values the descriptor does not propose (e.g. * or delete, 06), or has ` &&
                                 `another check indicator. It is your own setting, which is fine, or left from an earlier ` &&
                                 `version of the application: then remove it in SU24 before the role step runs, else the ` &&
                                 `role gets it again. Nothing is changed here. Objects the descriptor does not name, and ` &&
                                 `single values in a field it leaves open, are not named.`
      WHEN 'SU24_WAITING'   THEN `Hint only: the application has no hash yet (USOBHASH) - it appears after the service ` &&
                                 `binding is activated; the next run writes the SU24 values.`
      WHEN 'GW_CACHE'       THEN `After a pull or uninstall the kit clears the gateway cache (a test run only announces it; there ` &&
                                 `is no option to leave it out; SAP report ` &&
                                 `/IWFND/R_MED_CACHE_CLEANUP, like transaction /IWFND/CACHE_CLEANUP) and recalculates the ` &&
                                 `UI5 app index of the apps (/UI5/APP_INDEX_CALCULATE). Otherwise the hub may still know the ` &&
                                 `old service groups and the apps fail with "Failed to load UI5 component", and browsers keep the old ` &&
                                 `version of an updated app. The cleanup is system-wide (all ` &&
                                 `models of all services; the hub rebuilds them on the next call, the first calls are slower). No objects ` &&
                                 `change, nothing to transport; in follow-on systems do the same after the import.`
      WHEN 'LP_APP_HIDDEN'  THEN `Hint only: the app is or will be in the technical catalog, but users see a tile only through the ` &&
                                 `business catalog and the role. Level Developer changes neither. Run again with level Basis ` &&
                                 `(P_LPBAS): BCAT_UPDATE and ROLE_UPDATE add what is missing. Without the authorization for ` &&
                                 `that, send this row to the role administration.`
      WHEN 'ROLE_NEXT'      THEN `Hint only: level Developer installs apps and jobs, but creates no role and no business catalog, so ` &&
                                 `users see no tile yet. Level Basis creates both. In a system that delivers to production the role ` &&
                                 `administration usually builds its own roles. With SAP_ALL a role is needed only for the tiles.`
      WHEN 'REQUEST_SHARED' THEN `Hint only: a request is transported as a whole. When the optional repositories (e.g. demos) must ` &&
                                 `not reach the follow-on systems, uncheck them now and install them in a second run with another ` &&
                                 `request. After the real run their objects are in this request.`
      WHEN 'LP_BROKEN_REF'  THEN `Hint only: business catalogs (role administration) reference tiles ` &&
                                 `or target mappings of the technical catalog that no longer exist - after an uninstall ` &&
                                 `and a new installation of apps that an older kit had created with random IDs (today ` &&
                                 `the IDs are stable), or after apps were changed by hand. The kit repairs only the ` &&
                                 `business catalog P_BCAT of this client (P_LPBAS/P_LPUSR: BCAT_UPDATE of the app deployer, ` &&
                                 `local); for the others ` &&
                                 `in the Launchpad Content Manager remove the broken references and add the apps of the ` &&
                                 `technical catalog again.`
      WHEN 'UNINST_LP_REF'  THEN `Hint only (uninstall): business catalogs reference apps of this technical catalog. The ` &&
                                 `uninstall deletes the apps - until the project is installed again these business catalogs ` &&
                                 `show nothing for them (an open error in the system). A new installation creates the ` &&
                                 `apps with the same IDs (derived from catalog, semantic object and action), so the ` &&
                                 `references work again without changes. Apps created by an older kit had random IDs: ` &&
                                 `their references stay broken (see LP_BROKEN_REF).`
      ELSE `` ).
    CHECK r IS INITIAL.
    r = SWITCH #( i_category
      WHEN 'CONTENT'        THEN `Hint only: which service bindings and job catalogs below the root package have ` &&
                                 `deployment data in the installation descriptor (keys apps and jobCatalogs: launchpad ` &&
                                 `app, SU24 values) - read the descriptor to see what is created. Catalog titles come ` &&
                                 `from the installation descriptor (launchpad.catalogs).`
      WHEN 'CONTENT_ERROR'  THEN `Hint only: content of the installation descriptor cannot be created, e.g. an app in a ` &&
                                 `missing catalog that the descriptor does not name (launchpad.catalogs), or the app ` &&
                                 `deployer reports invalid content. Its content is not created - correct the descriptor.`
      WHEN 'UNINST_LP'      THEN `CRITICAL (uninstall): deletes the launchpad apps that the installation descriptor ` &&
                                 `defines for the repository and the catalogs only they use (SAP launchpad API, recorded in ` &&
                                 `P_TRKORR) and all SU24 values of its applications, your own additions included (SU24 API CL_SU2X_API, recorded ` &&
                                 `in P_TRKORR; otherwise they keep its authorization objects alive). Runs before the purge ` &&
                                 `because the service bindings and job catalogs that tie the content to the ` &&
                                 `repository go with it. Apps, SU24 values and catalogs are deleted ` &&
                                 `by the app deployer (ZFAD_APP_DEPLOYER). With P_LPBAS/P_LPUSR the deployer first removes the ` &&
                                 `assignment of P_ROLE to P_USER, the references of the apps in the business catalog ` &&
                                 `P_BCAT (local) and the role P_ROLE if the deployer created it (comment ` &&
                                 `line; PFCG API, recorded in P_RLTRK). The business catalog itself stays. When only a part of the project goes, the role and its users stay: only the ` &&
                                 `catalogs and jobs of the part leave its menu. Reversible: new installation.`
      WHEN 'REPO_INITCLASS' THEN `Init class of the repository (installation descriptor, key initClass; P_INIT): after the ` &&
                                 `pulls and before the checks the kit runs this class of the repository's package tree ` &&
                                 `(IF_OO_ADT_CLASSRUN, as F9 in ADT does) - e.g. a translation run or test data. What it ` &&
                                 `does and records is the repository's business; its output is the result of the row, an ` &&
                                 `exception an error (its open database changes are rolled back). CRITICAL: code of the ` &&
                                 `repository with your user - it runs with "Run all steps" or a click on the row, with ` &&
                                 `"Run safe steps" it waits for your go. Not undone by an uninstall; a test run only names it.`
      WHEN 'VERIFY_UNIT'    THEN `Check after a real installation (P_VERIFY): ABAP Unit tests of the repository with ` &&
                                 `risk level harmless (SAP API CL_AUCV_TASK). A failed test is an error. Changes nothing; ` &&
                                 `details in ADT or SE80 (run the unit tests of the package).`
      WHEN 'VERIFY_ATC'     THEN `Check after a real installation (P_VERIFY): ATC with the system default check variant ` &&
                                 `(released SAP API CL_SATC_API) for all objects of the repository. Priority 1 findings are ` &&
                                 `a warning: Standard ABAP objects checked with an ABAP Cloud variant report by design. ` &&
                                 `Changes nothing; details in the ATC result list (ADT: ATC Problems, transaction ATC).`
      WHEN 'UNINST_AUTH'      THEN `Warning (uninstall): these authorization objects of the repository stay because a ` &&
                                 `role or SU24 values outside the repositories use them - deleting them would break those ` &&
                                 `roles. They go with the next uninstall once the roles no longer use them (PFCG; the ` &&
                                 `role P_ROLE of the deployer with P_LPBAS/P_LPUSR). A new installation takes them over.`
      WHEN 'ROLE_UPDATE'    THEN `Normal on a first installation. ` &&
                                 `Via the app deployer, step Basis (only with P_LPBAS/P_LPUSR): creates the PFCG role P_ROLE ` &&
                                 `(comment line marks it as created by the deployer) or extends an existing role (except SAP roles): ` &&
                                 `technical catalog(s) into the menu (as SAP does with SAP_*_TCR_T roles), also the job catalogs of the ` &&
                                 `installation descriptor (key jobCatalogs), authorizations from the SU24 ` &&
                                 `default values merged with the existing ones, no * (fields without default value stay open), profile ` &&
                                 `generated - PFCG APIs (PRGN_*, CL_PFCG_MENU_MODIFY), recorded in the customizing request P_RLTRK (roles have ` &&
                                 `no package; required when the client records customizing changes, NO_ROLE_REQ). Long-term: users of the role can start the apps and schedule the jobs, with all ` &&
                                 `their SU24 values (e.g. delete for a clean-up job). Reversible: uninstall or PFCG.`
      WHEN 'NO_ROLE_REQ'    THEN `Stop (test run: warning): the steps Basis and My user create, change or delete the PFCG ` &&
                                 `role P_ROLE - client customizing without package. When the client records customizing changes ` &&
                                 `(SCC4), they need a modifiable customizing request in the field "Customizing request for roles" ` &&
                                 `(P_RLTRK), so that the transport landscape gets the same role. Create one in SE09/SE10 or choose ` &&
                                 `the step Developer (roles left to the role administration). The business catalog P_BCAT stays ` &&
                                 `local in this client (no request). Nothing was changed.`
      WHEN 'ROLE_MISSING'   THEN `Hint only (app deployer): the role does not exist and its option "create if missing" is off.`
      WHEN 'ROLE_WAITING'   THEN `Hint only (app deployer, P_LPBAS/P_LPUSR): the technical catalog does not exist yet - the role ` &&
                                 `takes it once it exists; run again after LP_CATALOG.`
      WHEN 'ROLE_FOREIGN'   THEN `Hint only (app deployer, P_LPBAS/P_LPUSR): P_ROLE is an SAP role (SAP_*, SAP namespace) - never ` &&
                                 `changed. Copy it to the customer namespace and use the copy as P_ROLE.`
      WHEN 'ROLE_STALE'     THEN `Hint only (app deployer, P_LPBAS/P_LPUSR): the active profile of the role does not match its ` &&
                                 `authorization data (e.g. saved in PFCG without generating) - users work with the old ` &&
                                 `authorizations. Generate the profile in PFCG.`
      WHEN 'ROLE_SURPLUS'   THEN `Hint only (app deployer, P_LPBAS/P_LPUSR): the role holds standard values that SU24 of ` &&
                                 `its applications no longer proposes, e.g. * or delete (06) removed in SU24. They stay ` &&
                                 `until the authorizations are merged again: that takes them away from the users, so it is ` &&
                                 `not done for this reason alone. Merge in PFCG and generate the profile. Values changed ` &&
                                 `in PFCG are not named.`
      WHEN 'ROLE_OPEN'      THEN `Hint only (app deployer, P_LPBAS/P_LPUSR): the role has fields without a value (SU24 has no ` &&
                                 `default value, e.g. which processes a monitoring app shows). Nothing is filled with * - maintain ` &&
                                 `them in PFCG first, then generate the profile there. This run generates none while a field is open: ` &&
                                 `a new role grants nothing until then, an existing one keeps its old profile. PFCG itself asks and ` &&
                                 `then generates with empty values: the users see empty lists, without an error. Users with SAP_ALL ` &&
                                 `need no profile of this role, only its menu (the tiles).`
      WHEN 'BCAT_UPDATE'    THEN `Normal on a first installation. ` &&
                                 `Via the app deployer, step Basis (only with P_LPBAS/P_LPUSR and P_BCAT): creates the business ` &&
                                 `catalog P_BCAT if missing and adds a reference to every tile and target mapping of the technical ` &&
                                 `catalog(s); references to apps that no longer exist are removed, other entries stay. SAP's page builder ` &&
                                 `API /UI2/CL_PB_API_CATALOG_PUB (customizing layer). LOCAL: only this client, no package, NOT transported, ` &&
                                 `no request - repeat in every client and system (or Launchpad Content Manager /UI2/FLPCM_CUST). Roles that ` &&
                                 `contain P_BCAT show the apps. Uninstall (UNINST_LP) removes the references of the apps. Reversible: ` &&
                                 `/UI2/FLPCM_CUST.`
      WHEN 'BCAT_MISSING'   THEN `Hint only (app deployer): the business catalog does not exist and its option "create if ` &&
                                 `missing" is off.`
      WHEN 'BCAT_FOREIGN'   THEN `Hint only (app deployer, P_LPBAS/P_LPUSR): P_BCAT exists as cross-client business catalog ` &&
                                 `(configuration layer). The page builder API records such a change only with a dialog, so it is not ` &&
                                 `changed: add the apps of the technical catalog(s) in /UI2/FLPCM_CONF.`
      WHEN 'USER_ASSIGN'    THEN `Normal on a first installation. ` &&
                                 `Via the app deployer, step My user (only with P_LPUSR): assigns P_ROLE to P_USER (adds it, ` &&
                                 `other roles stay; PRGN_RFC_ADD_USERS), user comparison for the role (RHAUTUPD_NEW, like PFUD) and clears ` &&
                                 `the launchpad cache of the user. Only for a role the deployer created. Changes the ` &&
                                 `authorizations of that user, only in this client. Reversible: uninstall or SU01/PFCG.`
      WHEN 'USER_WAITING'   THEN `Hint only (app deployer, P_LPUSR): the role does not exist yet - it is created by ` &&
                                 `ROLE_UPDATE, then run again.`
      WHEN 'NO_AUTH'        THEN `App deployer: a chosen step did not run, so the run is not complete. The user running the kit lacks authorizations that SAP's APIs of ` &&
                                 `one deployer step check (named in the row) - the step is skipped. Run the kit up to the ` &&
                                 `level you have and hand this step over to someone who has it (with the deployer on its own or the kit).`
      WHEN 'CAT_MISSING'    THEN `Hint only (app deployer): the technical catalog does not exist and its option "create if ` &&
                                 `missing" is off - not created by the kit itself.`
      WHEN 'LANG_DASH'      THEN `CRITICAL: sets the ABAP language version directly in the DDIC table (no SAP API for ` &&
                                 `this repair). Not transported by itself: activate the object afterwards so that a ` &&
                                 `request carries it, or repeat the repair in every system. Reversible only by the same direct change.`
      WHEN 'DRAFT_NOTADIR'  THEN `CRITICAL: deletes the rows of a source without TADIR entry directly from its tables ` &&
                                 `(ADT cannot delete it). The data is gone, nothing is transported - repeat in every system ` &&
                                 `where it occurs. Not reversible (pull the object again if it was needed).`
      WHEN 'G4BA_NOHASH'    THEN `CRITICAL: deletes a service group created by table copy (no USOBHASH) directly from its ` &&
                                 `tables; activating the binding creates it again properly. Not transported; not reversible.`
      WHEN 'UNINST_JOB'     THEN `CRITICAL (uninstall): deletes the scheduled jobs (status scheduled or released) that run ` &&
                                 `code of the repository: application jobs of its job catalogs with SAP's API ` &&
                                 `CL_APJ_RT_API=>CANCEL_JOB, other jobs with a step that runs one of its programs with ` &&
                                 `BP_JOB_DELETE. Runs before the purge, which deletes the catalogs and programs (the jobs ` &&
                                 `would fail); afterwards it resets SAP's APJ design-time buffer of the session ` &&
                                 `(CL_APJ_DT_CONTROLLER=>RESET), otherwise the purge cannot delete the job catalogs in ` &&
                                 `the same run. Jobs are local to the system and client, nothing is transported - repeat ` &&
                                 `the uninstall in every system. Finished jobs stay (SAP's job reorganization removes them). ` &&
                                 `Not reversible: schedule the jobs again after a new installation.`
      WHEN 'UNINST_JOB_RUN' THEN `Warning (uninstall): jobs that run code of the repository are active. The uninstall ` &&
                                 `of the repository waits - deleting their code would break them. Start the uninstall ` &&
                                 `again when SM37 shows them finished; until then the project stays in the installed projects.`
      WHEN 'UNINST_APPLOG'  THEN `CRITICAL (uninstall): deletes the application logs (SLG1) of the log objects of the ` &&
                                 `repository in this client (BAL_DB_DELETE). Runs before the purge, which deletes the ` &&
                                 `log objects. Logs are data, nothing is transported - other clients and systems keep ` &&
                                 `theirs (uninstall there or delete them with SLG2 - a log protected until its expiry date only after it). ` &&
                                 `Not reversible.`
      WHEN 'UNINST_OBJ'     THEN `CRITICAL: deletes all objects of the repository incl. table data (abapGit purge, ` &&
                                 `recorded in P_TRKORR - a transport deletes them in the follow-on systems too). Leftover ` &&
                                 `directory entries without object and the deletion flags of the open request are removed ` &&
                                 `directly, so a new installation starts clean. Not reversible except by a new installation. ` &&
                                 `On the root package (row "Root tree"): the objects of the project's packages below the root ` &&
                                 `(Fiori and authorization content) and of every package below them, deleted with the abapGit API without a ` &&
                                 `purge - the root, objects directly in it and the other packages below the root stay (a foreign ` &&
                                 `package below the project's packages stops the uninstall, REPO_NAMESPACE); the empty packages go ` &&
                                 `afterwards (UNINST_PKG).`
      WHEN 'UNINST_PKG'     THEN `CRITICAL: deletes the empty packages (abapGit API, recorded). Before that, TADIR entries ` &&
                                 `with deletion flag of the open request are removed (TR_TADIR_INTERFACE, directly where CTS ` &&
                                 `refuses) - the request keeps the deletion. ` &&
                                 `Reversible by a new installation.`
      WHEN 'UNINST_REPO'    THEN `CRITICAL: removes the abapGit registration (local, not transported). Reversible: register again.`
      ELSE `` ).
  ENDMETHOD.


  METHOD find_orphan_tadir.
    LOOP AT primary_tables( ) INTO DATA(ls_primary).
      LOOP AT select_tadir( ls_primary-object ) INTO DATA(ls_tadir).
        IF object_exists( i_object = ls_primary-object i_name = ls_tadir-obj_name
                          i_table  = ls_primary-table  i_field = ls_primary-field ) = abap_false.
          " locked in an open request (e.g. the deletion of the object is recorded there): the entry
          " cannot be deleted before the release - a hint, the first run after the release removes it
          SELECT SINGLE h~trkorr, h~strkorr FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
            WHERE e~pgmid = 'R3TR' AND e~object = @ls_primary-object AND e~obj_name = @ls_tadir-obj_name
              AND h~trstatus IN ( 'D', 'L' )
            INTO @DATA(ls_lock).
          IF sy-subrc = 0.
            add( i_kind = c_git i_category = 'ORPHAN_TADIR' i_object = ls_primary-object
                 i_name = ls_tadir-obj_name i_devclass = ls_tadir-devclass
                 i_info = |No object in { ls_primary-table }, TADIR entry locked in open request | &&
                          |{ COND #( WHEN ls_lock-strkorr IS NOT INITIAL THEN ls_lock-strkorr ELSE ls_lock-trkorr ) } | &&
                          |(records the deletion): removed by the first run after the release| ).
          ELSE.
            add( i_kind = c_git i_category = 'ORPHAN_TADIR' i_object = ls_primary-object
                 i_name = ls_tadir-obj_name i_devclass = ls_tadir-devclass
                 i_info = |No object in { ls_primary-table }: the TADIR entry is left over and blocks new imports | &&
                          |with this name|
                 i_action = 'Delete TADIR entry' ).
          ENDIF.
          CLEAR ls_lock.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_drafts_without_tadir.
    LOOP AT primary_tables( ) INTO DATA(ls_primary)
         WHERE object = 'DDLS' OR object = 'DCLS' OR object = 'DDLX' OR object = 'SRVD' OR object = 'SRVB'.
      LOOP AT table_names( i_table = ls_primary-table i_field = ls_primary-field ) INTO DATA(lv_name).
        IF tadir_exists( i_object = ls_primary-object i_name = lv_name ) = abap_false.
          add( i_kind = c_git i_category = 'DRAFT_NOTADIR' i_object = ls_primary-object i_name = lv_name
               i_info = |Source in { ls_primary-table } without TADIR entry: ADT can neither open nor delete it|
               i_action = 'Delete source' ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_no_package.
    CHECK s_pref[] IS NOT INITIAL.
    SELECT t~object, t~obj_name, t~devclass
      FROM tadir AS t
      LEFT OUTER JOIN tdevc AS d ON d~devclass = t~devclass
      WHERE t~pgmid    = 'R3TR'
        AND t~object   <> 'DEVC'
        AND t~obj_name IN @s_pref
        AND t~delflag  = @space
        AND t~devclass NOT LIKE '$%'
        AND d~devclass IS NULL
      INTO TABLE @DATA(lt_rows).
    LOOP AT lt_rows INTO DATA(ls_row).
      add( i_kind = c_git i_category = 'NO_PACKAGE' i_object = ls_row-object i_name = ls_row-obj_name
           i_devclass = ls_row-devclass
           i_info = COND string( WHEN ls_row-devclass IS INITIAL
                                 THEN `No package: no software component, transport or abapGit folder`
                                 ELSE |Package { ls_row-devclass } does not exist: the object is outside every repository| ) &&
                    COND string( WHEN p_target IS INITIAL
                                 THEN ` - assign a package in SE80/ADT (the repair needs P_TARGET, SUBMIT only)` )
           i_action = COND string( WHEN p_target IS NOT INITIAL THEN |Move to { p_target }| ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD find_language_dash.
    DATA(lt_checks) = VALUE string_table( ( `DD02L;TABNAME;TABL` ) ( `DDDDLSRC;DDLNAME;DDLS` ) ).
    LOOP AT lt_checks INTO DATA(lv_check).
      SPLIT lv_check AT ';' INTO DATA(lv_table) DATA(lv_field) DATA(lv_object).
      LOOP AT table_names( i_table = CONV #( lv_table ) i_field = CONV #( lv_field )
                           i_extra = ` AND ABAP_LANGUAGE_VERSION = '-'` ) INTO DATA(lv_name).
        add( i_kind = c_git i_category = 'LANG_DASH' i_object = CONV #( lv_object ) i_name = lv_name
             i_info = |Language version '-' in { lv_table } (abapGit "Ignore"): cannot be activated or deleted|
             i_action = |Set language version '{ p_langv }'| ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_worklist.
    SELECT DISTINCT object, obj_name FROM dwinactiv
      WHERE object IN ( 'DDLS', 'DCLS', 'DDLX', 'SRVD', 'SRVB', 'BDEF', 'TABL', 'DTEL', 'DOMA', 'PROG', 'CLAS', 'INTF' )
      INTO TABLE @DATA(lt_rows).
    LOOP AT lt_rows INTO DATA(ls_row).
      DATA(lv_name) = CONV sobj_name( ls_row-obj_name ).
      CHECK in_set( lv_name ) = abap_true.
      IF tadir_exists( i_object = ls_row-object i_name = lv_name ) = abap_false.
        add( i_kind = c_git i_category = 'WORKLIST' i_object = ls_row-object i_name = lv_name
             i_info = `In the inactive worklist, but no TADIR entry: every mass activation stumbles over it`
             i_action = 'Remove from worklist' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_g4ba_without_hash.
    LOOP AT select_tadir( 'G4BA' ) INTO DATA(ls_g4ba).
      DATA(lv_hash) = abap_false.
      SELECT SINGLE @abap_true FROM usobhash
        WHERE pgmid = 'R3TR' AND object = 'G4BA' AND obj_name = @ls_g4ba-obj_name
        INTO @lv_hash.
      IF lv_hash = abap_false
         AND object_exists( i_object = 'G4BA' i_name = ls_g4ba-obj_name
                            i_table = '/IWBEP/I_V4_MSGR' i_field = 'GROUP_ID' ) = abap_true.
        add( i_kind = c_git i_category = 'G4BA_NOHASH' i_object = 'G4BA' i_name = ls_g4ba-obj_name
             i_devclass = ls_g4ba-devclass
             i_info = `No USOBHASH (G4BA from a table copy): SU24 does not find the service. Activate the SRVB afterwards`
             i_action = 'Delete G4BA' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_orphan_locks.
    SELECT trkorr, object, lokey FROM tlock
      WHERE lokey LIKE 'Z%' OR lokey LIKE 'Y%' OR lokey LIKE '/%'
      INTO TABLE @DATA(lt_locks).
    LOOP AT lt_locks INTO DATA(ls_lock).
      " base name: lock keys are padded with null bytes and may carry suffixes (sub-object, ADIR, ...)
      DATA(lv_key) = CONV string( ls_lock-lokey ).
      FIND FIRST OCCURRENCE OF REGEX `^[A-Z0-9_/]+` IN lv_key MATCH LENGTH DATA(lv_len).
      CHECK sy-subrc = 0.
      DATA(lv_base) = substring( val = lv_key len = lv_len ).
      DATA(lv_name) = CONV sobj_name( lv_base ).
      CHECK in_set( lv_name ) = abap_true.
      SELECT trkorr FROM e070
        WHERE trkorr = @ls_lock-trkorr OR strkorr = @ls_lock-trkorr
        INTO TABLE @DATA(lt_requests).
      DATA(lv_found) = abap_false.
      IF lt_requests IS NOT INITIAL.
        " any object type: the request may hold the object as R3TR or as LIMU sub-object
        DATA(lv_like) = |{ lv_base }%|.
        SELECT obj_name FROM e071
          FOR ALL ENTRIES IN @lt_requests
          WHERE trkorr = @lt_requests-trkorr AND obj_name LIKE @lv_like
          INTO TABLE @DATA(lt_e071).
        lv_found = boolc( lt_e071 IS NOT INITIAL ).
      ENDIF.
      IF lv_found = abap_false.
        add( i_kind = c_git i_category = 'LOCK_ORPHAN' i_object = ls_lock-object i_name = lv_name
             i_info = |Locked in { ls_lock-trkorr } without entry in the request: blocks moving and deleting. Release the request| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_srvb_without_g4ba.
    LOOP AT select_tadir( 'SRVB' ) INTO DATA(ls_srvb).
      CHECK object_exists( i_object = 'SRVB' i_name = ls_srvb-obj_name
                           i_table = 'SRVB_HEAD' i_field = 'SRVB_NAME' ) = abap_true.
      IF object_exists( i_object = 'G4BA' i_name = ls_srvb-obj_name
                        i_table = '/IWBEP/I_V4_MSGR' i_field = 'GROUP_ID' ) = abap_false.
        add( i_kind = c_follow i_category = 'SRVB_NO_G4BA' i_object = 'SRVB' i_name = ls_srvb-obj_name
             i_devclass = ls_srvb-devclass
             i_info = `Service binding not activated: no service group, the service cannot be published and SU24 does not find it`
             i_action = 'To worklist (then activate)' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_g4ba_not_published.
    DATA lv_count TYPE i.
    LOOP AT select_tadir( 'G4BA' ) INTO DATA(ls_g4ba).
      CHECK object_exists( i_object = 'G4BA' i_name = ls_g4ba-obj_name
                           i_table = '/IWBEP/I_V4_MSGR' i_field = 'GROUP_ID' ) = abap_true.
      DATA(lv_where) = |GROUP_ID = '{ ls_g4ba-obj_name }'|.
      TRY.
          SELECT COUNT(*) FROM ('/IWFND/C_V4_MSGR') WHERE (lv_where) INTO @lv_count.
        CATCH cx_sy_dynamic_osql_error.
          CONTINUE.
      ENDTRY.
      IF lv_count = 0.
        add( i_kind = c_follow i_category = 'G4BA_NOPUBL' i_object = 'G4BA' i_name = ls_g4ba-obj_name
             i_devclass = ls_g4ba-devclass
             " the service of an app of the installation descriptor: the run is not green without it
             i_warn = xsdbool( line_exists( zcl_aik_descriptor=>gs-apps[ service_binding = condense( CONV string( ls_g4ba-obj_name ) ) ] ) )
             i_info = `Service group not published: the app gets no data. /IWFND/V4_ADMIN, Publish Service Groups, alias LOCAL` ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_su24_empty.
    " registered applications (USOBHASH) of the object set without SU24 values
    DATA(ls_content) = content( ).
    DATA(lt_apps) = VALUE tt_tadir( ).
    INSERT LINES OF select_tadir( 'G4BA' ) INTO TABLE lt_apps.
    INSERT LINES OF select_tadir( 'SAJC' ) INTO TABLE lt_apps.
    LOOP AT lt_apps INTO DATA(ls_app).
      SELECT SINGLE name, type FROM usobhash
        WHERE pgmid = 'R3TR' AND object = @ls_app-object AND obj_name = @ls_app-obj_name
        INTO @DATA(ls_hash).
      CHECK sy-subrc = 0.
      " defined in the installation descriptor: SU24_MISSING repairs it
      CHECK NOT line_exists( ls_content-su24[ object = CONV string( ls_app-object )
                                              name   = CONV string( ls_app-obj_name ) ] ).
      SELECT SINGLE @abap_true FROM usobx_c
        WHERE name = @ls_hash-name AND type = @ls_hash-type
        INTO @DATA(lv_values).
      IF lv_values = abap_false.
        add( i_kind = c_follow i_category = 'SU24_EMPTY' i_object = ls_app-object i_name = ls_app-obj_name
             i_devclass = ls_app-devclass
             i_info = |No SU24 default values in the repository (hash { ls_hash-name }): the app works, but a role | &&
                      |built from it gets no authorization proposals - the role administration maintains them by hand| ).
      ENDIF.
      CLEAR lv_values.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_app_auth.
    " read only: per application (service group, job catalog) what it needs - S_START for the
    " application and the SU24 proposals ('Y'), each activity on its own - and whether
    " P_USER has it. The kit maintains no roles: missing values become a request for the Basis
    DATA(lv_user) = COND xubname( WHEN p_user IS INITIAL THEN sy-uname ELSE p_user ).
    DATA(lt_apps) = VALUE tt_tadir( ).
    INSERT LINES OF select_tadir( 'G4BA' ) INTO TABLE lt_apps.
    INSERT LINES OF select_tadir( 'SAJC' ) INTO TABLE lt_apps.
    DATA lt_objects TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    DATA(lv_count) = 0.
    LOOP AT lt_apps INTO DATA(ls_app).
      SELECT SINGLE name, type FROM usobhash
        WHERE pgmid = 'R3TR' AND object = @ls_app-object AND obj_name = @ls_app-obj_name
        INTO @DATA(ls_hash).
      CHECK sy-subrc = 0.
      DATA(lv_needed)  = ``.
      DATA(lv_missing) = ``.
      " start authorization: S_START R3TR <type> <name> - for OData V4 service groups always (PFCG
      " derives it on some systems), for job catalogs when SU24 lists S_START
      SELECT SINGLE @abap_true FROM usobx_c
        WHERE name = @ls_hash-name AND type = @ls_hash-type AND object = 'S_START'
        INTO @DATA(lv_start_in_su24).
      IF ls_app-object = 'G4BA' OR lv_start_in_su24 = abap_true.
        lv_needed = |S_START AUTHOBJTYP={ ls_app-object } AUTHOBJNAM={ ls_app-obj_name }|.
        IF user_has( i_user = lv_user i_object = 'S_START'
                     i_field1 = 'AUTHOBJTYP' i_value1 = CONV #( ls_app-object )
                     i_field2 = 'AUTHOBJNAM' i_value2 = ls_app-obj_name ) = abap_false.
          lv_missing = lv_needed.
          INSERT `S_START` INTO TABLE lt_objects.
        ENDIF.
      ENDIF.
      CLEAR lv_start_in_su24.

      SELECT t~object, t~field, t~low FROM usobx_c AS x
        INNER JOIN usobt_c AS t ON t~name = x~name AND t~type = x~type AND t~object = x~object
        WHERE x~name = @ls_hash-name AND x~type = @ls_hash-type AND x~okflag = 'Y' AND t~low <> @space
        ORDER BY t~object, t~field, t~low
        INTO TABLE @DATA(lt_values).
      LOOP AT lt_values INTO DATA(ls_value) GROUP BY ls_value-object INTO DATA(lv_auth_object).
        " activities one by one; of the other fields the first value (fields without proposal
        " are not checked, as PFCG leaves them open)
        DATA lt_actvt TYPE STANDARD TABLE OF ust12-von WITH EMPTY KEY.
        DATA lv_field2 TYPE ust12-field.
        DATA lv_value2 TYPE ust12-von.
        CLEAR: lt_actvt, lv_field2, lv_value2.
        DATA(lv_text) = CONV string( lv_auth_object ).
        LOOP AT GROUP lv_auth_object INTO DATA(ls_member).
          IF ls_member-field = 'ACTVT'.
            APPEND ls_member-low TO lt_actvt.
          ELSEIF lv_field2 IS INITIAL.
            lv_field2 = ls_member-field.
            lv_value2 = ls_member-low.
          ENDIF.
          lv_text = |{ lv_text } { ls_member-field }={ ls_member-low }|.
        ENDLOOP.
        IF lt_actvt IS INITIAL.
          APPEND INITIAL LINE TO lt_actvt.
        ENDIF.
        DATA(lv_ok) = abap_true.
        LOOP AT lt_actvt INTO DATA(lv_actvt).
          IF user_has( i_user = lv_user i_object = lv_auth_object
                       i_field1 = COND #( WHEN lv_actvt IS NOT INITIAL THEN 'ACTVT' ) i_value1 = lv_actvt
                       i_field2 = lv_field2 i_value2 = lv_value2 ) = abap_false.
            lv_ok = abap_false.
          ENDIF.
        ENDLOOP.
        lv_needed = |{ lv_needed }{ COND string( WHEN lv_needed IS NOT INITIAL THEN `; ` ) }{ lv_text }|.
        IF lv_ok = abap_false.
          lv_missing = |{ lv_missing }{ COND string( WHEN lv_missing IS NOT INITIAL THEN `; ` ) }{ lv_text }|.
          INSERT CONV string( lv_auth_object ) INTO TABLE lt_objects.
        ENDIF.
      ENDLOOP.

      add( i_kind = c_follow i_category = 'APP_AUTH' i_object = ls_app-object i_name = ls_app-obj_name
           i_devclass = ls_app-devclass
           i_ok = xsdbool( lv_missing IS INITIAL )
           i_info = COND string(
                      WHEN lv_needed IS INITIAL
                        THEN |User { lv_user }: nothing to check (no SU24 proposals, see SU24_EMPTY)|
                      WHEN lv_missing IS INITIAL
                        THEN |User { lv_user }: OK, has all authorizations the app needs ({ lv_needed })|
                      ELSE |User { lv_user }: MISSING { lv_missing } - needs: { lv_needed }| ) ).
      IF lv_missing IS NOT INITIAL.
        lv_count += 1.
      ENDIF.
    ENDLOOP.

    IF lv_count > 0.
      DATA(lv_objects) = concat_lines_of( table = lt_objects sep = `, ` ).
      add( i_kind = c_follow i_category = 'AUTH_REQUEST' i_object = 'USER' i_name = CONV #( lv_user )
           i_info = |Request to the role administration: user { lv_user } lacks { lv_objects } | &&
                    |for { lv_count } application(s). Simplest: add the | &&
                    |services and job catalogs to the role menu (PFCG proposes the SU24 values). Values: APP_AUTH| ).
    ENDIF.
  ENDMETHOD.


  METHOD user_has.
    " standard check for any user; for oneself the plain AUTHORITY-CHECK, for another user
    " SU_RAUTH_CHECK_FOR_USER (needs S_RFC). Authorized = exception USER_IS_AUTHORIZED
    CALL FUNCTION 'AUTHORITY_CHECK'
      EXPORTING
        user                = i_user
        object              = i_object
        field1              = i_field1
        value1              = i_value1
        field2              = i_field2
        value2              = i_value2
      EXCEPTIONS
        user_dont_exist     = 1
        user_is_authorized  = 2
        user_not_authorized = 3
        user_is_locked      = 4
        OTHERS              = 5.
    r = xsdbool( sy-subrc = 2 ).
  ENDMETHOD.


  METHOD read_descriptors.
    " deployment data of the whole installation, read once per run - an uninstall reads it before
    " anything is deleted: every service binding (key apps) and application job catalog (key
    " jobCatalogs) of the installation descriptor that exists below the root package
    DATA lr_tree   TYPE RANGE OF devclass.
    DATA ls_result TYPE ty_c_descriptor.

    CHECK mv_desc_read = abap_false.
    mv_desc_read = abap_true.
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) WHERE ( table_line IS NOT INITIAL )
                       ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.

    " service bindings first, then job catalogs
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object IN ( 'SRVB', 'SAJC' ) AND devclass IN @lr_tree AND delflag = @space
      ORDER BY object DESCENDING, obj_name
      INTO TABLE @DATA(lt_objects).
    LOOP AT lt_objects INTO DATA(ls_object).
      CLEAR ls_result.
      IF ls_object-object = 'SRVB'.
        " every app on the binding (e.g. a list report and a custom page on one service): one row each;
        " the binding's SU24 values go with the first
        DATA(lv_first) = abap_true.
        LOOP AT zcl_aik_descriptor=>gs-apps INTO DATA(ls_app)
             WHERE service_binding = CONV string( ls_object-obj_name ).
          CLEAR ls_result.
          MOVE-CORRESPONDING ls_app-launchpad_app TO ls_result-launchpad_app EXPANDING NESTED TABLES.
          IF lv_first = abap_true.
            MOVE-CORRESPONDING ls_app-su24 TO ls_result-su24 EXPANDING NESTED TABLES.
          ENDIF.
          lv_first = abap_false.
          APPEND VALUE #( object     = ls_object-object
                          obj_name   = ls_object-obj_name
                          devclass   = ls_object-devclass
                          descriptor = ls_result ) TO mt_descriptors.
        ENDLOOP.
        CONTINUE.
      ELSE.
        READ TABLE zcl_aik_descriptor=>gs-job_catalogs INTO DATA(ls_job)
             WITH KEY job_catalog = CONV string( ls_object-obj_name ).
        CHECK sy-subrc = 0.
        MOVE-CORRESPONDING ls_job-su24 TO ls_result-su24 EXPANDING NESTED TABLES.
      ENDIF.
      APPEND VALUE #( object     = ls_object-object
                      obj_name   = ls_object-obj_name
                      devclass   = ls_object-devclass
                      descriptor = ls_result ) TO mt_descriptors.
    ENDLOOP.
    " an app on a service binding outside the project (e.g. an SAP demo service in a foreign package)
    " whose UI the project delivers: it belongs to the package of its BSP application
    LOOP AT zcl_aik_descriptor=>gs-apps INTO DATA(ls_foreign_app)
         WHERE launchpad_app-bsp IS NOT INITIAL.
      " a binding in the project's tree: its apps are read above
      CHECK NOT line_exists( lt_objects[ object = 'SRVB' obj_name = CONV #( ls_foreign_app-service_binding ) ] ).
      SELECT SINGLE devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = 'WAPA' AND obj_name = @ls_foreign_app-launchpad_app-bsp
          AND devclass IN @lr_tree AND delflag = @space
        INTO @DATA(lv_bsp_package).
      CHECK sy-subrc = 0.
      SELECT SINGLE @abap_true FROM tadir
        WHERE pgmid = 'R3TR' AND object = 'SRVB' AND obj_name = @ls_foreign_app-service_binding AND delflag = @space
        INTO @DATA(lv_binding_exists).
      CHECK sy-subrc = 0 AND lv_binding_exists = abap_true.
      " launchpad content only: the SU24 values of the binding belong to its owner (an uninstall
      " would delete them, also values that were there before) - su24 of such an app is ignored
      CLEAR ls_result.
      MOVE-CORRESPONDING ls_foreign_app-launchpad_app TO ls_result-launchpad_app EXPANDING NESTED TABLES.
      APPEND VALUE #( object     = 'SRVB'
                      obj_name   = CONV #( ls_foreign_app-service_binding )
                      devclass   = lv_bsp_package
                      descriptor = ls_result ) TO mt_descriptors.
    ENDLOOP.
  ENDMETHOD.


  METHOD content.
    " content of the whole installation, read once per run
    IF mv_content_read = abap_true.
      rs = ms_content.
      RETURN.
    ENDIF.
    mv_content_read = abap_true.
    content_of( EXPORTING i_root    = content_root( )
                IMPORTING es_content = ms_content
                          e_sources  = mv_content_sources
                          e_error    = mv_content_error ).
    rs = ms_content.
  ENDMETHOD.


  METHOD content_of.
    " content in the package tree I_ROOT (whole installation or one repository): apps and SU24
    " values of the installation descriptor for the objects there; technical catalogs of the
    " installation descriptor that these apps use - for a part of the installation only catalogs no
    " app outside the part uses (an uninstall of the demos must not delete the catalog of the core)
    CLEAR: es_content, e_sources, e_error.
    DATA lr_tree TYPE RANGE OF devclass.
    read_descriptors( ).
    lr_tree = VALUE #( FOR lv_pack IN subtree( i_root ) WHERE ( table_line IS NOT INITIAL )
                       ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.
    LOOP AT mt_descriptors INTO DATA(ls_object) WHERE devclass IN lr_tree.
      IF ls_object-descriptor-launchpad_app-semantic_object IS NOT INITIAL OR ls_object-descriptor-launchpad_app-catalog IS NOT INITIAL.
        APPEND ls_object-descriptor-launchpad_app TO es_content-apps.
      ENDIF.
      IF ls_object-descriptor-su24-object IS NOT INITIAL.
        APPEND ls_object-descriptor-su24 TO es_content-su24.
      ENDIF.
      e_sources = |{ e_sources }{ COND string( WHEN e_sources IS NOT INITIAL THEN `, ` ) }| &&
                  |{ ls_object-object } { ls_object-obj_name }|.
    ENDLOOP.
    LOOP AT es_content-apps INTO DATA(ls_app) WHERE catalog IS NOT INITIAL.
      CHECK NOT line_exists( es_content-catalogs[ id = ls_app-catalog ] ).
      READ TABLE zcl_aik_descriptor=>gs-launchpad-catalogs INTO DATA(ls_catalog) WITH KEY id = ls_app-catalog.
      IF sy-subrc <> 0.
        " titles unknown: an error only if the catalog is missing in the system as well
        SELECT SINGLE @abap_true FROM sui_tm_mm_cat WHERE id = @ls_app-catalog INTO @DATA(lv_cat_exists).
        IF sy-subrc <> 0.
          e_error = |{ e_error }Catalog { ls_app-catalog } of app { ls_app-ui5_app_id } is missing and not in the | &&
                    |installation descriptor (launchpad.catalogs) - not created. |.
        ENDIF.
        CLEAR lv_cat_exists.
        CONTINUE.
      ENDIF.
      DATA(lv_shared) = abap_false.
      LOOP AT mt_descriptors INTO DATA(ls_other) WHERE devclass NOT IN lr_tree.
        " descriptors are read once per run: one of a repository uninstalled meanwhile does not count
        IF ls_other-descriptor-launchpad_app-catalog = ls_app-catalog AND package_exists( ls_other-devclass ) = abap_true.
          lv_shared = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      CHECK lv_shared = abap_false.
      APPEND CORRESPONDING #( ls_catalog ) TO es_content-catalogs.
    ENDLOOP.
    " uninstall of the whole installation: catalogs of the installation descriptor that are left
    " (e.g. no app of the last repository pointed to them any more) go with the root tree
    IF p_uninst = abap_true AND i_root = p_all.
      LOOP AT zcl_aik_descriptor=>gs-launchpad-catalogs INTO ls_catalog.
        CHECK NOT line_exists( es_content-catalogs[ id = ls_catalog-id ] ).
        APPEND CORRESPONDING #( ls_catalog ) TO es_content-catalogs.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.



  METHOD lp_leftovers.
    " launchpad content and SU24 values of a repository that still exist (role and business catalog of
    " P_LPBAS/P_LPUSR: the deployer's step Basis decides, UNINST_LP runs it)
    content_of( EXPORTING i_root = i_package IMPORTING es_content = DATA(ls_content) ).
    DATA(lv_apps) = 0.
    LOOP AT ls_content-apps INTO DATA(ls_app).
      SELECT SINGLE @abap_true FROM sui_tm_mm_app
        WHERE cat_id = @ls_app-catalog AND sem_obj = @ls_app-semantic_object AND sem_act = @ls_app-action
        INTO @DATA(lv_app).
      IF sy-subrc = 0.
        lv_apps += 1.
      ENDIF.
      CLEAR lv_app.
    ENDLOOP.
    IF lv_apps > 0.
      r = |{ lv_apps } launchpad app(s)|.
    ENDIF.
    LOOP AT ls_content-catalogs INTO DATA(ls_catalog).
      SELECT SINGLE @abap_true FROM sui_tm_mm_cat WHERE id = @ls_catalog-id INTO @DATA(lv_catalog).
      IF sy-subrc = 0.
        r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }catalog { ls_catalog-id }|.
      ENDIF.
      CLEAR lv_catalog.
    ENDLOOP.
    DATA(lv_su24) = lines( su24_leftovers( i_package ) ).
    IF lv_su24 > 0.
      r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }SU24 values of { lv_su24 } application(s)|.
    ENDIF.
  ENDMETHOD.


  METHOD su24_leftovers.
    " SU24 values that the installation descriptor defines for the tree (written by SU24_MISSING); on
    " uninstall they go with the launchpad content - otherwise they keep the authorization objects alive
    content_of( EXPORTING i_root = i_package IMPORTING es_content = DATA(ls_content) ).
    LOOP AT ls_content-su24 INTO DATA(ls_su24).
      SELECT SINGLE h~name, h~type FROM usobhash AS h
        INNER JOIN usobx_c AS x ON x~name = h~name AND x~type = h~type
        WHERE h~pgmid = 'R3TR' AND h~object = @ls_su24-object AND h~obj_name = @ls_su24-name
        INTO @DATA(ls_key).
      IF sy-subrc = 0 AND NOT line_exists( rt[ name = ls_key-name type = ls_key-type ] ).
        APPEND VALUE #( name = ls_key-name type = ls_key-type ) TO rt.
      ENDIF.
      CLEAR ls_key.
    ENDLOOP.
  ENDMETHOD.


  METHOD auth_in_use.
    " authorization objects of the tree that a role (PFCG) or SU24 values still use cannot be deleted;
    " their authorization fields stay with them
    CLEAR: et_objects, e_users.
    DATA lr_tree TYPE RANGE OF devclass.
    " objects directly in the root package are not the project's (as in release_content)
    lr_tree = VALUE #( FOR lv_tree IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_tree ) ).
    IF i_package = p_all.
      DELETE lr_tree WHERE low = p_all.
    ENDIF.
    CHECK lr_tree IS NOT INITIAL.
    SELECT object, obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND object IN ('SUSO', 'AUTH', 'APIS') AND devclass IN @lr_tree
        AND delflag = @space
      INTO TABLE @DATA(lt_tadir).
    DATA lt_users  TYPE string_table.
    DATA lt_apps   TYPE string_table.
    DATA lt_fields TYPE string_table.
    LOOP AT lt_tadir INTO DATA(ls_suso) WHERE object = 'SUSO'.
      DATA(lv_object) = CONV xuobject( ls_suso-obj_name ).
      SELECT DISTINCT agr_name FROM agr_1251 WHERE object = @lv_object AND deleted = @space
        INTO TABLE @DATA(lt_roles).
      SELECT DISTINCT name FROM usobx_c WHERE object = @lv_object INTO TABLE @DATA(lt_su24).
      CHECK lt_roles IS NOT INITIAL OR lt_su24 IS NOT INITIAL.
      APPEND |{ ls_suso-obj_name }| TO et_objects.
      LOOP AT lt_roles INTO DATA(lv_role).
        DATA(lv_user) = |role { lv_role-agr_name }|.
        IF NOT line_exists( lt_users[ table_line = lv_user ] ).
          APPEND lv_user TO lt_users.
        ENDIF.
      ENDLOOP.
      LOOP AT lt_su24 INTO DATA(lv_app).
        IF NOT line_exists( lt_apps[ table_line = lv_app-name ] ).
          APPEND |{ lv_app-name }| TO lt_apps.
        ENDIF.
      ENDLOOP.
      SELECT SINGLE * FROM tobj WHERE objct = @lv_object INTO @DATA(ls_tobj).
      DO 10 TIMES.
        DATA(lv_component) = |FIEL{ sy-index }|.
        ASSIGN COMPONENT lv_component OF STRUCTURE ls_tobj TO FIELD-SYMBOL(<lv_field>).
        IF sy-subrc = 0 AND <lv_field> IS NOT INITIAL.
          APPEND |{ <lv_field> }| TO lt_fields.
        ENDIF.
      ENDDO.
      CLEAR ls_tobj.
    ENDLOOP.
    DATA(lt_kept_suso) = et_objects.
    LOOP AT lt_tadir INTO DATA(ls_auth) WHERE object = 'AUTH' OR object = 'APIS'.
      " APIS: release state of an object, name = object name, blanks, object type
      SPLIT ls_auth-obj_name AT space INTO DATA(lv_api_name) DATA(lv_api_rest) ##NEEDED.
      IF ( ls_auth-object = 'AUTH' AND line_exists( lt_fields[ table_line = ls_auth-obj_name ] ) )
      OR ( ls_auth-object = 'APIS' AND ls_auth-obj_name CP '* SUSO' AND line_exists( lt_kept_suso[ table_line = lv_api_name ] ) ).
        APPEND COND string( WHEN ls_auth-object = 'APIS' THEN |{ lv_api_name } (release state)|
                            ELSE |{ ls_auth-obj_name }| ) TO et_objects.
      ENDIF.
    ENDLOOP.
    IF lt_apps IS NOT INITIAL.
      APPEND |SU24 values of { lines( lt_apps ) } application(s) outside the repositories| TO lt_users.
    ENDIF.
    e_users = concat_lines_of( table = lt_users sep = `, ` ).
  ENDMETHOD.


  METHOD delete_lp.
    " before the purge of the repository (its service bindings and job catalogs go with it), all by
    " the app deployer with SAP's APIs: with P_LPBAS/P_LPUSR first its steps My user and Basis (assignment, the
    " role if the deployer created it, references in P_BCAT; P_RLTRK), then apps, SU24
    " values and catalogs (P_TRKORR)
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_before) = lp_leftovers( lv_package ).
    content_of( EXPORTING i_root = lv_package IMPORTING es_content = DATA(ls_content) ).
    IF i_test = abap_true.
      r = |Delete { lv_before } (launchpad API, SU24 API), record in { p_trkorr }| &&
          COND string( WHEN role_steps( is_content = ls_content i_uninst = abap_true ) = abap_true
                         THEN |; P_LPBAS/P_LPUSR{ role_goes_text( i_role = p_role i_request = p_rltrk
                                                                  i_part = xsdbool( all_selected( ) = abap_false ) ) }, references | &&
                              |in business catalog { p_bcat } (deployer step Basis, local in this client - no request)| ).
      RETURN.
    ENDIF.
    DATA(lv_errors) = ``.
    DATA(lv_basis_error) = abap_false.

    deployer( EXPORTING is_content = ls_content
                        i_uninst   = abap_true
                        i_test     = abap_false
              IMPORTING et_rows    = DATA(lt_rows)
                        e_error    = DATA(lv_error) ).
    IF lv_error IS NOT INITIAL.
      lv_errors = |{ lv_errors } / { lv_error }|.
    ENDIF.
    LOOP AT lt_rows INTO DATA(ls_row) WHERE failed = abap_true.
      lv_errors = |{ lv_errors } / { ls_row-object } { ls_row-obj_name }: { ls_row-result }|.
      IF ls_row-category = 'UNINST_ROLE' OR ls_row-category = 'UNINST_MENU' OR ls_row-category = 'UNINST_BCAT'
      OR ls_row-category = 'UNINST_USER'.
        lv_basis_error = abap_true.
      ENDIF.
    ENDLOOP.

    " what the deployer did to a role that stays, e.g. its old profile is still active (open fields)
    DATA(lv_menu) = VALUE string( lt_rows[ category = 'UNINST_MENU' ]-result OPTIONAL ).
    DATA(lv_after) = lp_leftovers( lv_package ).
    r = COND #( WHEN lv_after IS INITIAL AND lv_basis_error = abap_false
                THEN |Deleted: { lv_before }{ COND string( WHEN lv_menu IS NOT INITIAL THEN |; { lv_menu }| ) }|
                ELSE fail( |ERROR: left { lv_after }{ lv_errors }| ) ).
  ENDMETHOD.


  METHOD tree_jobs.
    " scheduled or running jobs that run code of the package tree: application jobs of its job catalogs
    " (APJ_D_JOB_EXE, read dynamically - older releases have no application jobs) and jobs with a step
    " that runs one of its programs (TBTCP)
    DATA lr_tree TYPE RANGE OF devclass.
    DATA lt_apj_names TYPE STANDARD TABLE OF btcjob WITH EMPTY KEY.
    lr_tree = VALUE #( FOR lv_pkg IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_pkg ) ).
    SELECT obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND object = 'SAJC' AND devclass IN @lr_tree AND delflag = @space
      INTO TABLE @DATA(lt_catalogs).
    IF lt_catalogs IS NOT INITIAL.
      TRY.
          SELECT job_name FROM ('APJ_D_JOB_EXE')
            FOR ALL ENTRIES IN @lt_catalogs
            WHERE job_catalog_entry = @lt_catalogs-obj_name
            INTO TABLE @lt_apj_names.
        CATCH cx_sy_dynamic_osql_error.
          CLEAR lt_apj_names.
      ENDTRY.
    ENDIF.
    IF lt_apj_names IS NOT INITIAL.
      SELECT jobname, jobcount, status FROM tbtco
        FOR ALL ENTRIES IN @lt_apj_names
        WHERE jobname = @lt_apj_names-table_line AND status IN ('P','S','Z','Y','R')
        INTO TABLE @DATA(lt_apj).
      rt = VALUE #( FOR ls_apj IN lt_apj ( jobname = ls_apj-jobname jobcount = ls_apj-jobcount
                                           status = ls_apj-status apj = abap_true ) ).
    ENDIF.
    SELECT obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND object = 'PROG' AND devclass IN @lr_tree AND delflag = @space
      INTO TABLE @DATA(lt_programs).
    IF lt_programs IS NOT INITIAL.
      SELECT o~jobname, o~jobcount, o~status FROM tbtcp AS p
        INNER JOIN tbtco AS o ON o~jobname = p~jobname AND o~jobcount = p~jobcount
        FOR ALL ENTRIES IN @lt_programs
        WHERE p~progname = @lt_programs-obj_name AND o~status IN ('P','S','Z','Y','R')
        INTO TABLE @DATA(lt_classic).
      LOOP AT lt_classic INTO DATA(ls_classic).
        IF NOT line_exists( rt[ jobname = ls_classic-jobname jobcount = ls_classic-jobcount ] ).
          APPEND VALUE #( jobname = ls_classic-jobname jobcount = ls_classic-jobcount status = ls_classic-status )
            TO rt.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD tree_log_objects.
    " application log objects (APLO) of the package tree
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pkg IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_pkg ) ).
    SELECT obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND object = 'APLO' AND devclass IN @lr_tree AND delflag = @space
      INTO TABLE @DATA(lt_objects).
    rt = VALUE #( FOR ls_object IN lt_objects ( sign = 'I' option = 'EQ' low = CONV #( ls_object-obj_name ) ) ).
  ENDMETHOD.


  METHOD delete_jobs.
    " scheduled and released jobs only: running ones make the uninstall wait (UNINST_JOB_RUN)
    DATA(lt_jobs) = tree_jobs( CONV #( i_name ) ).
    DELETE lt_jobs WHERE status = 'R' OR status = 'Y'.
    IF i_test = abap_true.
      r = |Delete { lines( lt_jobs ) } scheduled job(s) (application jobs: CL_APJ_RT_API=>CANCEL_JOB, | &&
          |others: BP_JOB_DELETE)|.
      RETURN.
    ENDIF.
    DATA(lv_errors) = ``.
    LOOP AT lt_jobs INTO DATA(ls_job).
      IF ls_job-apj = abap_true.
        TRY.
            CALL METHOD ('CL_APJ_RT_API')=>('CANCEL_JOB')
              EXPORTING iv_jobname  = ls_job-jobname
                        iv_jobcount = ls_job-jobcount.
          CATCH cx_root INTO DATA(lx_cancel).
            lv_errors = |{ lv_errors } / { ls_job-jobname }: { lx_cancel->get_text( ) }|.
        ENDTRY.
      ELSE.
        CALL FUNCTION 'BP_JOB_DELETE'
          EXPORTING  jobcount = ls_job-jobcount
                     jobname  = ls_job-jobname
          EXCEPTIONS OTHERS   = 1.
        IF sy-subrc <> 0.
          lv_errors = |{ lv_errors } / { ls_job-jobname }: BP_JOB_DELETE failed|.
        ENDIF.
      ENDIF.
    ENDLOOP.
    " CANCEL_JOB leaves the session's APJ design-time controller (a singleton) in scoping mode;
    " the workbench deletion of the job catalogs then fails in this session ("An exception was
    " raised", CM_APJ_DT from CL_APJ_DT_CONTROLLER=>GET_INSTANCE). Resetting the singleton only
    " clears SAP's buffer (no data change); without the method (other release) nothing happens
    IF line_exists( lt_jobs[ apj = abap_true ] ).
      TRY.
          CALL METHOD ('CL_APJ_DT_CONTROLLER')=>('RESET').
        CATCH cx_sy_dyn_call_error.
          " not there in this release: no singleton to reset
      ENDTRY.
    ENDIF.
    DATA(lt_left) = tree_jobs( CONV #( i_name ) ).
    DELETE lt_left WHERE status = 'R' OR status = 'Y'.
    r = COND #( WHEN lt_left IS INITIAL AND lv_errors IS INITIAL THEN |Deleted { lines( lt_jobs ) } scheduled job(s)|
                ELSE fail( |ERROR: { lines( lt_left ) } scheduled job(s) left{ lv_errors }| ) ).
  ENDMETHOD.


  METHOD delete_app_logs.
    " application logs of the log objects of the repository in this client, in packages
    DATA lt_headers TYPE balhdr_t.
    DATA(lr_objects) = tree_log_objects( CONV #( i_name ) ).
    " an empty range would select every log of the client
    IF lr_objects IS INITIAL.
      r = `No log objects`.
      RETURN.
    ENDIF.
    SELECT COUNT(*) FROM balhdr WHERE object IN @lr_objects INTO @DATA(lv_before).
    IF i_test = abap_true.
      r = |Delete { lv_before } application log(s) of { concat_lines_of( table = VALUE string_table(
            FOR ls_obj IN lr_objects ( CONV #( ls_obj-low ) ) ) sep = `, ` ) } in client { sy-mandt } (BAL_DB_DELETE)|.
      RETURN.
    ENDIF.
    DATA(lv_left) = lv_before.
    DO.
      SELECT * FROM balhdr WHERE object IN @lr_objects INTO TABLE @lt_headers UP TO 5000 ROWS.
      IF lt_headers IS INITIAL.
        EXIT.
      ENDIF.
      CALL FUNCTION 'BAL_DB_DELETE'
        EXPORTING  i_t_logs_to_delete = lt_headers
                   i_with_commit_work = abap_true
                   i_package_size     = 1000
        EXCEPTIONS OTHERS             = 1.
      DATA(lv_subrc) = sy-subrc.
      DATA(lv_last) = lv_left.
      SELECT COUNT(*) FROM balhdr WHERE object IN @lr_objects INTO @lv_left.
      IF lv_subrc <> 0 OR lv_left >= lv_last.
        EXIT.
      ENDIF.
    ENDDO.
    r = COND #( WHEN lv_left = 0 THEN |Deleted { lv_before } application log(s) in client { sy-mandt }|
                ELSE fail( |ERROR: { lv_left } of { lv_before } application log(s) left (BAL_DB_DELETE)| ) ).
  ENDMETHOD.


  METHOD find_content.
    " what the installation descriptor defines (apps, jobCatalogs) but the system lacks; created with
    " SAP's APIs (SAFE)
    DATA(ls_content) = content( ).
    IF mv_content_error IS NOT INITIAL.
      add( i_kind = c_install i_category = 'CONTENT_ERROR' i_object = 'DEVC' i_name = CONV #( content_root( ) )
           i_info = mv_content_error ).
    ENDIF.
    IF mv_content_sources IS NOT INITIAL.
      add( i_kind = c_install i_category = 'CONTENT' i_object = 'DEVC' i_name = CONV #( content_root( ) )
           i_ok = xsdbool( mv_content_error IS INITIAL )
           i_info = |{ lines( ls_content-catalogs ) } catalog(s), { lines( ls_content-apps ) } app(s), | &&
                    |{ lines( ls_content-su24 ) } SU24 definition(s) - { lines( mt_descriptors ) } object(s) | &&
                    |from the installation descriptor (apps, jobCatalogs): { mv_content_sources }| ).
    ENDIF.
    " the checks themselves are in the app deployer: a test run of it with the whole content
    CHECK ls_content-catalogs IS NOT INITIAL OR ls_content-apps IS NOT INITIAL OR ls_content-su24 IS NOT INITIAL.
    find_deployer( c_install ).
    deployer( EXPORTING is_content = ls_content
                        i_test     = abap_true
              IMPORTING et_rows    = DATA(lt_rows)
                        e_error    = DATA(lv_error) ).
    IF lv_error IS NOT INITIAL.
      RETURN.   " deployer missing: KIT_UPDATE first, the next round checks the content
    ENDIF.
    mv_basis_skipped = abap_false.
    LOOP AT lt_rows INTO DATA(ls_row).
      IF ls_row-category = 'NO_AUTH' AND ls_row-step = 'BAS'.
        mv_basis_skipped = abap_true.
      ENDIF.
      IF ls_row-category = 'CONTENT_ERROR'.
        CHECK mv_content_error IS INITIAL.   " the kit's own check said it already
        add( i_kind = c_install i_category = 'CONTENT_ERROR' i_object = ls_row-object i_name = ls_row-obj_name
             i_info = ls_row-info ).
        CONTINUE.
      ENDIF.
      add( i_kind     = COND #( WHEN ls_row-follow = abap_true THEN c_follow ELSE c_install )
           i_category = ls_row-category
           i_object   = ls_row-object
           i_name     = ls_row-obj_name
           " business catalogs (BCAT_*) are client customizing without package
           i_devclass = COND #( WHEN ( ls_row-object = 'UIAC' OR ls_row-object = 'UIAD' )
                                     AND ls_row-category NP 'BCAT*' THEN p_facnac )
           i_info     = COND string( WHEN ls_row-category = 'LP_CATALOG'
                                     THEN |{ ls_row-info } (defined in { mv_content_sources })|
                                     WHEN ls_row-category = 'BCAT_UPDATE'
                                     THEN |{ ls_row-info } (local in client { sy-mandt }, no request)|
                                     ELSE ls_row-info )
           i_action   = ls_row-action ).
    ENDLOOP.
  ENDMETHOD.


  METHOD role_goes_text.
    CHECK i_role IS NOT INITIAL.
    r = |, | && COND string( WHEN i_part = abap_true
                             THEN |only the entries of this part in role { condense( CONV string( i_role ) ) }, the role stays|
                             ELSE |role { condense( CONV string( i_role ) ) } with its user assignments if the deployer created it| ) &&
        | (request { COND string( WHEN i_request IS INITIAL THEN `-` ELSE condense( CONV string( i_request ) ) ) })|.
  ENDMETHOD.


  METHOD fills_role.
    r = xsdbool( i_catalogs > 0 OR ( i_project = 0 AND i_jobs > 0 AND i_others = abap_false ) ).
  ENDMETHOD.


  METHOD role_steps.
    " the deployer's steps Basis and My user for this content. An uninstall deletes a role the deployer
    " created: the uninstall of a part keeps it while job catalogs of the project stay (project without
    " launchpad catalogs), as a catalog that apps of another repository use keeps it
    CHECK p_lpdev = abap_false.
    DATA(lv_others) = abap_false.
    IF i_uninst = abap_true AND all_selected( ) = abap_false.
      LOOP AT mt_descriptors INTO DATA(ls_other) WHERE object = 'SAJC'.
        CHECK NOT line_exists( is_content-su24[ object = `SAJC` name = CONV string( ls_other-obj_name ) ] ).
        IF package_exists( ls_other-devclass ) = abap_true.
          lv_others = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDIF.
    r = fills_role( i_catalogs = lines( is_content-catalogs )
                    i_jobs     = REDUCE i( INIT n = 0 FOR ls_su24 IN is_content-su24
                                           WHERE ( object = `SAJC` ) NEXT n = n + 1 )
                    i_project  = lines( zcl_aik_descriptor=>gs-launchpad-catalogs )
                    i_others   = lv_others ).
  ENDMETHOD.


  METHOD deployer.
    " the app deployer with the content as JSON (SUBMIT, no list); its findings come via memory
    CLEAR: et_rows, e_error.
    DATA(lv_prog) = CONV progname( c_deployer ).
    SELECT SINGLE @abap_true FROM trdir WHERE name = @lv_prog INTO @DATA(lv_exists).
    IF lv_exists = abap_false.
      e_error = |Report { c_deployer } missing - it comes with the kit's tools (KIT_UPDATE)|.
      RETURN.
    ENDIF.
    DATA(lv_json) = /ui2/cl_json=>serialize( data        = is_content
                                             pretty_name = /ui2/cl_json=>pretty_mode-camel_case
                                             compress    = abap_true ).
    " steps of the deployer: Developer always; with P_LPBAS/P_LPUSR also Basis (role P_ROLE and/or business
    " catalog P_BCAT for the technical catalogs, the job catalogs into the role) and My user (P_ROLE for
    " P_USER). The kit creates what is missing (options "create if missing" on). Without a technical
    " catalog there is nothing for a business catalog
    DATA(lv_steps) = role_steps( is_content = is_content i_uninst = i_uninst ).
    DATA lv_bcat LIKE p_bcat.
    IF is_content-catalogs IS NOT INITIAL.
      lv_bcat = p_bcat.
    ENDIF.
    DATA(lv_basis) = xsdbool( lv_steps = abap_true AND ( p_role IS NOT INITIAL OR lv_bcat IS NOT INITIAL ) ).
    " a part of the project goes: the role and its users stay for the rest, the deployer takes only the
    " content of the part out of it (P_PART)
    DATA(lv_part)  = xsdbool( i_uninst = abap_true AND all_selected( ) = abap_false ).
    DATA(lv_user)  = xsdbool( lv_steps = abap_true AND p_lpusr = abap_true AND p_role IS NOT INITIAL AND lv_part = abap_false ).
    " a single step or an uninstall changes: the kit clears the caches once at the end (LP_CACHE_ONCE)
    DATA(lv_nocache) = xsdbool( i_item IS NOT INITIAL OR ( i_uninst = abap_true AND i_test = abap_false ) ).
    FREE MEMORY ID c_deployer.
    TRY.
        SUBMIT (lv_prog) WITH p_json   = lv_json
                         WITH p_sdev   = abap_true
                         WITH p_sbas   = lv_basis
                         WITH p_susr   = lv_user
                         WITH p_newcat = abap_true
                         WITH p_facnac = p_facnac
                         WITH p_trkorr = p_trkorr
                         WITH p_role   = p_role
                         WITH p_newrol = abap_true
                         WITH p_rolds  = p_rolds
                         WITH p_rltrk  = p_rltrk
                         WITH p_bcat   = lv_bcat
                         WITH p_newbct = abap_true
                         WITH p_user   = p_user
                         WITH p_test   = i_test
                         WITH p_uninst = i_uninst
                         WITH p_item   = i_item
                         WITH p_nocach = lv_nocache
                         WITH p_part   = lv_part
                         WITH p_start  = abap_false
                         WITH p_nodisp = abap_true
                         AND RETURN.
      CATCH cx_root INTO DATA(lx_submit).
        e_error = |{ c_deployer }: { exception_text( lx_submit ) }|.
        RETURN.
    ENDTRY.
    DATA(lv_imported) = abap_false.
    TRY.
        IMPORT rows = et_rows FROM MEMORY ID c_deployer.
        lv_imported = xsdbool( sy-subrc = 0 ).
      CATCH cx_sy_import_mismatch_error.
        " a deployer older than the kit (rows without FAILED)
        CLEAR et_rows.
    ENDTRY.
    IF lv_imported = abap_false.
      e_error = |{ c_deployer } returned no result (older version? KIT_UPDATE pulls the current one)|.
    ELSEIF i_item IS INITIAL.
      keep_levels( et_rows ).
    ENDIF.
    FREE MEMORY ID c_deployer.
  ENDMETHOD.


  METHOD keep_levels.
    " the levels this user cannot run, as the deployer said it: the screen marks them (LEVEL_TEXT).
    " Levels this call did not check keep what an earlier one found
    DATA lt_levels TYPE tt_level.
    IMPORT levels = lt_levels FROM MEMORY ID 'ZAIK_LEVELS'.
    DELETE lt_levels WHERE step = 'DEV'.
    IF p_lpdev = abap_false.
      DELETE lt_levels WHERE step = 'BAS'.
    ENDIF.
    IF p_lpusr = abap_true.
      DELETE lt_levels WHERE step = 'USR'.
    ENDIF.
    LOOP AT it_rows INTO DATA(ls_row) WHERE category = 'NO_AUTH'.
      DATA(lv_missing) = CONV string( ls_row-info ).
      IF lv_missing CS `: `.
        lv_missing = substring_after( val = lv_missing sub = `: ` ).
      ENDIF.
      INSERT VALUE #( step = ls_row-step missing = lv_missing ) INTO TABLE lt_levels.
    ENDLOOP.
    EXPORT levels = lt_levels TO MEMORY ID 'ZAIK_LEVELS'.
  ENDMETHOD.


  METHOD level_text.
    " a level the last test run found the user has no authorization for: marked, the missing one named
    DATA lt_levels TYPE tt_level.
    r = i_text.
    IMPORT levels = lt_levels FROM MEMORY ID 'ZAIK_LEVELS'.
    CHECK sy-subrc = 0.
    DATA(lv_missing) = VALUE string( lt_levels[ step = i_step ]-missing OPTIONAL ).
    CHECK lv_missing IS NOT INITIAL.
    r = |{ segment( val = i_text sep = `:` index = 1 ) } - not with your user: { lv_missing }|.
    IF strlen( r ) > 75.    " the comment on the screen
      r = |{ substring( val = r len = 72 ) }...|.
    ENDIF.
  ENDMETHOD.


  METHOD deployer_item.
    " one finding of the deployer (LP_CATALOG, LP_APP, SU24_MISSING; with P_LPBAS/P_LPUSR ROLE_UPDATE, BCAT_UPDATE,
    " USER_ASSIGN); a test run says what it would do
    deployer( EXPORTING is_content = content( )
                        i_item     = |{ i_category } { i_object } { i_name }|
                        i_test     = i_test
              IMPORTING et_rows    = DATA(lt_rows)
                        e_error    = DATA(lv_error) ).
    IF lv_error IS NOT INITIAL.
      r = fail( |ERROR: { lv_error }| ).
      RETURN.
    ENDIF.
    READ TABLE lt_rows INTO DATA(ls_row) WITH KEY category = CONV #( i_category ).
    IF sy-subrc = 0.
      r = COND #( WHEN ls_row-failed = abap_true THEN fail( ls_row-result ) ELSE ls_row-result ).
      IF ls_row-failed = abap_true AND i_category = 'LP_APP' AND i_test = abap_false.
        mv_app_index = abap_true.
      ENDIF.
      RETURN.
    ENDIF.
    " the step of the finding was skipped: the user lacks authorizations of SAP's APIs
    " (field STEP of the deployer's rows, never its texts)
    DATA(lv_step) = SWITCH ty_d_step( i_category WHEN 'ROLE_UPDATE' OR 'BCAT_UPDATE' THEN 'BAS'
                                                 WHEN 'USER_ASSIGN' THEN 'USR'
                                                 ELSE 'DEV' ).
    LOOP AT lt_rows INTO ls_row WHERE category = 'NO_AUTH' AND step = lv_step.
      r = fail( |ERROR: { ls_row-info }| ).
      RETURN.
    ENDLOOP.
    " the deployer reported nothing for this step (e.g. it ran only up to a level whose result the
    " step needs first): not "exists already" - the next round checks it again
    r = c_no_report.
  ENDMETHOD.


  METHOD kit_url.
    r = COND #( WHEN p_kiturl IS NOT INITIAL THEN p_kiturl ELSE c_kit_repo ).
  ENDMETHOD.


  METHOD kit_src_url.
    DATA lv_found  TYPE abap_bool.
    DATA lv_url    TYPE string.
    DATA lv_branch TYPE string.
    DATA lv_error  TYPE string.
    IF mv_kit_src_url IS INITIAL.
      mv_kit_src_url = COND #( WHEN p_kitsrc IS NOT INITIAL THEN p_kitsrc ELSE c_kit_url ).
      IF p_kitsrc IS INITIAL AND abapgit_installed( ) = abap_true.
        DATA(lv_pool) = git_pool( ).
        IF lv_pool IS NOT INITIAL.
          git( )->repo_info(
            EXPORTING i_package = p_kitpkg
            CHANGING  c_found = lv_found c_url = lv_url c_branch = lv_branch c_error = lv_error ).
        ENDIF.
        IF lv_found = abap_true AND same_repo( i_url1 = lv_url i_url2 = c_kit_repo ) = abap_true.
          REPLACE FIRST OCCURRENCE OF `refs/heads/` IN lv_branch WITH ``.
          IF lv_branch IS NOT INITIAL AND lv_branch <> `main`.
            REPLACE FIRST OCCURRENCE OF `/main/src/` IN mv_kit_src_url WITH |/{ lv_branch }/src/|.
          ENDIF.
        ENDIF.
      ENDIF.
    ENDIF.
    r = mv_kit_src_url.
  ENDMETHOD.


  METHOD kit_state.
    " empty = this report equals src/zaik_install_and_repair.prog.abap on GitHub, on the branch the
    " kit's package is registered with in abapGit (KIT_SRC_URL), or the source is not readable
    " (MV_KIT_ERROR); `differs` = another version is on GitHub
    DATA lt_local TYPE tt_d_line.
    IF mv_kit_read = abap_false.
      mv_kit_read = abap_true.
      DATA(lv_url) = kit_src_url( ).
      GET TIME STAMP FIELD DATA(lv_now).
      zcl_aik_descriptor=>fetch( EXPORTING i_url   = |{ lv_url }{ COND string( WHEN lv_url CS '?' THEN `&` ELSE `?` ) }t={ lv_now }|
                                       i_what  = `Kit source`
                                       i_timeout = COND #( WHEN mv_kit_quick = abap_true THEN 5 )
                             IMPORTING e_json  = DATA(lv_source)
                                       e_error = mv_kit_error ).
      " also at the screen start (a system without a trusted certificate for raw.githubusercontent.com
      " may still reach GitHub through abapGit - the screen said "not reachable")
      IF mv_kit_error IS NOT INITIAL.
        mv_kit_error = |raw.githubusercontent.com: { mv_kit_error }|.
        " no HTTPS to raw.githubusercontent.com (SSL): the same file via abapGit - repository, branch and
        " folder from the raw URL (the report lies in src/, not in installer/)
        DATA(lv_git_repo)   = c_kit_repo.
        DATA(lv_git_branch) = `main`.
        DATA(lv_git_path)   = `/src/`.
        DATA(lv_git_file)   = `zaik_install_and_repair.prog.abap`.
        DATA(lv_is_raw) = abap_false.
        zcl_aik_descriptor=>split_raw_url( EXPORTING i_url    = lv_url
                                           IMPORTING e_repo   = DATA(lv_raw_repo)
                                                     e_branch = DATA(lv_raw_branch)
                                                     e_path   = DATA(lv_raw_path)
                                                     e_file   = DATA(lv_raw_file)
                                           RECEIVING r        = lv_is_raw ).
        IF lv_is_raw = abap_true.
          lv_git_repo   = lv_raw_repo.
          lv_git_branch = lv_raw_branch.
          lv_git_path   = lv_raw_path.
          lv_git_file   = lv_raw_file.
        ENDIF.
        zcl_aik_descriptor=>fetch_abapgit( EXPORTING i_repo   = lv_git_repo
                                                 i_branch = lv_git_branch
                                                 i_path   = lv_git_path
                                                 i_file   = lv_git_file
                                       IMPORTING e_json   = lv_source
                                                 e_error  = DATA(lv_git_error) ).
        IF lv_git_error IS INITIAL.
          CLEAR mv_kit_error.
        ELSE.
          mv_kit_error = |{ mv_kit_error } / via abapGit: { lv_git_error }|.
        ENDIF.
      ENDIF.
      REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf IN lv_source WITH cl_abap_char_utilities=>newline.
      SPLIT lv_source AT cl_abap_char_utilities=>newline INTO TABLE DATA(lt_split).
      mt_kit_src = VALUE #( FOR lv_line IN lt_split ( CONV ty_d_line( lv_line ) ) ).
      WHILE mt_kit_src IS NOT INITIAL AND mt_kit_src[ lines( mt_kit_src ) ] IS INITIAL.
        DELETE mt_kit_src INDEX lines( mt_kit_src ).
      ENDWHILE.
      IF mv_kit_error IS INITIAL AND mt_kit_src IS INITIAL.
        mv_kit_error = `empty file`.
      ENDIF.
    ENDIF.
    CHECK mv_kit_error IS INITIAL.
    " the running report, whatever name it was copied under
    DATA(lv_prog) = CONV progname( sy-repid ).
    READ REPORT lv_prog INTO lt_local.
    WHILE lt_local IS NOT INITIAL AND lt_local[ lines( lt_local ) ] IS INITIAL.
      DELETE lt_local INDEX lines( lt_local ).
    ENDWHILE.
    IF lt_local <> mt_kit_src AND mv_kit_git = abap_false.
      " raw.githubusercontent.com caches a file up to 5 minutes (max-age=300): right after a push it may
      " still send the old one - the branch head through abapGit decides
      mv_kit_git = abap_true.
      lv_url = kit_src_url( ).
      CLEAR lv_git_error.
      lv_git_repo   = c_kit_repo.
      lv_git_branch = `main`.
      lv_git_path   = `/src/`.
      lv_git_file   = `zaik_install_and_repair.prog.abap`.
      lv_is_raw = abap_false.
      zcl_aik_descriptor=>split_raw_url( EXPORTING i_url    = lv_url
                                         IMPORTING e_repo   = lv_raw_repo
                                                   e_branch = lv_raw_branch
                                                   e_path   = lv_raw_path
                                                   e_file   = lv_raw_file
                                         RECEIVING r        = lv_is_raw ).
      IF lv_is_raw = abap_true.
        lv_git_repo   = lv_raw_repo.
        lv_git_branch = lv_raw_branch.
        lv_git_path   = lv_raw_path.
        lv_git_file   = lv_raw_file.
      ENDIF.
      zcl_aik_descriptor=>fetch_abapgit( EXPORTING i_repo   = lv_git_repo
                                               i_branch = lv_git_branch
                                               i_path   = lv_git_path
                                               i_file   = lv_git_file
                                     IMPORTING e_json   = lv_source
                                               e_error  = lv_git_error ).
      IF lv_git_error IS INITIAL.
        REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf IN lv_source WITH cl_abap_char_utilities=>newline.
        SPLIT lv_source AT cl_abap_char_utilities=>newline INTO TABLE lt_split.
        DATA(lt_git) = VALUE tt_d_line( FOR lv_line IN lt_split ( CONV ty_d_line( lv_line ) ) ).
        WHILE lt_git IS NOT INITIAL AND lt_git[ lines( lt_git ) ] IS INITIAL.
          DELETE lt_git INDEX lines( lt_git ).
        ENDWHILE.
        IF lt_git IS NOT INITIAL.
          mt_kit_src = lt_git.
        ENDIF.
      ENDIF.
    ENDIF.
    IF lt_local <> mt_kit_src.
      r = `differs`.
    ENDIF.
  ENDMETHOD.


  METHOD kit_tools.
    " the kit's own installation descriptor (installer/installation-descriptor.json of P_KITURL) lists its
    " tools (key repositories): the kit's repository (run log) and the app deployer, each in a local
    " package below $TMP. The kit's own repository always uses P_KITURL and P_KITPKG. Descriptor not
    " readable: the kit's repository alone (KIT_DESCRIPTOR)
    IF mv_tools_read = abap_false.
      mv_tools_read = abap_true.
      " from the kit's own branch: a feature branch of the kit brings the tools of that branch
      zcl_aik_descriptor=>read( EXPORTING i_url    = kit_url( )
                                      i_json   = ``
                                      i_branch = kit_branch( )
                            IMPORTING es      = DATA(ls_desc)
                                      e_error = mv_tools_error ).
      mt_tools = ls_desc-repositories.
      DATA(lv_own) = abap_false.
      LOOP AT mt_tools ASSIGNING FIELD-SYMBOL(<ls_tool>).
        IF same_repo( i_url1 = <ls_tool>-url i_url2 = c_kit_repo ) = abap_true
           OR same_repo( i_url1 = <ls_tool>-url i_url2 = kit_url( ) ) = abap_true.
          <ls_tool>-url     = kit_url( ).
          <ls_tool>-package = p_kitpkg.
          lv_own = abap_true.
        ENDIF.
      ENDLOOP.
      IF lv_own = abap_false.
        INSERT VALUE #( name        = `Kit`
                        url         = kit_url( )
                        package     = p_kitpkg
                        description = `abapGit Installation Kit: run log` ) INTO mt_tools INDEX 1.
      ENDIF.
    ENDIF.
    rt = mt_tools.
  ENDMETHOD.


  METHOD same_repo.
    " two GitHub URLs of the same repository: case, .git and a trailing slash do not matter
    DATA(lv_url1) = to_lower( condense( CONV string( i_url1 ) ) ).
    DATA(lv_url2) = to_lower( condense( CONV string( i_url2 ) ) ).
    REPLACE PCRE `(\.git)?/?$` IN lv_url1 WITH ``.
    REPLACE PCRE `(\.git)?/?$` IN lv_url2 WITH ``.
    r = xsdbool( lv_url1 IS NOT INITIAL AND lv_url1 = lv_url2 ).
  ENDMETHOD.


  METHOD kit_syntax_error.
    DATA lv_msg    TYPE string.
    DATA lv_line   TYPE i.
    DATA lv_word   TYPE string.
    zcl_aik_descriptor=>fetch_abapgit_files( EXPORTING i_repo   = i_url
                                                       i_branch = i_branch
                                             IMPORTING et_files = DATA(lt_files)
                                                       e_error  = DATA(lv_error) ).
    CHECK lv_error IS INITIAL.
    " a version with a new interface, class or table cannot be checked before it is pulled: the source
    " uses objects this system does not have yet and would look broken - the kit could never update to it
    CHECK kit_new_object( lt_files ) IS INITIAL.
    DATA(lt_check) = kit_check_source( lt_files ).
    CHECK lt_check IS NOT INITIAL.
    DATA(lv_prog) = CONV program( c_kit ).
    SYNTAX-CHECK FOR lt_check MESSAGE lv_msg LINE lv_line WORD lv_word PROGRAM lv_prog.
    CHECK sy-subrc = 4.
    r = |{ lv_msg } ({ condense( VALUE string( lt_check[ lv_line ] OPTIONAL ) ) })|.
  ENDMETHOD.


  METHOD kit_new_object.
    LOOP AT it_files INTO DATA(ls_file) WHERE path = `/src/`.
      FIND PCRE `^([^.]+)\.([a-z]{4})\.` IN to_lower( ls_file-filename ) SUBMATCHES DATA(lv_name) DATA(lv_type).
      CHECK sy-subrc = 0 AND lv_type <> `devc`.
      DATA(lv_object) = CONV trobjtype( to_upper( lv_type ) ).
      DATA(lv_obj_name) = CONV sobj_name( to_upper( lv_name ) ).
      SELECT SINGLE @abap_true FROM tadir
        WHERE pgmid = 'R3TR' AND object = @lv_object AND obj_name = @lv_obj_name
        INTO @DATA(lv_exists) ##NEEDED.
      IF sy-subrc <> 0.
        r = |{ lv_object } { lv_obj_name }|.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD kit_check_source.
    " the new report may call methods only the new classes have: checked against the installed ones it
    " would look broken. So the classes of the same state go into the checked source as local classes
    " (a local class hides the global one): definitions before the report's code, implementations after it
    DATA lt_def    TYPE string_table.
    DATA lt_impl   TYPE string_table.
    DATA lt_report TYPE string_table.
    LOOP AT it_files INTO DATA(ls_file) WHERE path = `/src/`.
      DATA(lv_file) = to_lower( ls_file-filename ).
      DATA(lv_is_report) = xsdbool( lv_file = `zaik_install_and_repair.prog.abap` ).
      CHECK lv_is_report = abap_true OR lv_file CP `zcl_aik_*.clas.abap`.
      TRY.
          DATA(lv_source) = cl_abap_codepage=>convert_from( ls_file-data ).
        CATCH cx_root.
          RETURN.
      ENDTRY.
      REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf IN lv_source WITH cl_abap_char_utilities=>newline.
      SPLIT lv_source AT cl_abap_char_utilities=>newline INTO TABLE DATA(lt_lines).
      DATA(lv_in_impl) = abap_false.
      LOOP AT lt_lines INTO DATA(lv_text).
        IF lv_is_report = abap_true.
          APPEND lv_text TO lt_report.
          CONTINUE.
        ENDIF.
        IF to_upper( lv_text ) CP 'CLASS ZCL_AIK_* DEFINITION PUBLIC *'.
          REPLACE FIRST OCCURRENCE OF ` DEFINITION PUBLIC ` IN lv_text WITH ` DEFINITION ` IGNORING CASE.
        ELSEIF to_upper( lv_text ) CP 'CLASS ZCL_AIK_* IMPLEMENTATION*'.
          lv_in_impl = abap_true.
        ENDIF.
        IF lv_in_impl = abap_true.
          APPEND lv_text TO lt_impl.
        ELSE.
          APPEND lv_text TO lt_def.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
    CHECK lt_report IS NOT INITIAL.
    DATA(lv_placed) = abap_false.
    LOOP AT lt_report INTO DATA(lv_report_line).
      APPEND lv_report_line TO rt.
      IF lv_placed = abap_false AND to_upper( lv_report_line ) CP 'REPORT ZAIK_INSTALL_AND_REPAIR*.*'.
        lv_placed = abap_true.
        APPEND LINES OF lt_def TO rt.
      ENDIF.
    ENDLOOP.
    IF lv_placed = abap_false.
      CLEAR rt.
      RETURN.
    ENDIF.
    APPEND LINES OF lt_impl TO rt.
  ENDMETHOD.


  METHOD tool_package_state.
    " what the local package of a tool needs: empty = registered and equal to GitHub
    IF package_exists( i_package ) = abap_false.
      r = |package { i_package } missing|.
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    IF repo_registered( i_package ) = abap_false.
      r = |{ i_package } not registered in abapGit|.
      RETURN.
    ENDIF.
    " a tool follows the kit's branch (where its repository has it), else main
    DATA lv_tool_found  TYPE abap_bool.
    DATA lv_tool_url    TYPE string.
    DATA lv_tool_branch TYPE string.
    DATA lv_tool_error  TYPE string.
    git( )->repo_info(
      EXPORTING i_package = i_package
      CHANGING  c_found = lv_tool_found c_url = lv_tool_url c_branch = lv_tool_branch c_error = lv_tool_error ).
    REPLACE FIRST OCCURRENCE OF `refs/heads/` IN lv_tool_branch WITH ``.
    IF lv_tool_found = abap_true AND lv_tool_branch IS NOT INITIAL AND p_kitpkg <> i_package.
      DATA(lv_tool_want) = tool_branch( lv_tool_url ).
      IF lv_tool_branch <> lv_tool_want.
        r = |on branch { lv_tool_branch }, the kit's tools use { lv_tool_want }|.
        RETURN.
      ENDIF.
    ENDIF.
    DATA(lv_count) = 0.
    DATA(lv_i18n)  = 0.
    DATA(lv_error) = ``.
    DATA(lv_empty) = ``.
    DATA lt_files TYPE string_table.
    DATA lt_local TYPE string_table.
    DATA lt_unread TYPE string_table.
    DATA lt_i18n TYPE string_table.
    git( )->repo_changes(
      EXPORTING i_package = i_package i_user = lv_empty i_token = lv_empty i_keep = abap_true
      CHANGING  c_count = lv_count c_i18n = lv_i18n c_error = lv_error ct_files = lt_files ct_local = lt_local
                ct_unread = lt_unread ct_i18n = lt_i18n ).
    DATA(lv_no_display) = display_missing( lt_files ).
    IF lv_error IS NOT INITIAL.
      r = fail( |ERROR: { github_error( lv_error ) }| ).
    ELSEIF lv_no_display IS NOT INITIAL.
      r = fail( |ERROR: { i_package } not readable, so not compared - no display authorization (S_DEVELOP 03): { lv_no_display }| ).
    ELSEIF lv_count > 0.
      r = |{ lv_count } file(s) differ from GitHub: { file_list( lt_files ) }|.
    ENDIF.
  ENDMETHOD.


  METHOD find_kit.
    " KIT_OUTDATED: this report differs from the version on GitHub - a warning. The report is part of
    " the kit's repository: KIT_UPDATE pulls the new version, the running load stays until the
    " next start
    " a project run from the screen: the kit block shows the state and locks an outdated kit - no rows
    " in the list; background runs and the kit-only run keep them
    DATA(lv_kit_rows) = xsdbool( sy-batch = abap_true OR p_kitonl = abap_true OR p_nodisp = abap_true ).
    IF p_kitchk = abap_true AND lv_kit_rows = abap_true.
      DATA(lv_state) = kit_state( ).
      IF lv_state IS NOT INITIAL.
        add( i_kind = c_install i_category = 'KIT_OUTDATED' i_object = 'PROG' i_name = CONV #( sy-repid ) i_warn = abap_true
             i_info = |{ sy-repid } differs from { kit_src_url( ) }: | &&
                      COND string( WHEN p_kitonl = abap_true
                                   THEN |KIT_UPDATE pulls the new version into { p_kitpkg } - start the kit again to use it|
                                   ELSE |update it first: "Update kit" on the selection screen (it restarts the kit)| ) ).
      ELSEIF mv_kit_error IS NOT INITIAL.
        add( i_kind = c_install i_category = 'KIT_CHECK' i_object = 'PROG' i_name = CONV #( sy-repid ) i_warn = abap_true
             i_info = |Version on GitHub not readable ({ github_error( mv_kit_error ) }) - not compared| ).
      ENDIF.
    ENDIF.
    " KIT_UPDATE: the kit's tools (repositories of its own descriptor) in local packages below $TMP
    CHECK p_kitupd = abap_true OR p_kitonl = abap_true.
    CHECK abapgit_installed( ) = abap_true.
    DATA(lt_tools) = kit_tools( ).
    IF mv_tools_error IS NOT INITIAL.
      add( i_prio = 3 i_kind = c_install i_category = 'KIT_DESCRIPTOR' i_object = 'DEVC' i_name = CONV #( p_kitpkg )
           i_warn = abap_true
           i_info = |Descriptor of the kit not readable ({ github_error( mv_tools_error ) }) - only { kit_url( ) } is updated| ).
    ENDIF.
    LOOP AT lt_tools INTO DATA(ls_tool).
      DATA(lv_tool_package) = CONV devclass( ls_tool-package ).
      " tools live in local packages only: never transported, no project depends on them
      IF lv_tool_package IS INITIAL OR lv_tool_package(1) <> '$' OR ls_tool-url IS INITIAL.
        add( i_prio = 3 i_kind = c_install i_category = 'KIT_DESCRIPTOR' i_object = 'DEVC'
             i_name = CONV #( COND string( WHEN lv_tool_package IS NOT INITIAL THEN lv_tool_package ELSE ls_tool-name ) )
             i_warn = abap_true
             i_info = |Tool { ls_tool-name } of the kit's descriptor skipped: needs a URL and a local package ($...)| ).
        CONTINUE.
      ENDIF.
      " a project run installs a missing tool (the launchpad steps need the deployer); an outdated one
      " is the button "Update kit" on the screen, no step of the project's plan
      DATA(lv_tool_there) = xsdbool( package_exists( lv_tool_package ) = abap_true
                                     AND repo_registered( lv_tool_package ) = abap_true ).
      CLEAR mv_failed.
      DATA(lv_package) = tool_package_state( lv_tool_package ).
      DATA(lv_package_failed) = mv_failed.
      CLEAR mv_failed.
      DATA(lv_old_package) = tool_old_package( ls_tool ).
      IF lv_old_package IS NOT INITIAL.
        lv_package = |{ COND string( WHEN lv_package IS NOT INITIAL THEN |{ lv_package }; | ) }| &&
                     |old local package { lv_old_package } (kit 0.2) still holds it - to be uninstalled|.
      ENDIF.
      IF lv_package IS INITIAL.
        CONTINUE.
      ENDIF.
      IF lv_package_failed = abap_true.
        add( i_prio = 3 i_kind = c_install i_category = 'KIT_UPDATE' i_object = 'DEVC' i_name = CONV #( lv_tool_package )
             i_warn = abap_true i_info = |Kit part { ls_tool-name } ({ ls_tool-url }): { lv_package }| ).
        CONTINUE.
      ENDIF.
      IF p_kitonl = abap_false AND lv_tool_there = abap_true.
        CHECK lv_kit_rows = abap_true.
        add( i_prio = 3 i_kind = c_install i_category = 'KIT_UPDATE' i_object = 'DEVC' i_name = CONV #( lv_tool_package )
             i_warn = abap_true
             i_info = |Kit part { ls_tool-name }: { lv_package } - "Update kit" on the selection screen| ).
        CONTINUE.
      ENDIF.
      add( i_prio = 3 i_kind = c_install i_category = 'KIT_UPDATE' i_object = 'DEVC' i_name = CONV #( lv_tool_package )
           i_info = |Kit part { ls_tool-name } ({ ls_tool-description }; { ls_tool-url }): { lv_package }|
           i_action = 'Create, register, pull' ).
    ENDLOOP.
  ENDMETHOD.


  METHOD kit_branch.
    IF mv_kit_branch IS INITIAL.
      mv_kit_branch = `main`.
      DATA(lv_pool) = COND string( WHEN abapgit_installed( ) = abap_true THEN git_pool( ) ).
      IF lv_pool IS NOT INITIAL.
        DATA lv_found  TYPE abap_bool.
        DATA lv_url    TYPE string.
        DATA lv_branch TYPE string.
        DATA lv_error  TYPE string.
        git( )->repo_info(
          EXPORTING i_package = p_kitpkg
          CHANGING  c_found = lv_found c_url = lv_url c_branch = lv_branch c_error = lv_error ).
        REPLACE FIRST OCCURRENCE OF `refs/heads/` IN lv_branch WITH ``.
        IF lv_found = abap_true AND lv_branch IS NOT INITIAL.
          mv_kit_branch = lv_branch.
        ENDIF.
      ENDIF.
    ENDIF.
    r = mv_kit_branch.
  ENDMETHOD.


  METHOD tool_branch.
    r = `main`.
    DATA(lv_kit) = kit_branch( ).
    CHECK lv_kit <> `main`.
    DATA(lv_pool) = git_pool( ).
    CHECK lv_pool IS NOT INITIAL.
    DATA(lv_url) = git_url( i_url ).
    DATA(lv_sha) = ``.
    DATA(lv_error) = ``.
    git( )->remote_branch_head(
      EXPORTING i_url = lv_url i_branch = lv_kit
      CHANGING  c_sha = lv_sha c_error = lv_error ).
    IF lv_sha IS NOT INITIAL.
      r = lv_kit.
    ENDIF.
  ENDMETHOD.


  METHOD tool_old_package.
    " only this one known move of a released kit (0.2: app deployer in $ZAFD) - any other local package
    " with the same repository may be a developer's own clone and is left alone
    CONSTANTS c_old_deployer_package TYPE devclass VALUE '$ZAFD'.
    CHECK to_upper( condense( is_tool-package ) ) <> c_old_deployer_package.
    CHECK package_exists( c_old_deployer_package ) = abap_true.
    DATA(lv_pool) = git_pool( ).
    CHECK lv_pool IS NOT INITIAL.
    DATA lv_found  TYPE abap_bool.
    DATA lv_url    TYPE string.
    DATA lv_branch TYPE string.
    DATA lv_error  TYPE string.
    DATA(lv_old) = c_old_deployer_package.
    git( )->repo_info(
      EXPORTING i_package = lv_old
      CHANGING  c_found = lv_found c_url = lv_url c_branch = lv_branch c_error = lv_error ).
    IF lv_found = abap_true AND same_repo( i_url1 = lv_url i_url2 = is_tool-url ) = abap_true.
      r = c_old_deployer_package.
    ENDIF.
  ENDMETHOD.


  METHOD update_tool_package.
    " local package below $TMP (no request), abapGit online repository (the kit's package keeps its branch,
    " the other tools follow it where their repository has it, else main), pull without
    " popups. Objects of the repository found in another local package (e.g. a copy in $TMP) are moved
    " by abapGit
    DATA(lt_tools) = kit_tools( ).
    READ TABLE lt_tools INTO DATA(ls_tool) WITH KEY package = CONV string( i_package ).
    IF sy-subrc <> 0.
      r = fail( |ERROR: { i_package } is no tool of the kit's descriptor| ).
      RETURN.
    ENDIF.
    DATA(lv_state) = tool_package_state( i_package ).
    DATA(lv_old)   = tool_old_package( ls_tool ).
    IF lv_state IS INITIAL AND lv_old IS INITIAL.
      r = `Up to date`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |{ COND string( WHEN lv_old IS NOT INITIAL
                          THEN |Uninstall the old local package { lv_old } (abapGit uninstall: kit 0.2 put this tool there), | ) }| &&
          |{ COND string( WHEN package_exists( i_package ) = abap_false THEN |Create local package { i_package } below $TMP, | ) }| &&
          |{ COND string( WHEN repo_registered( i_package ) = abap_false THEN |register { ls_tool-url }, | ) }| &&
          |pull (no request: local objects)|.
      RETURN.
    ENDIF.
    " the deployer's prefix ZAFD became ZFAD: kit 0.2 installed it in $ZAFD - its
    " objects are not in the repository any more and would stay. Uninstalled first: a local package of
    " the kit's tool, never transported, nothing else lives there
    IF lv_old IS NOT INITIAL.
      DATA(lv_old_pool) = git_pool( ).
      IF lv_old_pool IS INITIAL.
        r = fail( |ERROR: { mv_pool_error }| ).
        RETURN.
      ENDIF.
      DATA lt_old_messages TYPE string_table.
      DATA lv_old_error    TYPE string.
      DATA lv_old_trkorr   TYPE trkorr.
      " directory entries without object first: abapGit's purge stops on them
      remove_ghosts( lv_old ).
      git( )->repo_purge(
        EXPORTING i_package = lv_old i_trkorr = lv_old_trkorr
        CHANGING  ct_messages = lt_old_messages c_error = lv_old_error ).
      " what counts is what is left: a purge that failed after the objects were gone kept the registration
      " and the empty package, and every run repeated the error
      IF release_content( lv_old ) IS NOT INITIAL.
        r = fail( |ERROR: old local package { lv_old } not uninstalled, | &&
                  |{ lines( release_content( lv_old ) ) } object(s) left: { lv_old_error }| ).
        RETURN.
      ENDIF.
      DATA lv_old_rest TYPE string.
      IF repo_registered( lv_old ) = abap_true.
        git( )->repo_delete(
          EXPORTING i_package = lv_old
          CHANGING  c_error = lv_old_rest ).
      ENDIF.
      IF package_exists( lv_old ) = abap_true.
        DATA(lt_old_tree) = subtree( lv_old ).
        DATA(lv_old_index) = lines( lt_old_tree ).
        WHILE lv_old_index > 0.
          DATA(lt_old_list) = VALUE string_table( ( |DEVC\|{ lt_old_tree[ lv_old_index ] }\|{ lt_old_tree[ lv_old_index ] }| ) ).
          git( )->objects_delete(
            EXPORTING it_objects = lt_old_list i_trkorr = lv_old_trkorr
            CHANGING  ct_messages = lt_old_messages c_error = lv_old_rest ).
          lv_old_index -= 1.
        ENDWHILE.
      ENDIF.
      " an empty package without registration harms nothing; a registration would bring the step back
      IF repo_registered( lv_old ) = abap_true.
        r = fail( |ERROR: { lv_old } is empty but still registered in abapGit: { lv_old_error } { lv_old_rest } - | &&
                  |remove the repository in abapGit| ).
        RETURN.
      ENDIF.
      r = |Old local package { lv_old } uninstalled / |.
      IF lv_state IS INITIAL.
        r = |{ r }{ i_package } up to date|.
        RETURN.
      ENDIF.
    ENDIF.
    IF package_exists( i_package ) = abap_false.
      DATA lo_package TYPE REF TO if_package.
      DATA(ls_data) = VALUE scompkdtln( devclass   = i_package
                                        ctext      = COND #( WHEN ls_tool-description IS NOT INITIAL
                                                             THEN ls_tool-description ELSE ls_tool-name )
                                        parentcl   = '$TMP'
                                        dlvunit    = 'LOCAL'
                                        language   = 'E'
                                        masterlang = 'E'
                                        as4user    = sy-uname ).
      cl_package_factory=>create_new_package(
        EXPORTING
          i_reuse_deleted_object = abap_true
          i_suppress_dialog      = abap_true
        IMPORTING
          e_package              = lo_package
        CHANGING
          c_package_data         = ls_data
        EXCEPTIONS
          OTHERS                 = 1 ).
      IF sy-subrc <> 0.
        r = fail( |ERROR: package { i_package } not created: { last_message( ) }| ).
        RETURN.
      ENDIF.
      lo_package->save( EXPORTING i_suppress_dialog = abap_true EXCEPTIONS OTHERS = 1 ).
      IF sy-subrc <> 0.
        r = fail( |ERROR: package { i_package } not saved: { last_message( ) }| ).
        RETURN.
      ENDIF.
      lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 0 ).
      COMMIT WORK.
      r = |{ r }Package { i_package } created / |.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |{ r }ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    " stale worklist entries of the kit's tools (a source without inactive version, left by an earlier
    " pull, seen for ZAIK_REGRESSION): the pull's activation stops on them ("Activation cancelled") -
    " removed first, as for a project; all tool packages, also one that is up to date itself
    DATA lt_tool_tree TYPE tt_devclass.
    LOOP AT lt_tools INTO DATA(ls_any_tool).
      APPEND LINES OF subtree( CONV #( ls_any_tool-package ) ) TO lt_tool_tree.
    ENDLOOP.
    LOOP AT inactive_objects( i_stale = abap_true it_packages = lt_tool_tree ) INTO DATA(ls_stale_tool).
      r = |{ r }{ delete_worklist( i_object = ls_stale_tool-object i_name = CONV #( ls_stale_tool-obj_name )
                                   i_test   = abap_false ) } / |.
    ENDLOOP.
    DATA(lv_error) = ``.
    DATA(lv_empty) = ``.
    DATA(lv_url)   = ls_tool-url.
    " the kit's own package keeps its branch (the kit was installed from it); the other tools follow it
    DATA(lv_branch) = COND string( WHEN i_package = p_kitpkg THEN kit_branch( ) ELSE tool_branch( lv_url ) ).
    IF repo_registered( i_package ) = abap_false.
      IF lv_branch = `main`.
        git( )->repo_register(
          EXPORTING i_package = i_package i_url = lv_url i_user = lv_empty i_token = lv_empty
          CHANGING  c_error = lv_error ).
      ELSE.
        git( )->repo_register_branch(
          EXPORTING i_package = i_package i_url = lv_url i_user = lv_empty i_token = lv_empty i_branch = lv_branch
          CHANGING  c_error = lv_error ).
      ENDIF.
      IF lv_error IS NOT INITIAL.
        r = fail( |{ r }ERROR: not registered: { github_error( lv_error ) }| ).
        RETURN.
      ENDIF.
      r = |{ r }registered{ COND string( WHEN lv_branch <> `main` THEN | (branch { lv_branch })| ) } / |.
    ELSEIF i_package <> p_kitpkg.
      DATA lv_reg_found  TYPE abap_bool.
      DATA lv_reg_url    TYPE string.
      DATA lv_reg_branch TYPE string.
      git( )->repo_info(
        EXPORTING i_package = i_package
        CHANGING  c_found = lv_reg_found c_url = lv_reg_url c_branch = lv_reg_branch c_error = lv_error ).
      REPLACE FIRST OCCURRENCE OF `refs/heads/` IN lv_reg_branch WITH ``.
      IF lv_reg_found = abap_true AND lv_reg_branch IS NOT INITIAL AND lv_reg_branch <> lv_branch.
        git( )->repo_switch_branch(
          EXPORTING i_package = i_package i_branch = lv_branch
          CHANGING  c_error = lv_error ).
        IF lv_error IS NOT INITIAL.
          r = fail( |{ r }ERROR: branch { lv_branch } not set: { github_error( lv_error ) }| ).
          RETURN.
        ENDIF.
        r = |{ r }branch { lv_reg_branch } -> { lv_branch } / |.
      ENDIF.
      CLEAR lv_error.
    ENDIF.
    " a version of this report that does not activate leaves the active one without its selection screen:
    " every start dumps (DYNPRO_NOT_FOUND) and the kit cannot pull its own correction any more
    IF i_package = p_kitpkg.
      DATA(lv_syntax) = kit_syntax_error( i_url = lv_url i_branch = lv_branch ).
      IF lv_syntax IS NOT INITIAL.
        r = fail( |{ r }ERROR: not pulled - the kit on GitHub (branch { lv_branch }) has a syntax error here, the installed kit stays: { lv_syntax }| ).
        RETURN.
      ENDIF.
    ENDIF.
    DATA lt_messages TYPE string_table.
    DATA lv_status   TYPE sy-msgty.
    DATA lv_trkorr   TYPE trkorr.
    GET TIME.
    DATA(lv_date) = sy-datum.
    DATA(lv_time) = sy-uzeit.
    " tools of the kit live in local packages and are always taken over: nothing to remember
    DATA lt_own TYPE string_table.
    DATA lv_own TYPE abap_bool.
    DATA lt_own_new TYPE string_table.
    DATA(lt_drafts) = drafts( i_package ).
    git( )->repo_pull(
      EXPORTING i_package = i_package i_trkorr = lv_trkorr i_user = lv_empty i_token = lv_empty i_takeover = abap_true
                i_keep = abap_true it_own = lt_own it_drafts = lt_drafts
      CHANGING  ct_messages = lt_messages c_status = lv_status c_error = lv_error ct_own = lt_own_new c_own = lv_own ).
    IF lv_error IS NOT INITIAL.
      DATA(lv_ddic) = ddic_error( i_date = lv_date i_time = lv_time ).
      r = fail( |{ r }ERROR: pull: { COND string( WHEN lv_ddic IS NOT INITIAL THEN |{ lv_ddic }. | ) }{ github_error( lv_error ) }| ).
      RETURN.
    ENDIF.
    DATA lt_errors TYPE string_table.
    LOOP AT lt_messages INTO DATA(lv_message) WHERE table_line CP 'E *' OR table_line CP 'A *'
                                                 OR table_line CS 'skipped: data loss'.
      APPEND lv_message TO lt_errors.
    ENDLOOP.
    DATA(lv_errors) = lines( lt_errors ).
    add_log( i_prio = 3 i_kind = c_install i_category = 'PULL_LOG' i_name = CONV #( i_package ) it_lines = lt_errors ).
    r = COND #( WHEN lv_errors > 0 THEN fail( |{ r }ERROR: pulled with { lv_errors } error(s), see PULL_LOG| )
                ELSE |{ r }pulled| ).
  ENDMETHOD.


  METHOD find_deployer.
    " the launchpad and SU24 steps need the app deployer - it is a tool of the kit's descriptor (KIT_UPDATE)
    CHECK NOT line_exists( mt_issues[ category = 'DEPLOYER' ] ).
    DATA(lv_prog) = CONV progname( c_deployer ).
    SELECT SINGLE @abap_true FROM trdir WHERE name = @lv_prog INTO @DATA(lv_exists).
    CHECK lv_exists = abap_false.
    add( i_prio = 2 i_kind = i_kind i_category = 'DEPLOYER' i_object = 'PROG' i_name = CONV #( c_deployer )
         i_warn = abap_true
         i_info = |App deployer { c_deployer } missing: it comes with the kit's tools (KIT_UPDATE) - | &&
                  |the launchpad and SU24 steps follow after it| ).
  ENDMETHOD.


  METHOD content_root.
    " package tree of the content: the root package
    r = p_all.
  ENDMETHOD.


  METHOD gw_cache_denied.
    " the same checks as the report (2025: SACF scenario V4 or the configuration view /IWFND/I_MED_CTC,
    " S_TABU_NAM / S_TABU_DIS), called dynamically - no static dependency on the gateway
    DATA lv_sacf TYPE abap_bool.
    DATA lv_ok   TYPE abap_bool.
    TRY.
        ASSIGN ('/IWBEP/CL_AUTHORITY_OBSOLETE=>GCS_SACF_SCENARIO_NAME') TO FIELD-SYMBOL(<ls_scen>).
        IF sy-subrc = 0.
          ASSIGN COMPONENT 'V4' OF STRUCTURE <ls_scen> TO FIELD-SYMBOL(<lv_v4>).
        ENDIF.
        IF <lv_v4> IS ASSIGNED.
          CALL METHOD ('/IWBEP/CL_AUTHORITY_OBSOLETE')=>('IS_SACF_SCENARIO_ENABLED')
            EXPORTING iv_sacf_scenario_name = <lv_v4>
            RECEIVING rv_is_sacf_scenario_enabled = lv_sacf.
        ENDIF.
        IF lv_sacf = abap_true.
          ASSIGN ('/IWBEP/CL_AUTHORITY=>GCS_AREA') TO FIELD-SYMBOL(<ls_area>).
          ASSIGN COMPONENT 'OPERATION' OF STRUCTURE <ls_area> TO FIELD-SYMBOL(<ls_op_area>).
          ASSIGN COMPONENT 'SUPPORT' OF STRUCTURE <ls_op_area> TO FIELD-SYMBOL(<lv_support>).
          ASSIGN ('/IWBEP/CL_AUTHORITY=>GCS_ACTIVITY') TO FIELD-SYMBOL(<ls_act>).
          ASSIGN COMPONENT 'OPERATION' OF STRUCTURE <ls_act> TO FIELD-SYMBOL(<ls_op_act>).
          ASSIGN COMPONENT 'CHANGE' OF STRUCTURE <ls_op_act> TO FIELD-SYMBOL(<lv_change>).
          IF <lv_support> IS NOT ASSIGNED OR <lv_change> IS NOT ASSIGNED.
            RETURN.    " another release: the report decides itself
          ENDIF.
          CALL METHOD ('/IWBEP/CL_AUTHORITY_OBSOLETE')=>('IS_OK_FOR_OPERATION_IF_SACF')
            EXPORTING iv_operation_area     = <lv_support>
                      iv_activity           = <lv_change>
                      iv_sacf_scenario_name = <lv_v4>
            RECEIVING rv_has_authority      = lv_ok.
          IF lv_ok = abap_false.
            r = `missing authorization for gateway operation (SACF scenario V4)`.
          ENDIF.
        ELSE.
          CALL METHOD ('/IWFND/CL_COF_UTIL')=>('AUTHORITY_CHECK_CONFIG')
            EXPORTING iv_db_name          = '/IWFND/I_MED_CTC'
                      iv_read_only_access = abap_true.
        ENDIF.
      CATCH cx_sy_dyn_call_error cx_sy_assign_error.
        " another release without these APIs: the report decides itself
        CLEAR r.
      CATCH cx_root INTO DATA(lx_auth).
        r = exception_text( lx_auth ).
    ENDTRY.
  ENDMETHOD.


  METHOD refresh_caches.
    " SAP's own reports, no objects changed, nothing to transport: the gateway model and service
    " alias cache (/IWFND/CACHE_CLEANUP) and the UI5 app index of the apps' BSP applications
    DATA(lv_gw_denied) = COND string( WHEN i_index_only = abap_false THEN gw_cache_denied( ) ).
    IF i_index_only = abap_true.
      r = `Gateway cache not touched`.
    ELSEIF lv_gw_denied IS NOT INITIAL.
      r = fail( |ERROR gateway cache not cleared - { lv_gw_denied }. Have it cleared with transaction | &&
                |/IWFND/CACHE_CLEANUP by a user with this authorization| ).
    ELSE.
      TRY.
          SUBMIT /iwfnd/r_med_cache_cleanup WITH allmodel = abap_true WITH allproxy = abap_true
            EXPORTING LIST TO MEMORY AND RETURN.
          CALL FUNCTION 'LIST_FREE_MEMORY'.
          r = `Gateway cache cleared (/IWFND/R_MED_CACHE_CLEANUP)`.
        CATCH cx_root INTO DATA(lx_gw).
          r = fail( |ERROR gateway cache: { exception_text( lx_gw ) }| ).
      ENDTRY.
    ENDIF.
    DATA lv_start TYPE timestamp. " full seconds like UPDATED_ON
    DATA(lv_apps) = 0.
    LOOP AT content( )-apps INTO DATA(ls_app) WHERE bsp IS NOT INITIAL.
      DATA(lv_bsp) = to_upper( ls_app-bsp ).
      SELECT SINGLE @abap_true FROM o2appl WHERE applname = @lv_bsp INTO @DATA(lv_bsp_exists).
      CHECK sy-subrc = 0.
      TRY.
          " P_ALL is hidden and preset with X: P_REPO would be ignored and only index entries older than
          " 24 hours calculated - an updated app kept its cache token, the browser the old files
          GET TIME STAMP FIELD lv_start.
          SUBMIT /ui5/app_index_calculate WITH p_all = abap_false WITH p_repo = lv_bsp
            EXPORTING LIST TO MEMORY AND RETURN.
          CALL FUNCTION 'LIST_FREE_MEMORY'.
          " the report raises nothing (missing authorization, upgrade running): the index entry tells
          SELECT SINGLE updated_on, ui5_rep_error FROM /ui5/appidx WHERE bsp_appl_name = @lv_bsp
            INTO @DATA(ls_index).
          IF sy-subrc <> 0 OR ls_index-updated_on < lv_start.
            r = fail( |{ r } / ERROR app index { lv_bsp } not recalculated, browsers keep the old version of the app: | &&
                      |run /UI5/APP_INDEX_CALCULATE for this repository (authorization S_SUISUPRT or S_DEVELOP, activity 02)| ).
          ELSEIF ls_index-ui5_rep_error = abap_true.
            r = fail( |{ r } / ERROR app index { lv_bsp } recalculated with errors: | &&
                      |run /UI5/APP_INDEX_CALCULATE for this repository, its log names them| ).
          ELSE.
            lv_apps += 1.
          ENDIF.
        CATCH cx_root INTO DATA(lx_idx).
          r = fail( |{ r } / ERROR app index { lv_bsp }: { exception_text( lx_idx ) }| ).
      ENDTRY.
      CLEAR: lv_bsp_exists, ls_index.
    ENDLOOP.
    r = |{ r } / UI5 app index of { lv_apps } app(s) recalculated (/UI5/APP_INDEX_CALCULATE)|.
  ENDMETHOD.


  METHOD bcat_shared.
    DATA(lv_page) = |X-SAP-UI2-CATALOGPAGE:{ i_bcat }|.
    SELECT SINGLE @abap_true FROM /ui2/pb_c_page WHERE id = @lv_page INTO @r.
  ENDMETHOD.


  METHOD bcat_stays_text.
    r = |business catalog { i_bcat } stays| &&
        COND string( WHEN i_shared = abap_true
                       THEN ` with its references: it is cross-client, remove the apps in /UI2/FLPCM_CONF`
                     ELSE ` without the apps: delete it in /UI2/FLPCM_CUST if nobody needs it` ).
  ENDMETHOD.


  METHOD catalog_references.
    " other catalog pages (business catalogs of the role administration) that reference tiles or
    " target mappings of the technical catalog I_CATALOG, as "name (count), ..."; with I_BROKEN only
    " references whose target is gone (a new installation creates the apps with new IDs). Read-only,
    " SAP's page builder tables (configuration and customizing layer)
    TYPES: BEGIN OF ty_ref,
             parentid        TYPE /ui2/pb_c_chip-parentid,
             referencechipid TYPE /ui2/pb_c_chip-referencechipid,
           END OF ty_ref.
    DATA lt_refs TYPE STANDARD TABLE OF ty_ref WITH EMPTY KEY.
    DATA(lv_page)   = |X-SAP-UI2-CATALOGPAGE:{ i_catalog }|.
    DATA(lv_prefix) = replace( val = |X-SAP-UI2-PAGE:{ lv_page }:| sub = `_` with = `#_` occ = 0 ) && `%`.
    SELECT parentid, referencechipid FROM /ui2/pb_c_chip
      WHERE referencechipid LIKE @lv_prefix ESCAPE '#' AND parentid <> @lv_page
      INTO CORRESPONDING FIELDS OF TABLE @lt_refs.
    SELECT parentid, referencechipid FROM /ui2/pb_c_chipm
      WHERE referencechipid LIKE @lv_prefix ESCAPE '#' AND parentid <> @lv_page
      APPENDING CORRESPONDING FIELDS OF TABLE @lt_refs.
    SORT lt_refs BY parentid referencechipid.
    DELETE ADJACENT DUPLICATES FROM lt_refs COMPARING parentid referencechipid.

    DATA lv_last  TYPE string.
    DATA lv_count TYPE i.
    IF i_without IS NOT INITIAL.
      DELETE lt_refs WHERE parentid = |X-SAP-UI2-CATALOGPAGE:{ i_without }|.
    ENDIF.
    LOOP AT lt_refs INTO DATA(ls_ref).
      IF i_broken = abap_true.
        SELECT SINGLE @abap_true FROM /ui2/pb_c_chip
          WHERE id = @ls_ref-referencechipid AND parentid = @lv_page
          INTO @DATA(lv_found).
        IF sy-subrc = 0.
          CLEAR lv_found.
          CONTINUE.
        ENDIF.
      ENDIF.
      DATA(lv_name) = replace( val = CONV string( ls_ref-parentid ) sub = `X-SAP-UI2-CATALOGPAGE:` with = `` ).
      IF lv_name <> lv_last AND lv_last IS NOT INITIAL.
        r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }{ lv_last } ({ lv_count })|.
        CLEAR lv_count.
      ENDIF.
      lv_last  = lv_name.
      lv_count = lv_count + 1.
    ENDLOOP.
    IF lv_last IS NOT INITIAL.
      r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }{ lv_last } ({ lv_count })|.
    ENDIF.
  ENDMETHOD.


  METHOD exception_text.
    " text of the exception plus its detail messages (the launchpad API puts the CTS messages
    " into MT_ADDITIONAL_MESSAGES)
    r = ix->get_text( ).
    FIELD-SYMBOLS <lt_messages> TYPE ANY TABLE.
    ASSIGN ix->('MT_ADDITIONAL_MESSAGES') TO <lt_messages>.
    IF sy-subrc = 0.
      LOOP AT <lt_messages> ASSIGNING FIELD-SYMBOL(<ls_message>).
        ASSIGN COMPONENT 'PLAINTEXT' OF STRUCTURE <ls_message> TO FIELD-SYMBOL(<lv_text>).
        IF sy-subrc = 0 AND <lv_text> IS NOT INITIAL.
          r = |{ r } / { <lv_text> }|.
        ENDIF.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD find_to_worklist.
    DATA(lt_types) = VALUE string_table( ( `DDLS` ) ( `DCLS` ) ( `DDLX` ) ( `BDEF` ) ( `SRVD` ) ( `SRVB` ) ).
    LOOP AT lt_types INTO DATA(lv_type).
      LOOP AT select_tadir( CONV #( lv_type ) ) INTO DATA(ls_row).
        add( i_kind = c_tool i_category = 'TO_WORKLIST' i_object = ls_row-object i_name = ls_row-obj_name
             i_devclass = ls_row-devclass
             i_info = `For the mass activation (ADT: Activate Inactive Objects)`
             i_action = 'To worklist' ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD has_blocking.
    " prio 0 always blocks; prio 1 and 2 block while a repair is open. Not an empty package that waits
    " for its go (PKG_OBSOLETE): it harms nothing, whoever keeps it still gets a finished installation
    LOOP AT mt_issues TRANSPORTING NO FIELDS
         WHERE prio = 0 OR ( prio BETWEEN 1 AND 2 AND action IS NOT INITIAL AND status <> c_done AND category <> 'PKG_OBSOLETE' ).
      r = abap_true.
      RETURN.
    ENDLOOP.
  ENDMETHOD.


  METHOD request_open.
    SELECT SINGLE @abap_true FROM e070 WHERE trkorr = @p_trkorr AND ( trstatus = 'D' OR trstatus = 'L' ) INTO @r.
  ENDMETHOD.


  METHOD find_closed_request.
    " without this check the run stops half-way: every step that records fails
    CHECK p_trkorr IS NOT INITIAL AND request_open( ) = abap_false.
    add( i_prio = COND #( WHEN p_test = abap_true THEN 2 ELSE 0 ) i_kind = i_kind i_category = 'NO_REQUEST'
         i_object = 'DEVC' i_name = CONV #( p_all ) i_warn = p_test
         i_info = |Request { p_trkorr } is released or does not exist: | &&
                  COND string( WHEN p_test = abap_true THEN `the real run stops with it - ` ) &&
                  |enter an open workbench request in P_TRKORR (field "Record changes in request")| ).
  ENDMETHOD.


  METHOD check_root.
    " language version of the root: the descriptor's rootLanguageVersion (default ABAP Cloud)
    DATA(lv_want) = zcl_aik_descriptor=>package_kind( zcl_aik_descriptor=>gs-root_language_version ).
    DATA(lv_text) = COND string( WHEN lv_want = '5' THEN `ABAP for Cloud Development` ELSE `Standard ABAP` ).
    " an old descriptor that still names rootPackage: ignored
    IF zcl_aik_descriptor=>gs-root_package IS NOT INITIAL.
      add( i_prio = 1 i_kind = c_struct i_category = 'DESC_ROOT' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |The installation descriptor still names rootPackage { zcl_aik_descriptor=>gs-root_package } - | &&
                    |ignored since kit 0.2 (the root package is chosen in P_ALL): remove the key| ).
    ENDIF.
    " old names abapCloud / standardAbap: read as AC / NAC, a hint for the author
    IF zcl_aik_descriptor=>gv_old_names IS NOT INITIAL.
      add( i_prio = 3 i_kind = c_struct i_category = 'DESC_OLDNAMES' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |The installation descriptor uses old names ({ zcl_aik_descriptor=>gv_old_names }) - | &&
                    |read as AC / NAC; rename them once your users have kit 0.3| ).
    ENDIF.
    IF p_all IS INITIAL.
      add( i_prio = 0 i_kind = c_struct i_category = 'ROOT_MISSING' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |No root package chosen: enter the root package (P_ALL, F4) - an existing package with | &&
                    |{ lv_text }, below which the project's packages are created| ).
      RETURN.
    ENDIF.
    " the root is the parent of the project's packages, never one of them (it would become its own
    " superpackage: the real run stops half-way with PKG_PARENT)
    DATA(lv_own) = root_own_kind( ).
    IF lv_own IS NOT INITIAL.
      add( i_prio = 0 i_kind = c_struct i_category = 'ROOT_IN_DESC' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = COND string( WHEN lv_own = `P_FAC` OR lv_own = `P_FACNAC`
                      THEN |If { lv_own } is right, give a root above it (P_ALL); otherwise give { lv_own } a package below | &&
                           |the root or leave it empty. Root package { p_all } is or lies below the run's { lv_own }|
                      ELSE |Root package { p_all } is or lies below a package of the descriptor ({ lv_own }): choose a | &&
                           |package above the project's packages as root (P_ALL), a new one with { lv_text }| ) ).
      RETURN.
    ENDIF.
    SELECT SINGLE package_kind FROM tdevc WHERE devclass = @p_all INTO @DATA(lv_kind).
    DATA(lv_root_exists) = xsdbool( sy-subrc = 0 ).
    IF lv_root_exists = abap_false.
      add( i_prio = 0 i_kind = c_struct i_category = 'ROOT_MISSING' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root package { p_all } does not exist: create it ({ lv_text }, rootLanguageVersion of the | &&
                    |installation descriptor), then run the report again| ).
    ELSEIF p_trkorr IS NOT INITIAL AND p_all(1) = '$'.
      " a chosen root: a local root cannot hold transportable packages
      add( i_prio = 0 i_kind = c_struct i_category = 'ROOT_LOCAL' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root package { p_all } is local, but request { p_trkorr } is set: packages below a local | &&
                    |package cannot be transported - choose a transportable root package or no request| ).
    ELSEIF xsdbool( lv_kind = '5' ) <> xsdbool( lv_want = '5' ).
      " the root package is a precondition: the kit never creates or changes it
      add( i_prio = 0 i_kind = c_struct i_category = 'ROOT_LANG' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root package { p_all } is { COND string( WHEN lv_kind = '5' THEN `ABAP for Cloud Development` ELSE `Standard ABAP` ) } | &&
                    |('{ lv_kind }'); the installation descriptor wants { lv_text } (rootLanguageVersion): set its | &&
                    |language version in ADT or SE21 (the kit never changes the root package), then run the report again| ).
    ENDIF.
    " repositories installed below different parents, or below another root than P_ALL: the run moves
    " them below P_ALL (PKG_REPARENT, CRITICAL) - said once here, with where they are
    DATA lt_elsewhere TYPE string_table.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_root_repo) WHERE package IS NOT INITIAL.
      CHECK repo_foreign( ls_root_repo-package ) IS INITIAL.   " not the project's (REPO_FOREIGN)
      DATA(lv_repo_pack) = CONV devclass( to_upper( condense( ls_root_repo-package ) ) ).
      " below a package of packages[] is fine: the root is the first package above the project's own
      DATA(lv_repo_parent) = above_project( i_package = lv_repo_pack is_desc = zcl_aik_descriptor=>gs ).
      IF lv_repo_parent IS NOT INITIAL AND lv_repo_parent <> p_all.
        APPEND |{ lv_repo_pack } below { lv_repo_parent }| TO lt_elsewhere.
      ENDIF.
    ENDLOOP.
    IF lt_elsewhere IS NOT INITIAL AND lv_root_exists = abap_true.
      add( i_prio = 1 i_kind = c_struct i_category = 'ROOT_PARENTS' i_object = 'DEVC' i_name = CONV #( p_all )
           i_warn = abap_true
           i_info = |Installed below another root than { p_all }: { concat_lines_of( table = lt_elsewhere sep = `, ` ) } - | &&
                    COND string( WHEN p_uninst = abap_true
                                 THEN |an uninstall sees only the tree below { p_all } - choose their root|
                                 ELSE |a real run moves them below { p_all } (PKG_REPARENT); to keep them, choose their root| ) ).
    ENDIF.
    " a real run records every change: without a request the package API and abapGit fail later with
    " misleading messages ("already exists in the buffer") and abapGit creates missing packages itself
    " (without parent, component HOME). Any recording package of the tree counts - new packages
    " inherit the recording of the root
    " A test run shows it as a warning and plans on, so it predicts the real run
    find_closed_request( c_struct ).
    IF p_trkorr IS INITIAL AND lv_root_exists = abap_true.
      DATA lr_tree TYPE RANGE OF devclass.
      lr_tree = VALUE #( FOR lv_pack IN root_tree( ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
      SELECT devclass FROM tdevc WHERE devclass IN @lr_tree AND korrflag = @abap_true
        INTO TABLE @DATA(lt_recording) UP TO 3 ROWS.
      IF lt_recording IS NOT INITIAL AND p_test = abap_true.
        add( i_prio = 2 i_kind = c_struct i_category = 'NO_REQUEST' i_object = 'DEVC' i_name = CONV #( p_all )
             i_warn = abap_true
             i_info = |Package { lt_recording[ 1 ]-devclass } records changes: the real run needs a workbench | &&
                      |request in P_TRKORR (field "Record changes in request"), without one it stops| ).
      ELSEIF lt_recording IS NOT INITIAL.
        add( i_prio = 0 i_kind = c_struct i_category = 'NO_REQUEST' i_object = 'DEVC' i_name = CONV #( p_all )
             i_info = |Package { lt_recording[ 1 ]-devclass } records changes: enter a workbench request in P_TRKORR | &&
                      |(field "Record changes in request") or start a test run| ).
      ENDIF.
    ENDIF.
    " the role changes of the Basis steps need a customizing request
    find_role_request( ).
    find_fac_missing( ).
  ENDMETHOD.


  METHOD find_role_request.
    " NO_ROLE_REQ (install and uninstall): the Basis steps change the role P_ROLE - with a client that
    " records customizing changes only with a customizing request P_RLTRK. Test run: warning
    DATA(lv_role_request) = role_request_problem( ).
    CHECK lv_role_request IS NOT INITIAL.
    add( i_prio = COND #( WHEN p_test = abap_true THEN 2 ELSE 0 ) i_kind = c_struct i_category = 'NO_ROLE_REQ'
         i_object = 'ACGR' i_name = CONV #( p_role ) i_warn = p_test
         i_info = |{ lv_role_request }{ COND string( WHEN p_test = abap_true
                                                    THEN ` - without it the real run stops` ) }| ).
  ENDMETHOD.


  METHOD find_fac_missing.
    " Fiori and authorization content in a repository tree needs a package outside the repositories
    " (FIORI_AUTH moves it there). Without one in the descriptor abapGit tries to delete the content
    " on the next pull, the deletion fails and the whole pull stops - stop before
    CHECK p_fac IS INITIAL OR p_facnac IS INITIAL.
    DATA lr_repo_tree TYPE RANGE OF devclass.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      " a package another abapGit repository holds is not the project's (REPO_FOREIGN)
      CHECK repo_foreign( ls_repo-package ) IS INITIAL.
      lr_repo_tree = VALUE #( BASE lr_repo_tree FOR lv_sub IN subtree( CONV #( ls_repo-package ) )
                              ( sign = 'I' option = 'EQ' low = lv_sub ) ).
    ENDLOOP.
    CHECK lr_repo_tree IS NOT INITIAL.
    " UIAD: a project may deliver launchpad apps by abapGit (as FIND_FIORI_AUTH)
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object IN ('G4BA','SUSH','UIAC','NONT','RONT')
        AND devclass IN @lr_repo_tree AND delflag = @space
      INTO TABLE @DATA(lt_objects).
    DATA(lv_count) = 0.
    DATA(lv_list)  = ``.
    LOOP AT lt_objects INTO DATA(ls_object).
      CHECK fac_target( ls_object-devclass ) IS INITIAL.
      " delivered by the repository itself: abapGit keeps it, no reason to stop
      CHECK repo_delivers( i_object = ls_object-object i_name = ls_object-obj_name ) = abap_false.
      lv_count += 1.
      IF lv_count <= 5.
        lv_list = |{ lv_list } { ls_object-object } { ls_object-obj_name }|.
      ENDIF.
    ENDLOOP.
    IF lv_count > 0.
      add( i_prio = 0 i_kind = c_struct i_category = 'FAC_MISSING' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |{ lv_count } Fiori and authorization object(s) in repository packages:{ lv_list }| &&
                    |{ COND string( WHEN lv_count > 5 THEN ` ...` ) } - the installation descriptor names no | &&
                    |package for them (fioriAuthContent.{ COND string( WHEN p_fac IS INITIAL THEN `AC`
                                                                       ELSE `NAC` ) } missing): | &&
                    |the next pull would try to delete them and stop| ).
      RETURN.
    ENDIF.
    " nothing there yet, but publishing a service binding of the repositories creates it
    CHECK p_fac IS INITIAL AND p_facnac IS INITIAL.
    SELECT SINGLE obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND object = 'SRVB' AND devclass IN @lr_repo_tree AND delflag = @space
      INTO @DATA(lv_srvb).
    IF sy-subrc = 0.
      add( i_prio = 1 i_kind = c_struct i_category = 'FAC_MISSING' i_object = 'SRVB' i_name = lv_srvb
           i_warn = abap_true
           i_info = |The repositories contain service bindings (e.g. { lv_srvb }), the installation descriptor | &&
                    |names no package for Fiori and authorization content (fioriAuthContent): publishing creates | &&
                    |service groups and SU22 values in the repository packages, the next pull stops on them| ).
    ELSE.
      " first installation: no object in the system yet, but the descriptor names service bindings
      LOOP AT zcl_aik_descriptor=>gs-apps INTO DATA(ls_app) WHERE service_binding IS NOT INITIAL.
        add( i_prio = 1 i_kind = c_struct i_category = 'FAC_MISSING' i_object = 'SRVB'
             i_name = CONV #( ls_app-service_binding ) i_warn = abap_true
             i_info = |The installation descriptor names service bindings (apps, e.g. { ls_app-service_binding }) | &&
                      |but no package for Fiori and authorization content (fioriAuthContent): publishing creates | &&
                      |service groups and SU22 values in the repository packages, the next pull stops on them| ).
        EXIT.
      ENDLOOP.
    ENDIF.
    IF repo_selected( ) = abap_true AND abapgit_installed( ) = abap_false.
      add( i_prio = 0 i_kind = c_install i_category = 'ABAPGIT_ABSENT' i_object = 'CLAS'
           i_name = 'ZCL_ABAPGIT_REPO_SRV'
           i_info = `abapGit developer version missing - the standalone version is not enough (its classes are local ` &&
                    `to its program). In the standalone version: "New Online" https://github.com/abapGit/abapGit into ` &&
                    `a local package (e.g. $ABAPGIT), pull, then run the kit again` ).
    ENDIF.
  ENDMETHOD.


  METHOD root_tree.
    " the root package and the packages of the project below it (SUBTREE of P_ALL); leftovers waiting
    " for deletion (*TO_BE_DELETED*, whole subtree) are not part of the installation
    rt = subtree( p_all ).
  ENDMETHOD.


  METHOD subtree.
    rt = VALUE #( ( i_root ) ).
    " no package (no root chosen yet): nothing below it - the walk would read every top package
    " of the system (parentcl empty), and the ranges built from it dump with DBSQL_STMNT_TOO_LARGE
    " (a test run without P_ALL)
    IF i_root IS INITIAL.
      RETURN.
    ENDIF.
    " the root package is only the parent of the project's packages: its tree
    " is the root itself plus the packages the installation descriptor names (repository packages,
    " its packages, the packages for Fiori and authorization content) with their subpackages. Other
    " packages below the root belong to someone else and are never read as part of the project
    IF i_root = p_all AND p_all IS NOT INITIAL.
      " only packages that exist, as the walk through TDEVC gives them for any other package -
      " otherwise a deleted package would count as left forever (UNINST_PKG NOT_FINISHED)
      LOOP AT expected_packages( ) INTO DATA(ls_named) WHERE devclass <> p_all.
        CHECK NOT line_exists( rt[ table_line = ls_named-devclass ] ).
        " held by another abapGit repository or in a namespace the system only receives: not the
        " project's tree (REPO_FOREIGN, REPO_NAMESPACE) - never read, purged or deleted as the root's
        CHECK repo_foreign( ls_named-devclass ) IS INITIAL.
        CHECK foreign_namespace( ls_named-devclass ) IS INITIAL.
        CHECK package_exists( ls_named-devclass ) = abap_true.
        " below a package that is not the project's: part of that tree
        CHECK foreign_above( ls_named-devclass ) = abap_false.
        " a subpackage that is not the project's takes its whole subtree with it
        DATA lt_kept TYPE tt_devclass.
        CLEAR lt_kept.
        LOOP AT subtree( ls_named-devclass ) INTO DATA(lv_branch).
          CHECK NOT line_exists( lt_kept[ table_line = lv_branch ] ).
          IF foreign_namespace( lv_branch ) IS NOT INITIAL OR repo_foreign( lv_branch ) IS NOT INITIAL.
            APPEND LINES OF subtree( lv_branch ) TO lt_kept.
            CONTINUE.
          ENDIF.
          IF NOT line_exists( rt[ table_line = lv_branch ] ).
            APPEND lv_branch TO rt.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
      RETURN.
    ENDIF.
    DATA(lv_index) = 1.
    WHILE lv_index <= lines( rt ).
      DATA(lv_parent) = rt[ lv_index ].
      SELECT devclass FROM tdevc WHERE parentcl = @lv_parent INTO TABLE @DATA(lt_sub).
      DELETE lt_sub WHERE table_line CP '*TO_BE_DELETED*'.
      APPEND LINES OF lt_sub TO rt.
      lv_index += 1.
    ENDWHILE.
  ENDMETHOD.


  METHOD system_release.
    SELECT SINGLE release FROM cvers WHERE component = 'SAP_BASIS' INTO @DATA(lv_release).
    r = COND #( WHEN lv_release CO '0123456789 ' AND lv_release IS NOT INITIAL THEN CONV i( lv_release ) ).
  ENDMETHOD.


  METHOD system_year.
    DATA(lv_system) = system_release( ).
    CHECK lv_system > 0.
    DATA(lv_year) = 2019.
    WHILE lv_year < 2100.
      lv_year += 1.
      IF zcl_aik_abapgit=>release_of_year( |{ lv_year }| ) = lv_system.
        r = |{ lv_year }|.
        RETURN.
      ENDIF.
    ENDWHILE.
  ENDMETHOD.


  METHOD other_release_packages.
    " key stacks of the descriptor: per package, for which releases it is relevant - default all,
    " otherwise a clear statement per release
    rt = not_for_year( it_packages = zcl_aik_descriptor=>gs-packages i_year = system_year( ) ).
  ENDMETHOD.


  METHOD not_for_year.
    CHECK i_year IS NOT INITIAL.
    LOOP AT it_packages INTO DATA(ls_package) WHERE stacks IS NOT INITIAL.
      DATA(lv_relevant) = abap_false.
      LOOP AT ls_package-stacks INTO DATA(lv_stack).
        IF condense( lv_stack ) = condense( CONV string( i_year ) ).
          lv_relevant = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_relevant = abap_false.
        APPEND to_upper( condense( ls_package-name ) ) TO rt.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD release_reason.
    READ TABLE zcl_aik_descriptor=>gs-packages INTO DATA(ls_package) WITH KEY name = CONV string( i_devclass ).
    r = |for { concat_lines_of( table = ls_package-stacks sep = `, ` ) } only (installation | &&
        |descriptor, stacks), this system is { system_year( ) }|.
  ENDMETHOD.


  METHOD release_packages.
    " packages below i_root the descriptor marks for other releases (top of each subtree only,
    " the folder exclusion covers the subpackages)
    DATA lv_parent TYPE devclass.
    DATA(lt_other) = other_release_packages( ).
    CHECK lt_other IS NOT INITIAL.
    DATA(lt_tree) = subtree( i_root ).
    LOOP AT lt_tree INTO DATA(lv_pack).
      CHECK line_exists( lt_other[ table_line = condense( CONV string( lv_pack ) ) ] ).
      CLEAR lv_parent.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_pack INTO @lv_parent.
      CHECK NOT line_exists( lt_other[ table_line = condense( CONV string( lv_parent ) ) ] ).
      APPEND CONV string( lv_pack ) TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD release_tree.
    " all packages (with subpackages) below the root for other releases
    LOOP AT release_packages( p_all ) INTO DATA(lv_pack).
      APPEND LINES OF subtree( CONV #( lv_pack ) ) TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD transport_mix.
    " abapGit records one pull in one request; CTS asks with a popup (dump in background) when a
    " package's route does not fit that request. Packages without recording do not count.
    DATA lt_routes TYPE string_table.
    DATA(lt_tree) = subtree( i_root ).
    DATA(lt_skip) = release_tree( ).
    LOOP AT lt_tree INTO DATA(lv_pack).
      CHECK NOT line_exists( lt_skip[ table_line = lv_pack ] ).
      SELECT SINGLE korrflag, pdevclass FROM tdevc WHERE devclass = @lv_pack INTO @DATA(ls_pack).
      CHECK sy-subrc = 0 AND ls_pack-korrflag IS NOT INITIAL.
      DATA(lv_route) = COND string( WHEN ls_pack-pdevclass IS INITIAL THEN `local` ELSE CONV string( ls_pack-pdevclass ) ).
      IF NOT line_exists( lt_routes[ table_line = lv_route ] ).
        APPEND lv_route TO lt_routes.
      ENDIF.
    ENDLOOP.
    CHECK lt_routes IS NOT INITIAL.
    IF lines( lt_routes ) > 1.
      r = |packages record into different routes ({ concat_lines_of( table = lt_routes sep = `, ` ) })|.
      RETURN.
    ENDIF.
    CHECK p_trkorr IS NOT INITIAL.
    SELECT SINGLE strkorr, tarsystem FROM e070 WHERE trkorr = @p_trkorr INTO @DATA(ls_request).
    IF sy-subrc <> 0.
      r = |request { p_trkorr } does not exist|.
      RETURN.
    ENDIF.
    IF ls_request-strkorr IS NOT INITIAL.
      SELECT SINGLE tarsystem FROM e070 WHERE trkorr = @ls_request-strkorr INTO @ls_request-tarsystem.
    ENDIF.
    IF lt_routes[ 1 ] = `local` AND ls_request-tarsystem IS NOT INITIAL.
      r = |packages are local, request { p_trkorr } has target { ls_request-tarsystem }: use a local request|.
    ELSEIF lt_routes[ 1 ] <> `local` AND ls_request-tarsystem IS INITIAL.
      r = |packages have transport layer { lt_routes[ 1 ] }, request { p_trkorr } is local: use a request with that target|.
    ENDIF.
  ENDMETHOD.


  METHOD expected_packages.
    " package structure below the root from the installation descriptor (parent ROOT = P_ALL);
    " translations of the descriptions come with the repositories or the translation tool - the
    " kit writes no texts directly. Derived first (parents before children): the package of every
    " repository (abapGit needs it to register the repository) and the packages for Fiori and authorization content
    " (in no repository) - the descriptor lists them only to give another parent or text. Its
    " "packages" then only need what abapGit cannot create right: a package with another ABAP
    " language version than its parent (abapGit takes the parent's), e.g. Standard ABAP below ABAP Cloud
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      CHECK NOT line_exists( zcl_aik_descriptor=>gs-packages[ name = ls_repo-package ] ).
      " held by another abapGit repository: not part of the installation (REPO_FOREIGN)
      CHECK repo_foreign( ls_repo-package ) IS INITIAL.
      APPEND VALUE #( devclass = ls_repo-package parentcl = p_all
                      text_en  = |{ ls_repo-name } ({ p_all })| ) TO rt.
    ENDLOOP.
    " a Fiori and authorization content package another abapGit repository holds: never created or
    " moved (REPO_FOREIGN)
    IF p_fac IS NOT INITIAL AND NOT line_exists( zcl_aik_descriptor=>gs-packages[ name = CONV string( p_fac ) ] )
       AND repo_foreign( p_fac ) IS INITIAL.
      APPEND VALUE #( devclass = p_fac parentcl = p_all
                      text_en  = 'Fiori and authorization content (not in a repository)' ) TO rt.
    ENDIF.
    IF p_facnac IS NOT INITIAL AND p_facnac <> p_fac
       AND NOT line_exists( zcl_aik_descriptor=>gs-packages[ name = CONV string( p_facnac ) ] )
       AND repo_foreign( p_facnac ) IS INITIAL.
      APPEND VALUE #( devclass = p_facnac parentcl = COND #( WHEN p_fac IS NOT INITIAL THEN p_fac ELSE p_all )
                      text_en  = 'Fiori and authorization content - Standard ABAP' ) TO rt.
    ENDIF.
    LOOP AT zcl_aik_descriptor=>gs-packages INTO DATA(ls_package) WHERE name IS NOT INITIAL AND parent IS NOT INITIAL.
      " a repository package listed here that another abapGit repository holds: never created, moved
      " or deleted (REPO_FOREIGN)
      CHECK repo_foreign( ls_package-name ) IS INITIAL.
      " below a package that is not the project's (today, or by the descriptor's parent): never the project's
      CHECK foreign_above( ls_package-name ) = abap_false.
      IF ls_package-parent <> `ROOT` AND to_upper( ls_package-parent ) <> `NONE`.
        CHECK repo_foreign( ls_package-parent ) IS INITIAL AND foreign_namespace( ls_package-parent ) IS INITIAL
          AND foreign_above( ls_package-parent ) = abap_false.
      ENDIF.
      APPEND VALUE #( devclass = ls_package-name
                      " ROOT = the chosen root; the descriptor rejects the default root's name
                      " NONE = a top package without parent, e.g. a namespace package /DMO/FLIGHT
                      parentcl = COND #( WHEN ls_package-parent = `ROOT` THEN p_all
                                         WHEN to_upper( ls_package-parent ) = `NONE` THEN space
                                         ELSE CONV devclass( ls_package-parent ) )
                      text_en  = condense( ls_package-description ) ) TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD package_exists.
    SELECT SINGLE @abap_true FROM tdevc WHERE devclass = @i_devclass INTO @r.
  ENDMETHOD.


  METHOD language_of.
    " explicit in the installation descriptor: the package itself or the nearest parent listed there
    " (templates and packages for Fiori and authorization content by their kind); the root and everything without
    " such a parent: rootLanguageVersion of the descriptor (default ABAP for Cloud Development)
    DATA lv_parent TYPE devclass.
    " the root's language version (descriptor rootLanguageVersion): for the root and as last resort
    r = zcl_aik_descriptor=>package_kind( zcl_aik_descriptor=>gs-root_language_version ).
    DATA(lv_pack) = i_devclass.
    DO 30 TIMES.
      IF lv_pack = p_tplnac OR lv_pack = p_facnac.
        r = space.
        RETURN.
      ELSEIF lv_pack = p_tplac OR lv_pack = p_fac.
        r = '5'.
        RETURN.
      ELSEIF lv_pack = p_all.
        RETURN.
      ENDIF.
      READ TABLE zcl_aik_descriptor=>gs-packages INTO DATA(ls_package) WITH KEY name = CONV string( lv_pack ).
      IF sy-subrc = 0.
        r = zcl_aik_descriptor=>package_kind( ls_package-language_version ).
        RETURN.
      ENDIF.
      CLEAR lv_parent.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_pack INTO @lv_parent.
      IF lv_parent IS INITIAL.
        RETURN.
      ENDIF.
      lv_pack = lv_parent.
    ENDDO.
  ENDMETHOD.


  METHOD is_standard.
    r = xsdbool( language_of( i_devclass ) = space ).
  ENDMETHOD.


  METHOD tree_recording.
    " as the root package: a local root (no recording) cannot be switched to recording
    " ("No change recording for local packages"), so the whole tree follows the root
    SELECT SINGLE korrflag FROM tdevc WHERE devclass = @p_all INTO @r.
  ENDMETHOD.


  METHOD target_attributes.
    " language version from the installation descriptor; software component and transport layer from
    " the template of the same language version (they differ per system)
    CLEAR: e_source, es_attr.
    DATA(lv_nac) = is_standard( i_devclass ).
    DATA(lv_template) = COND devclass( WHEN lv_nac = abap_true THEN p_tplnac ELSE p_tplac ).
    IF lv_template IS NOT INITIAL AND lv_template <> i_devclass AND package_exists( lv_template ) = abap_true.
      SELECT SINGLE dlvunit, pdevclass FROM tdevc WHERE devclass = @lv_template
        INTO CORRESPONDING FIELDS OF @es_attr.
      e_source = |rule, template { lv_template }|.
    ELSE.
      " no template (or the template itself): component and transport layer of the root package -
      " a package of the tree in another component (e.g. HOME, as abapGit creates a missing package)
      " cannot use the project's ABAP Cloud objects ("use of ... not permitted"); a package that moves
      " to a new parent (I_LIKE) takes them from that one; the root package keeps its own
      DATA(lv_like) = COND devclass( WHEN i_like IS NOT INITIAL THEN i_like
                                     WHEN i_devclass <> p_all AND package_exists( p_all ) = abap_true THEN p_all
                                     ELSE i_devclass ).
      SELECT SINGLE dlvunit, pdevclass FROM tdevc WHERE devclass = @lv_like
        INTO CORRESPONDING FIELDS OF @es_attr.
      e_source = COND #( WHEN i_like IS NOT INITIAL THEN |rule, parent { i_like }|
                         WHEN lv_like = p_all    THEN |rule, root { p_all }|
                         ELSE `rule` ).
      IF sy-subrc <> 0.
        SELECT SINGLE dlvunit, pdevclass FROM tdevc WHERE devclass = @p_all
          INTO CORRESPONDING FIELDS OF @es_attr.
        e_source = |rule, root { p_all }|.
      ENDIF.
    ENDIF.
    es_attr-package_kind = COND #( WHEN lv_nac = abap_true THEN space ELSE '5' ).

    " Standard ABAP needs a software component that allows it: on some systems the local component
    " (e.g. ZLOCAL on some releases) allows ABAP for Cloud Development only (ABAP_LANGU_SWCMP) - then HOME.
    " Read dynamically: the table does not exist on every release
    IF lv_nac = abap_true AND es_attr-dlvunit IS NOT INITIAL.
      DATA lv_allowed TYPE string.
      DATA(lv_where) = |DLVUNIT = '{ es_attr-dlvunit }'|.
      TRY.
          SELECT SINGLE ('ALLOWED_ABAP_LANGUAGE_VERSIONS') FROM ('ABAP_LANGU_SWCMP') WHERE (lv_where)
            INTO @lv_allowed.
          IF sy-subrc = 0 AND condense( lv_allowed ) = '5'.
            e_source = |{ e_source }; component { es_attr-dlvunit } allows ABAP Cloud only -> HOME|.
            es_attr-dlvunit = 'HOME'.
          ENDIF.
        CATCH cx_sy_dynamic_osql_error.
          CLEAR lv_allowed.
      ENDTRY.
    ENDIF.
  ENDMETHOD.


  METHOD find_missing_packages.
    " packages of a repository that is not chosen (an optional one left out) and everything below it:
    " not created - an empty package for a repository that is not installed (an optional one)
    DATA lr_skip TYPE RANGE OF devclass.
    LOOP AT repo_catalog( ) INTO DATA(ls_skip_repo) WHERE selected = abap_false AND package IS NOT INITIAL.
      APPEND VALUE #( sign = 'I' option = 'EQ' low = ls_skip_repo-package ) TO lr_skip.
    ENDLOOP.
    " packages the descriptor marks for other releases: not created here
    LOOP AT other_release_packages( ) INTO DATA(lv_other).
      APPEND VALUE #( sign = 'I' option = 'EQ' low = lv_other ) TO lr_skip.
    ENDLOOP.
    DATA(lt_all_exp) = expected_packages( ).
    IF lr_skip IS NOT INITIAL.
      DO 5 TIMES.    " children of skipped packages, level by level
        LOOP AT lt_all_exp INTO DATA(ls_child) WHERE parentcl IN lr_skip AND devclass NOT IN lr_skip.
          APPEND VALUE #( sign = 'I' option = 'EQ' low = ls_child-devclass ) TO lr_skip.
        ENDLOOP.
      ENDDO.
      DELETE lt_all_exp WHERE devclass IN lr_skip.
    ENDIF.
    LOOP AT lt_all_exp INTO DATA(ls_exp).
      " exists, but not where the descriptor wants it - e.g. a repository package that abapGit
      " created itself (no parent, component HOME) when the kit could not create it first
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @ls_exp-devclass INTO @DATA(lv_parent_now).
      IF sy-subrc = 0.
        " an existing package in a namespace the system only receives (not the project's) stays where
        " it is: SAP's /DMO/ is never moved below a customer root
        IF lv_parent_now <> ls_exp-parentcl AND ls_exp-parentcl IS NOT INITIAL
           AND foreign_namespace( ls_exp-devclass ) IS INITIAL.
          add( i_prio = 1 i_kind = c_struct i_category = COND ty_category( WHEN lv_parent_now IS INITIAL THEN 'PKG_PARENT'
                                                                  ELSE 'PKG_REPARENT' )
               i_object = 'DEVC' i_name = CONV #( ls_exp-devclass ) i_devclass = ls_exp-parentcl
               i_info = |Package { ls_exp-devclass } is { COND string( WHEN lv_parent_now IS INITIAL THEN `without parent`
                                                                      ELSE |below { lv_parent_now }| ) }, | &&
                        |the installation descriptor expects it below { ls_exp-parentcl }|
               i_action = |Move below { ls_exp-parentcl } (package API)| ).
        ENDIF.
        CONTINUE.
      ENDIF.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_MISSING' i_object = 'DEVC'
           i_name = CONV #( ls_exp-devclass ) i_devclass = ls_exp-parentcl
           i_info = |Package { ls_exp-devclass } { COND string( WHEN ls_exp-parentcl IS INITIAL
                                                              THEN `(without parent)`
                                                              ELSE |below { ls_exp-parentcl }| ) }: | &&
                    |not there yet - will be created before the repositories are pulled|
           i_action = |Create ({ COND string( WHEN is_standard( ls_exp-devclass ) = abap_true
                                              THEN `Standard ABAP` ELSE `ABAP Cloud` ) })| ).
    ENDLOOP.
    " subpackages the descriptor does not name: their parent comes from the folders of the repository.
    " One below another package (e.g. an old root) is outside the project's tree - its apps, SU24
    " values and job catalogs would be missing from the plan without a word
    DATA(lt_desc_packs) = expected_packages( ).
    LOOP AT repo_texts( ) INTO DATA(ls_folder) WHERE parentcl IS NOT INITIAL.
      CHECK NOT line_exists( lt_desc_packs[ devclass = ls_folder-devclass ] ).
      CHECK lr_skip IS INITIAL OR ( ls_folder-repo NOT IN lr_skip AND ls_folder-devclass NOT IN lr_skip ).
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @ls_folder-devclass INTO @DATA(lv_folder_parent).
      CHECK sy-subrc = 0 AND lv_folder_parent <> ls_folder-parentcl.
      CHECK package_exists( ls_folder-parentcl ) = abap_true.
      CHECK repo_foreign( ls_folder-repo ) IS INITIAL AND repo_foreign( ls_folder-devclass ) IS INITIAL
        AND foreign_namespace( ls_folder-devclass ) IS INITIAL.
      add( i_prio = 1 i_kind = c_struct i_category = COND ty_category( WHEN lv_folder_parent IS INITIAL THEN 'PKG_PARENT'
                                                              ELSE 'PKG_REPARENT' )
           i_object = 'DEVC' i_name = CONV #( ls_folder-devclass ) i_devclass = ls_folder-parentcl
           i_info = |Package { ls_folder-devclass } is { COND string( WHEN lv_folder_parent IS INITIAL THEN `without parent`
                                                                     ELSE |below { lv_folder_parent }| ) }, | &&
                    |its repository has it below { ls_folder-parentcl } - its content is missing from the plan until then|
           i_action = |Move below { ls_folder-parentcl } (package API)| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD find_package_attributes.
    IF p_tplac IS NOT INITIAL AND package_exists( p_tplac ) = abap_false.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_ATTR' i_object = 'DEVC' i_name = CONV #( p_tplac )
           i_info = |Template { p_tplac } missing: component and transport layer of ABAP Cloud packages are not checked| ).
    ENDIF.
    IF p_tplnac IS NOT INITIAL AND package_exists( p_tplnac ) = abap_false.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_ATTR' i_object = 'DEVC' i_name = CONV #( p_tplnac )
           i_info = |Template { p_tplnac } missing: component and transport layer of Standard ABAP packages are not checked| ).
    ENDIF.

    " only packages in the tree below the root: leftovers elsewhere (e.g. Z_TO_BE_DELETED) are not touched
    DATA(lt_tree) = root_tree( ).
    DATA(lv_root_korr) = tree_recording( ).
    " the root package itself is never changed: the tree follows its recording
    " only packages the installation asks for: others (e.g. of an earlier name, PKG_OBSOLETE) have no
    " expected language version or attributes
    DATA(lt_known) = known_packages( ).
    LOOP AT lt_tree INTO DATA(lv_pack) FROM 2.   " line 1 = root package: prio 0
      CHECK line_exists( lt_known[ table_line = lv_pack ] ).
      DATA(ls_tadir) = VALUE ty_tadir( object = 'DEVC' obj_name = lv_pack devclass = lv_pack ).
      SELECT SINGLE dlvunit, package_kind, pdevclass, korrflag FROM tdevc WHERE devclass = @lv_pack INTO @DATA(ls_old).
      CHECK sy-subrc = 0.       " no TDEVC: ORPHAN_TADIR
      target_attributes( EXPORTING i_devclass = lv_pack IMPORTING e_source = DATA(lv_source) es_attr = DATA(ls_new) ).
      " short text as in package.devc.xml of the repository: otherwise abapGit deserializes the
      " package on the next pull and resets it (Standard ABAP, HOME, no parent)
      DATA(lt_texts) = repo_texts( ).
      READ TABLE lt_texts INTO DATA(ls_repo_text) WITH TABLE KEY devclass = lv_pack.
      IF sy-subrc = 0 AND ls_repo_text-ctext IS NOT INITIAL AND keep_package( lv_pack ) = abap_false.
        SELECT SINGLE masterlang FROM tadir
          WHERE pgmid = 'R3TR' AND object = 'DEVC' AND obj_name = @lv_pack
          INTO @DATA(lv_masterlang).
        SELECT SINGLE ctext FROM tdevct
          WHERE devclass = @lv_pack AND spras = @( COND #( WHEN lv_masterlang IS INITIAL THEN 'E' ELSE lv_masterlang ) )
          INTO @DATA(lv_ctext).
        IF lv_ctext <> ls_repo_text-ctext.
          add( i_prio = 1 i_kind = c_struct i_category = 'PKG_TEXT' i_object = 'DEVC' i_name = ls_tadir-obj_name
               i_devclass = ls_tadir-devclass
               i_info = |Short text '{ lv_ctext }' differs from package.devc.xml '{ ls_repo_text-ctext }': the pull | &&
                        |would reset the package (Standard ABAP, HOME, no parent)|
               i_action = 'Set short text (package API)' ).
        ENDIF.
        CLEAR: lv_masterlang, lv_ctext.
      ENDIF.
      " language version (e.g. reset by a pull: abapGit deserializes package.devc.xml when it differs)
      IF ls_old-package_kind <> ls_new-package_kind.
        add( i_prio = 1 i_kind = c_struct i_category = 'PKG_LANG' i_object = 'DEVC' i_name = ls_tadir-obj_name
             i_devclass = ls_tadir-devclass
             i_info = |Language version '{ ls_old-package_kind }', the installation descriptor expects | &&
                      |'{ ls_new-package_kind }' ({ COND string( WHEN ls_new-package_kind = space THEN `Standard ABAP`
                                                                ELSE `ABAP for Cloud Development` ) })|
             i_action = 'Set language version (package API)' ).
      ENDIF.
      DATA(lv_diff) = ``.
      IF ls_old-dlvunit <> ls_new-dlvunit.
        lv_diff = |{ lv_diff }{ COND string( WHEN lv_diff IS NOT INITIAL THEN `, ` ) }component { ls_old-dlvunit } -> { ls_new-dlvunit }|.
      ENDIF.
      IF ls_old-pdevclass <> ls_new-pdevclass.
        lv_diff = |{ lv_diff }{ COND string( WHEN lv_diff IS NOT INITIAL THEN `, ` ) }transport layer '{ ls_old-pdevclass }' -> '{ ls_new-pdevclass }'|.
      ENDIF.
      " change recording as in the root package: abapGit refuses a repository that mixes recording
      " and local packages ("Mix of transportable and non-transportable packages")
      " only switched on: a package CTS wants recording (HOME, PKG_RECORD) cannot be switched off
      IF lv_root_korr = abap_true AND ls_old-korrflag IS INITIAL.
        lv_diff = |{ lv_diff }{ COND string( WHEN lv_diff IS NOT INITIAL THEN `, ` ) }change recording | &&
                  |'{ ls_old-korrflag }' -> '{ lv_root_korr }' (as root { p_all })|.
      ENDIF.
      CHECK lv_diff IS NOT INITIAL.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_ATTR' i_object = 'DEVC' i_name = ls_tadir-obj_name
           i_devclass = ls_tadir-devclass
           i_info = |{ COND string( WHEN ls_new-package_kind = space THEN `Standard ABAP`
                                    ELSE `ABAP for Cloud Development` ) } package ({ lv_source }): { lv_diff }|
           i_action = 'Set attributes (package API)' ).
    ENDLOOP.
  ENDMETHOD.


  METHOD create_package.
    DATA lo_package TYPE REF TO if_package.
    DATA(lv_pack) = CONV devclass( i_name ).
    DATA(lt_expected) = expected_packages( ).
    READ TABLE lt_expected INTO DATA(ls_exp) WITH KEY devclass = lv_pack.
    IF sy-subrc <> 0.
      r = fail( `ERROR: not part of the standard structure` ).
      RETURN.
    ENDIF.
    IF package_exists( lv_pack ) = abap_true.
      " created a moment ago as the parent of another package ("Package exists" under a plan
      " "not there yet" read as a contradiction)
      r = COND #( WHEN line_exists( mt_pkg_created[ table_line = lv_pack ] )
                  THEN `Created in this run, as parent of a package of the rows above`
                  ELSE `Package exists` ).
      RETURN.
    ENDIF.

    IF i_depth > 30.
      r = fail( `ERROR: package hierarchy has no end (cycle via parent)` ).
      RETURN.
    ENDIF.
    DATA(lv_prefix) = ``.
    IF ls_exp-parentcl IS NOT INITIAL AND package_exists( ls_exp-parentcl ) = abap_false.
      " the root package is a precondition: never created by the kit (ROOT_MISSING)
      IF ls_exp-parentcl = p_all.
        r = fail( |ERROR: root package { p_all } does not exist - create it first, the kit never creates it| ).
        RETURN.
      ENDIF.
      " a test run: the parent has its own row and is created first in the same run - the order is the
      " kit's business, not the user's ("Possible after ..." was noise)
      IF i_test = abap_false.
        " the parent's result first, named as such: "Created (ABAP Cloud ...) / Created (Standard
        " ABAP ...)" read as if the package itself had the wrong language version
        lv_prefix = |Parent { ls_exp-parentcl }: { create_package( i_name = CONV #( ls_exp-parentcl ) i_test = abap_false
                                                                   i_depth = i_depth + 1 ) } - then { lv_pack }: |.
        IF mv_failed = abap_true.
          r = lv_prefix.
          RETURN.
        ENDIF.
      ENDIF.
    ENDIF.

    IF i_test = abap_true.
      r = |Create { COND string( WHEN ls_exp-parentcl IS INITIAL THEN `without parent`
                                 ELSE |below { ls_exp-parentcl }| ) } as { COND string( WHEN is_standard( lv_pack ) = abap_true
                                                               THEN `Standard ABAP` ELSE `ABAP Cloud` ) }|
       && COND string( WHEN p_trkorr IS NOT INITIAL THEN |, request { p_trkorr }| ).
      RETURN.
    ENDIF.

    " package API with the attributes by rule (language version, component, transport layer);
    " saving with P_TRKORR records R3TR DEVC in the request
    " without parent: recording and transport class like the root package
    DATA(lv_like) = COND devclass( WHEN ls_exp-parentcl IS INITIAL THEN p_all ELSE ls_exp-parentcl ).
    SELECT SINGLE korrflag, tpclass FROM tdevc
      WHERE devclass = @lv_like
      INTO @DATA(ls_parent).
    target_attributes( EXPORTING i_devclass = lv_pack IMPORTING es_attr = DATA(ls_attr) ).
    " a new package only: short text as in package.devc.xml of the repository, else the descriptor's
    DATA(lt_texts) = repo_texts( ).
    READ TABLE lt_texts INTO DATA(ls_repo_text) WITH TABLE KEY devclass = lv_pack.
    DATA(ls_data) = VALUE scompkdtln( devclass   = lv_pack
                                      ctext      = COND #( WHEN ls_repo_text-ctext IS NOT INITIAL THEN ls_repo_text-ctext
                                                           WHEN ls_exp-text_en IS NOT INITIAL
                                                           THEN ls_exp-text_en ELSE CONV #( lv_pack ) )
                                      parentcl   = ls_exp-parentcl
                                      dlvunit    = ls_attr-dlvunit
                                      " like the parent: below a local package CTS refuses change recording
                                      " on creation ("No change recording for local packages"); PKG_ATTR
                                      " switches a HOME package to recording in the next round
                                      korrflag   = ls_parent-korrflag
                                      pdevclass  = ls_attr-pdevclass
                                      tpclass    = ls_parent-tpclass
                                      packkind   = ls_attr-package_kind
                                      language   = 'E'
                                      masterlang = 'E'
                                      as4user    = sy-uname ).
    cl_package_factory=>create_new_package(
      EXPORTING
        i_reuse_deleted_object = abap_true
        i_suppress_dialog      = abap_true
      IMPORTING
        e_package              = lo_package
      CHANGING
        c_package_data         = ls_data
      EXCEPTIONS
        OTHERS                 = 1 ).
    IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
      r = fail( |{ lv_prefix }ERROR create: { last_message( ) }| ).
      RETURN.
    ENDIF.
    " the factory takes the language version of the parent (a Standard ABAP package below an
    " ABAP Cloud parent becomes ABAP Cloud): set it explicitly via its sign, as abapGit does
    ls_data-packkind = ls_attr-package_kind.
    lo_package->set_all_attributes( EXPORTING  i_package_data = ls_data
                                               i_data_sign    = VALUE scompksign( packkind = abap_true )
                                    EXCEPTIONS OTHERS         = 1 ).
    IF sy-subrc <> 0.
      r = fail( |{ lv_prefix }ERROR language version: { last_message( ) }| ).
      lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
      RETURN.
    ENDIF.
    lo_package->save( EXPORTING  i_transport_request = p_trkorr
                                 i_suppress_dialog   = abap_true
                      EXCEPTIONS OTHERS              = 1 ).
    IF sy-subrc <> 0.
      r = fail( |{ lv_prefix }ERROR save: { last_message( ) }| ).
      lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
      RETURN.
    ENDIF.
    lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
    INSERT lv_pack INTO TABLE mt_pkg_created.
    r = |{ lv_prefix }Created ({ COND string( WHEN ls_attr-package_kind = space THEN `Standard ABAP`
                                              ELSE `ABAP Cloud` ) }, component { ls_attr-dlvunit }), | &&
        |recorded in { COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }|.
  ENDMETHOD.


  METHOD set_package_parent.
    " package API (like SE21/ADT): parent from the installation descriptor, component and transport
    " layer by rule (as PKG_ATTR), change recording as the root; SAVE with P_TRKORR records R3TR DEVC.
    " The language version: PKG_LANG (SET_PACKAGE_LANGUAGE)
    DATA(lv_pack) = CONV devclass( i_name ).
    IF package_exists( i_parent ) = abap_false.
      r = COND #( WHEN i_test = abap_true THEN |Move below { i_parent } (created before in the same run, PKG_MISSING)|
                  ELSE fail( |ERROR: parent { i_parent } does not exist| ) ).
      RETURN.
    ENDIF.
    target_attributes( EXPORTING i_devclass = lv_pack i_like = i_parent
                       IMPORTING e_source = DATA(lv_source) es_attr = DATA(ls_attr) ).
    IF i_test = abap_true.
      r = |Package API: parent { i_parent }, component { ls_attr-dlvunit }, transport layer '{ ls_attr-pdevclass }' | &&
          |({ lv_source }){ COND string( WHEN p_trkorr IS NOT INITIAL THEN |, recorded in { p_trkorr }| ) }|.
      RETURN.
    ENDIF.
    " only what changes is flagged (see PACKAGE_API_CHANGE)
    SELECT SINGLE dlvunit, pdevclass, korrflag FROM tdevc WHERE devclass = @lv_pack INTO @DATA(ls_now).
    DATA(lv_root_korr) = tree_recording( ).
    DATA(lv_error) = package_api_change(
      i_pack  = lv_pack
      is_data = VALUE #( parentcl  = i_parent
                         dlvunit   = ls_attr-dlvunit
                         pdevclass = ls_attr-pdevclass
                         korrflag  = lv_root_korr )
      is_sign = VALUE #( parentcl  = abap_true
                         dlvunit   = xsdbool( ls_now-dlvunit <> ls_attr-dlvunit )
                         pdevclass = xsdbool( ls_now-pdevclass <> ls_attr-pdevclass )
                         " only switched on
                         korrflag  = xsdbool( lv_root_korr = abap_true AND ls_now-korrflag IS INITIAL ) ) ).
    r = COND #( WHEN lv_error IS NOT INITIAL THEN fail( |ERROR { lv_error }| )
                ELSE |Moved below { i_parent } (component { ls_attr-dlvunit }), recorded in | &&
        |{ COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }| ).
  ENDMETHOD.


  METHOD find_record_packages.
    " subpackages a pull could not create ("Change recording must be activated for package"): CTS
    " wants them recording (e.g. HOME), abapGit creates them like their parent. The kit creates them
    " with recording in P_TRKORR; the parent comes from the folder structure of the repository
    LOOP AT mt_record_pkgs INTO DATA(lv_entry).
      SPLIT lv_entry AT '|' INTO DATA(lv_pack) DATA(lv_repo).
      CHECK package_exists( CONV #( lv_pack ) ) = abap_false.
      " a tree without recording (local root): a recording package in it makes abapGit refuse the
      " repository ("Mix of transportable and non-transportable packages") - no step
      " once the repository is registered abapGit no longer checks the tree (seen with a
      " registered repository and two recording subpackages below it) - only before the registration
      IF tree_recording( ) IS INITIAL AND repo_registered( CONV #( lv_repo ) ) = abap_false.
        add( i_prio = 1 i_kind = c_struct i_category = 'PKG_RECORD' i_object = 'DEVC' i_name = CONV #( lv_pack )
             i_devclass = CONV #( lv_repo ) i_error = abap_true
             i_info = |Subpackage of { lv_repo }: CTS demands change recording, but the tree below { p_all } | &&
                      |records no changes, and { lv_repo } is not registered yet - created now, abapGit would | &&
                      |refuse to register the repository. Register it first (REPO_MISSING), then run again| ).
        CONTINUE.
      ENDIF.
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_RECORD' i_object = 'DEVC' i_name = CONV #( lv_pack )
           i_devclass = CONV #( lv_repo )
           i_info = |Subpackage of { lv_repo }: abapGit cannot create it without change recording| &&
                    COND string( WHEN p_trkorr IS INITIAL THEN ` - enter a request (P_TRKORR)` )
           i_action = COND #( WHEN p_trkorr IS NOT INITIAL THEN 'Create with recording (API)' ) ).
    ENDLOOP.
  ENDMETHOD.


  METHOD create_record_package.
    DATA lo_package TYPE REF TO if_package.
    DATA lv_parent  TYPE devclass.
    DATA(lv_pack) = CONV devclass( i_name ).
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    git( )->repo_package_parent(
      EXPORTING i_package = i_repo i_sub = lv_pack i_user = lv_user i_token = lv_token
      CHANGING  c_parent = lv_parent ).
    IF lv_parent IS INITIAL OR package_exists( lv_parent ) = abap_false.
      r = fail( |ERROR: parent of { lv_pack } not found in the repository folders ('{ lv_parent }')| ).
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Create below { lv_parent } with change recording, request { p_trkorr }|.
      RETURN.
    ENDIF.
    " component and language version as the parent (the package itself is not there yet)
    target_attributes( EXPORTING i_devclass = lv_parent IMPORTING es_attr = DATA(ls_attr) ).
    " a new package only: short text as in package.devc.xml of the repository
    DATA(lt_texts) = repo_texts( ).
    READ TABLE lt_texts INTO DATA(ls_repo_text) WITH TABLE KEY devclass = lv_pack.
    DATA(ls_data) = VALUE scompkdtln( devclass   = lv_pack
                                      ctext      = COND #( WHEN ls_repo_text-ctext IS NOT INITIAL
                                                           THEN ls_repo_text-ctext ELSE CONV #( lv_pack ) )
                                      parentcl   = lv_parent
                                      dlvunit    = ls_attr-dlvunit
                                      korrflag   = abap_true
                                      pdevclass  = ls_attr-pdevclass
                                      packkind   = ls_attr-package_kind
                                      language   = 'E'
                                      masterlang = 'E'
                                      as4user    = sy-uname ).
    cl_package_factory=>create_new_package( EXPORTING  i_reuse_deleted_object = abap_true
                                                       i_suppress_dialog      = abap_true
                                            IMPORTING  e_package              = lo_package
                                            CHANGING   c_package_data         = ls_data
                                            EXCEPTIONS OTHERS                 = 1 ).
    IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
      " the failed pull left the package in the buffer of the package API (same session): take
      " that one and give it change recording
      DATA(lv_create_error) = last_message( ).
      cl_package_factory=>load_package( EXPORTING  i_package_name = lv_pack
                                        IMPORTING  e_package      = lo_package
                                        EXCEPTIONS OTHERS         = 1 ).
      IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
        r = fail( |ERROR create: { lv_create_error }| ).
        RETURN.
      ENDIF.
      lo_package->set_changeable( EXPORTING  i_changeable = abap_true i_suppress_dialog = abap_true
                                  EXCEPTIONS OTHERS = 1 ).
      lo_package->set_all_attributes(
        EXPORTING  i_package_data = ls_data
                   i_data_sign    = VALUE scompksign( korrflag = abap_true dlvunit = abap_true packkind = abap_true )
        EXCEPTIONS OTHERS         = 1 ).
      IF sy-subrc <> 0.
        r = fail( |ERROR create: { lv_create_error } / buffer: { last_message( ) }| ).
        lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
        RETURN.
      ENDIF.
    ENDIF.
    lo_package->save( EXPORTING  i_transport_request = p_trkorr i_suppress_dialog = abap_true
                      EXCEPTIONS OTHERS              = 1 ).
    r = COND #( WHEN sy-subrc <> 0 THEN fail( |ERROR save: { last_message( ) }| )
                ELSE |Created below { lv_parent } with change recording (component { ls_attr-dlvunit }), | &&
                     |recorded in { p_trkorr } - the next pull fills it| ).
    lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
  ENDMETHOD.


  METHOD copy_package_attributes.
    DATA(lv_pack) = CONV devclass( i_name ).
    target_attributes( EXPORTING i_devclass = lv_pack IMPORTING e_source = DATA(lv_source) es_attr = DATA(ls_new) ).
    IF i_test = abap_true.
      r = |Package API: component { ls_new-dlvunit }, | &&
          |transport layer '{ ls_new-pdevclass }' ({ lv_source })| &&
          COND string( WHEN p_trkorr IS NOT INITIAL THEN |, recorded in { p_trkorr }| ).
      RETURN.
    ENDIF.
    r = |{ save_package_attributes( i_devclass = lv_pack is_attr = ls_new ) } ({ lv_source })|.
  ENDMETHOD.


  METHOD repo_texts.
    " every package of the repositories (one per folder) with its parent and the short text of
    " package.devc.xml (PKG_TEXT, new packages). Read once per run via the abapGit API from the branch
    " the run installs; a repository that cannot be read (private, no abapGit) is left out
    IF mv_repo_texts_read = abap_true.
      rt = mt_repo_texts.
      RETURN.
    ENDIF.
    mv_repo_texts_read = abap_true.
    CHECK abapgit_installed( ) = abap_true.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL AND url IS NOT INITIAL.
      zcl_aik_descriptor=>fetch_abapgit_files( EXPORTING i_repo   = ls_repo-url
                                                         i_branch = branch_for( ls_repo-url )
                                           IMPORTING et_files = DATA(lt_files) e_error = DATA(lv_error) ).
      CHECK lv_error IS INITIAL.
      " starting folder and folder logic from .abapgit.xml (defaults of abapGit: /src/, PREFIX)
      DATA(lv_start) = `/src/`.
      DATA(lv_logic) = `PREFIX`.
      READ TABLE lt_files INTO DATA(ls_dot) WITH KEY path = `/` filename = `.abapgit.xml`.
      IF sy-subrc = 0.
        DATA(lv_dot) = cl_abap_codepage=>convert_from( ls_dot-data ).
        FIND PCRE `<STARTING_FOLDER>([^<]*)</STARTING_FOLDER>` IN lv_dot SUBMATCHES DATA(lv_found).
        IF sy-subrc = 0 AND lv_found IS NOT INITIAL.
          lv_start = lv_found.
        ENDIF.
        FIND PCRE `<FOLDER_LOGIC>([^<]*)</FOLDER_LOGIC>` IN lv_dot SUBMATCHES lv_found.
        IF sy-subrc = 0 AND lv_found IS NOT INITIAL.
          lv_logic = to_upper( lv_found ).
        ENDIF.
      ENDIF.
      DATA(lv_start_len) = strlen( lv_start ).
      LOOP AT lt_files INTO DATA(ls_file).
        CHECK strlen( ls_file-path ) >= lv_start_len AND ls_file-path(lv_start_len) = lv_start.
        DATA(lv_rest) = substring( val = ls_file-path off = lv_start_len ).
        SPLIT lv_rest AT `/` INTO TABLE DATA(lt_folders).
        DELETE lt_folders WHERE table_line IS INITIAL.
        " folder -> package as abapGit maps it: PREFIX = parent name + '_' + folder, MIXED = repository
        " package + '_' + folder, FULL = the folder is the name (# for / of a namespace, $ of a local tree)
        " - every level, also a folder that only holds other folders
        DATA(lv_package) = CONV string( ls_repo-package ).
        DATA(lv_above) = ``.
        LOOP AT lt_folders INTO DATA(lv_folder).
          lv_above = lv_package.
          lv_package = COND #( WHEN lv_logic = `FULL`
                                 THEN |{ COND string( WHEN ls_repo-package(1) = '$' THEN `$` ) }| &&
                                      |{ translate( val = to_upper( lv_folder ) from = `#` to = `/` ) }|
                               WHEN lv_logic = `MIXED` THEN |{ ls_repo-package }_{ to_upper( lv_folder ) }|
                               ELSE |{ lv_package }_{ to_upper( lv_folder ) }| ).
          IF NOT line_exists( mt_repo_texts[ devclass = CONV #( lv_package ) ] ).
            INSERT VALUE #( devclass = CONV #( lv_package ) parentcl = CONV #( lv_above ) repo = ls_repo-package )
                   INTO TABLE mt_repo_texts.
          ENDIF.
        ENDLOOP.
        READ TABLE mt_repo_texts ASSIGNING FIELD-SYMBOL(<ls_text>) WITH TABLE KEY devclass = CONV #( lv_package ).
        IF sy-subrc <> 0.
          INSERT VALUE #( devclass = CONV #( lv_package ) parentcl = CONV #( lv_above ) repo = ls_repo-package )
                 INTO TABLE mt_repo_texts ASSIGNING <ls_text>.
        ENDIF.
        CHECK ls_file-filename = `package.devc.xml`.
        DATA(lv_xml) = cl_abap_codepage=>convert_from( ls_file-data ).
        FIND PCRE `<CTEXT>([^<]*)</CTEXT>` IN lv_xml SUBMATCHES DATA(lv_text).
        CHECK sy-subrc = 0.
        REPLACE ALL OCCURRENCES OF `&lt;`   IN lv_text WITH `<`.
        REPLACE ALL OCCURRENCES OF `&gt;`   IN lv_text WITH `>`.
        REPLACE ALL OCCURRENCES OF `&quot;` IN lv_text WITH `"`.
        REPLACE ALL OCCURRENCES OF `&apos;` IN lv_text WITH `'`.
        REPLACE ALL OCCURRENCES OF `&amp;`  IN lv_text WITH `&`.
        <ls_text>-ctext = lv_text.
      ENDLOOP.
    ENDLOOP.
    rt = mt_repo_texts.
  ENDMETHOD.


  METHOD set_package_text.
    " package API: the short text of package.devc.xml, so the next pull finds no difference and does
    " not deserialize (reset) the package; SAVE with P_TRKORR records R3TR DEVC
    DATA(lv_pack) = CONV devclass( i_name ).
    DATA(lt_texts) = repo_texts( ).
    READ TABLE lt_texts INTO DATA(ls_text) WITH TABLE KEY devclass = lv_pack.
    IF sy-subrc <> 0.
      r = fail( `ERROR: no short text in package.devc.xml of the repository` ).
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Package API: short text '{ ls_text-ctext }'| &&
          COND string( WHEN p_trkorr IS NOT INITIAL THEN |, recorded in { p_trkorr }| ).
      RETURN.
    ENDIF.
    " the package API writes the short text in the current language (TDEVCT, SPRAS = SY-LANGU), the
    " detection and abapGit read it in the package's original language: switch to that language for
    " the change, as abapGit does for (de)serializing (logon in DE, package in EN - the text
    " never reached EN and the step repeated in every round)
    SELECT SINGLE masterlang FROM tadir
      WHERE pgmid = 'R3TR' AND object = 'DEVC' AND obj_name = @lv_pack
      INTO @DATA(lv_masterlang).
    DATA(lv_lang)  = COND spras( WHEN lv_masterlang IS INITIAL THEN 'E' ELSE lv_masterlang ).
    DATA(lv_logon) = sy-langu.
    SET LOCALE LANGUAGE lv_lang.
    DATA(lv_error) = package_api_change( i_pack  = lv_pack
                                         is_data = VALUE #( ctext = ls_text-ctext )
                                         is_sign = VALUE #( ctext = abap_true ) ).
    SET LOCALE LANGUAGE lv_logon.
    IF lv_error IS NOT INITIAL.
      r = fail( |ERROR { lv_error }| ).
      RETURN.
    ENDIF.
    r = |Package API: short text '{ ls_text-ctext }' (language { lv_lang }), recorded in | &&
        |{ COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }|.
    " read back as the detection reads it: a save that did not reach the text would repeat in every
    " round - an error that says why, once
    SELECT SINGLE ctext FROM tdevct WHERE devclass = @lv_pack AND spras = @lv_lang INTO @DATA(lv_now).
    IF lv_now <> ls_text-ctext.
      r = fail( |ERROR: saved, but the short text in the package's original language { lv_lang } is still | &&
                |'{ lv_now }' - set it in SE21/ADT (logon language { lv_lang })| ).
    ENDIF.
  ENDMETHOD.


  METHOD keep_package.
    DATA(lv_pack) = CONV devclass( i_package ).
    IF lv_pack = p_all.
      r = abap_true.    " never created by the kit (ROOT_MISSING)
      RETURN.
    ENDIF.
    DATA(lt_expected) = expected_packages( ).
    READ TABLE lt_expected INTO DATA(ls_expected) WITH KEY devclass = lv_pack.
    CHECK sy-subrc = 0 AND ls_expected-parentcl IS INITIAL.
    CHECK package_exists( lv_pack ) = abap_true.
    CHECK NOT line_exists( mt_pkg_created[ table_line = lv_pack ] ).
    " created by an earlier run of the kit: the run log has its step PKG_MISSING as done, on the day the
    " package was created (deleted and created by hand since: another day). In doubt it is not the kit's
    r = abap_true.
    DATA(lv_name) = CONV sobj_name( lv_pack ).
    DATA(lv_created_at) = last_done( i_name = lv_name i_where = `i~category = 'PKG_MISSING'` ).
    CHECK lv_created_at IS NOT INITIAL.
    CONVERT TIME STAMP lv_created_at TIME ZONE sy-zonlo INTO DATE DATA(lv_run_date).
    SELECT SINGLE created_on FROM tdevc WHERE devclass = @lv_pack INTO @DATA(lv_created_on).
    r = xsdbool( lv_created_on <> lv_run_date ).
  ENDMETHOD.


  METHOD set_package_language.
    " package API (as abapGit and CREATE_PACKAGE): the language version via its sign; SAVE with
    " P_TRKORR records R3TR DEVC. SAP refuses a version that does not fit the content - then the error
    " is reported, nothing forced
    DATA(lv_pack) = CONV devclass( i_name ).
    target_attributes( EXPORTING i_devclass = lv_pack IMPORTING es_attr = DATA(ls_new) ).
    DATA(lv_text) = COND string( WHEN ls_new-package_kind = space THEN `Standard ABAP` ELSE `ABAP for Cloud Development` ).
    IF i_test = abap_true.
      r = |Package API: language version { lv_text }| &&
          COND string( WHEN p_trkorr IS NOT INITIAL THEN |, recorded in { p_trkorr }| ).
      RETURN.
    ENDIF.
    DATA(lv_error) = package_api_change( i_pack  = lv_pack
                                         is_data = VALUE #( packkind = ls_new-package_kind )
                                         is_sign = VALUE #( packkind = abap_true ) ).
    r = COND #( WHEN lv_error IS NOT INITIAL THEN fail( |ERROR { lv_error }| )
                ELSE |Package API: language version { lv_text }, recorded in | &&
        |{ COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }| ).
  ENDMETHOD.



  METHOD save_package_attributes.
    " official package API (like SE21/ADT): software component, transport layer and change
    " recording (the language version: PKG_LANG, SET_PACKAGE_LANGUAGE);
    " SAVE with P_TRKORR records R3TR DEVC, so a transport landscape gets the same attributes. SAP
    " refuses a change that does not fit the content - then the error is reported, nothing forced
    " only what changes is flagged (see PACKAGE_API_CHANGE)
    SELECT SINGLE dlvunit, pdevclass, korrflag FROM tdevc WHERE devclass = @i_devclass INTO @DATA(ls_now).
    DATA(lv_root_korr) = tree_recording( ).
    DATA(lv_error) = package_api_change(
      i_pack  = i_devclass
      is_data = VALUE #( dlvunit   = is_attr-dlvunit
                         pdevclass = is_attr-pdevclass
                         " change recording as in the root (see FIND_PACKAGE_ATTRIBUTES)
                         korrflag  = lv_root_korr )
      is_sign = VALUE #( dlvunit   = xsdbool( ls_now-dlvunit <> is_attr-dlvunit )
                         pdevclass = xsdbool( ls_now-pdevclass <> is_attr-pdevclass )
                         " only switched on
                         korrflag  = xsdbool( lv_root_korr = abap_true AND ls_now-korrflag IS INITIAL ) ) ).
    r = COND #( WHEN lv_error IS NOT INITIAL THEN fail( |ERROR { lv_error }| )
                ELSE |Package API: attributes set, recorded in | &&
        |{ COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }| ).
  ENDMETHOD.


  METHOD find_fiori_auth.
    " Fiori and authorization content - service groups, SU22 values, technical catalogs, launchpad
    " apps, object types - is in no repository: in a repository tree abapGit would
    " try to delete it on every pull. It belongs into P_FAC / P_FACNAC; found anywhere else in the
    " root tree (also in packages of an earlier name, e.g. *_MANUAL) it is moved there
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) WHERE ( table_line <> p_fac AND table_line <> p_facnac AND table_line <> p_all )
                       ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.
    " a target package another abapGit repository holds is not the project's: nothing is moved into it
    CHECK ( p_fac IS INITIAL OR repo_foreign( p_fac ) IS INITIAL )
      AND ( p_facnac IS INITIAL OR repo_foreign( p_facnac ) IS INITIAL ).
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object IN ('G4BA','SUSH','UIAC','UIAD','NONT','RONT')
        AND devclass IN @lr_tree AND delflag = @space
      INTO TABLE @DATA(lt_objects).
    " an object a repository delivers itself (in its files) stays where abapGit puts it - moved, the
    " next pull would miss it and create it again. Launchpad apps (UIAD) only from outside the
    " repositories: a project may deliver them by abapGit
    DATA lr_repo_tree TYPE RANGE OF devclass.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      lr_repo_tree = VALUE #( BASE lr_repo_tree FOR lv_sub IN subtree( CONV #( ls_repo-package ) )
                              ( sign = 'I' option = 'EQ' low = lv_sub ) ).
    ENDLOOP.
    LOOP AT lt_objects INTO DATA(ls_object).
      CHECK ls_object-object <> 'UIAD' OR lr_repo_tree IS INITIAL OR ls_object-devclass NOT IN lr_repo_tree.
      CHECK repo_delivers( i_object = ls_object-object i_name = ls_object-obj_name ) = abap_false.
      DATA(lv_target) = fac_target( ls_object-devclass ).
      CHECK lv_target IS NOT INITIAL.
      add( i_prio = 1 i_kind = c_struct i_category = 'FIORI_AUTH' i_object = ls_object-object
           i_name = ls_object-obj_name i_devclass = ls_object-devclass
           i_info = |Fiori and authorization content in { ls_object-devclass }: belongs into the package for it (not in a repository)|
           i_action = |Move to { lv_target }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD find_obsolete_packages.
    " empty packages of the root tree that nothing asks for any more - neither the installation
    " descriptor, a repository nor the packages for Fiori and authorization content - e.g. the
    " packages of an earlier name (*_MANUAL) once FIORI_AUTH moved their content. Read from the
    " system, not from names: only the topmost package of an empty subtree is listed, the deletion
    " takes its subpackages along. Without a descriptor nothing is known to be obsolete
    CHECK zcl_aik_descriptor=>gs-repositories IS NOT INITIAL.
    DATA lr_keep TYPE RANGE OF devclass.
    DATA lr_sub  TYPE RANGE OF devclass.
    DATA lt_candidates TYPE tt_devclass.
    DATA(lt_expected) = expected_packages( ).
    lr_keep = VALUE #( FOR lv_known IN known_packages( ) ( sign = 'I' option = 'EQ' low = lv_known ) ).
    " a package below a repository package that the repository no longer has (e.g. emptied by a pull that
    " moved its last object): not needed. A repository that could not be read keeps its whole tree
    DATA(lt_repo_packs) = repo_texts( ).
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      CHECK line_exists( lt_repo_packs[ devclass = CONV #( ls_repo-package ) ] ).
      LOOP AT subtree( CONV #( ls_repo-package ) ) INTO DATA(lv_gone).
        CHECK NOT line_exists( lt_repo_packs[ devclass = lv_gone ] ).
        CHECK NOT line_exists( lt_expected[ devclass = lv_gone ] ).
        DELETE lr_keep WHERE low = lv_gone.
      ENDLOOP.
    ENDLOOP.
    LOOP AT root_tree( ) INTO DATA(lv_pack) WHERE table_line NOT IN lr_keep.
      DATA(lt_sub) = subtree( lv_pack ).
      lr_sub = VALUE #( FOR lv_sub IN lt_sub ( sign = 'I' option = 'EQ' low = lv_sub ) ).
      " a package that is still needed below it, or any object in the subtree: not obsolete
      LOOP AT lt_sub TRANSPORTING NO FIELDS WHERE table_line IN lr_keep.
        EXIT.
      ENDLOOP.
      CHECK sy-subrc <> 0.
      " a package below it that is not the project's (received namespace, another abapGit repository)
      " would go with the deletion: not obsolete
      DATA(lv_foreign_below) = abap_false.
      LOOP AT lt_sub INTO DATA(lv_below).
        IF foreign_namespace( lv_below ) IS NOT INITIAL OR repo_foreign( lv_below ) IS NOT INITIAL.
          lv_foreign_below = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      CHECK lv_foreign_below = abap_false.
      SELECT COUNT(*) FROM tadir
        WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_sub AND delflag = @space
        INTO @DATA(lv_objects).
      CHECK lv_objects = 0.
      APPEND lv_pack TO lt_candidates.
    ENDLOOP.
    LOOP AT lt_candidates INTO lv_pack.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_pack INTO @DATA(lv_parent).
      CHECK NOT line_exists( lt_candidates[ table_line = lv_parent ] ).
      add( i_prio = 1 i_kind = c_struct i_category = 'PKG_OBSOLETE' i_object = 'DEVC' i_name = CONV #( lv_pack )
           i_devclass = lv_pack
           i_info = |Empty package { lv_pack } ({ lines( subtree( lv_pack ) ) } incl. subpackages): not in the | &&
                    |installation descriptor, no repository, no package for Fiori and authorization content|
           i_action = 'Delete package(s)' ).
      CLEAR lv_parent.
    ENDLOOP.
  ENDMETHOD.


  METHOD known_packages.
    rt = VALUE #( ( p_all ) ).
    LOOP AT expected_packages( ) INTO DATA(ls_expected).
      APPEND ls_expected-devclass TO rt.
    ENDLOOP.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      CHECK repo_foreign( ls_repo-package ) IS INITIAL.   " not the project's (REPO_FOREIGN)
      APPEND LINES OF subtree( CONV #( ls_repo-package ) ) TO rt.
    ENDLOOP.
    SORT rt BY table_line.
    DELETE ADJACENT DUPLICATES FROM rt COMPARING table_line.
  ENDMETHOD.


  METHOD fac_target.
    " a package of the descriptor structure: by the language version the descriptor gives it - a pull
    " can reset the package (abapGit deserializes package.devc.xml: Standard ABAP, HOME, no parent)
    " and the package repair (prio 1) must not be blocked by a wrong FAC_MISSING (prio 0)
    DATA(lt_expected) = expected_packages( ).
    IF line_exists( lt_expected[ devclass = i_devclass ] ).
      r = COND #( WHEN is_standard( i_devclass ) = abap_true THEN p_facnac ELSE p_fac ).
      RETURN.
    ENDIF.
    " otherwise by the language version the package really has (e.g. a package of an earlier name):
    " Standard ABAP content needs the Standard ABAP package
    SELECT SINGLE package_kind FROM tdevc WHERE devclass = @i_devclass INTO @DATA(lv_kind).
    r = COND #( WHEN sy-subrc = 0 AND lv_kind = space THEN p_facnac
                WHEN sy-subrc = 0                     THEN p_fac
                WHEN is_standard( i_devclass ) = abap_true THEN p_facnac
                ELSE p_fac ).
  ENDMETHOD.


  METHOD move_object.
    CALL FUNCTION 'TR_TADIR_INTERFACE'
      EXPORTING
        wi_test_modus     = i_test
        wi_tadir_pgmid    = 'R3TR'
        wi_tadir_object   = i_object
        wi_tadir_obj_name = i_name
        wi_tadir_devclass = i_target
      EXCEPTIONS
        OTHERS            = 1.
    IF sy-subrc = 0.
      r = |{ COND string( WHEN i_test = abap_true THEN `Possible:` ELSE `Moved:` ) } { i_target }|.
    ELSE.
      r = fail( |ERROR: { last_message( ) }| ).
    ENDIF.
  ENDMETHOD.


  METHOD derive_object_names.
    " exact names instead of patterns: every object the repositories deliver (installed or not yet),
    " so the checks also find them outside the package tree - without a list in the descriptor.
    " Also type and name of every delivered object (REPO_DELIVERS). I_KEYS_ONLY: S_PREF stays
    DATA lt_names TYPE string_table.
    CLEAR mt_repo_keys.
    mv_repo_keys_read = abap_true.
    DATA(lv_pool) = git_pool( ).
    CHECK lv_pool IS NOT INITIAL.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    LOOP AT repo_catalog( ) INTO DATA(ls_repo).
      CHECK repo_registered( ls_repo-package ) = abap_true.
      " another abapGit repository's objects are not the project's: no checks, no steps
      CHECK repo_foreign( ls_repo-package ) IS INITIAL.
      git( )->repo_object_names(
        EXPORTING i_package = ls_repo-package i_user = lv_user i_token = lv_token
        CHANGING  ct_names = lt_names ct_keys = mt_repo_keys ).
    ENDLOOP.
    SORT mt_repo_keys.
    DELETE ADJACENT DUPLICATES FROM mt_repo_keys.
    CHECK i_keys_only = abap_false.
    s_pref[] = VALUE #( FOR lv_name IN lt_names ( sign = 'I' option = 'EQ' low = lv_name ) ).
  ENDMETHOD.


  METHOD repo_delivers.
    " the object is in the file list of a registered repository (abapGit serializes it)
    IF mv_repo_keys_read = abap_false.
      derive_object_names( abap_true ).
    ENDIF.
    READ TABLE mt_repo_keys TRANSPORTING NO FIELDS WITH KEY table_line = |{ i_object } { i_name }| BINARY SEARCH.
    r = xsdbool( sy-subrc = 0 ).
  ENDMETHOD.


  METHOD lp_cache_row.
    DATA lt_rows TYPE tt_d_row.
    DATA(lv_prog) = CONV progname( c_deployer ).
    FREE MEMORY ID c_deployer.
    TRY.
        SUBMIT (lv_prog) WITH p_cache  = abap_true
                         WITH p_nodisp = abap_true
                         WITH p_test   = i_test
                         WITH p_user   = p_user
                         AND RETURN.
        IMPORT rows = lt_rows FROM MEMORY ID c_deployer.
      CATCH cx_root.
        CLEAR lt_rows.
    ENDTRY.
    FREE MEMORY ID c_deployer.
    rs = VALUE #( lt_rows[ category = 'LP_CACHE' ] OPTIONAL ).
  ENDMETHOD.


  METHOD before_repo_delete.
    r = xsdbool( i_category = 'UNINST_LP' OR i_category = 'UNINST_JOB' OR i_category = 'UNINST_APPLOG' ).
  ENDMETHOD.


  METHOD cache_preview.
    " both caches are cleared for all users of the system: whoever starts the kit has to know it before
    " the real run. That run clears them after the steps, so no finding of the test run says it
    CHECK p_test = abap_true.
    DATA(lv_gw)   = abap_false.
    DATA(lv_lp)   = abap_false.
    DATA(lv_new)  = abap_false.   " a repository is registered first: its file list is not known yet
    LOOP AT mt_issues INTO DATA(ls_step) WHERE status = c_tested.
      IF clears_gw_cache( ls_step-category ) = abap_true
         OR ( ls_step-obj_name <> p_all AND before_repo_delete( ls_step-category ) = abap_true ).
        lv_gw = abap_true.
      ENDIF.
      " new SU24 values: with step Basis the role takes them in the next round
      IF clears_lp_cache( ls_step-category ) = abap_true
         OR ( p_uninst = abap_false AND p_lpdev = abap_false AND p_role IS NOT INITIAL
              AND ( ls_step-category = 'SU24_MISSING' OR ls_step-category = 'SU24_UPDATE' ) ).
        lv_lp = abap_true.
      ENDIF.
      IF ls_step-category = 'REPO_MISSING' OR ls_step-category = 'REPO_BRANCH'.
        lv_new = abap_true.
      ENDIF.
    ENDLOOP.
    IF lv_gw = abap_true.
      DATA(lv_denied) = gw_cache_denied( ).
      add( i_kind = c_follow i_category = 'GW_CACHE' i_object = 'DEVC' i_name = CONV #( p_all )
           i_warn = xsdbool( lv_denied IS NOT INITIAL )
           i_info = COND string(
             WHEN lv_denied IS INITIAL
               THEN `After a pull or uninstall the real run clears the gateway cache of the whole system (first calls ` &&
                    `of all services and users are slower once) and recalculates the UI5 app index of the project's apps`
             ELSE |The real run cannot clear the gateway cache - { lv_denied }. Have /IWFND/CACHE_CLEANUP run after it| ) ).
    ENDIF.
    " the detection already showed it for launchpad findings; an app that comes with the pull has none yet
    CHECK NOT line_exists( mt_issues[ category = 'LP_CACHE' ] ).
    IF lv_lp = abap_false AND lv_gw = abap_true AND p_uninst = abap_false.
      LOOP AT zcl_aik_descriptor=>gs-apps INTO DATA(ls_app) WHERE launchpad_app-semantic_object IS NOT INITIAL.
        SELECT SINGLE @abap_true FROM sui_tm_mm_app
          WHERE cat_id = @ls_app-launchpad_app-catalog AND sem_obj = @ls_app-launchpad_app-semantic_object
            AND sem_act = @ls_app-launchpad_app-action
          INTO @DATA(lv_exists).
        CHECK sy-subrc <> 0.
        IF lv_new = abap_true OR repo_delivers( i_object = 'SRVB' i_name = ls_app-service_binding ) = abap_true
           OR repo_delivers( i_object = 'WAPA' i_name = to_upper( ls_app-launchpad_app-bsp ) ) = abap_true.
          lv_lp = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDIF.
    CHECK lv_lp = abap_true.
    DATA(ls_row) = lp_cache_row( abap_true ).
    IF ls_row IS INITIAL.
      " the app deployer comes with this run
      ls_row = VALUE #( object = 'TRAN' obj_name = '/UI2/INVAL_CACHES'
                        info   = `After the launchpad changes the real run clears the launchpad caches of all users ` &&
                                 `(/UI2/INVALIDATE_GLOBAL_CACHES, if authorized): their next start of the launchpad is slower once` ).
    ENDIF.
    add( i_kind = c_follow i_category = 'LP_CACHE' i_object = ls_row-object i_name = ls_row-obj_name i_info = ls_row-info ).
  ENDMETHOD.


  METHOD find_hidden_apps.
    " level Developer creates an app in the technical catalog only. Users see its tile through the
    " business catalog and the role: when the project has them already, say what they lack. Read here
    " and not by the deployer's step Basis: a developer often has no authorization for that step
    CHECK p_uninst = abap_false AND p_lpdev = abap_true AND p_kitonl = abap_false.
    DATA(ls_content) = content( ).
    CHECK ls_content-apps IS NOT INITIAL.
    DATA lt_hidden TYPE string_table.
    DATA(lv_found) = 0.
    DATA(lv_bcat)  = condense( CONV string( p_bcat ) ).
    DATA(lv_page)  = |X-SAP-UI2-CATALOGPAGE:{ lv_bcat }|.
    DATA(lv_local) = abap_false.
    DATA(lv_conf)  = abap_false.
    IF lv_bcat IS NOT INITIAL.
      SELECT SINGLE @abap_true FROM /ui2/pb_c_pagem WHERE id = @lv_page INTO @lv_local.
      SELECT SINGLE @abap_true FROM /ui2/pb_c_page WHERE id = @lv_page INTO @lv_conf.
    ENDIF.
    DATA(lv_exists) = xsdbool( lv_local = abap_true OR lv_conf = abap_true ).
    LOOP AT ls_content-apps INTO DATA(ls_app) WHERE semantic_object IS NOT INITIAL.
      DATA(lv_title) = |"{ VALUE string( ls_app-texts[ langu = CONV string( sy-langu ) ]-title
                                    DEFAULT VALUE string( ls_app-texts[ 1 ]-title OPTIONAL ) ) }"|.
      SELECT SINGLE app_id FROM sui_tm_mm_app
        WHERE cat_id = @ls_app-catalog AND sem_obj = @ls_app-semantic_object AND sem_act = @ls_app-action
        INTO @DATA(lv_app_id).
      IF sy-subrc <> 0.
        " a test run: the app is still to be created. A real run: LP_APP says why it is missing
        IF p_test = abap_true.
          lv_found += 1.
          APPEND lv_title TO lt_hidden.
        ENDIF.
        CONTINUE.
      ENDIF.
      lv_found += 1.
      CHECK lv_exists = abap_true.
      " a business catalog references the target mapping <app ID>_TM of the technical catalog
      DATA(lv_chip) = |X-SAP-UI2-PAGE:X-SAP-UI2-CATALOGPAGE:{ ls_app-catalog }:{ lv_app_id }_TM|.
      SELECT SINGLE @abap_true FROM /ui2/pb_c_chipm WHERE parentid = @lv_page AND referencechipid = @lv_chip
        INTO @DATA(lv_ref).
      IF sy-subrc <> 0.
        SELECT SINGLE @abap_true FROM /ui2/pb_c_chip WHERE parentid = @lv_page AND referencechipid = @lv_chip
          INTO @lv_ref.
      ENDIF.
      IF sy-subrc <> 0.
        APPEND lv_title TO lt_hidden.
      ENDIF.
    ENDLOOP.
    CHECK lv_found > 0.
    IF lv_exists = abap_true AND lt_hidden IS NOT INITIAL.
      add( i_kind = c_follow i_category = 'LP_APP_HIDDEN' i_object = 'UIAC' i_name = CONV #( lv_bcat )
           i_info = |{ lines( lt_hidden ) } app(s) not in business catalog { lv_bcat }, its users do not see them: | &&
                    |{ first_names( lt_hidden ) }. | &&
                    COND string( WHEN lv_conf = abap_true
                                 THEN `The catalog is cross-client: add them in /UI2/FLPCM_CONF`
                                 ELSE `Launchpad level Basis (P_LPBAS) adds them and updates the role` ) ).
    ENDIF.
    " the role: its menu holds the business catalog, or without one the technical catalogs
    CHECK p_role IS NOT INITIAL.
    SELECT SINGLE @abap_true FROM agr_define WHERE agr_name = @p_role INTO @DATA(lv_role).
    CHECK sy-subrc = 0.
    DATA lt_lacks TYPE string_table.
    LOOP AT COND string_table( WHEN lv_exists = abap_true THEN VALUE #( ( lv_bcat ) )
                               ELSE VALUE #( FOR ls_cat IN ls_content-catalogs ( CONV #( ls_cat-id ) ) ) ) INTO DATA(lv_cat).
      DATA(lv_url)  = |X-SAP-UI2-CATALOGPAGE:{ lv_cat }|.
      DATA(lv_like) = |{ lv_url }?%|.
      SELECT SINGLE @abap_true FROM agr_buffi WHERE agr_name = @p_role AND ( url = @lv_url OR url LIKE @lv_like )
        INTO @DATA(lv_node).
      IF sy-subrc <> 0.
        APPEND lv_cat TO lt_lacks.
      ENDIF.
    ENDLOOP.
    IF lt_lacks IS NOT INITIAL.
      add( i_kind = c_follow i_category = 'LP_APP_HIDDEN' i_object = 'ACGR' i_name = CONV #( p_role )
           i_info = |Role { p_role } does not hold catalog(s) { first_names( lt_lacks ) }: its users do not see the | &&
                    |apps. Launchpad level Basis (P_LPBAS) adds them| ).
    ENDIF.
  ENDMETHOD.


  METHOD find_role_next.
    CHECK p_uninst = abap_false AND p_kitonl = abap_false AND p_lpdev = abap_true AND p_role IS NOT INITIAL.
    " a stopped run has other things to say
    CHECK NOT line_exists( mt_issues[ prio = 0 ] ).
    SELECT SINGLE @abap_true FROM agr_define WHERE agr_name = @p_role INTO @DATA(lv_exists).
    DATA(lv_text) = role_next_text( i_role = p_role i_exists = lv_exists ).
    CHECK lv_text IS NOT INITIAL.
    add( i_kind = c_follow i_category = 'ROLE_NEXT' i_object = 'ACGR' i_name = CONV #( p_role ) i_info = lv_text ).
  ENDMETHOD.


  METHOD role_next_text.
    CHECK i_role IS NOT INITIAL AND i_exists = abap_false.
    r = |No role at level Developer. Next: run again with level Basis, it creates role { condense( CONV string( i_role ) ) }, | &&
        |or let the role administration build a role|.
  ENDMETHOD.


  METHOD find_shared_request.
    " only before it happens: afterwards the objects are in the request
    CHECK p_uninst = abap_false AND p_kitonl = abap_false AND p_test = abap_true.
    DATA lt_required TYPE string_table.
    DATA lt_optional TYPE string_table.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo).
      CHECK line_exists( mt_repo_sel[ table_line = to_upper( condense( ls_repo-name ) ) ] ).
      DATA(lv_package) = CONV sobj_name( to_upper( condense( ls_repo-package ) ) ).
      CHECK first_install( lv_package ) = abap_true.
      IF ls_repo-optional = abap_true.
        APPEND ls_repo-name TO lt_optional.
      ELSE.
        APPEND ls_repo-name TO lt_required.
      ENDIF.
    ENDLOOP.
    DATA(lv_text) = shared_request_text( it_required = lt_required it_optional = lt_optional i_request = p_trkorr ).
    CHECK lv_text IS NOT INITIAL.
    add( i_kind = c_follow i_category = 'REQUEST_SHARED' i_object = 'TRKO' i_name = CONV #( p_trkorr ) i_info = lv_text ).
  ENDMETHOD.


  METHOD first_install.
    DATA(lv_name) = CONV sobj_name( i_package ).
    r = xsdbool( line_exists( mt_issues[ category = 'REPO_MISSING' obj_name = lv_name ] ) ).
    IF r = abap_false AND line_exists( mt_issues[ category = 'REPO_WAITING' obj_name = lv_name ] ).
      r = xsdbool( repo_registered( CONV #( i_package ) ) = abap_false ).
    ENDIF.
  ENDMETHOD.


  METHOD check_remote.
    CHECK p_test = abap_true.
    DATA(lv_pool) = CONV progname( i_pool ).
    DATA(lv_url) = git_url( is_repo-url ).
    DATA(lv_branch) = branch_for( is_repo-url ).
    DATA(lv_sha) = ``.
    DATA(lv_error) = ``.
    git( )->remote_branch_head(
      EXPORTING i_url = lv_url i_branch = lv_branch
      CHANGING  c_sha = lv_sha c_error = lv_error ).
    CHECK lv_sha IS INITIAL.
    add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = CONV #( is_repo-package ) i_warn = abap_true
         i_info = |{ is_repo-name } cannot be read, the real run would not install it: { lv_url }, branch { lv_branch } - | &&
                  |{ COND string( WHEN lv_error IS INITIAL THEN `no such branch`
                                  WHEN p_gitdst IS INITIAL AND login_error( lv_error ) = abap_true
                                    THEN |{ lv_error } - wrong URL, or private: SM59 destination in P_GITDST (F1)|
                                  ELSE github_error( lv_error ) ) }| ).
  ENDMETHOD.


  METHOD shared_request_text.
    CHECK i_request IS NOT INITIAL AND it_required IS NOT INITIAL AND it_optional IS NOT INITIAL.
    r = |Same request { condense( CONV string( i_request ) ) } for { file_list( it_optional ) } (optional) and | &&
        |{ file_list( it_required ) }: a transport carries both. To keep them apart, install the optional ones | &&
        |in a second run with a request of their own|.
  ENDMETHOD.


  METHOD lp_cache_once.
    " the deployer used to clear the caches after every single step (a run with 12 apps: about 15 times);
    " now each step skips it and the kit asks for it once, only when the run changed the launchpad
    CHECK p_test = abap_false OR i_click = abap_true.
    DATA(lv_changed) = mv_app_index.   " a failed LP_APP can have created the app
    CLEAR mv_app_index.
    LOOP AT mt_issues INTO DATA(ls_changed) WHERE status = c_done.
      IF clears_lp_cache( ls_changed-category ) = abap_true.
        lv_changed = abap_true.
        EXIT.
      ENDIF.
    ENDLOOP.
    CHECK lv_changed = abap_true.
    DATA(ls_row) = lp_cache_row( abap_false ).
    " the row of this call replaces the preview row of a detection round, in place (a click in the
    " result list addresses MT_ISSUES by row index: no row may move)
    DATA(lv_at) = line_index( mt_issues[ category = 'LP_CACHE' ] ).
    IF ls_row IS INITIAL.
      " a deployer without the cache-only run (older than the kit): the users see the changes later
      ls_row = VALUE #( object = 'TRAN' obj_name = '/UI2/INVAL_CACHES' failed = abap_true
                        info   = `Launchpad caches not cleared (the app deployer did not report it) - run ` &&
                                 `transaction /UI2/INVAL_CACHES so that users see the launchpad changes now` ).
    ENDIF.
    add( i_kind = c_follow i_category = 'LP_CACHE' i_object = ls_row-object i_name = ls_row-obj_name
         i_info = ls_row-info i_warn = ls_row-failed ).
    DATA(ls_cache) = mt_issues[ lines( mt_issues ) ].
    ls_cache-result = ls_row-result.
    IF ls_row-failed = abap_false.
      ls_cache-status = c_done.
    ENDIF.
    IF lv_at > 0.
      DELETE mt_issues INDEX lines( mt_issues ).
      mt_issues[ lv_at ] = ls_cache.
    ELSE.
      mt_issues[ lines( mt_issues ) ] = ls_cache.
    ENDIF.
  ENDMETHOD.


  METHOD run_init_classes.
    " the repositories of this run in installation order: each names at most one class (initClass) that
    " sets it up - a translation run, test data. The kit runs only a class of the repository's own
    " package tree that implements IF_OO_ADT_CLASSRUN; what it does is the repository's business
    CHECK p_inst = abap_true AND p_kitonl = abap_false.
    LOOP AT repo_install_order( ) INTO DATA(ls_repo) WHERE init_class IS NOT INITIAL AND selected = abap_true.
      DATA(lv_name) = CONV sobj_name( ls_repo-init_class ).
      IF p_init = abap_false.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_INITCLASS' i_object = 'CLAS' i_name = lv_name
             i_devclass = ls_repo-package
             i_info = |{ ls_repo-name }: init class { lv_name } not run (switched off for this run)| ).
        CONTINUE.
      ENDIF.
      " only when the run changes the repository: first installation, pull or takeover (a test run: the
      " step would come; a real run: the gate below checks it is done). Otherwise an installed project
      " stays "all fine, nothing to do" - S_GO REPO_INITCLASS runs the class anyway
      DATA(lv_forced) = abap_false.
      LOOP AT s_go INTO DATA(ls_go) WHERE sign = 'I' AND option = 'EQ' AND low = 'REPO_INITCLASS'.
        lv_forced = abap_true.
      ENDLOOP.
      IF init_class_needed( it_issues = mt_issues i_package = ls_repo-package i_forced = lv_forced
                            i_first   = first_install( ls_repo-package )
                            i_pending = init_class_pending( i_class = lv_name i_package = CONV #( ls_repo-package ) ) )
         = abap_false.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_INITCLASS' i_object = 'CLAS' i_name = lv_name
             i_devclass = ls_repo-package i_ok = abap_true
             i_info = |{ ls_repo-name }: init class { lv_name } not needed - it ran after the last change of the | &&
                      |repository and nothing changes in this run| ).
        CONTINUE.
      ENDIF.
      IF p_test = abap_true.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_INITCLASS' i_object = 'CLAS' i_name = lv_name
             i_devclass = ls_repo-package
             i_action = 'Run init class'
             i_info = |{ ls_repo-name }: would run its init class { lv_name } after the pull (code of the repository)| ).
        fix( EXPORTING i_test = abap_true CHANGING cs_issue = mt_issues[ lines( mt_issues ) ] ).
        CONTINUE.
      ENDIF.
      " the gates (complete repository, own package tree, IF_OO_ADT_CLASSRUN) - the same method as for a
      " click on the row: a class not run always gets a row (a developer looks for REPO_INITCLASS)
      init_class_gate( EXPORTING i_class = lv_name i_package = CONV #( ls_repo-package )
                       IMPORTING e_reason = DATA(lv_reason) e_level = DATA(lv_level) ).
      IF lv_reason IS NOT INITIAL AND lv_level <> 'O'.
        add( i_prio = COND #( WHEN lv_level = 'E' THEN 1 ELSE 2 ) i_kind = c_install i_category = 'REPO_INITCLASS'
             i_object = 'CLAS' i_name = lv_name i_devclass = ls_repo-package
             i_error = xsdbool( lv_level = 'E' ) i_warn = xsdbool( lv_level = 'W' )
             i_info = |{ ls_repo-name }: init class { lv_name } not run - { lv_reason }| ).
        CONTINUE.
      ENDIF.
      " another step is open (e.g. a pull that waits for its go): this one waits with it, no error of its own
      IF lv_level = 'O'.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_INITCLASS' i_object = 'CLAS' i_name = lv_name
             i_devclass = ls_repo-package i_action = 'Run init class'
             i_info = |{ ls_repo-name }: init class { lv_name } waits - { lv_reason }| ).
        CONTINUE.
      ENDIF.
      " CRITICAL: runs with "Run all steps", a click on the row or S_GO REPO_INITCLASS; with "Run safe
      " steps" it waits for the go (FIX sets GO NEEDED)
      verify_progress( |Init class { lv_name }| ).
      add( i_prio = 2 i_kind = c_install i_category = 'REPO_INITCLASS' i_object = 'CLAS' i_name = lv_name
           i_devclass = ls_repo-package i_action = 'Run init class'
           i_info = |{ ls_repo-name }: init class { lv_name } (code of the repository, runs with your user)| ).
      fix( EXPORTING i_test = abap_false CHANGING cs_issue = mt_issues[ lines( mt_issues ) ] ).
    ENDLOOP.
  ENDMETHOD.


  METHOD init_class_run.
    " the init class of a repository (descriptor key initClass): MAIN once, then COMMIT; an exception
    " rolls back the open database LUW. The gates run here again: a click on the row of a test run's
    " result (pull still open) or of a later state must not run a class the real run would not
    IF i_test = abap_true.
      r = |Would run { i_class }: code of the repository, with your user and your authorizations|.
      RETURN.
    ENDIF.
    init_class_gate( EXPORTING i_class = i_class i_package = i_package
                     IMPORTING e_reason = DATA(lv_reason) ).
    IF lv_reason IS NOT INITIAL.
      r = fail( |Not run - { lv_reason }| ).
      RETURN.
    ENDIF.
    DATA(lv_runnable) = CONV seoclsname( i_class ).
    DATA(lo_out) = NEW lcl_classrun_out( ).
    DATA lo_init TYPE REF TO object.
    TRY.
        CREATE OBJECT lo_init TYPE (lv_runnable).
        CAST if_oo_adt_classrun( lo_init )->main( lo_out ).
        COMMIT WORK.
      CATCH cx_root INTO DATA(lx_init).
        ROLLBACK WORK.
        r = fail( |failed - { exception_text( lx_init ) }| ).
        RETURN.
    ENDTRY.
    DATA(lv_output) = lo_out->text( ).
    r = COND #( WHEN lv_output IS INITIAL THEN `No output`
                WHEN strlen( lv_output ) > 245 THEN |Output: { substring( val = lv_output len = 242 ) }...|
                ELSE |Output: { lv_output }| ).
  ENDMETHOD.


  METHOD init_class_needed.
    DATA(lv_package) = CONV sobj_name( i_package ).
    r = xsdbool( i_forced = abap_true OR i_pending = abap_true OR i_first = abap_true
              OR line_exists( it_issues[ category = 'REPO_PULL'     obj_name = lv_package ] )
              OR line_exists( it_issues[ category = 'REPO_TAKEOVER' obj_name = lv_package ] )
              OR line_exists( it_issues[ category = 'REPO_MISSING'  obj_name = lv_package ] )
              OR line_exists( it_issues[ category = 'REPO_BRANCH'   obj_name = lv_package ] ) ).
  ENDMETHOD.


  METHOD init_class_pending.
    " the last installation run that changed the repository (pull, takeover, registration DONE) - also a
    " test run: there a step is DONE only by a click, saved into that run - against the last DONE init class
    DATA(lv_changed) = last_done( i_name  = i_package
                                  i_where = `r~run_mode = 'INSTALL' AND ( i~category = 'REPO_PULL' OR i~category = 'REPO_TAKEOVER'` &&
                                            ` OR i~category = 'REPO_MISSING' OR i~category = 'REPO_BRANCH' )` ).
    DATA(lv_ran) = last_done( i_name  = i_class
                              i_where = `r~test_run = ' ' AND r~run_mode = 'INSTALL' AND i~category = 'REPO_INITCLASS'` ).
    r = xsdbool( lv_changed IS NOT INITIAL AND lv_changed > lv_ran ).
  ENDMETHOD.


  METHOD i18n_pull_needed.
    r = xsdbool( i_files = 0 AND i_i18n > 0 AND i_known = abap_false AND i_pulled = abap_false ).
  ENDMETHOD.


  METHOD i18n_text.
    r = |{ i_repo }: { lines( it_files ) } translation file(s) not imported by abapGit, these texts stay as they were - | &&
        |maintain them in the system (SE63): { file_list( it_files ) }|.
  ENDMETHOD.


  METHOD diff_text.
    r = |differs after the pull{ COND string( WHEN i_sha IS NOT INITIAL THEN | at { i_sha }| ) }: { i_file }|.
    " cut as ADD does it: the row is compared with the run log
    IF strlen( r ) > 255.
      r = |{ substring( val = r len = 252 ) }...|.
    ENDIF.
  ENDMETHOD.


  METHOD diff_known.
    CHECK i_sha IS NOT INITIAL AND it_files IS NOT INITIAL.
    DATA lt_rows TYPE zcl_aik_run_log=>tt_run_item.
    DATA(lv_name) = CONV sobj_name( i_package ).
    DATA(lv_like) = |{ diff_text( i_sha = i_sha ) }%|.
    SELECT info FROM (zcl_aik_run_log=>c_item_tab)
      WHERE category = 'LOG_DETAIL' AND obj_name = @lv_name AND info LIKE @lv_like
      INTO CORRESPONDING FIELDS OF TABLE @lt_rows.
    LOOP AT it_files INTO DATA(lv_file).
      CHECK NOT line_exists( lt_rows[ info = diff_text( i_sha = i_sha i_file = lv_file ) ] ).
      RETURN.
    ENDLOOP.
    r = abap_true.
  ENDMETHOD.


  METHOD pull_resolved.
    r = xsdbool( line_exists( it_compared[ table_line = i_package ] ) ).
    IF r = abap_true AND line_exists( it_left_out[ table_line = i_package ] ).
      r = abap_false.
      LOOP AT it_later TRANSPORTING NO FIELDS WHERE ( category = 'REPO_PULL' OR category = 'REPO_TAKEOVER' )
                                                AND obj_name = i_package AND status = c_done.
        r = abap_true.
        RETURN.
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD activation_stays.
    LOOP AT it_failed INTO DATA(ls_failed).
      DATA(lv_name) = CONV sobj_name( ls_failed-package ).
      DATA(lv_found) = abap_false.
      LOOP AT ct_issues ASSIGNING FIELD-SYMBOL(<ls_issue>)
           WHERE ( category = 'REPO_PULL' OR category = 'REPO_TAKEOVER' ) AND obj_name = lv_name.
        lv_found = abap_true.
        CHECK <ls_issue>-status <> c_failed.
        <ls_issue>-status = c_failed.
        <ls_issue>-result = |ERROR: { ls_failed-text } - a later pull of this run brought the rest only|.
      ENDLOOP.
      CHECK lv_found = abap_false.
      APPEND VALUE #( prio = 2 kind = c_install category = 'REPO_ERROR' object = 'DEVC' obj_name = lv_name status = c_failed
                      info = |Pulled, but not everything is active: { ls_failed-text }|
                      explain = |{ ls_failed-text }. Correct the table on GitHub (or in the system), then run again.| ) TO ct_issues.
    ENDLOOP.
  ENDMETHOD.


  METHOD types_unknown.
    " TABLE_LOSS of ZCL_AIK_ABAPGIT: "TABLE: field F: type of data element E not known"
    r = xsdbool( it_texts IS NOT INITIAL ).
    LOOP AT it_texts TRANSPORTING NO FIELDS WHERE table_line NS 'not known' OR table_line CS ' removed' OR table_line CS ' to '.
      r = abap_false.
      RETURN.
    ENDLOOP.
  ENDMETHOD.


  METHOD activation_settled.
    r = abap_true.
    LOOP AT it_messages INTO DATA(lv_message).
      FIND PCRE `(?-x)^W TABL (\S+) skipped: data loss` IN lv_message SUBMATCHES DATA(lv_table).
      CHECK sy-subrc = 0.
      FIND PCRE |(?-x)(^\|[^\\w/]){ lv_table }([^\\w/]\|$)| IN i_failed.
      IF sy-subrc = 0.
        r = abap_false.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD own_rows.
    DATA(lv_start) = |{ c_own_row }{ i_at }: |.
    APPEND |{ lv_start }{ lines( it_files ) } file(s) this system writes differently from GitHub | &&
           |(a change made while the pull was running counts as the pull's own)| TO r.
    LOOP AT it_files INTO DATA(lv_file).
      " a row that does not fit is left out: its object then needs a go, as before
      CHECK strlen( lv_start ) + strlen( lv_file ) <= 255.
      APPEND |{ lv_start }{ lv_file }| TO r.
    ENDLOOP.
  ENDMETHOD.


  METHOD own_read.
    CONSTANTS c_time TYPE i VALUE 14.
    CONSTANTS c_hash TYPE i VALUE 40.
    DATA(lv_from) = strlen( c_own_row ).
    DATA(lv_text) = lv_from + c_time + 2.
    DATA(lv_newest) = ``.
    LOOP AT it_rows INTO DATA(lv_row).
      CHECK strlen( lv_row ) > lv_text AND substring( val = lv_row len = lv_from ) = c_own_row.
      DATA(lv_at) = substring( val = lv_row off = lv_from len = c_time ).
      CHECK lv_at CO `0123456789` AND lv_at >= lv_newest.
      IF lv_at > lv_newest.
        lv_newest = lv_at.
        CLEAR r.
      ENDIF.
      DATA(lv_file) = substring( val = lv_row off = lv_text ).
      DATA(lv_hash) = segment( val = lv_file index = 1 sep = ` ` ).
      IF strlen( lv_hash ) = c_hash OR lv_hash = zcl_aik_abapgit=>c_no_file.
        APPEND lv_file TO r.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD own_files.
    READ TABLE mt_own_files INTO DATA(ls_own) WITH TABLE KEY package = i_package.
    IF sy-subrc = 0.
      r = ls_own-files.
      RETURN.
    ENDIF.
    DATA lt_rows TYPE zcl_aik_run_log=>tt_run_item.
    DATA(lv_name) = CONV sobj_name( i_package ).
    DATA(lv_like) = |{ c_own_row }%|.
    TRY.
        SELECT info FROM (zcl_aik_run_log=>c_item_tab)
          WHERE category = 'LOG_DETAIL' AND obj_name = @lv_name AND info LIKE @lv_like
          INTO CORRESPONDING FIELDS OF TABLE @lt_rows.
      CATCH cx_sy_dynamic_osql_error.
        RETURN.
    ENDTRY.
    r = own_read( VALUE #( FOR ls_row IN lt_rows ( CONV string( ls_row-info ) ) ) ).
  ENDMETHOD.


  METHOD last_done.
    TYPES: BEGIN OF ty_at,
             started_at TYPE timestampl,
           END OF ty_at.
    DATA lt_at TYPE STANDARD TABLE OF ty_at WITH EMPTY KEY.
    DATA(lv_columns) = `r~started_at`.
    DATA(lv_from)  = |{ zcl_aik_run_log=>c_run_tab } AS r INNER JOIN { zcl_aik_run_log=>c_item_tab } AS i ON i~run_id = r~run_id|.
    DATA(lv_where) = |i~obj_name = { cl_abap_dyn_prg=>quote( condense( CONV string( i_name ) ) ) } AND i~status = 'DONE' AND { i_where }|.
    DATA(lv_order) = `r~started_at DESCENDING`.
    SELECT (lv_columns) FROM (lv_from) WHERE (lv_where) ORDER BY (lv_order)
      INTO CORRESPONDING FIELDS OF TABLE @lt_at UP TO 1 ROWS.
    r = VALUE #( lt_at[ 1 ]-started_at OPTIONAL ).
  ENDMETHOD.


  METHOD catalog_comes.
    r = xsdbool( i_used = abap_true OR i_all = abap_true OR i_new = abap_true ).
  ENDMETHOD.


  METHOD file_listed.
    " /src/pkg/#ns#cl_x.clas.testclasses.abap -> CLAS /NS/CL_X
    FIND PCRE `(?-x)([^/]+?)\.([a-z0-9]{4})\.[^/]*$` IN i_file SUBMATCHES DATA(lv_name) DATA(lv_type).
    CHECK sy-subrc = 0.
    REPLACE ALL OCCURRENCES OF `#` IN lv_name WITH `/`.
    DATA(lv_object) = to_upper( | { lv_type } { lv_name } | ).
    LOOP AT it_lines INTO DATA(lv_line).
      IF | { lv_line } | CS lv_object.
        r = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD init_class_waits.
    LOOP AT it_issues INTO DATA(ls_issue)
         WHERE prio BETWEEN 1 AND 2 AND action IS NOT INITIAL AND status <> c_done
           AND category <> 'REPO_INITCLASS' AND category <> 'PKG_OBSOLETE'.
      r = |{ ls_issue-category } { ls_issue-obj_name }|.
      RETURN.
    ENDLOOP.
  ENDMETHOD.


  METHOD init_class_gate.
    " the facts from the system, the verdict from INIT_CLASS_VERDICT (unit-tested)
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pkg IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_pkg ) ).
    DATA(lv_own) = abap_false.
    " an empty range would match every package
    IF lr_tree IS NOT INITIAL.
      SELECT SINGLE devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = 'CLAS' AND obj_name = @i_class AND devclass IN @lr_tree
        INTO @DATA(lv_class_pkg) ##NEEDED.
      lv_own = xsdbool( sy-subrc = 0 ).
    ENDIF.
    SELECT SINGLE clsname FROM seometarel
      WHERE clsname = @i_class AND refclsname = 'IF_OO_ADT_CLASSRUN' AND version = '1'
      INTO @DATA(lv_runnable) ##NEEDED.
    DATA(lv_is_runnable) = xsdbool( sy-subrc = 0 ).
    init_class_verdict( EXPORTING it_issues  = mt_issues
                                  i_package  = i_package
                                  i_class    = i_class
                                  i_foreign  = xsdbool( repo_foreign( i_package ) IS NOT INITIAL )
                                  i_complete = xsdbool( package_exists( i_package ) = abap_true
                                                    AND repo_registered( i_package ) = abap_true )
                                  i_own      = lv_own
                                  i_runnable = lv_is_runnable
                        IMPORTING e_reason   = e_reason
                                  e_level    = e_level ).
  ENDMETHOD.


  METHOD init_class_verdict.
    CLEAR: e_reason, e_level.
    IF i_foreign = abap_true.
      e_reason = |package { i_package } belongs to another repository (REPO_FOREIGN)|.
      e_level  = 'I'.
      RETURN.
    ENDIF.
    " a stop of the run (not another run's lock)
    LOOP AT it_issues TRANSPORTING NO FIELDS WHERE prio = 0 AND category <> 'KIT_RUNNING' AND category <> 'SUMMARY'
                                               AND status <> c_done AND status <> c_ok.
      e_reason = `the run stopped before`.
      e_level  = 'W'.
      RETURN.
    ENDLOOP.
    " other steps of this run still open (e.g. a critical one waiting for its go with "Run safe steps",
    " also the repository's own pull or branch switch): the row stays a step, a click runs it after them
    DATA(lv_step) = init_class_waits( it_issues ).
    IF lv_step IS NOT INITIAL.
      e_reason = |the step { lv_step } is still open - run it first, then click Action (click) of this row|.
      e_level  = 'O'.
      RETURN.
    ENDIF.
    " the repository is complete: same gate as the checks after the installation (rows without a step,
    " e.g. REPO_WAITING for another repository)
    DATA(lv_package) = CONV sobj_name( i_package ).
    LOOP AT it_issues TRANSPORTING NO FIELDS
         WHERE ( category = 'REPO_PULL' OR category = 'REPO_TAKEOVER' OR category = 'REPO_MISSING' OR category = 'REPO_WAITING'
                 OR category = 'REPO_ERROR' OR category = 'REPO_BRANCH' OR ( category = 'REPO_PINNED' AND action IS NOT INITIAL ) )
           AND obj_name = lv_package AND status <> c_done.
      e_reason = `the repository is not complete yet`.
      EXIT.
    ENDLOOP.
    IF e_reason IS INITIAL AND i_complete = abap_false.
      e_reason = `the repository is not complete yet`.
    ENDIF.
    IF e_reason IS NOT INITIAL.
      e_level = 'W'.
      RETURN.
    ENDIF.
    " only the repository's own class: in its package tree, active, with IF_OO_ADT_CLASSRUN
    IF i_own = abap_false.
      e_reason = |it is not a class of package { i_package } or below|.
      e_level  = 'E'.
    ELSEIF i_runnable = abap_false.
      e_reason = |{ i_class } does not implement IF_OO_ADT_CLASSRUN (active)|.
      e_level  = 'E'.
    ENDIF.
  ENDMETHOD.


  METHOD verify.
    " only after a real installation: a test run changes nothing that would need a check
    CHECK p_inst = abap_true AND p_test = abap_false AND p_verify = abap_true.
    " packages or installation not in order (POSTPONED): the checks follow with the run that completes it
    CHECK NOT line_exists( mt_issues[ category = 'POSTPONED' ] ).
    " ATC only for the repositories selected for this run: the others were not touched. Unit
    " tests for every installed repository: a pull of one can break the tests of another that uses it
    " (an optional repository was left out)
    LOOP AT repo_catalog( ) INTO DATA(ls_repo).
      CHECK package_exists( ls_repo-package ) = abap_true.
      CHECK repo_foreign( ls_repo-package ) IS INITIAL.   " not the project's (REPO_FOREIGN)
      CHECK ls_repo-selected = abap_true OR repo_registered( ls_repo-package ) = abap_true.
      " a repository that waits for another one or whose pull failed has nothing complete to check -
      " its own row (REPO_WAITING, REPO_PULL) is the finding, not an empty or broken ATC object set
      CHECK NOT line_exists( mt_issues[ category = 'REPO_WAITING' obj_name = CONV sobj_name( ls_repo-package ) ] ).
      LOOP AT mt_issues TRANSPORTING NO FIELDS
           WHERE ( category = 'REPO_PULL' OR category = 'REPO_TAKEOVER' OR category = 'REPO_MISSING' )
             AND obj_name = CONV sobj_name( ls_repo-package ) AND status <> c_done.
        EXIT.
      ENDLOOP.
      CHECK sy-subrc <> 0.
      CHECK release_content( ls_repo-package ) IS NOT INITIAL.
      verify_unit( ls_repo ).
      IF ls_repo-selected = abap_true.
        verify_atc( ls_repo ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD verify_unit.
    DATA lr_tree TYPE RANGE OF devclass.
    DATA lt_keys TYPE cl_aucv_task=>ty_object_directory_elements.
    lr_tree = VALUE #( FOR lv_pkg IN subtree( is_repo-package ) ( sign = 'I' option = 'EQ' low = lv_pkg ) ).
    SELECT object, obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND object IN ('CLAS', 'PROG', 'FUGR') AND devclass IN @lr_tree AND delflag = @space
      INTO TABLE @DATA(lt_tadir).
    LOOP AT lt_tadir INTO DATA(ls_tadir).
      INSERT VALUE #( object = ls_tadir-object obj_name = ls_tadir-obj_name ) INTO TABLE lt_keys.
    ENDLOOP.
    DATA(lo_listener) = NEW lcl_aunit_listener( ).
    DATA(lv_classes) = 0.
    DATA(lv_error) = ``.
    TRY.
        " harmless only: the kit may run in the main development system of a customer
        DATA(lo_task) = cl_aucv_task=>create( i_listener              = lo_listener
                                             i_max_risk_level        = if_aunit_task=>c_risk_level-harmless
                                             i_max_duration_category = if_aunit_task=>c_duration_category-long ).
        lv_classes = lo_task->add_associated_unit_tests( lt_keys ).
        IF lv_classes > 0.
          " one long step without progress of its own: say what runs and since when
          verify_progress( |Unit tests "{ is_repo-name }"| ).
          lo_task->run( if_aunit_task=>c_run_mode-catch_short_dump ).
        ENDIF.
      CATCH cx_root INTO DATA(lx_unit).
        lv_error = exception_text( lx_unit ).
    ENDTRY.
    DATA(lv_failed) = xsdbool( lv_error IS NOT INITIAL OR lo_listener->mv_failures > 0 ).
    add( i_kind = c_install i_category = 'VERIFY_UNIT' i_object = 'DEVC' i_name = CONV #( is_repo-package )
         i_ok   = xsdbool( lv_failed = abap_false )
         i_info = COND #( WHEN lv_error IS NOT INITIAL
                            THEN |{ is_repo-name }: unit tests could not run|
                          WHEN lo_listener->mv_methods = 0
                            THEN |{ is_repo-name }: 0 unit tests (none with risk level harmless)|
                          WHEN lo_listener->mv_failures = 0
                            THEN |{ is_repo-name }: { lo_listener->mv_passed } unit test(s) passed | &&
                                 |({ lv_classes } test class(es))| &&
                                 COND string( WHEN lo_listener->mv_skipped > 0
                                              THEN |, { lo_listener->mv_skipped } skipped by the test itself | &&
                                                   `(prerequisite missing - reason in the details)` )
                          ELSE |{ is_repo-name }: { lo_listener->mv_failures } failure(s) in | &&
                               |{ lo_listener->mv_methods } unit test(s)| ) ).
    IF lv_failed = abap_false AND lo_listener->mv_skipped > 0.
      mt_issues[ lines( mt_issues ) ]-result = |Skipped: { lo_listener->skip_text( ) }|.
    ENDIF.
    IF lv_failed = abap_true.
      ASSIGN mt_issues[ lines( mt_issues ) ] TO FIELD-SYMBOL(<ls_unit>).
      <ls_unit>-result = COND #( WHEN lv_error IS NOT INITIAL THEN |ERROR: { lv_error }|
                                 ELSE |ERROR: { concat_lines_of( table = lo_listener->mt_texts sep = ` / ` ) }| ).
      <ls_unit>-status = c_failed.
    ENDIF.
  ENDMETHOD.


  METHOD verify_progress.
    " dialog only: the progress line with the start time - unit tests and ATC run several minutes
    " without a step of their own and looked as if they hung
    CHECK sy-batch = abap_false.
    cl_progress_indicator=>progress_indicate( i_text               = |{ i_text } - since { sy-uzeit(2) }:{ sy-uzeit+2(2) }|
                                              i_output_immediately = abap_true ).
  ENDMETHOD.


  METHOD verify_atc.
    DATA lr_tree TYPE RANGE OF devclass.
    DATA lt_keys TYPE if_satc_object_set=>ty_object_keys.
    DATA lt_findings TYPE if_satc_api_result=>ty_findings.
    lr_tree = VALUE #( FOR lv_pkg IN subtree( is_repo-package ) ( sign = 'I' option = 'EQ' low = lv_pkg ) ).
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_tree AND delflag = @space
      INTO TABLE @DATA(lt_tadir).
    LOOP AT lt_tadir INTO DATA(ls_tadir).
      INSERT VALUE #( obj_name = ls_tadir-obj_name obj_type = ls_tadir-object ) INTO TABLE lt_keys.
    ENDLOOP.
    DATA(lv_error) = ``.
    DATA(lv_variant_error) = ``.
    DATA(lv_variant) = ``.
    DATA(lv_objects) = 0.
    TRY.
        " released ATC API: works with check variants of SCI and of type CHKV (newer releases); the
        " object set contains the checkable objects of the list only, the variant is the system default
        DATA(lo_api) = cl_satc_api=>create_api_factory( ).
        " the API ends with a short dump (no exception) when the system default variant is missing or
        " broken: check it first and leave ATC out with a hint - a system setting, not the installation
        CAST if_satc_ac_config_ci( NEW cl_satc_ac_config_ci( ) )->get_ci_check_variant( IMPORTING e_name = DATA(lv_default) ).
        " the system default first; when it is missing or broken
        " the SAP variants that every system has - the row names the variant that ran
        " create_run_configuration itself reads the system default and ends with a short dump when it
        " is missing or broken - whatever variant the kit sets. So the default must be
        " usable: otherwise ATC is left out with a row (a system setting, not the installation)
        DATA lo_variant TYPE REF TO cl_satc_api_check_variant.
        TRY.
            IF lv_default IS INITIAL.
              lv_variant_error = `no default check variant in this system`.
            ELSE.
              lo_variant = lo_api->get_check_variant_by_name( CONV #( lv_default ) ).
              lv_variant = lv_default.
            ENDIF.
          CATCH cx_satc_api INTO DATA(lx_variant).
            lv_variant_error = |default check variant { lv_default } not usable ({ exception_text( lx_variant ) })|.
        ENDTRY.
        IF lv_variant_error IS NOT INITIAL.
          " louder than a plain warning: a run without ATC is not verified, the summary says so
          lv_variant_error = |ATC NOT VERIFIED: { lv_variant_error } - set a valid default variant in transaction | &&
                             `ATC (Setup, Configure ATC), then run the kit again`.
        ENDIF.
        IF lv_variant_error IS INITIAL.
          DATA(lo_set) = lo_api->create_object_set_for_list( lt_keys ).
          lv_objects = lines( lo_set->get_object_keys( ) ).
          verify_progress( |ATC "{ is_repo-name }"| ).
          DATA(lo_config) = lo_api->create_run_configuration( lo_set ).
          lo_config->set_check_variant( lo_variant ).
          lo_config->set_description( CONV #( |abapGit Installation Kit: { is_repo-name }| ) ).
          lt_findings = lo_api->create_run( lo_config )->run( )->get_findings( ).
        ENDIF.
      CATCH cx_root INTO DATA(lx_atc).
        lv_error = exception_text( lx_atc ).
    ENDTRY.
    IF lv_variant_error IS NOT INITIAL.
      add( i_kind = c_install i_category = 'VERIFY_ATC' i_object = 'DEVC' i_name = CONV #( is_repo-package )
           i_warn = abap_true i_info = |{ is_repo-name }: { lv_variant_error }| ).
      RETURN.
    ENDIF.
    DATA(lv_p1) = 0.
    DATA(lv_p1_std) = 0.
    DATA(lv_p2) = 0.
    DATA(lv_p3) = 0.
    DATA lt_p1_objects TYPE string_table.
    LOOP AT lt_findings INTO DATA(ls_finding) WHERE exemption_status = if_satc_api_result=>exemption_status-unresolved.
      CASE ls_finding-severity.
        WHEN if_ci_atc_check=>finding_severities-error.
          lv_p1 += 1.
          IF is_standard( ls_finding-package ) = abap_true.
            lv_p1_std += 1.
          ELSEIF NOT line_exists( lt_p1_objects[ table_line = CONV string( ls_finding-object-name ) ] )
             AND lines( lt_p1_objects ) < 5.
            APPEND CONV string( ls_finding-object-name ) TO lt_p1_objects.
          ENDIF.
        WHEN if_ci_atc_check=>finding_severities-warning.
          lv_p2 += 1.
        WHEN OTHERS.
          lv_p3 += 1.
      ENDCASE.
    ENDLOOP.
    " priority 1 in Standard ABAP objects (_NAC packages) comes from cloud rules that do not apply to
    " them (e.g. a not released API) - shown, but no warning
    DATA(lv_p1_cloud) = lv_p1 - lv_p1_std.
    add( i_kind = c_install i_category = 'VERIFY_ATC' i_object = 'DEVC' i_name = CONV #( is_repo-package )
         i_ok   = xsdbool( lv_error IS INITIAL AND lv_p1_cloud = 0 )
         i_warn = xsdbool( lv_error IS INITIAL AND lv_p1_cloud > 0 )
         i_info = COND #( WHEN lv_error IS NOT INITIAL
                            THEN |{ is_repo-name }: ATC could not run|
                          ELSE |{ is_repo-name }: ATC { COND string( WHEN lv_p1_cloud = 0 THEN `OK` ELSE |{ lv_p1_cloud } priority 1| ) }| &&
                               | (check variant { lv_variant })| &&
                               COND string( WHEN lv_p1_std > 0
                                            THEN | - plus { lv_p1_std } in Standard ABAP objects, not counted: cloud rules do not apply there| ) &&
                               |; { lv_p2 } priority 2, { lv_p3 } priority 3 in { lv_objects } object(s)| &&
                               COND string( WHEN lt_p1_objects IS NOT INITIAL
                                            THEN |; priority 1 in { concat_lines_of( table = lt_p1_objects sep = `, ` ) }| ) ) ).
    IF lv_error IS NOT INITIAL.
      ASSIGN mt_issues[ lines( mt_issues ) ] TO FIELD-SYMBOL(<ls_atc>).
      <ls_atc>-result = |ERROR: { lv_error }|.
      <ls_atc>-status = c_failed.
    ENDIF.
  ENDMETHOD.


  METHOD repo_catalog.
    " installation order = order of the installation descriptor (e.g. tools first - decoupled,
    " nothing depends on them -, core, demos and tests); selected in the repository popup or S_REPO
    DATA(lv_step) = 0.
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      lv_step += 1.
      APPEND VALUE #( step     = lv_step
                      name     = condense( ls_repo-name )
                      url      = condense( ls_repo-url )
                      package  = ls_repo-package
                      depends  = ls_repo-depends_on
                      optional = ls_repo-optional
                      text     = ls_repo-description
                      init_class = to_upper( condense( ls_repo-init_class ) )
                      selected = xsdbool( line_exists( mt_repo_sel[ table_line = to_upper( ls_repo-name ) ] ) ) )
             TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD repo_install_order.
    " stable: the descriptor order, except that a repository comes after the ones it depends on;
    " the descriptor check rejects dependsOn cycles - what is left anyway goes last, in order
    DATA(lt_rest) = repo_catalog( ).
    WHILE lt_rest IS NOT INITIAL.
      DATA(lv_found) = abap_false.
      LOOP AT lt_rest INTO DATA(ls_repo).
        DATA(lv_index) = sy-tabix.
        DATA(lv_ready) = abap_true.
        LOOP AT ls_repo-depends INTO DATA(lv_dep).
          IF line_exists( lt_rest[ name = condense( lv_dep ) ] ).
            lv_ready = abap_false.
          ENDIF.
        ENDLOOP.
        IF lv_ready = abap_true.
          APPEND ls_repo TO rt.
          DELETE lt_rest INDEX lv_index.
          lv_found = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_found = abap_false.
        APPEND LINES OF lt_rest TO rt.
        CLEAR lt_rest.
      ENDIF.
    ENDWHILE.
    LOOP AT rt ASSIGNING FIELD-SYMBOL(<ls_order>).
      <ls_order>-step = sy-tabix.
    ENDLOOP.
  ENDMETHOD.


  METHOD load_pinned.
    " the head of main before and after the read must be the same commit - otherwise a push came in
    " between: read again (at most 3 times). P_DESC, a .json URL or no abapGit: no commit, the pull
    " takes the head of main as before
    CLEAR: mv_desc_sha, mv_desc_branch.
    IF p_desc IS NOT INITIAL OR p_url IS INITIAL OR to_lower( p_url ) CP '*.json'
       OR abapgit_installed( ) = abap_false.
      r = zcl_aik_descriptor=>load( i_url = p_url i_json = p_desc ).
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    DATA(lv_url) = git_url( p_url ).
    " the head of the branch the entry repository is pulled on (P_BRANCH) - before, always main
    DATA(lv_branch) = branch_for( p_url ).
    DO 3 TIMES.
      DATA(lv_before) = ``.
      DATA(lv_after) = ``.
      DATA(lv_error) = ``.
      IF lv_pool IS NOT INITIAL.
        git( )->remote_branch_head(
          EXPORTING i_url = lv_url i_branch = lv_branch
          CHANGING  c_sha = lv_before c_error = lv_error ).
      ENDIF.
      r = zcl_aik_descriptor=>load( i_url = p_url i_json = p_desc i_branch = lv_branch ).
      IF lv_before IS INITIAL OR r = abap_false.
        RETURN.
      ENDIF.
      git( )->remote_branch_head(
        EXPORTING i_url = lv_url i_branch = lv_branch
        CHANGING  c_sha = lv_after c_error = lv_error ).
      IF lv_after = lv_before.
        mv_desc_sha = lv_before.
        mv_desc_branch = lv_branch.
        RETURN.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD repo_selected.
    r = xsdbool( mt_repo_sel IS NOT INITIAL ).
  ENDMETHOD.


  METHOD abapgit_installed.
    SELECT SINGLE @abap_true FROM seoclass WHERE clsname = 'ZCL_ABAPGIT_REPO_SRV' INTO @r.
  ENDMETHOD.


  METHOD git_credentials.
    " public repositories need no login; a private one goes through the SM59 destination P_GITDST
    " (abapGit user exit, GIT_EXIT) - the kit itself never has a token
    CLEAR: e_user, e_token.
  ENDMETHOD.


  METHOD find_git_login.
    " private repositories: the GitHub token stays in the SM59 destination (secure store). The kit
    " tests the destination with a read of the entry repository and makes abapGit use it
    DATA lo_client  TYPE REF TO if_http_client.
    DATA lv_code    TYPE i.
    DATA lv_reason  TYPE string.
    DATA lv_message TYPE string.
    DATA(lv_dest) = CONV rfcdest( to_upper( condense( p_gitdst ) ) ).
    DATA(lv_setup) = `(type G, host github.com, port 443, SSL active with ANONYM, basic authentication: GitHub user, ` &&
                     `token with read access as password)`.
    " only these repositories go through the destination - public ones (e.g. of other products)
    " stay without login, so an expired token cannot stop them
    LOOP AT it_urls INTO DATA(lv_url).
      DATA(lv_norm) = git_url( lv_url ).
      IF lv_norm CP 'https://github.com/*' AND NOT line_exists( mt_git_urls[ table_line = lv_norm ] ).
        APPEND lv_norm TO mt_git_urls.
      ENDIF.
    ENDLOOP.
    git_login_memory( i_dest = lv_dest it_urls = mt_git_urls ).
    IF i_dest_test = abap_false.
      SELECT SINGLE rfcdest FROM rfcdes WHERE rfcdest = @lv_dest INTO @DATA(lv_known).
      CHECK sy-subrc = 0.
    ELSE.
    SELECT SINGLE rfctype FROM rfcdes WHERE rfcdest = @lv_dest INTO @DATA(lv_type).
    DATA(lv_found) = xsdbool( sy-subrc = 0 ).
    IF lv_found = abap_false OR lv_type <> 'G'.
      add( i_prio = 0 i_kind = c_install i_category = 'GIT_DEST' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |SM59 destination { lv_dest } { COND string( WHEN lv_found = abap_false THEN `missing`
                                                                 ELSE |has type { lv_type }, not G| ) }: | &&
                    |create it in SM59 { lv_setup }| ).
      RETURN.
    ENDIF.

    " connection test: what abapGit asks first for every pull (the entry repository's references)
    DATA(lv_entry) = condense( CONV string( p_url ) ).
    FIND PCRE `^https://github\.com/([^/]+)/([^/]+?)(\.git)?/?$` IN lv_entry IGNORING CASE
      SUBMATCHES DATA(lv_owner) DATA(lv_repo).
    IF sy-subrc = 0.
      cl_http_client=>create_by_destination( EXPORTING  destination = lv_dest
                                             IMPORTING  client      = lo_client
                                             EXCEPTIONS OTHERS      = 1 ).
      IF sy-subrc <> 0 OR lo_client IS NOT BOUND.
        add( i_prio = 0 i_kind = c_install i_category = 'GIT_DEST' i_object = 'DEVC' i_name = CONV #( p_all )
             i_info = |SM59 destination { lv_dest } not usable (rc { sy-subrc }): check it in SM59 { lv_setup }| ).
        RETURN.
      ENDIF.
      lo_client->propertytype_logon_popup = if_http_client=>co_disabled.
      lo_client->request->set_method( 'GET' ).
      cl_http_utility=>set_request_uri( request = lo_client->request
                                        uri     = |/{ lv_owner }/{ lv_repo }.git/info/refs?service=git-upload-pack| ).
      lo_client->send( EXCEPTIONS OTHERS = 1 ).
      IF sy-subrc = 0.
        lo_client->receive( EXCEPTIONS OTHERS = 1 ).
      ENDIF.
      IF sy-subrc <> 0.
        lo_client->get_last_error( IMPORTING message = lv_message ).
        lo_client->close( EXCEPTIONS OTHERS = 1 ).
        add( i_prio = 0 i_kind = c_install i_category = 'GIT_DEST' i_object = 'DEVC' i_name = CONV #( p_all )
             i_info = |SM59 destination { lv_dest }: github.com not reached - { github_error( lv_message ) } (SSL: STRUST, client ANONYM)| ).
        RETURN.
      ENDIF.
      lo_client->response->get_status( IMPORTING code = lv_code reason = lv_reason ).
      lo_client->close( EXCEPTIONS OTHERS = 1 ).
      IF lv_code <> 200.
        add( i_prio = 0 i_kind = c_install i_category = 'GIT_DEST' i_object = 'DEVC' i_name = CONV #( p_all )
             i_info = |SM59 destination { lv_dest }: GitHub answers HTTP { lv_code } { lv_reason } for { lv_owner }/{ lv_repo }| &&
                      |{ COND string( WHEN lv_code = 401 OR lv_code = 403 OR lv_code = 404
                                      THEN ` - token invalid, expired or without read access to the repository` ) }| ).
        RETURN.
      ENDIF.
    ENDIF.
    ENDIF.

    " abapGit's user exit: none yet -> the kit creates it; the kit's own for another destination ->
    " adapted; a foreign one is never changed. Prio 1: blocks only while open - prio 0 would block the
    " whole run even after the exit was created
    SELECT SINGLE clsname FROM seoclass WHERE clsname = @c_git_exit INTO @DATA(lv_exit).
    IF sy-subrc <> 0.
      add( i_prio = 1 i_kind = c_install i_category = 'GIT_EXIT' i_object = 'CLAS' i_name = CONV #( c_git_exit )
           i_info = |No abapGit user exit: abapGit would read the private repositories without the destination { lv_dest }. | &&
                    |First create it, then start the kit again: only then a test run shows the plan|
           i_action = 'Create abapGit exit ($TMP)' ).
      RETURN.
    ENDIF.
    " the kit's exit holds no destination: it takes it from the run (C_GIT_MEMORY). One of kit 0.1 with
    " a fixed destination (C_DESTINATION) routes for every user - a warning, the project owner repairs it
    SELECT SINGLE descript FROM seoclasstx WHERE clsname = @c_git_exit INTO @DATA(lv_text).
    SELECT SINGLE attvalue FROM seocompodf
      WHERE clsname = @c_git_exit AND cmpname = 'C_DESTINATION' INTO @DATA(lv_value).
    DATA(lv_fixed) = xsdbool( sy-subrc = 0 ).
    IF lv_text CP 'ZAIK*' AND lv_fixed = abap_true.
      add( i_prio = 1 i_kind = c_install i_category = 'GIT_EXIT' i_object = 'CLAS' i_name = CONV #( c_git_exit )
           i_warn = abap_true
           i_info = |abapGit user exit of kit 0.1: destination { lv_value } fixed in the class, it applies to | &&
                    `every abapGit user - delete it in SE24, the next run creates the current one (see CHANGELOG)` ).
    ELSEIF lv_text NP 'ZAIK*'.
      add( i_prio = 1 i_kind = c_install i_category = 'GIT_EXIT' i_object = 'CLAS' i_name = CONV #( c_git_exit )
           i_warn = abap_true
           i_info = |Own abapGit user exit ({ lv_text }): the kit does not change it - for the destination of this | &&
                    |run, its method CREATE_HTTP_CLIENT reads IMPORT destination = ... repos = ... FROM MEMORY | &&
                    |ID '{ c_git_memory }' (see F1 of P_GITDST)| ).
    ENDIF.
  ENDMETHOD.


  METHOD f4_git_destination.
    " the standard value help of RFCDEST did not list GIT_GENERAL (an HTTP destination of type G):
    " own list of the type G destinations with description and target host
    TYPES: BEGIN OF ty_f4,
             rfcdest TYPE rfcdest,
             host    TYPE c LENGTH 60,
             text    TYPE c LENGTH 60,
           END OF ty_f4.
    DATA lt_f4     TYPE STANDARD TABLE OF ty_f4 WITH EMPTY KEY.
    DATA lt_return TYPE STANDARD TABLE OF ddshretval WITH EMPTY KEY.
    SELECT rfcdest, rfcoptions FROM rfcdes WHERE rfctype = 'G' INTO TABLE @DATA(lt_dest).
    LOOP AT lt_dest INTO DATA(ls_dest).
      DATA(ls_f4) = VALUE ty_f4( rfcdest = ls_dest-rfcdest ).
      FIND PCRE `H=([^,]*)` IN ls_dest-rfcoptions SUBMATCHES DATA(lv_host).
      IF sy-subrc = 0.
        ls_f4-host = lv_host.
      ENDIF.
      SELECT SINGLE rfcdoc1 FROM rfcdoc WHERE rfcdest = @ls_dest-rfcdest AND rfclang = @sy-langu INTO @ls_f4-text.
      APPEND ls_f4 TO lt_f4.
      CLEAR lv_host.
    ENDLOOP.
    " GitHub targets first, then by name
    SORT lt_f4 BY rfcdest.
    DATA lt_github LIKE lt_f4.
    LOOP AT lt_f4 INTO ls_f4 WHERE host CS 'github'.
      APPEND ls_f4 TO lt_github.
      DELETE lt_f4.
    ENDLOOP.
    INSERT LINES OF lt_github INTO lt_f4 INDEX 1.
    CALL FUNCTION 'F4IF_INT_TABLE_VALUE_REQUEST'
      EXPORTING
        retfield        = 'RFCDEST'
        value_org       = 'S'
        dynpprog        = sy-repid
        dynpnr          = sy-dynnr
        dynprofield     = 'P_GITDST'
      TABLES
        value_tab       = lt_f4
        return_tab      = lt_return
      EXCEPTIONS
        OTHERS          = 1.
    IF sy-subrc = 0 AND lt_return IS NOT INITIAL.
      p_gitdst = lt_return[ 1 ]-fieldval.
    ENDIF.
  ENDMETHOD.


  METHOD git_login_memory.
    " ABAP memory belongs to this run (and the programs it calls): another session or user never sees it
    FREE MEMORY ID c_git_memory.
    CHECK i_dest IS NOT INITIAL.
    DATA(lv_dest) = CONV rfcdest( to_upper( condense( i_dest ) ) ).
    DATA(lt_repos) = VALUE string_table( ).
    LOOP AT it_urls INTO DATA(lv_url).
      DATA(lv_norm) = to_lower( condense( lv_url ) ).
      IF lv_norm CP '*/'.
        lv_norm = substring( val = lv_norm len = strlen( lv_norm ) - 1 ).
      ENDIF.
      IF lv_norm CP '*.git'.
        lv_norm = substring( val = lv_norm len = strlen( lv_norm ) - 4 ).
      ENDIF.
      APPEND lv_norm TO lt_repos.
    ENDLOOP.
    EXPORT destination = lv_dest repos = lt_repos TO MEMORY ID c_git_memory.
  ENDMETHOD.


  METHOD git_url.
    r = to_lower( condense( CONV string( i_url ) ) ).
    IF r CP '*/'.
      r = substring( val = r len = strlen( r ) - 1 ).
    ENDIF.
    IF r CP '*.git'.
      r = substring( val = r len = strlen( r ) - 4 ).
    ENDIF.
  ENDMETHOD.


  METHOD branch_choice.
    r = COND #( WHEN i_has = abap_true           THEN i_want
                WHEN i_named IS NOT INITIAL      THEN i_named
                WHEN i_installed IS NOT INITIAL  THEN i_installed
                ELSE `main` ).
  ENDMETHOD.


  METHOD branch_for.
    " P_BRANCH: one branch name across the repositories of a change - a repository
    " without that branch stays on its own branch: the descriptor's repositories[].branch (e.g.
    " ABAP-platform-2025 of an SAP sample), else the branch it is installed on (nobody asked to take
    " a release branch back to main), else main. Asked once per repository and run
    DATA(lv_url) = git_url( i_url ).
    DATA(lv_named) = branch_named( i_url ).
    DATA(lv_base) = COND string( WHEN lv_named IS NOT INITIAL THEN lv_named ELSE `main` ).
    r = lv_base.
    DATA(lv_want) = condense( CONV string( p_branch ) ).
    IF lv_want IS INITIAL OR lv_want = lv_base.
      RETURN.
    ENDIF.
    LOOP AT mt_branch INTO DATA(lv_cached).
      SPLIT lv_cached AT `|` INTO DATA(lv_cached_url) DATA(lv_has) DATA(lv_stays).
      IF lv_cached_url = lv_url.
        " the facts are cached, not the answer: the entry repository is asked before its descriptor is read
        r = branch_choice( i_want = lv_want i_has = CONV #( lv_has ) i_named = lv_named i_installed = lv_stays ).
        RETURN.
      ENDIF.
    ENDLOOP.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      " no abapGit: nothing can be registered anyway - the descriptor read names the branch
      r = lv_want.
      RETURN.
    ENDIF.
    DATA(lv_sha) = ``.
    DATA(lv_error) = ``.
    git( )->remote_branch_head(
      EXPORTING i_url = lv_url i_branch = lv_want
      CHANGING  c_sha = lv_sha c_error = lv_error ).
    " GitHub not reachable: keep the wanted branch, the read or pull then fails visibly instead of
    " silently taking main
    lv_has = xsdbool( lv_sha IS NOT INITIAL OR lv_error IS NOT INITIAL ).
    lv_stays = COND #( WHEN lv_has = abap_false THEN branch_installed( lv_url ) ).
    r = branch_choice( i_want = lv_want i_has = CONV #( lv_has ) i_named = lv_named i_installed = lv_stays ).
    APPEND |{ lv_url }\|{ lv_has }\|{ lv_stays }| TO mt_branch.
  ENDMETHOD.


  METHOD branch_named.
    DATA(lv_url) = git_url( i_url ).
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_desc_repo) WHERE branch IS NOT INITIAL.
      IF git_url( ls_desc_repo-url ) = lv_url.
        r = condense( ls_desc_repo-branch ).
      ENDIF.
    ENDLOOP.
    LOOP AT zcl_aik_descriptor=>gs-references INTO DATA(ls_desc_ref) WHERE branch IS NOT INITIAL.
      IF git_url( ls_desc_ref-url ) = lv_url.
        r = condense( ls_desc_ref-branch ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD branch_installed.
    DATA(lv_url) = git_url( i_url ).
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      RETURN.
    ENDIF.
    DATA(lv_package) = VALUE devclass( ).
    LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_desc_repo).
      IF git_url( ls_desc_repo-url ) = lv_url.
        lv_package = to_upper( condense( ls_desc_repo-package ) ).
      ENDIF.
    ENDLOOP.
    DATA(lv_branch) = ``.
    git( )->repo_url_branch(
      EXPORTING i_url = lv_url i_package = lv_package
      CHANGING  c_branch = lv_branch ).
    " a tag or a commit is no branch to stay on
    IF lv_branch NP 'refs/heads/*'.
      RETURN.
    ENDIF.
    lv_branch = substring_after( val = lv_branch sub = `refs/heads/` ).
    DATA(lv_sha) = ``.
    DATA(lv_error) = ``.
    git( )->remote_branch_head(
      EXPORTING i_url = lv_url i_branch = lv_branch
      CHANGING  c_sha = lv_sha c_error = lv_error ).
    IF lv_sha IS NOT INITIAL OR lv_error IS NOT INITIAL.
      r = lv_branch.
    ENDIF.
  ENDMETHOD.


  METHOD git_exit_source.
    " no token and no destination in the class: only a run of the kit that has a
    " destination puts it into its ABAP memory - every other abapGit user and program is unaffected
    rt = VALUE #(
      ( `"! abapGit user exit, generated by ZAIK_INSTALL_AND_REPAIR (GIT_EXIT): only inside a run of the kit` )
      ( `"! with an SM59 destination (P_GITDST) - passed in the ABAP memory of that run, ID ZAIK_GIT_LOGIN:` )
      ( `"! requests to the run's private repositories go through that destination. Otherwise it does` )
      ( `"! nothing. No token and no destination in this class. Remove: delete this class (SE24).` )
      ( `CLASS zcl_abapgit_user_exit DEFINITION PUBLIC FINAL CREATE PUBLIC.` )
      ( `  PUBLIC SECTION.` )
      ( `    INTERFACES zif_abapgit_exit.` )
      ( |    CONSTANTS c_memory_id TYPE c LENGTH 14 VALUE '{ c_git_memory }'.| )
      ( `ENDCLASS.` )
      ( `` )
      ( `CLASS zcl_abapgit_user_exit IMPLEMENTATION.` )
      ( `  METHOD zif_abapgit_exit~create_http_client.` )
      ( `    DATA lv_destination TYPE rfcdest.` )
      ( `    DATA lt_repos TYPE string_table.` )
      ( `    IMPORT destination = lv_destination repos = lt_repos FROM MEMORY ID c_memory_id.` )
      ( `    CHECK sy-subrc = 0 AND lv_destination IS NOT INITIAL.` )
      ( `    DATA(lv_url) = to_lower( condense( iv_url ) ).` )
      ( `    IF lv_url CP '*/'.` )
      ( `      lv_url = substring( val = lv_url len = strlen( lv_url ) - 1 ).` )
      ( `    ENDIF.` )
      ( `    IF lv_url CP '*.git'.` )
      ( `      lv_url = substring( val = lv_url len = strlen( lv_url ) - 4 ).` )
      ( `    ENDIF.` )
      ( `    CHECK line_exists( lt_repos[ table_line = lv_url ] ).` )
      ( `    cl_http_client=>create_by_destination( EXPORTING  destination = lv_destination` )
      ( `                                           IMPORTING  client      = ri_client` )
      ( `                                           EXCEPTIONS OTHERS      = 1 ).` )
      ( `    IF sy-subrc <> 0.` )
      ( `      zcx_abapgit_exception=>raise( |SM59 destination { lv_destination } not usable (rc { sy-subrc })| ).` )
      ( `    ENDIF.` )
      ( `  ENDMETHOD.` ) ).
    " the other methods of the interface: empty (abapGit then uses its defaults)
    SELECT cmpname FROM seocompo
      WHERE clsname = 'ZIF_ABAPGIT_EXIT' AND cmptype = '1' AND cmpname <> 'CREATE_HTTP_CLIENT'
      ORDER BY cmpname INTO TABLE @DATA(lt_methods).
    LOOP AT lt_methods INTO DATA(ls_method).
      APPEND |  METHOD zif_abapgit_exit~{ to_lower( ls_method-cmpname ) }.| TO rt.
      APPEND `  ENDMETHOD.` TO rt.
    ENDLOOP.
    APPEND `ENDCLASS.` TO rt.
  ENDMETHOD.


  METHOD create_git_exit.
    " abapGit's own class API (called dynamically, no static dependency): create the class, write the
    " source, activate - in $TMP, not transported
    DATA lo_fnc   TYPE REF TO object.
    DATA ls_props TYPE vseoclass.
    DATA ls_key   TYPE seoclskey.
    DATA lt_objects TYPE tt_inactive.
    IF i_test = abap_true.
      r = |Create class { c_git_exit } in $TMP: routes only runs of the kit that pass a destination|.
      RETURN.
    ENDIF.
    DATA(lt_source) = git_exit_source( ).
    ls_props-clsname  = c_git_exit.
    ls_props-langu    = sy-langu.
    ls_props-descript = `ZAIK: abapGit exit, SM59 destination of a kit run`.
    ls_props-exposure = '2'.
    ls_props-state    = '1'.
    ls_props-clsccincl = abap_true.
    ls_props-fixpt    = abap_true.
    ls_props-unicode  = abap_true.
    ls_key-clsname    = c_git_exit.
    TRY.
        CREATE OBJECT lo_fnc TYPE ('ZCL_ABAPGIT_OO_CLASS').
        CALL METHOD lo_fnc->('ZIF_ABAPGIT_OO_OBJECT_FNC~CREATE')
          EXPORTING iv_check      = abap_false
                    iv_package    = '$TMP'
          CHANGING  cg_properties = ls_props.
        CALL METHOD lo_fnc->('ZIF_ABAPGIT_OO_OBJECT_FNC~DESERIALIZE_SOURCE')
          EXPORTING is_key     = ls_key
                    it_source  = lt_source
                    iv_package = '$TMP'
                    iv_version = 'X'.
      CATCH cx_root INTO DATA(lx_error).
        ROLLBACK WORK.
        r = fail( |ERROR: { c_git_exit } not created: { lx_error->get_text( ) }| ).
        RETURN.
    ENDTRY.
    COMMIT WORK.
    SELECT * FROM dwinactiv WHERE obj_name LIKE 'ZCL_ABAPGIT_USER_EXIT%' AND uname = @sy-uname
      INTO CORRESPONDING FIELDS OF TABLE @lt_objects.
    IF lt_objects IS NOT INITIAL.
      CALL FUNCTION 'RS_WORKING_OBJECTS_ACTIVATE'
        EXPORTING
          activate_ddic_objects = abap_false
          with_popup            = abap_false
          ui_decoupled          = abap_true
        TABLES
          objects               = lt_objects
        EXCEPTIONS
          OTHERS                = 1.
      COMMIT WORK.
    ENDIF.
    SELECT COUNT(*) FROM dwinactiv WHERE obj_name LIKE 'ZCL_ABAPGIT_USER_EXIT%'.
    IF sy-dbcnt > 0.
      r = fail( |ERROR: { c_git_exit } created but still inactive - activate it in SE24| ).
      RETURN.
    ENDIF.
    r = |Class { c_git_exit } active in $TMP: routes only runs of the kit that pass a destination - from the next start of the kit on|.
  ENDMETHOD.


  METHOD git.
    IF mo_git IS NOT BOUND.
      mo_git = NEW lcl_git( git_pool( ) ).
    ENDIF.
    ro = mo_git.
  ENDMETHOD.


  METHOD git_pool.
    " the abapGit API through the subroutine pool of ZCL_AIK_ABAPGIT, generated once per run
    IF mv_pool IS NOT INITIAL OR mv_pool_error IS NOT INITIAL.
      r = mv_pool.
      RETURN.
    ENDIF.
    mv_pool = zcl_aik_abapgit=>generate_pool( IMPORTING e_error = mv_pool_error ).
    r = mv_pool.
  ENDMETHOD.


  METHOD find_repositories.
    " Prio 2 - one step per repository in catalog order; a step waits while a step it depends on
    " has an open action or an error (tools are decoupled: nothing waits for them)
    DATA lt_open TYPE string_table.

    CHECK repo_selected( ) = abap_true.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = CONV #( p_all ) i_warn = abap_true
           i_info = mv_pool_error ).
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).

    " a referenced project that is not installed yet in this run: what depends on it waits
    LOOP AT mt_issues INTO DATA(ls_ref_open) WHERE category = 'REF_PROJECT' AND action IS NOT INITIAL.
      LOOP AT zcl_aik_descriptor=>gs-references INTO DATA(ls_ref_desc).
        IF CONV sobj_name( to_upper( ls_ref_desc-name ) ) = ls_ref_open-obj_name.
          APPEND condense( ls_ref_desc-name ) TO lt_open.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
    " the same repository registered for another package too, selected or not (e.g. an earlier
    " installation by hand): its objects may lie there - said, never repaired
    LOOP AT repo_catalog( ) INTO DATA(ls_twice).
      DATA(lv_elsewhere) = repo_elsewhere( ls_twice ).
      CHECK lv_elsewhere IS NOT INITIAL.
      add( i_prio = 2 i_kind = c_install i_category = 'REPO_TWICE' i_object = 'DEVC' i_name = CONV #( ls_twice-package )
           i_warn = abap_true
           i_info = |{ ls_twice-name }: abapGit has this repository for package { lv_elsewhere } as well, not only for | &&
                    |{ ls_twice-package } of the project. Objects may lie there: uninstall or remove that registration in abapGit| ).
    ENDLOOP.
    " in installation order: a repository that depends on a later one in the descriptor waits for it
    " (a project listed Tools before Core)
    LOOP AT repo_install_order( ) INTO DATA(ls_repo) WHERE selected = abap_true.
      DATA(lv_name) = CONV sobj_name( ls_repo-package ).
      " another abapGit repository holds the package: skipped, never registered a second time -
      " said before any waiting: it is not installed after the others either
      DATA(lv_foreign) = repo_foreign( ls_repo-package ).
      IF lv_foreign IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_FOREIGN' i_object = 'DEVC' i_name = lv_name
             i_warn = abap_true
             i_info = |{ ls_repo-name }: { ls_repo-package } is { lv_foreign } - skipped (not pulled, not | &&
                      |registered again). To let the kit take it over, remove that registration in abapGit| ).
        CONTINUE.
      ENDIF.
      DATA(lv_waits_for) = ``.
      LOOP AT ls_repo-depends INTO DATA(lv_depends).
        IF line_exists( lt_open[ table_line = lv_depends ] ).
          lv_waits_for = |{ lv_waits_for }{ COND string( WHEN lv_waits_for IS NOT INITIAL THEN `, ` ) }{ lv_depends }|.
        ENDIF.
      ENDLOOP.
      IF lv_waits_for IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_WAITING' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: installed after { lv_waits_for } in the same run| &&
                      COND string( WHEN p_test = abap_true THEN ` (a test run shows its steps once that is there)` ) ).
        IF p_test = abap_true AND repo_registered( ls_repo-package ) = abap_false.
          check_remote( is_repo = ls_repo i_pool = lv_pool ).
        ENDIF.
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.

      DATA(lv_found)  = abap_false.
      DATA(lv_url)    = ``.
      DATA(lv_branch) = ``.
      DATA(lv_error)  = ``.
      git( )->repo_info(
        EXPORTING i_package = ls_repo-package
        CHANGING  c_found = lv_found c_url = lv_url c_branch = lv_branch c_error = lv_error ).
      IF lv_error IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = lv_name i_warn = abap_true
             i_info = |{ ls_repo-name }: { lv_error }| ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.
      IF lv_found = abap_false.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_MISSING' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: not registered in abapGit yet - will be registered and pulled into | &&
                      |{ ls_repo-package } ({ ls_repo-url }, branch { branch_for( ls_repo-url ) })|
             i_action = 'Register repository' ).
        check_remote( is_repo = ls_repo i_pool = lv_pool ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.
      " same repository, not just a matching prefix (zproj-core-demo contains zproj-core)
      DATA(lv_url_have) = replace( val = to_lower( lv_url ) pcre = `(\.git)?/?$` with = `` ).
      DATA(lv_url_want) = replace( val = to_lower( ls_repo-url ) pcre = `(\.git)?/?$` with = `` ).
      IF lv_url_have <> lv_url_want.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_URL' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name } is connected to { lv_url } ({ lv_branch }), expected { ls_repo-url }| ).
      ENDIF.
      " fixed to a commit: every pull would stay there without a word. The kit pins only the entry
      " repository, for the time of its pull - a pin left there is released; any other one is the user's
      DATA(lv_pinned) = ``.
      git( )->repo_pinned(
        EXPORTING i_package = ls_repo-package
        CHANGING  c_sha = lv_pinned ).
      IF lv_pinned IS NOT INITIAL.
        DATA(lv_own_pin) = same_repo( i_url1 = ls_repo-url i_url2 = p_url ).
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_PINNED' i_object = 'DEVC' i_name = lv_name i_warn = abap_true
             i_info = |{ ls_repo-name } is fixed to commit { substring( val = lv_pinned len = nmin( val1 = 7 val2 = strlen( lv_pinned ) ) ) } | &&
                      |in abapGit| &&
                      COND string( WHEN lv_own_pin = abap_true THEN | - probably left by a stopped run of the kit; pulls would stay on it|
                                   ELSE |: pulls stay on it. Not wanted: select its branch again in abapGit| )
             i_action = COND #( WHEN lv_own_pin = abap_true THEN 'Follow the branch again' ) ).
        IF lv_own_pin = abap_true.
          hold_drafts( ls_repo-package ).
          APPEND ls_repo-name TO lt_open.
          CONTINUE.
        ENDIF.
      ENDIF.
      " the branch of the run (BRANCH_FOR). Another branch is switched
      " only with a go - a test system may stand on a feature branch on purpose
      DATA(lv_branch_want) = branch_for( ls_repo-url ).
      DATA(lv_branch_have) = replace( val = lv_branch sub = `refs/heads/` with = `` ).
      IF lv_url_have = lv_url_want AND lv_branch_have IS NOT INITIAL AND lv_branch_have <> lv_branch_want.
        DATA(lv_held_count) = hold_drafts( ls_repo-package ).
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_BRANCH' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name } is on branch { lv_branch_have }, this run wants { lv_branch_want }| &&
                      COND string( WHEN p_branch IS INITIAL AND lv_branch_want = `main` THEN ` (no branch given: main)` ) &&
                      COND string( WHEN lv_held_count > 0 THEN | - { lv_held_count } inactive draft(s) stay inactive until the switch| )
             i_action = |Switch to { lv_branch_want }| ).
        " no pull or takeover row before the switch: it would compare with the old branch, and a click
        " on it would pull that branch (deleting objects of the wanted one); the next round or run checks
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.
      DATA(lv_branch_named) = branch_named( ls_repo-url ).
      IF p_branch IS NOT INITIAL AND lv_branch_want <> condense( CONV string( p_branch ) )
         AND lv_branch_want <> COND string( WHEN lv_branch_named IS NOT INITIAL THEN lv_branch_named ELSE `main` ).
        add( i_prio = 5 i_kind = c_install i_category = 'REPO_STAYS' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name } stays on branch { lv_branch_want }: it has no branch { condense( CONV string( p_branch ) ) }| ).
      ENDIF.

      " packages for other releases: exclude their folders locally before anything is pulled
      DATA(lt_release) = release_packages( ls_repo-package ).
      IF lt_release IS NOT INITIAL.
        DATA(lt_missing) = VALUE string_table( ).
        git( )->repo_exclude(
          EXPORTING i_package = ls_repo-package it_sub = lt_release i_apply = abap_false
          CHANGING  ct_missing = lt_missing c_error = lv_error ).
        IF lv_error IS NOT INITIAL.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = lv_name i_warn = abap_true
               i_info = |{ ls_repo-name }: { lv_error }| ).
          APPEND ls_repo-name TO lt_open.
          CONTINUE.
        ENDIF.
        IF lt_missing IS NOT INITIAL.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_RELEASE' i_object = 'DEVC' i_name = lv_name
               i_info = |{ ls_repo-name }: { concat_lines_of( table = lt_release sep = `, ` ) } not for this release | &&
                        |({ release_reason( CONV #( lt_release[ 1 ] ) ) }) - exclude | &&
                        |{ concat_lines_of( table = lt_missing sep = `, ` ) }|
               i_action = 'Exclude locally (abapGit)' ).
          APPEND ls_repo-name TO lt_open.
          CONTINUE.
        ENDIF.
      ENDIF.
      " packages the descriptor marks for other releases that are not here yet: their folders are
      " excluded before the pull - also for an installed repository whose descriptor got the key later
      DATA(lt_other_rel) = other_release_packages( ).
      IF lt_other_rel IS NOT INITIAL.
        DATA(lt_other_missing) = VALUE string_table( ).
        git_credentials( IMPORTING e_user = DATA(lv_rel_user) e_token = DATA(lv_rel_token) ).
        git( )->repo_exclude_remote_names(
          EXPORTING i_package = ls_repo-package i_user = lv_rel_user i_token = lv_rel_token it_names = lt_other_rel
                    i_apply = abap_false
          CHANGING  ct_missing = lt_other_missing c_error = lv_error ).
        IF lv_error IS INITIAL AND lt_other_missing IS NOT INITIAL.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_RELEASE' i_object = 'DEVC' i_name = lv_name
               i_info = |{ ls_repo-name }: { concat_lines_of( table = lt_other_rel sep = `, ` ) } not for this | &&
                        |release ({ release_reason( CONV #( lt_other_rel[ 1 ] ) ) }) - exclude | &&
                        |{ concat_lines_of( table = lt_other_missing sep = `, ` ) }|
               i_action = 'Exclude locally (abapGit)' ).
          APPEND ls_repo-name TO lt_open.
          CONTINUE.
        ENDIF.
        CLEAR lv_error.
      ENDIF.

      " one request per pull: all recording packages must fit P_TRKORR (no popup, no dump)
      DATA(lv_mix) = transport_mix( ls_repo-package ).
      IF lv_mix IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'TRANSPORT_MIX' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_mix } - no pull; align the transport layer of templates | &&
                      |{ p_tplac }/{ p_tplnac } (PKG_ATTR) or choose another request| ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.

      DATA(lv_count) = 0.
      DATA(lv_i18n)  = 0.
      DATA lt_files TYPE string_table.
      DATA lt_local TYPE string_table.
      DATA lt_unread TYPE string_table.
      DATA lt_i18n TYPE string_table.
      " a root the kit did not create keeps its text: its package.devc.xml is no difference
      DATA(lv_keep) = keep_package( ls_repo-package ).
      git( )->repo_changes(
        EXPORTING i_package = ls_repo-package i_user = lv_user i_token = lv_token i_keep = lv_keep
        CHANGING  c_count = lv_count c_i18n = lv_i18n c_error = lv_error ct_files = lt_files ct_local = lt_local
                  ct_unread = lt_unread ct_i18n = lt_i18n ).
      IF lv_error IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = lv_name i_warn = abap_true
             i_info = |{ ls_repo-name }: { github_error( lv_error ) }{ COND string( WHEN lv_token IS INITIAL AND login_error( lv_error ) = abap_true
                                                                THEN ` - private repository? SM59 destination with a ` &&
                                                                     `GitHub token in P_GITDST (F1)` ) }| ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.
      " objects the user may not display look deleted or changed to abapGit: no pull is planned on that
      DATA(lv_no_display) = display_missing( lt_files ).
      IF lv_no_display IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'NO_AUTH_DEV' i_object = 'DEVC' i_name = lv_name i_error = abap_true
             i_info = |{ ls_repo-name }: not compared with GitHub - no display authorization (S_DEVELOP activity 03) for | &&
                      |object types { lv_no_display }. No pull planned: it could overwrite objects that are the same| ).
        APPEND ls_repo-name TO lt_open.
        CONTINUE.
      ENDIF.
      " objects abapGit could not read for another reason (e.g. a lost database connection)
      IF lt_unread IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_UNREAD' i_object = 'DEVC' i_name = lv_name i_warn = abap_true
             i_info = |{ ls_repo-name }: abapGit could not read { lines( lt_unread ) } object(s), the comparison is not | &&
                      |reliable - run the test again before you pull: { file_list( lt_unread ) }| ).
      ENDIF.
      " tables whose change can lose data: named here, left out of the pull and of its reasons
      DATA(lt_held_names) = VALUE string_table( ).
      LOOP AT lt_files TRANSPORTING NO FIELDS WHERE table_line CP '*.tabl.xml'.
        EXIT.
      ENDLOOP.
      IF sy-subrc = 0.
        DATA(lt_held_files) = VALUE string_table( ).
        DATA(lt_held_texts) = VALUE string_table( ).
        git( )->repo_tables_held(
          EXPORTING i_package = ls_repo-package i_user = lv_user i_token = lv_token
          CHANGING  ct_names = lt_held_names ct_files = lt_held_files ct_texts = lt_held_texts c_error = lv_error ).
        IF lv_error IS NOT INITIAL.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = lv_name i_warn = abap_true
               i_info = |{ ls_repo-name }: { github_error( lv_error ) }| ).
          APPEND ls_repo-name TO lt_open.
          CONTINUE.
        ENDIF.
        LOOP AT lt_held_files INTO DATA(lv_held_file).
          DELETE lt_files WHERE table_line = lv_held_file.
          IF sy-subrc = 0.
            lv_count -= 1.
          ENDIF.
        ENDLOOP.
        IF lt_held_texts IS NOT INITIAL.
          APPEND ls_repo-package TO mt_left_out.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_DATALOSS' i_object = 'DEVC' i_name = lv_name i_warn = abap_true
               i_info = |{ ls_repo-name }: { lines( lt_held_texts ) } table(s) not pulled, | &&
                        |{ COND string( WHEN types_unknown( lt_held_texts ) = abap_true THEN `the kit cannot tell whether the change loses data` ELSE `the change can lose data` ) }| &&
                        |: { file_list( lt_held_texts ) }| ).
          LOOP AT lt_held_texts INTO DATA(lv_held_text).
            add( i_prio = 2 i_kind = c_install i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = lv_name
                 i_info = |table not pulled: { lv_held_text }| ).
          ENDLOOP.
        ENDIF.
      ENDIF.
      IF lt_unread IS INITIAL.
        APPEND ls_repo-package TO mt_compared.
      ENDIF.
      " only translations differ: a pull brings them where abapGit imports the type - once per GitHub
      " state; what still differs after it is a hint (REPO_I18N)
      IF lv_count = 0 AND lt_i18n IS NOT INITIAL.
        DATA(lv_i18n_head) = ``.
        DATA(lv_i18n_error) = ``.
        DATA(lv_i18n_url) = git_url( ls_repo-url ).
        git( )->remote_branch_head(
          EXPORTING i_url = lv_i18n_url i_branch = lv_branch_want
          CHANGING  c_sha = lv_i18n_head c_error = lv_i18n_error ).
        DATA(lv_i18n_known) = diff_known( i_package = ls_repo-package i_sha = lv_i18n_head it_files = lt_i18n ).
        READ TABLE mt_pull_seen ASSIGNING FIELD-SYMBOL(<ls_i18n_seen>) WITH TABLE KEY package = ls_repo-package.
        DATA(lv_i18n_pulled) = COND abap_bool( WHEN sy-subrc = 0 THEN <ls_i18n_seen>-pulled ).
        IF i18n_pull_needed( i_files = lv_count i_i18n = lines( lt_i18n ) i_known = lv_i18n_known i_pulled = lv_i18n_pulled ) = abap_true.
          lt_files = lt_i18n.
          lv_count = lines( lt_files ).
        ELSEIF lv_i18n_pulled = abap_false OR <ls_i18n_seen>-logged = abap_false.
          " the run log keeps them with the commit: the next run does not pull for them again
          LOOP AT lt_i18n INTO DATA(lv_i18n_file).
            add( i_prio = 2 i_kind = c_install i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = lv_name
                 i_info = diff_text( i_sha = lv_i18n_head i_file = lv_i18n_file ) ).
          ENDLOOP.
          IF lv_i18n_pulled = abap_true.
            <ls_i18n_seen>-logged = abap_true.
          ENDIF.
        ENDIF.
      ENDIF.
      " pulled in this run and the same files still differ: abapGit writes them differently from the
      " files in Git (e.g. a final line break) - another pull changes nothing; a warning, the run goes on
      DATA(lv_diff_sig) = concat_lines_of( table = lt_files sep = `,` ).
      DATA(lv_diff_stays) = abap_false.
      " the same after an earlier run: one such file made every later run pull and overwrite the whole
      " repository. As long as GitHub is at the same commit there is nothing to pull
      DATA(lv_diff_head) = ``.
      DATA(lv_diff_known) = abap_false.
      DATA(lv_pull_planned) = abap_false.
      IF lv_count > 0.
        DATA(lv_head_error) = ``.
        DATA(lv_head_url) = git_url( ls_repo-url ).
        git( )->remote_branch_head(
          EXPORTING i_url = lv_head_url i_branch = lv_branch_want
          CHANGING  c_sha = lv_diff_head c_error = lv_head_error ).
        IF lt_unread IS INITIAL.
          lv_diff_known = diff_known( i_package = ls_repo-package i_sha = lv_diff_head it_files = lt_files ).
        ENDIF.
      ENDIF.
      IF lv_count > 0 AND p_test = abap_false.
        READ TABLE mt_pull_seen ASSIGNING FIELD-SYMBOL(<ls_pull_seen>) WITH TABLE KEY package = ls_repo-package.
        IF sy-subrc <> 0.
          INSERT VALUE #( package = ls_repo-package files = lv_diff_sig ) INTO TABLE mt_pull_seen ASSIGNING <ls_pull_seen>.
        ELSEIF <ls_pull_seen>-pulled = abap_true AND <ls_pull_seen>-files = lv_diff_sig.
          lv_diff_stays = abap_true.
        ELSE.
          <ls_pull_seen>-files  = lv_diff_sig.
          <ls_pull_seen>-pulled = abap_false.
        ENDIF.
      ENDIF.
      IF lv_diff_known = abap_true AND lv_diff_stays = abap_false.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_DIFFSTAYS' i_object = 'DEVC' i_name = lv_name
             i_warn = abap_true
             i_info = |{ ls_repo-name }: the same { lv_count } file(s) stayed different after an earlier pull of this GitHub state | &&
                      |({ lv_branch }) - not pulled again: { file_list( lt_files ) }| ).
        LOOP AT lt_files INTO DATA(lv_known_file).
          add( i_prio = 2 i_kind = c_install i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = lv_name
               i_info = diff_text( i_sha = lv_diff_head i_file = lv_known_file ) ).
        ENDLOOP.
      ELSEIF lv_diff_stays = abap_true.
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_DIFFSTAYS' i_object = 'DEVC' i_name = lv_name
             i_warn = abap_true
             i_info = |{ ls_repo-name }: pulled in this run, the same { lv_count } file(s) still differ from GitHub | &&
                      |({ lv_branch }) - the run goes on; the files are listed in the run log: { file_list( lt_files ) }| ).
        IF <ls_pull_seen>-logged = abap_false.
          LOOP AT lt_files INTO DATA(lv_diff_file).
            add( i_prio = 2 i_kind = c_install i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = lv_name
                 i_info = diff_text( i_sha = lv_diff_head i_file = lv_diff_file ) ).
          ENDLOOP.
          <ls_pull_seen>-logged = abap_true.
        ENDIF.
      ELSEIF lv_count > 0.
        lv_pull_planned = abap_true.
        " what the pull would overwrite (changed in the system, same name in another package): a go first
        DATA(lt_takeover) = VALUE string_table( ).
        DATA(lv_take_error) = ``.
        DATA(lt_own) = own_files( ls_repo-package ).
        DATA(lt_kept) = VALUE string_table( ).
        DATA(lt_drafts) = drafts( ls_repo-package ).
        git( )->repo_takeover(
          EXPORTING i_package = ls_repo-package i_user = lv_user i_token = lv_token i_keep = lv_keep it_own = lt_own
                    it_drafts = lt_drafts
          CHANGING  ct_items = lt_takeover ct_kept = lt_kept c_error = lv_take_error ).
        LOOP AT lt_kept INTO DATA(lv_kept).
          add( i_prio = 2 i_kind = c_install i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = lv_name
               i_info = |unchanged since the last pull, no go needed: { lv_kept } (this system writes it differently from GitHub)| ).
        ENDLOOP.
        " a table that stays out of the pull is not overwritten
        LOOP AT lt_held_names INTO DATA(lv_held_name).
          DATA(lv_held_line) = |overwrite TABL { lv_held_name } *|.
          DELETE lt_takeover WHERE table_line CP lv_held_line.
        ENDLOOP.
        " an unread object looks new: the pull would overwrite it without a word - a go first
        IF lv_count > 0 AND lt_unread IS NOT INITIAL.
          LOOP AT lt_unread INTO DATA(lv_unread).
            APPEND |overwrite { lv_unread } (not readable)| TO lt_takeover.
          ENDLOOP.
        ENDIF.
        IF lt_takeover IS NOT INITIAL.
          SORT lt_takeover BY table_line.    " delete, move, overwrite
          DATA(lv_take_del) = REDUCE i( INIT n = 0 FOR lv_t IN lt_takeover WHERE ( table_line CP 'delete *' ) NEXT n = n + 1 ).
          DATA(lv_take_mov) = REDUCE i( INIT n = 0 FOR lv_t IN lt_takeover WHERE ( table_line CP 'move *' ) NEXT n = n + 1 ).
          DATA(lv_take_ovw) = lines( lt_takeover ) - lv_take_del - lv_take_mov.
          " the whole list before the go: one detail row per object (double-click, run log)
          LOOP AT lt_takeover INTO DATA(lv_take_line).
            add( i_prio = 2 i_kind = c_install i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = lv_name
                 i_info = |takeover: { lv_take_line }| ).
            IF lv_take_line CS 'the inactive draft of'.
              SPLIT lv_take_line AT ` ` INTO DATA(lv_take_do) DATA(lv_take_type) DATA(lv_take_name) DATA(lv_take_rest).
              APPEND |{ lv_take_type } { lv_take_name }| TO mt_held_drafts.
            ENDIF.
          ENDLOOP.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_TAKEOVER' i_object = 'DEVC' i_name = lv_name
               " what is lost here first, then what comes: a changed class of the pull was not named
               i_info = |{ ls_repo-name }: the pull would | &&
                        COND string( WHEN lv_take_del > 0 THEN |delete { lv_take_del }, | ) &&
                        COND string( WHEN lv_take_mov > 0 THEN |move { lv_take_mov }, | ) &&
                        |overwrite { lv_take_ovw } object(s) of this system: { file_list( lt_takeover ) }; | &&
                        |{ lv_count } file(s) from GitHub ({ lv_branch }): { file_list( lt_files ) }|
               i_action = 'Pull and overwrite' ).
        ELSE.
          add( i_prio = 2 i_kind = c_install i_category = 'REPO_PULL' i_object = 'DEVC' i_name = lv_name
               i_info = |{ ls_repo-name }: { lv_count } file(s) differ from GitHub ({ lv_branch }): { file_list( lt_files ) }|
               i_action = 'Pull' ).
        ENDIF.
        APPEND ls_repo-name TO lt_open.
      ENDIF.
      " sources that differ in the system only: a pull does not touch them. After a pull of this run the
      " object may still have its old active source (abapGit reported it as imported): open, never green
      IF lt_local IS NOT INITIAL.
        READ TABLE mt_pull_seen INTO DATA(ls_seen_now) WITH TABLE KEY package = ls_repo-package.
        DATA(lv_old_source) = xsdbool( sy-subrc = 0 AND ls_seen_now-pulled = abap_true ).
        " the planned pull overwrites these objects and the row above lists them: "no pull changes them" is wrong
        IF lv_old_source = abap_false AND lv_count > 0 AND lv_pull_planned = abap_true.
          DATA(lt_overwritten) = lt_takeover.
          APPEND LINES OF lt_kept TO lt_overwritten.
          LOOP AT lt_local INTO DATA(lv_local_src).
            IF file_listed( i_file = lv_local_src it_lines = lt_overwritten ) = abap_true.
              DELETE lt_local.
            ENDIF.
          ENDLOOP.
        ENDIF.
      ENDIF.
      IF lt_local IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_install i_object = 'DEVC' i_name = lv_name i_warn = abap_true
             i_category = COND ty_category( WHEN lv_old_source = abap_true THEN 'REPO_OLDSRC' ELSE 'REPO_LOCAL' )
             i_info = |{ ls_repo-name }: { lines( lt_local ) } source(s) differ from GitHub ({ lv_branch }) | &&
                      COND string( WHEN lv_old_source = abap_true
                                   THEN |after the pull of this run - an old source may still be active: |
                                   ELSE |in the system only, no pull changes them: | ) &&
                      file_list( lt_local ) ).
        LOOP AT lt_local INTO DATA(lv_local_file).
          add( i_prio = 2 i_kind = c_install i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = lv_name
               i_info = |source in the system: { lv_local_file }| ).
        ENDLOOP.
      ENDIF.
      " translation files (.i18n.*) left after the pull: abapGit cannot import all of them on every
      " release - hint, translate in the system if needed
      IF lv_i18n > 0 AND lv_pull_planned = abap_false.
        " information, not "fine" ("differ" in green confused)
        add( i_prio = 2 i_kind = c_install i_category = 'REPO_I18N' i_object = 'DEVC' i_name = lv_name
             i_info = i18n_text( i_repo = CONV #( ls_repo-name ) it_files = lt_i18n ) ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD inactive_objects.
    " inactive objects whose object directory entry is in the installation tree
    " - without packages of a newer release (they cannot be activated here) and of repositories not
    " selected (not this run's: what cannot be activated there stopped every later step)
    DATA lr_tree TYPE RANGE OF devclass.
    DATA(lt_skip) = release_tree( ).
    APPEND LINES OF unselected_tree( ) TO lt_skip.
    IF it_packages IS SUPPLIED.
      lr_tree = VALUE #( FOR lv_tool IN it_packages WHERE ( table_line IS NOT INITIAL )
                         ( sign = 'I' option = 'EQ' low = lv_tool ) ).
      CLEAR lt_skip.
    ELSE.
      lr_tree = VALUE #( FOR lv_pack IN root_tree( ) WHERE ( table_line IS NOT INITIAL AND table_line <> p_all )
                         ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    ENDIF.
    LOOP AT lt_skip INTO DATA(lv_skip).
      DELETE lr_tree WHERE low = lv_skip.
    ENDLOOP.
    CHECK lr_tree IS NOT INITIAL.
    IF i_stale = abap_false.
      SELECT w~* FROM dwinactiv AS w
        INNER JOIN tadir AS t ON t~object = w~object AND t~obj_name = w~obj_name
        WHERE t~pgmid = 'R3TR' AND t~devclass IN @lr_tree AND t~delflag = @space
        INTO CORRESPONDING FIELDS OF TABLE @rt.
    ENDIF.

    " sub-objects without an own directory entry (e.g. REPS of a function group or of an
    " include): main object via the standard mapping LIMU -> R3TR (TR_CHECK_TYPE).
    " A source (REPS) without inactive version is a stale worklist entry (seen after abapGit
    " pulls): activation fails on it, removing it from the worklist is the repair
    DATA lt_sub TYPE tt_inactive.
    SELECT w~* FROM dwinactiv AS w
      WHERE NOT EXISTS ( SELECT obj_name FROM tadir
                           WHERE pgmid = 'R3TR' AND object = w~object AND obj_name = w~obj_name )
      INTO CORRESPONDING FIELDS OF TABLE @lt_sub.
    LOOP AT lt_sub INTO DATA(ls_sub).
      DATA(ls_main) = main_object( ls_sub ).
      CHECK ls_main-obj_name IS NOT INITIAL.
      SELECT SINGLE devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @ls_main-object AND obj_name = @ls_main-obj_name
          AND delflag = @space      " deleted in an open request: only the worklist entry is left
        INTO @DATA(lv_main_devclass).
      CHECK sy-subrc = 0 AND lv_main_devclass IN lr_tree.
      DATA(lv_stale) = abap_false.
      IF ls_sub-object = 'REPS'.
        SELECT SINGLE @abap_true FROM reposrc
          WHERE progname = @ls_sub-obj_name AND r3state = 'I'
          INTO @DATA(lv_has_inactive).
        lv_stale = xsdbool( sy-subrc <> 0 ).
        CLEAR lv_has_inactive.
      ELSEIF ls_sub-object = 'REPT'.
        " text pool without inactive version (a function group deleted and installed again)
        TRY.
            DATA(lv_pool_where) = |PROGNAME = { cl_abap_dyn_prg=>quote( CONV string( ls_sub-obj_name ) ) } AND R3STATE = 'I'|.
            DATA(lv_pool_table) = `REPOTEXT`.
            SELECT COUNT(*) FROM (lv_pool_table) WHERE (lv_pool_where) INTO @DATA(lv_pool_count).
            lv_stale = xsdbool( lv_pool_count = 0 ).
          CATCH cx_sy_dynamic_osql_error.
            lv_stale = abap_false.
        ENDTRY.
      ENDIF.
      IF lv_stale = i_stale.
        APPEND ls_sub TO rt.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD hold_drafts.
    LOOP AT drafts( i_package ) INTO DATA(lv_draft).
      SPLIT lv_draft AT ` ` INTO DATA(lv_type) DATA(lv_name) DATA(lv_users).
      APPEND |{ lv_type } { lv_name }| TO mt_held_drafts.
      r += 1.
    ENDLOOP.
  ENDMETHOD.


  METHOD to_activate.
    rt = inactive_objects( ).
    CHECK mt_held_drafts IS NOT INITIAL.
    LOOP AT rt INTO DATA(ls_row).
      DATA(lv_index) = sy-tabix.
      DATA(ls_main) = main_object( ls_row ).
      IF line_exists( mt_held_drafts[ table_line = |{ ls_main-object } { ls_main-obj_name }| ] ).
        DELETE rt INDEX lv_index.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD main_object.
    SELECT SINGLE * FROM tadir
      WHERE pgmid = 'R3TR' AND object = @is_row-object AND obj_name = @is_row-obj_name
      INTO @rs.
    CHECK sy-subrc <> 0.
    DATA(ls_e071) = VALUE e071( pgmid = 'LIMU' object = is_row-object obj_name = is_row-obj_name ).
    CALL FUNCTION 'TR_CHECK_TYPE'
      EXPORTING wi_e071  = ls_e071
      IMPORTING we_tadir = rs.
    " a method comes back with the fill characters of its class name (ZCL_X====): not the TADIR key
    rs-obj_name = translate( val = CONV string( rs-obj_name ) from = `=` to = `` ).
  ENDMETHOD.


  METHOD drafts.
    TYPES: BEGIN OF ty_draft,
             object TYPE string,
             uname  TYPE string,
           END OF ty_draft.
    DATA lt_drafts TYPE SORTED TABLE OF ty_draft WITH UNIQUE KEY object uname.
    DATA(lv_pulled) = xsdbool( line_exists( mt_pulled[ table_line = i_package ] ) ).
    LOOP AT inactive_objects( it_packages = subtree( i_package ) ) INTO DATA(ls_row).
      DATA(ls_main) = main_object( ls_row ).
      CHECK ls_main-obj_name IS NOT INITIAL.
      IF ls_main-object = 'CLAS' OR ls_main-object = 'INTF'.
        CHECK zcl_aik_abapgit=>draft_programs( ls_main-obj_name ) IS NOT INITIAL.
      ELSE.
        CHECK lv_pulled = abap_false.
      ENDIF.
      INSERT VALUE #( object = |{ ls_main-object } { ls_main-obj_name }| uname = ls_row-uname ) INTO TABLE lt_drafts.
    ENDLOOP.
    LOOP AT lt_drafts INTO DATA(ls_draft).
      AT NEW object.
        APPEND ls_draft-object TO rt ASSIGNING FIELD-SYMBOL(<lv_line>).
        DATA(lv_sep) = ` `.
      ENDAT.
      <lv_line> = |{ <lv_line> }{ lv_sep }{ ls_draft-uname }|.
      lv_sep = `, `.
    ENDLOOP.
  ENDMETHOD.


  METHOD pull_open.
    LOOP AT it_issues INTO DATA(ls_issue) WHERE ( category = 'REPO_PULL' OR category = 'REPO_TAKEOVER' )
                                            AND obj_name = i_package.
      r = xsdbool( ls_issue-status <> c_done ).
    ENDLOOP.
  ENDMETHOD.


  METHOD nothing_to_install.
    DATA lt_last TYPE SORTED TABLE OF ty_issue WITH NON-UNIQUE KEY obj_name.
    LOOP AT it_issues INTO DATA(ls_issue) WHERE category = 'REPO_PULL' OR category = 'REPO_TAKEOVER'.
      " the last row of a repository counts: an earlier round may have failed
      DELETE lt_last WHERE obj_name = ls_issue-obj_name.
      INSERT ls_issue INTO TABLE lt_last.
    ENDLOOP.
    DELETE lt_last WHERE status = c_done.
    DATA(lv_failed) = abap_false.
    LOOP AT lt_last TRANSPORTING NO FIELDS WHERE status = c_failed.
      lv_failed = abap_true.
    ENDLOOP.
    r = COND #( WHEN lt_last IS INITIAL    THEN `Nothing to install: everything is there`
                WHEN lv_failed = abap_true THEN `No object is missing, but a pull failed: objects here still differ from GitHub`
                ELSE `No object is missing, but a pull is open: objects here differ from GitHub` ).
  ENDMETHOD.


  METHOD inactive_ddic.
    DATA lr_tree TYPE RANGE OF devclass.
    DATA(lt_skip) = release_tree( ).
    APPEND LINES OF unselected_tree( ) TO lt_skip.
    LOOP AT root_tree( ) INTO DATA(lv_pack) WHERE table_line IS NOT INITIAL AND table_line <> p_all.
      CHECK NOT line_exists( lt_skip[ table_line = lv_pack ] ).
      APPEND VALUE #( sign = 'I' option = 'EQ' low = lv_pack ) TO lr_tree.
    ENDLOOP.
    CHECK lr_tree IS NOT INITIAL.
    SELECT t~object, t~obj_name, d~as4user AS uname FROM tadir AS t INNER JOIN dd02l AS d ON d~tabname = t~obj_name
      WHERE t~pgmid = 'R3TR' AND t~object = 'TABL' AND t~devclass IN @lr_tree AND t~delflag = @space AND d~as4local = 'N'
      INTO CORRESPONDING FIELDS OF TABLE @rt.
    SELECT t~object, t~obj_name, d~as4user AS uname FROM tadir AS t INNER JOIN dd04l AS d ON d~rollname = t~obj_name
      WHERE t~pgmid = 'R3TR' AND t~object = 'DTEL' AND t~devclass IN @lr_tree AND t~delflag = @space AND d~as4local = 'N'
      APPENDING CORRESPONDING FIELDS OF TABLE @rt.
    SELECT t~object, t~obj_name, d~as4user AS uname FROM tadir AS t INNER JOIN dd01l AS d ON d~domname = t~obj_name
      WHERE t~pgmid = 'R3TR' AND t~object = 'DOMA' AND t~devclass IN @lr_tree AND t~delflag = @space AND d~as4local = 'N'
      APPENDING CORRESPONDING FIELDS OF TABLE @rt.
    LOOP AT rt INTO DATA(ls_ddic).
      " in the worklist: INACTIVE activates it (a table is there with its definition, too)
      SELECT SINGLE @abap_true FROM dwinactiv WHERE obj_name = @ls_ddic-obj_name INTO @DATA(lv_listed) ##NEEDED.
      IF sy-subrc = 0.
        DELETE rt.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD unselected_tree.
    LOOP AT repo_catalog( ) INTO DATA(ls_repo) WHERE selected = abap_false AND package IS NOT INITIAL.
      CHECK package_exists( ls_repo-package ) = abap_true.
      APPEND LINES OF subtree( ls_repo-package ) TO rt.
    ENDLOOP.
    CHECK rt IS NOT INITIAL.
    LOOP AT repo_catalog( ) INTO ls_repo WHERE selected = abap_true AND package IS NOT INITIAL.
      CHECK line_exists( rt[ table_line = ls_repo-package ] ).
      LOOP AT subtree( ls_repo-package ) INTO DATA(lv_selected).
        DELETE rt WHERE table_line = lv_selected.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_inactive.
    " content of packages for another release (pulled before the exclusion, or by hand): one row
    " per release package. A hint only - the objects may still be used:
    " when in doubt, a hint, not an intervention; deleted together (abapGit sorts the
    " dependencies) only with the deliberate go S_GO = RELEASE_OBJ
    DATA(lv_release_go) = abap_false.
    LOOP AT s_go TRANSPORTING NO FIELDS WHERE low = 'RELEASE_OBJ'.
      lv_release_go = abap_true.
    ENDLOOP.
    LOOP AT release_packages( p_all ) INTO DATA(lv_release).
      DATA(lt_content) = release_content( CONV #( lv_release ) ).
      CHECK lt_content IS NOT INITIAL.
      DATA(lv_names) = ``.
      LOOP AT lt_content INTO DATA(lv_entry) TO 6.
        SPLIT lv_entry AT '|' INTO DATA(lv_type) DATA(lv_obj) DATA(lv_dummy).
        lv_names = |{ lv_names } { lv_type } { lv_obj }|.
      ENDLOOP.
      add( i_prio = 2 i_kind = c_install i_category = 'RELEASE_OBJ' i_object = 'DEVC'
           i_name = CONV #( lv_release ) i_devclass = CONV #( lv_release )
           i_warn = xsdbool( lv_release_go = abap_false )
           i_info = |{ lines( lt_content ) } object(s) { release_reason( CONV #( lv_release ) ) }:{ lv_names }| &&
                    COND string( WHEN lines( lt_content ) > 6 THEN ` ...` ) &&
                    COND string( WHEN lv_release_go = abap_false
                                 THEN ` - not deleted: delete the content yourself if nothing uses it` )
           i_action = COND #( WHEN lv_release_go = abap_true THEN 'Delete content (abapGit)' ) ).
    ENDLOOP.

    " stale worklist entries first: they are no inactive objects, but every activation stops on them
    LOOP AT inactive_objects( i_stale = abap_true ) INTO DATA(ls_stale).
      add( i_prio = 2 i_kind = c_install i_category = 'WORKLIST' i_object = ls_stale-object
           i_name = CONV #( ls_stale-obj_name )
           i_info = `In the inactive worklist, but there is no inactive version: every mass activation stumbles over it`
           i_action = 'Remove from worklist' ).
    ENDLOOP.

    DATA(lt_other) = inactive_objects( it_packages = unselected_tree( ) ).
    IF lt_other IS NOT INITIAL.
      add( i_prio = 2 i_kind = c_install i_category = 'INACTIVE_OTHER' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |{ lines( lt_other ) } inactive object(s) in repositories not selected - not activated, no | &&
                    |effect on this run (e.g. { lt_other[ 1 ]-object } { lt_other[ 1 ]-obj_name } of { lt_other[ 1 ]-uname })| ).
    ENDIF.

    " never activated by the kit: the table may have been left out of the pull because it would lose data
    LOOP AT inactive_ddic( ) INTO DATA(ls_ddic).
      add( i_prio = 2 i_kind = c_install i_category = 'INACTIVE' i_object = ls_ddic-object i_name = CONV #( ls_ddic-obj_name )
           i_warn = abap_true
           i_info = |{ ls_ddic-object } { ls_ddic-obj_name } has an inactive version of { ls_ddic-uname } that is not in the | &&
                    |worklist (an activation failed) - the active version stays in use, the kit does not activate it. Way out: the | &&
                    |next activation of the object in SE11 or by a pull| ).
    ENDLOOP.

    DATA(lt_inactive) = to_activate( ).
    CHECK lt_inactive IS NOT INITIAL.
    DATA(lv_list) = ``.
    LOOP AT lt_inactive INTO DATA(ls_object) TO 5.
      lv_list = |{ lv_list } { ls_object-object } { ls_object-obj_name }|.
    ENDLOOP.
    add( i_prio = 2 i_kind = c_install i_category = 'INACTIVE' i_object = 'DEVC' i_name = CONV #( p_all )
         i_info = |{ lines( lt_inactive ) } inactive object(s) below the root:{ lv_list }|
               && COND string( WHEN lines( lt_inactive ) > 5 THEN ` ...` )
         i_action = 'Activate (mass, loop)' ).
  ENDMETHOD.


  METHOD register_repo.
    DATA(lt_catalog) = repo_catalog( ).
    READ TABLE lt_catalog INTO DATA(ls_repo) WITH KEY package = CONV devclass( i_name ).
    IF sy-subrc <> 0.
      r = fail( `ERROR: not in the repository catalog` ).
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      " a tree with and without change recording: abapGit refuses it, the real run may then delete the
      " empty recording subpackages (only abapGit's answer tells, so the test run names the candidates)
      DATA lr_test_tree TYPE RANGE OF devclass.
      lr_test_tree = VALUE #( FOR lv_test_sub IN subtree( ls_repo-package ) ( sign = 'I' option = 'EQ' low = lv_test_sub ) ).
      SELECT devclass, korrflag FROM tdevc WHERE devclass IN @lr_test_tree INTO TABLE @DATA(lt_test_rec).
      DATA lt_test_cand TYPE string_table.
      LOOP AT lt_test_rec INTO DATA(ls_test_rec) WHERE korrflag = abap_true AND devclass <> ls_repo-package.
        APPEND CONV string( ls_test_rec-devclass ) TO lt_test_cand.
      ENDLOOP.
      DATA(lv_test_mixed) = xsdbool( lt_test_cand IS NOT INITIAL
                                     AND line_exists( lt_test_rec[ devclass = ls_repo-package korrflag = abap_false ] ) ).
      " candidates first: the run log keeps 255 characters
      r = COND string( WHEN lv_test_mixed = abap_true
            THEN |Mixed change recording - if abapGit refuses it, the real run deletes these subpackages | &&
                 |when all are empty and can go (P_TRKORR): { concat_lines_of( table = lt_test_cand sep = `, ` ) }. | ) &&
          |Register { ls_repo-url } for { ls_repo-package } (branch { branch_for( ls_repo-url ) }, | &&
          |folder logic FULL, language version any)|.
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    DATA(lv_error) = ``.
    DATA(lv_branch) = branch_for( ls_repo-url ).
    git( )->repo_register_branch(
      EXPORTING i_package = ls_repo-package i_url = ls_repo-url i_user = lv_user i_token = lv_token
                i_branch = lv_branch
      CHANGING  c_error = lv_error ).
    " abapGit refuses a package tree that mixes packages with and without change recording: name them
    " (e.g. subpackages CTS created with recording below a local root)
    IF lv_error CS 'Mix of transportable'.
      DATA lr_tree TYPE RANGE OF devclass.
      lr_tree = VALUE #( FOR lv_sub IN subtree( ls_repo-package ) ( sign = 'I' option = 'EQ' low = lv_sub ) ).
      " only subpackages: the repository package itself is the one to register
      SELECT devclass FROM tdevc WHERE devclass IN @lr_tree AND devclass <> @ls_repo-package AND korrflag = @abap_true
        INTO TABLE @DATA(lt_recording).
      " empty recording subpackages (e.g. left by an uninstall) block it: when every one of them can go,
      " they are deleted and the registration tried again - the pull (or PKG_RECORD) creates again those
      " that are folders of the repository. One that must stay (objects, a package that is not the
      " project's below it) or no authorization: nothing is deleted, the row names what to do
      DATA lt_mix_kept TYPE string_table.
      LOOP AT lt_recording INTO DATA(ls_recording).
        DATA lr_one TYPE RANGE OF devclass.
        lr_one = VALUE #( FOR lv_one IN subtree( ls_recording-devclass ) ( sign = 'I' option = 'EQ' low = lv_one ) ).
        " entries with deletion flag count too: they belong to an open request (perhaps another one's)
        SELECT COUNT(*) FROM tadir
          WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_one
          INTO @DATA(lv_content).
        " not the project's (received namespace, another abapGit repository) anywhere in its subtree: the
        " deletion would take it along - never deleted
        DATA(lv_foreign_in) = abap_false.
        LOOP AT lr_one INTO DATA(ls_one_pkg).
          IF foreign_namespace( ls_one_pkg-low ) IS NOT INITIAL OR repo_foreign( ls_one_pkg-low ) IS NOT INITIAL.
            lv_foreign_in = abap_true.
            EXIT.
          ENDIF.
        ENDLOOP.
        " ... or above it (between it and the root): a package below a received namespace stays too
        IF lv_content > 0 OR lv_foreign_in = abap_true OR foreign_above( ls_recording-devclass ) = abap_true.
          APPEND CONV string( ls_recording-devclass ) TO lt_mix_kept.
        ENDIF.
      ENDLOOP.
      DATA(lv_removed) = ``.
      " deleting packages (CTS API) is gated like the direct table changes: authorization gate
      DATA(lv_mix_auth) = direct_tables_allowed( ).
      DATA(lv_mix_fail) = ``.
      " deleting recording subpackages only helps below a repository package without recording
      SELECT SINGLE korrflag FROM tdevc WHERE devclass = @ls_repo-package INTO @DATA(lv_mix_repo_rec).
      " once per run: a later round would create the deleted ones again (PKG_MISSING) and delete them again
      DATA(lv_mix_again) = xsdbool( line_exists( mt_mix_tried[ table_line = ls_repo-package ] ) ).
      " deleted earlier in this run and still missing (one a later round created again stays in the request)
      DATA(lv_mix_gone) = ``.
      IF lv_mix_again = abap_true.
        LOOP AT mt_mix_deleted INTO DATA(lv_mix_del).
          IF package_exists( CONV #( lv_mix_del ) ) = abap_false.
            lv_mix_gone = |{ lv_mix_gone }{ COND string( WHEN lv_mix_gone IS NOT INITIAL THEN `, ` ) }{ lv_mix_del }|.
          ENDIF.
        ENDLOOP.
      ENDIF.
      IF lt_mix_kept IS INITIAL AND lv_mix_auth = abap_true AND lv_mix_repo_rec = abap_false AND lv_mix_again = abap_false.
        INSERT ls_repo-package INTO TABLE mt_mix_tried.
        LOOP AT lt_recording INTO ls_recording.
          DATA(lv_deleted) = delete_packages( i_name = CONV #( ls_recording-devclass ) i_test = abap_false ).
          IF package_exists( ls_recording-devclass ) = abap_true.
            " the reason goes into the row (the first failure is enough)
            IF lv_mix_fail IS INITIAL.
              lv_mix_fail = |{ ls_recording-devclass }: { lv_deleted }|.
            ENDIF.
            " stop at the first failure: the rest stays
            EXIT.
          ENDIF.
          lv_removed = |{ lv_removed }{ COND string( WHEN lv_removed IS NOT INITIAL THEN `, ` ) }{ ls_recording-devclass }|.
          APPEND CONV string( ls_recording-devclass ) TO mt_mix_deleted.
          CLEAR lv_deleted.
        ENDLOOP.
      ENDIF.
      " a deletion that failed: no retry (it would fail again), the row names both
      IF lv_removed IS NOT INITIAL AND lv_mix_fail IS INITIAL.
        CLEAR lv_error.
        git( )->repo_register_branch(
          EXPORTING i_package = ls_repo-package i_url = ls_repo-url i_user = lv_user i_token = lv_token
                    i_branch = lv_branch
          CHANGING  c_error = lv_error ).
        IF lv_error IS INITIAL.
          r = |Registered in abapGit (branch { lv_branch }) after deleting the empty recording package(s) | &&
              |{ lv_removed } - the pull creates again those that are folders of the repository|.
          RETURN.
        ENDIF.
      ENDIF.
      SELECT devclass FROM tdevc WHERE devclass IN @lr_tree AND devclass <> @ls_repo-package AND korrflag = @abap_true
        INTO TABLE @lt_recording.
      " remedy and names first: the run log keeps 255 characters (abapGit's own text goes last)
      DATA(lv_mix_error) = lv_error.
      DATA(lv_mix_list) = concat_lines_of( table = lt_recording sep = `, ` ).
      lv_error = COND string(
        WHEN lv_mix_again = abap_true
          THEN |Mixed change recording: deleting already tried in this run - align the recording of | &&
               |{ ls_repo-package }, its subpackages and the root (SE21), run again| &&
               |{ COND string( WHEN lv_mix_gone IS NOT INITIAL
                   THEN |; deleted and not created again: { lv_mix_gone } (take them out of the open request, SE01)| ) }|
        WHEN lv_mix_repo_rec = abap_true
          THEN |Mixed change recording: { ls_repo-package } records changes, some of its subpackages do not - give | &&
               |them the same recording (SE21, check the subpackages of { ls_repo-package }), run again|
        WHEN lv_mix_fail IS NOT INITIAL
          THEN |Mixed change recording, a deletion failed: align the recording of { lv_mix_list } (SE21)| &&
               |{ COND string( WHEN lv_removed IS NOT INITIAL
                   THEN |; take the deleted { lv_removed } out of the open request (SE01)| ) }; run again. | &&
               |Failure: { lv_mix_fail }|
        WHEN lv_removed IS NOT INITIAL
          THEN |Mixed change recording, retry failed after deleting { lv_removed }: align the recording of | &&
               |{ ls_repo-package }, its subpackages and the root (SE21) or take the deleted names out of the | &&
               |open request (SE01), run again|
        WHEN lt_recording IS INITIAL
          THEN |Mixed change recording in { ls_repo-package }: give it, its subpackages and the root the same | &&
               |recording (SE21), run again|
        WHEN lt_mix_kept IS NOT INITIAL
          THEN |Mixed change recording, nothing deleted: { concat_lines_of( table = lt_mix_kept sep = `, ` ) } | &&
               |must stay - align the recording of { lv_mix_list } (SE21), run again|
        WHEN lv_mix_auth = abap_false
          THEN |Mixed change recording: deleting the empty { lv_mix_list } needs S_TABU_DIS (NO_AUTH_DEV) - or | &&
               |align their recording (SE21), run again|
        ELSE |Mixed change recording: align the recording of { lv_mix_list } (SE21) or take their names out of the open request | &&
             |(SE01), run again| ) && | - abapGit: { lv_mix_error }|.
    ENDIF.
    r = COND #( WHEN lv_error IS INITIAL THEN |Registered in abapGit (branch { lv_branch })|
                ELSE fail( |ERROR: { github_error( lv_error ) }| ) ).
  ENDMETHOD.


  METHOD takeover_unseen.
    r = xsdbool( i_category = 'REPO_TAKEOVER' AND i_click = abap_false
                 AND line_exists( it_switched[ table_line = condense( CONV string( i_package ) ) ] ) ).
  ENDMETHOD.


  METHOD branch_switch_text.
    r = |Switch { i_repo } in abapGit to branch { i_branch }; the next pull takes its state. If that overwrites | &&
        |objects here, the run lists them and stops for a new go|.
    IF it_other IS NOT INITIAL.
      r = |{ r }. Before that pull the real run excludes the folders of { concat_lines_of( table = it_other sep = `, ` ) } | &&
          |(not for this release, REPO_RELEASE) where the branch has them|.
    ENDIF.
  ENDMETHOD.


  METHOD release_pin.
    " REPO_PINNED: the repository follows the head of its branch again
    IF i_test = abap_true.
      r = `Release the commit in abapGit; the pull after it takes the head of the branch`.
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_error) = ``.
    git( )->repo_pin(
      EXPORTING i_package = lv_package i_sha = ``
      CHANGING  c_error = lv_error ).
    r = COND #( WHEN lv_error IS INITIAL THEN `Follows its branch again`
                ELSE fail( |ERROR: still fixed to a commit ({ lv_error }) - select the branch again in abapGit| ) ).
  ENDMETHOD.


  METHOD switch_branch.
    " REPO_BRANCH: the repository to the branch of the run; the pull after it takes that state
    DATA(lt_catalog) = repo_catalog( ).
    READ TABLE lt_catalog INTO DATA(ls_repo) WITH KEY package = CONV devclass( i_name ).
    IF sy-subrc <> 0.
      r = fail( `ERROR: not in the repository catalog` ).
      RETURN.
    ENDIF.
    DATA(lv_branch) = branch_for( ls_repo-url ).
    IF i_test = abap_true.
      r = branch_switch_text( i_repo = ls_repo-name i_branch = lv_branch it_other = other_release_packages( ) ).
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    DATA(lv_error) = ``.
    git( )->repo_switch_branch(
      EXPORTING i_package = ls_repo-package i_branch = lv_branch
      CHANGING  c_error = lv_error ).
    IF lv_error IS INITIAL.
      APPEND condense( CONV string( i_name ) ) TO mt_switched.
    ENDIF.
    r = COND #( WHEN lv_error IS INITIAL THEN |Switched to branch { lv_branch }|
                ELSE fail( |ERROR: { github_error( lv_error ) }| ) ).
  ENDMETHOD.


  METHOD developer_allowed.
    " the root package of this run, or another one (the root of a referenced project, UNINST_REF)
    DATA(lv_package) = COND devclass( WHEN i_package IS INITIAL THEN p_all ELSE i_package ).
    AUTHORITY-CHECK OBJECT 'S_DEVELOP'
      ID 'DEVCLASS' FIELD lv_package
      ID 'OBJTYPE'  FIELD 'DEVC'
      ID 'OBJNAME'  FIELD lv_package
      ID 'P_GROUP'  DUMMY
      ID 'ACTVT'    FIELD '02'.
    r = xsdbool( sy-subrc = 0 ).
  ENDMETHOD.


  METHOD language_version_value.
    " condensed: a string with one blank is not equal to SPACE
    r = condense( |{ i_version }| ).
    IF r IS INITIAL OR r = `X`.
      r = `' ' (blank, Standard ABAP)`.
    ENDIF.
  ENDMETHOD.


  METHOD uninst_auth_missing.
    DATA lt_tree TYPE RANGE OF devclass.
    lt_tree = VALUE #( FOR lv_pkg IN root_tree( ) ( sign = 'I' option = 'EQ' low = lv_pkg ) ).
    CHECK lt_tree IS NOT INITIAL.
    SELECT object, obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND devclass IN @lt_tree AND object IN ('CLAS', 'INTF', 'PROG', 'SICF', 'SRVB')
      INTO TABLE @DATA(lt_objects).
    " SICF: CL_ICF_TREE checks the node delete (any host and node: the kit does not know the host)
    IF line_exists( lt_objects[ object = 'SICF' ] ).
      AUTHORITY-CHECK OBJECT 'S_ICF_ADM'
        ID 'ICF_TYPE' FIELD 'NODE'
        ID 'ACTVT'    FIELD '06'
        ID 'ICF_HOST' DUMMY
        ID 'ICF_NODE' DUMMY.
      IF sy-subrc <> 0.
        r = |{ r }S_ICF_ADM (ICF_TYPE NODE, ACTVT 06) for the SICF services; |.
      ENDIF.
    ENDIF.
    " service bindings: /IWBEP/CL_AUTHORITY checks the gateway support area
    IF line_exists( lt_objects[ object = 'SRVB' ] ).
      AUTHORITY-CHECK OBJECT 'S_GW_OP'
        ID 'GW_OPAREA'  FIELD 'SUPPORT'
        ID 'GW_USERCAT' DUMMY
        ID 'ACTVT'      FIELD '06'.
      IF sy-subrc <> 0.
        r = |{ r }S_GW_OP (GW_OPAREA SUPPORT, ACTVT 06) for the service bindings; |.
      ENDIF.
    ENDIF.
    " the language versions of the sources (TRDIR-UCCHECK of the class / interface pool or program):
    " SAP's own check (SACF scenario ABAP_LANGUAGE_VERSION, S_ABPLNGVS) decides which need what -
    " a class delete checks activity 02 (A5c) and 06
    DATA lt_progs TYPE RANGE OF trdir-name.
    LOOP AT lt_objects INTO DATA(ls_object) WHERE object <> 'SICF' AND object <> 'SRVB'.
      APPEND VALUE #( sign = 'I' option = 'EQ' low = SWITCH #( ls_object-object
        WHEN 'CLAS' THEN |{ ls_object-obj_name WIDTH = 30 PAD = '=' }CP|
        WHEN 'INTF' THEN |{ ls_object-obj_name WIDTH = 30 PAD = '=' }IP|
        ELSE ls_object-obj_name ) ) TO lt_progs.
    ENDLOOP.
    CHECK lt_progs IS NOT INITIAL.
    SELECT DISTINCT uccheck FROM trdir WHERE name IN @lt_progs INTO TABLE @DATA(lt_versions).
    " UCCHECK holds the source form: X = Standard ABAP. SAP converts it to blank and checks that value, too (#188)
    LOOP AT lt_versions ASSIGNING FIELD-SYMBOL(<lv_version>) WHERE uccheck = 'X'.
      <lv_version>-uccheck = space.
    ENDLOOP.
    SORT lt_versions BY uccheck.
    DELETE ADJACENT DUPLICATES FROM lt_versions COMPARING uccheck.
    " typed as the API returns it (a RECEIVING of REF TO OBJECT would not fit), called dynamically
    DATA lo_lang TYPE REF TO object.
    DATA lr_handler TYPE REF TO data.
    FIELD-SYMBOLS <lo_handler> TYPE any.
    TRY.
        CREATE DATA lr_handler TYPE REF TO ('IF_ABAP_LANGUAGE_VERSION').
        ASSIGN lr_handler->* TO <lo_handler>.
        CALL METHOD ('CL_ABAP_LANGUAGE_VERSION')=>('GET_INSTANCE') RECEIVING ro_version_handler = <lo_handler>.
        lo_lang = <lo_handler>.
      CATCH cx_root.
        RETURN.    " older release: no language version check
    ENDTRY.
    CHECK lo_lang IS BOUND.
    DATA lv_ok TYPE abap_bool.
    LOOP AT lt_versions INTO DATA(lv_version).
      LOOP AT VALUE string_table( ( `02` ) ( `06` ) ) INTO DATA(lv_actvt).
        TRY.
            CALL METHOD lo_lang->('IF_ABAP_LANGUAGE_VERSION~IS_USER_AUTHORIZED')
              EXPORTING iv_object_type = 'CLAS' iv_version = lv_version-uccheck iv_activity = CONV activ_auth( lv_actvt )
              RECEIVING rv_is_authorized = lv_ok.
          CATCH cx_root.
            lv_ok = abap_true.    " cannot be determined: SAP decides at the delete
        ENDTRY.
        IF lv_ok = abap_false.
          r = |{ r }S_ABPLNGVS (ABP_LNG_VS { language_version_value( lv_version-uccheck ) }, ACTVT { lv_actvt }) for the sources; |.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
    r = condense( r ).
    IF r CP '*;'.
      r = substring( val = r len = strlen( r ) - 1 ).
    ENDIF.
  ENDMETHOD.


  METHOD lp_auth_missing.
    " the deployer's test run with the steps of the real uninstall (P_LPDEV/P_LPBAS/P_LPUSR): one NO_AUTH
    " row per step it would skip. No deployer or no launchpad content: nothing to check here
    DATA(ls_content) = content( ).
    CHECK ls_content-apps IS NOT INITIAL OR ls_content-catalogs IS NOT INITIAL
       OR role_steps( is_content = ls_content i_uninst = abap_true ) = abap_true.
    deployer( EXPORTING is_content = ls_content
                        i_uninst   = abap_true
                        i_test     = abap_true
              IMPORTING et_rows    = DATA(lt_rows) ).
    LOOP AT lt_rows INTO DATA(ls_row) WHERE category = 'NO_AUTH'.
      r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `; ` ) }{ ls_row-info }|.
    ENDLOOP.
  ENDMETHOD.


  METHOD direct_tables_allowed.
    " the groups of the tables the kit writes (TDDAT): TADIR STRW; DD02L, DDDDLSRC and object tables
    " have none (&NC&) on the systems checked; read again for the customer's system
    DATA lr_groups TYPE RANGE OF tddat-cclass.
    SELECT 'I' AS sign, 'EQ' AS option, cclass AS low FROM tddat
      WHERE tabname IN ('TADIR', 'DD02L', 'DDDDLSRC') AND cclass <> @space
      INTO CORRESPONDING FIELDS OF TABLE @lr_groups.
    DATA lt_groups TYPE SORTED TABLE OF tddat-cclass WITH UNIQUE KEY table_line.
    lt_groups = VALUE #( FOR ls_g IN lr_groups ( ls_g-low ) ).
    " a table without group counts as &NC& - DD02L and DDDDLSRC have none
    INSERT CONV tddat-cclass( '&NC&' ) INTO TABLE lt_groups.
    r = abap_true.
    LOOP AT lt_groups INTO DATA(lv_group).
      AUTHORITY-CHECK OBJECT 'S_TABU_DIS'
        ID 'ACTVT'     FIELD '02'
        ID 'DICBERCLS' FIELD lv_group.
      IF sy-subrc <> 0.
        r = abap_false.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD direct_table_step.
    " steps that change SAP tables directly where SAP has no API (TADIR, DD02L, DDDDLSRC, object tables)
    r = xsdbool( i_category = 'TADIR_DELFLAG' OR i_category = 'RELEASE_OBJ' OR i_category = 'UNINST_OBJ'
              OR i_category = 'UNINST_PKG' OR i_category = 'PKG_OBSOLETE' OR i_category = 'DRAFT_NOTADIR'
              OR i_category = 'G4BA_NOHASH' OR i_category = 'LANG_DASH' ).
  ENDMETHOD.


  METHOD entry_current.
    r = abap_true.
    LOOP AT repo_catalog( ) INTO DATA(ls_repo).
      CHECK same_repo( i_url1 = ls_repo-url i_url2 = p_url ) = abap_true.
      LOOP AT mt_issues INTO DATA(ls_issue)
           WHERE obj_name = ls_repo-package AND status <> c_done
             AND ( category = 'REPO_MISSING' OR category = 'REPO_BRANCH' OR category = 'REPO_PULL' OR category = 'REPO_PINNED'
                   OR category = 'REPO_TAKEOVER' OR category = 'REPO_ERROR' OR category = 'REPO_FOREIGN' ).
        r = abap_false.
        RETURN.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD pull_locks.
    " locks (TLOCK) of objects the repository delivers, held by another open request than P_TRKORR -
    " also of objects not in the system any more (deleted in an open request, e.g. by an uninstall)
    DATA lt_names TYPE string_table.
    DATA lt_keys  TYPE string_table.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    git( )->repo_object_names(
      EXPORTING i_package = i_package i_user = lv_user i_token = lv_token
      CHANGING  ct_names = lt_names ct_keys = lt_keys ).
    CHECK lt_names IS NOT INITIAL.
    DATA lt_name_set TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.
    lt_name_set = VALUE #( FOR lv_n IN lt_names ( lv_n ) ).
    SELECT l~trkorr, h~strkorr, l~object, l~lokey
      FROM tlock AS l INNER JOIN e070 AS h ON h~trkorr = l~trkorr
      WHERE l~lokey LIKE 'Z%' OR l~lokey LIKE 'Y%' OR l~lokey LIKE '/%'
      INTO TABLE @DATA(lt_locks).
    DATA lt_found TYPE string_table.
    DATA lt_requests TYPE string_table.
    LOOP AT lt_locks INTO DATA(ls_lock).
      " lock keys are padded and may carry suffixes (sub-object): the base name
      DATA(lv_key) = CONV string( ls_lock-lokey ).
      FIND FIRST OCCURRENCE OF REGEX `^[A-Z0-9_/]+` IN lv_key MATCH LENGTH DATA(lv_len).
      CHECK sy-subrc = 0.
      DATA(lv_base) = substring( val = lv_key len = lv_len ).
      CHECK line_exists( lt_name_set[ table_line = lv_base ] ).
      DATA(lv_request) = COND trkorr( WHEN ls_lock-strkorr IS NOT INITIAL THEN ls_lock-strkorr ELSE ls_lock-trkorr ).
      CHECK lv_request <> p_trkorr.
      DATA(lv_entry) = |{ ls_lock-object } { lv_base }|.
      IF NOT line_exists( lt_found[ table_line = lv_entry ] ).
        APPEND lv_entry TO lt_found.
      ENDIF.
      IF NOT line_exists( lt_requests[ table_line = CONV string( lv_request ) ] ).
        APPEND CONV string( lv_request ) TO lt_requests.
      ENDIF.
    ENDLOOP.
    CHECK lt_found IS NOT INITIAL.
    DATA(lv_list) = ``.
    LOOP AT lt_found INTO DATA(lv_f) TO 5.
      lv_list = |{ lv_list }{ COND string( WHEN lv_list IS NOT INITIAL THEN `, ` ) }{ lv_f }|.
    ENDLOOP.
    r = |{ lines( lt_found ) } object(s) locked in open request { concat_lines_of( table = lt_requests sep = `, ` ) } | &&
        |({ lv_list }{ COND string( WHEN lines( lt_found ) > 5 THEN `, ...` ) }): CTS records an object | &&
        |in one request only. Release request { concat_lines_of( table = lt_requests sep = `, ` ) } (SE09; e.g. left open | &&
        |by an uninstall) or enter it as P_TRKORR, then run again|.
  ENDMETHOD.


  METHOD pull_repo.
    DATA lt_messages TYPE string_table.
    DATA lv_status   TYPE sy-msgty.

    DATA(lt_catalog) = repo_catalog( ).
    READ TABLE lt_catalog INTO DATA(ls_repo) WITH KEY package = CONV devclass( i_name ).
    IF sy-subrc <> 0.
      r = fail( `ERROR: not in the repository catalog` ).
      RETURN.
    ENDIF.
    IF i_test = abap_true AND git_pool( ) IS NOT INITIAL.
      " the test run shows the lock stop the real run would hit
      DATA(lv_test_locks) = pull_locks( i_package = ls_repo-package i_pool = git_pool( ) ).
      IF lv_test_locks IS NOT INITIAL.
        r = fail( |ERROR: would not be pulled - { lv_test_locks }| ).
        RETURN.
      ENDIF.
    ENDIF.
    IF i_test = abap_true.
      r = |Pull { ls_repo-name }: { COND string( WHEN i_takeover = abap_true
                                                 THEN `overwrite the objects listed in the finding`
                                                 ELSE `objects changed in the system are not overwritten` ) }, | &&
          |data loss no, activation without popup|
       && COND string( WHEN p_trkorr IS NOT INITIAL THEN |, request { p_trkorr }| ).
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    DATA(lv_error) = ``.
    " objects of the repository locked in another open request: abapGit's deserializer dumps
    " (CX_WB_OBJECT_OPERATION_ERROR, e.g. SKTD locked in the uninstall's request) - stop first
    DATA(lv_locks) = pull_locks( i_package = ls_repo-package i_pool = lv_pool ).
    IF lv_locks IS NOT INITIAL.
      r = fail( |ERROR: not pulled - { lv_locks }| ).
      RETURN.
    ENDIF.
    " the entry repository at the commit its descriptor was read from: a push during the run
    " mixed an old descriptor with new sources
    " (only on the same branch: the descriptor may name another one for its own repository)
    DATA(lv_pin) = xsdbool( mv_desc_sha IS NOT INITIAL AND same_repo( i_url1 = ls_repo-url i_url2 = p_url ) = abap_true
                            AND mv_desc_branch = branch_for( ls_repo-url ) ).
    DATA(lv_pin_error) = ``.
    DATA(lv_unpin_error) = ``.
    IF lv_pin = abap_true.
      git( )->repo_pin(
        EXPORTING i_package = ls_repo-package i_sha = mv_desc_sha
        CHANGING  c_error = lv_pin_error ).
    ENDIF.
    DATA(lv_keep) = keep_package( ls_repo-package ).
    GET TIME.
    DATA(lv_date) = sy-datum.
    DATA(lv_time) = sy-uzeit.
    DATA(lt_own) = own_files( ls_repo-package ).
    DATA lt_own_new TYPE string_table.
    DATA lv_own TYPE abap_bool.
    DATA(lt_drafts) = drafts( ls_repo-package ).
    git( )->repo_pull(
      EXPORTING i_package = ls_repo-package i_trkorr = p_trkorr i_user = lv_user i_token = lv_token
                i_takeover = i_takeover i_keep = lv_keep it_own = lt_own it_drafts = lt_drafts
      CHANGING  ct_messages = lt_messages c_status = lv_status c_error = lv_error ct_own = lt_own_new c_own = lv_own ).
    IF lv_error IS INITIAL OR lv_status IS NOT INITIAL.
      APPEND ls_repo-package TO mt_pulled.
    ENDIF.
    " limit: a change made while the pull is running, after its object was imported, cannot be told apart and
    " counts as the pull's own - the next pull overwrites it without a go.
    " what the system writes differently from GitHub right after this pull is no change of a developer: the
    " run log keeps file and hash, so that the next pull can tell (REPO_PULL instead of REPO_TAKEOVER)
    IF lv_own = abap_true.
      DELETE mt_own_files WHERE package = ls_repo-package.
      INSERT VALUE #( package = ls_repo-package files = lt_own_new ) INTO TABLE mt_own_files.
      GET TIME STAMP FIELD DATA(lv_own_at).
      LOOP AT own_rows( i_at = |{ lv_own_at }| it_files = lt_own_new ) INTO DATA(lv_own_row).
        add( i_prio = 2 i_kind = c_install i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = i_name i_info = lv_own_row ).
      ENDLOOP.
    ENDIF.
    IF lv_error IS NOT INITIAL.
      DATA(lv_ddic) = ddic_error( i_date = lv_date i_time = lv_time ).
      IF lv_ddic IS NOT INITIAL.
        lv_error = |{ lv_ddic }. { lv_error }|.
        DELETE mt_act_failed WHERE package = ls_repo-package.
        INSERT VALUE #( package = ls_repo-package text = lv_ddic ) INTO TABLE mt_act_failed.
      ENDIF.
    ELSEIF line_exists( mt_act_failed[ package = ls_repo-package ] ).
      IF activation_settled( i_failed = mt_act_failed[ package = ls_repo-package ]-text it_messages = lt_messages ) = abap_true.
        DELETE mt_act_failed WHERE package = ls_repo-package.
      ENDIF.
    ENDIF.
    IF lv_pin = abap_true.
      " back to the branch head: abapGit and the next run follow the branch again
      git( )->repo_pin(
        EXPORTING i_package = ls_repo-package i_sha = ``
        CHANGING  c_error = lv_unpin_error ).
      IF lv_pin_error IS NOT INITIAL.
        APPEND |W DEVC { ls_repo-package } pulled at the head of its branch, not at commit | &&
               |{ substring( val = mv_desc_sha len = 7 ) } of the descriptor: { lv_pin_error }| TO lt_messages.
      ENDIF.
    ENDIF.

    " every warning and error of the pull as its own row (once): material to improve the kit.
    " Known harmless: abapGit cannot import translations of package texts (name > 30 characters
    " in the translation key) - one summary row
    DATA lt_seen TYPE string_table.
    DATA(lv_harmless) = 0.
    DATA(lv_errors)   = 0.
    " objects abapGit could not import because their package records no changes: abapGit reports
    " two errors per object ("Change recording must be activated for package X", "Import of object
    " ... failed") - one row per package instead, the kit sets the recording (PKG_RECORD) and pulls
    " again; what still fails then shows up in the next pull's log
    TYPES: BEGIN OF ty_rec,
             package TYPE string,
             count   TYPE i,
           END OF ty_rec.
    DATA lt_rec        TYPE SORTED TABLE OF ty_rec WITH UNIQUE KEY package.
    DATA lt_rec_prefix TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    LOOP AT lt_messages INTO DATA(lv_rec_msg).
      " (?-x): ABAP runs PCRE in extended mode, blanks in the pattern would be ignored
      FIND PCRE `(?-x)^(.*)Change recording must be activated for package (\S+)` IN lv_rec_msg
           SUBMATCHES DATA(lv_rec_prefix) DATA(lv_rec_pkg).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      INSERT lv_rec_prefix INTO TABLE lt_rec_prefix.
      READ TABLE lt_rec ASSIGNING FIELD-SYMBOL(<ls_rec>) WITH TABLE KEY package = lv_rec_pkg.
      IF sy-subrc <> 0.
        INSERT VALUE #( package = lv_rec_pkg ) INTO TABLE lt_rec ASSIGNING <ls_rec>.
      ENDIF.
      <ls_rec>-count += 1.
      IF NOT line_exists( mt_record_pkgs[ table_line = |{ lv_rec_pkg }\|{ ls_repo-package }| ] ).
        APPEND |{ lv_rec_pkg }\|{ ls_repo-package }| TO mt_record_pkgs.
      ENDIF.
    ENDLOOP.
    LOOP AT lt_messages INTO DATA(lv_message).
      IF lv_message CS 'exceeds ABAP 30-characters' OR lv_message CS 'Import of translations for'.
        lv_harmless += 1.
        CONTINUE.
      ENDIF.
      IF lv_message CP 'E *' OR lv_message CP 'A *'.
        lv_errors += 1.
      ENDIF.
      IF lt_rec_prefix IS NOT INITIAL.
        FIND PCRE `(?-x)^(.*)(Change recording must be activated|Import of object .* failed)` IN lv_message
             SUBMATCHES DATA(lv_msg_prefix).
        IF sy-subrc = 0 AND line_exists( lt_rec_prefix[ table_line = lv_msg_prefix ] ).
          CONTINUE.   " in the row per package below
        ENDIF.
      ENDIF.
      CHECK NOT line_exists( lt_seen[ table_line = lv_message ] ).
      APPEND lv_message TO lt_seen.
    ENDLOOP.
    add_log( i_prio = 2 i_kind = c_install i_category = 'PULL_LOG' i_name = i_name it_lines = lt_seen ).
    IF lv_harmless > 0.
      add( i_prio = 2 i_kind = c_install i_category = 'PULL_LOG' i_object = 'DEVC' i_name = i_name
           i_info = |{ lv_harmless } message(s) on translations of package texts ignored (known abapGit limit, harmless)| ).
    ENDIF.
    LOOP AT lt_rec INTO DATA(ls_rec).
      add( i_prio = 2 i_kind = c_install i_category = 'PULL_LOG' i_object = 'DEVC' i_name = i_name
           i_info = |Package { ls_rec-package } records no changes: { ls_rec-count } object(s) not imported - | &&
                    |the kit sets the recording (PKG_RECORD) and pulls again| ).
    ENDLOOP.
    foreign_blockers( it_messages = lt_messages i_repo = CONV #( ls_repo-name ) i_name = i_name ).
    " abapGit may report an object active although it has a syntax error: check the classes,
    " interfaces and programs of the repository - every error is its own REPO_SYNTAX row
    IF lv_error IS INITIAL.
      repo_syntax( ls_repo-package ).
    ENDIF.
    " a complete pull only (no error, no package without recording). Tables left out for data loss have
    " their own row (REPO_DATALOSS) and do not count as differing files:
    " the same files differing after it are abapGit's serialization (REPO_DIFFSTAYS), not a failed import
    IF lv_error IS INITIAL AND lv_errors = 0 AND lt_rec IS INITIAL.
      DATA(lv_complete) = abap_true.
      LOOP AT lt_messages INTO DATA(lv_skip_msg) WHERE table_line CS 'not deleted: table has data'.
        lv_complete = abap_false.
        EXIT.
      ENDLOOP.
      READ TABLE mt_pull_seen ASSIGNING FIELD-SYMBOL(<ls_pulled>) WITH TABLE KEY package = ls_repo-package.
      IF sy-subrc = 0 AND lv_complete = abap_true.
        <ls_pulled>-pulled = abap_true.
      ENDIF.
    ENDIF.
    r = COND #( WHEN lv_unpin_error IS NOT INITIAL
                  THEN fail( |ERROR: { COND string( WHEN lv_error IS NOT INITIAL THEN |{ github_error( lv_error ) }; | ) }the repository stays fixed to | &&
                             |commit { substring( val = mv_desc_sha len = 7 ) } ({ lv_unpin_error }) - the next round or run releases it (REPO_PINNED)| )
                WHEN lv_error IS NOT INITIAL THEN fail( |ERROR: { github_error( lv_error ) }| )
                WHEN lv_status = 'E' AND lv_errors > 0
                                             THEN fail( |ERROR: pulled with errors ({ lv_errors } error(s), see PULL_LOG)| )
                WHEN lv_status = 'E'         THEN |Pulled (only known harmless translation messages)|
                ELSE |Pulled (status { lv_status }, { lines( lt_seen ) } message(s) in PULL_LOG| &&
                     |{ COND string( WHEN lv_harmless > 0 THEN |, { lv_harmless } known harmless left out| ) })| ).
  ENDMETHOD.


  METHOD repo_syntax.
    " syntax check of every active class, interface and program of the repository tree, as the
    " editor does it (main program with its includes from the database); at most 20 rows, the rest
    " counted in the last one. Read only
    TYPES ty_line TYPE c LENGTH 255.
    DATA lt_src  TYPE STANDARD TABLE OF ty_line WITH EMPTY KEY.
    DATA lv_msg  TYPE string.
    DATA lv_line TYPE i.
    DATA lv_word TYPE string.
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.
    SELECT object, obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND object IN ('CLAS','INTF','PROG') AND devclass IN @lr_tree AND delflag = @space
      ORDER BY object, obj_name
      INTO TABLE @DATA(lt_objects).
    DATA(lv_errors) = 0.
    DATA(lt_drafts) = drafts( i_package ).
    LOOP AT lt_objects INTO DATA(ls_object).
      DATA(lv_prog) = SWITCH program( ls_object-object
        WHEN 'CLAS' THEN cl_oo_classname_service=>get_classpool_name( CONV #( ls_object-obj_name ) )
        WHEN 'INTF' THEN cl_oo_classname_service=>get_interfacepool_name( CONV #( ls_object-obj_name ) )
        ELSE ls_object-obj_name ).
      " programs: executable ones and module pools only (an include is checked with its main program)
      IF ls_object-object = 'PROG'.
        SELECT SINGLE subc FROM trdir WHERE name = @lv_prog INTO @DATA(lv_subc).
        CHECK sy-subrc = 0 AND lv_subc <> 'I'.
      ENDIF.
      CLEAR lt_src.
      READ REPORT lv_prog INTO lt_src.
      CHECK sy-subrc = 0.
      SYNTAX-CHECK FOR lt_src MESSAGE lv_msg LINE lv_line WORD lv_word PROGRAM lv_prog.
      CHECK sy-subrc <> 0.
      lv_errors += 1.
      CHECK lv_errors <= 20.
      DATA(lv_users) = zcl_aik_abapgit=>draft_users( i_type = ls_object-object i_name = ls_object-obj_name it_drafts = lt_drafts ).
      add( i_prio = 2 i_kind = c_install i_category = 'REPO_SYNTAX' i_object = ls_object-object
           i_name = ls_object-obj_name i_devclass = i_package i_error = abap_true
           i_info = |Syntax error (line { lv_line }): { lv_msg }| &&
                    COND string( WHEN lv_users IS NOT INITIAL
                                 THEN | - may come from the inactive draft of { lv_users }, not from GitHub: correct and activate it | &&
                                      |or go back to the active version| ) ).
    ENDLOOP.
    IF lv_errors > 20.
      add( i_prio = 2 i_kind = c_install i_category = 'REPO_SYNTAX' i_object = 'DEVC'
           i_name = CONV #( i_package ) i_devclass = i_package i_error = abap_true
           i_info = |{ lv_errors - 20 } more object(s) with syntax errors in { i_package }| ).
    ENDIF.
  ENDMETHOD.


  METHOD exclude_release.
    " local abapGit setting exclude_remote_paths: the folders of packages for other releases are
    " neither pulled nor treated as local objects to delete (the repository stays unchanged)
    DATA lt_missing TYPE string_table.
    DATA(lt_release) = release_packages( CONV #( i_name ) ).
    IF lt_release IS INITIAL.
      " only packages the descriptor marks for other releases, not here yet: by the remote list
      r = COND #( WHEN other_release_packages( ) IS INITIAL THEN `Nothing to exclude`
                  ELSE exclude_release_remote( i_name = i_name i_test = i_test ) ).
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    DATA(lv_error)   = ``.
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_apply)   = xsdbool( i_test = abap_false ).
    git( )->repo_exclude(
      EXPORTING i_package = lv_package it_sub = lt_release i_apply = lv_apply
      CHANGING  ct_missing = lt_missing c_error = lv_error ).
    r = COND #( WHEN lv_error IS NOT INITIAL THEN fail( |ERROR: { lv_error }| )
                WHEN i_test = abap_true      THEN |Exclude { concat_lines_of( table = lt_missing sep = `, ` ) }|
                ELSE |Excluded { concat_lines_of( table = lt_missing sep = `, ` ) }| ).
    IF lv_error IS INITIAL AND other_release_packages( ) IS NOT INITIAL.
      r = |{ r } / { exclude_release_remote( i_name = i_name i_test = i_test ) }|.
    ENDIF.
  ENDMETHOD.


  METHOD exclude_release_remote.
    " before the first pull the packages for other releases do not exist locally: their folders
    " are found in the remote file list by the names of the descriptor (key stacks) and excluded in
    " the local abapGit settings (not transported, the repository is unchanged)
    DATA lt_missing TYPE string_table.
    DATA(lt_other) = other_release_packages( ).
    IF lt_other IS INITIAL.
      r = `Nothing to exclude (remote)`.
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    git_credentials( IMPORTING e_user = DATA(lv_user) e_token = DATA(lv_token) ).
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_apply)   = xsdbool( i_test = abap_false ).
    DATA(lv_error)   = ``.
    git( )->repo_exclude_remote_names(
      EXPORTING i_package = lv_package i_user = lv_user i_token = lv_token it_names = lt_other i_apply = lv_apply
      CHANGING  ct_missing = lt_missing c_error = lv_error ).
    r = COND #( WHEN lv_error IS NOT INITIAL THEN fail( |ERROR: { lv_error }| )
                WHEN lt_missing IS INITIAL   THEN `Nothing to exclude (remote)`
                WHEN i_test = abap_true      THEN |Exclude before the first pull: { concat_lines_of( table = lt_missing sep = `, ` ) }|
                ELSE |Excluded before the first pull: { concat_lines_of( table = lt_missing sep = `, ` ) }| ).
  ENDMETHOD.


  METHOD release_content.
    " all objects (except packages) in the package and its subpackages: "TYPE|NAME|PACKAGE".
    " Deletion flag set = already deleted in an open request (TADIR goes with the release)
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    " objects directly in the root package are not the project's (only its packages are)
    IF i_package = p_all.
      APPEND VALUE #( sign = 'E' option = 'EQ' low = p_all ) TO lr_tree.
    ENDIF.
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_tree AND delflag = @space
      ORDER BY object, obj_name
      INTO TABLE @DATA(lt_tadir).
    rt = VALUE #( FOR ls_tadir IN lt_tadir ( |{ ls_tadir-object }\|{ ls_tadir-obj_name }\|{ ls_tadir-devclass }| ) ).
  ENDMETHOD.


  METHOD content_names.
    LOOP AT it_content INTO DATA(lv_entry) TO 10.
      SPLIT lv_entry AT '|' INTO DATA(lv_type) DATA(lv_name) DATA(lv_dummy) ##NEEDED.
      r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }{ lv_type } { lv_name }|.
    ENDLOOP.
    IF lines( it_content ) > 10.
      r = |{ r }, ...|.
    ENDIF.
  ENDMETHOD.


  METHOD delete_release_content.
    " objects for a newer release cannot work here (syntax of that release): delete them with the
    " abapGit API - it sorts the dependencies (projection before BO, BDEF before class, DDLS order)
    " and deletes active and inactive versions; the package stays (folder excluded locally)
    DATA lt_messages TYPE string_table.
    DATA(lt_content) = release_content( CONV #( i_name ) ).
    IF lt_content IS INITIAL.
      r = `Nothing to delete`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Delete { lines( lt_content ) } object(s) via abapGit{ COND string( WHEN p_trkorr IS NOT INITIAL
                                                                         THEN |, request { p_trkorr }| ) }|.
      RETURN.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS INITIAL.
      r = fail( |ERROR: { mv_pool_error }| ).
      RETURN.
    ENDIF.
    DATA(lv_error) = ``.
    " abapGit may remove an object and fail afterwards (BDEF on 758: "... does not exist"), and an
    " object may only go once another one is gone (behavior pool after its BDEF): drop directory
    " entries without object and repeat with the rest while the number decreases (max. 3 passes)
    DATA(lv_ghosts) = 0.
    DATA(lv_pass)   = 0.
    WHILE lt_content IS NOT INITIAL AND lv_pass < 3.
      lv_pass += 1.
      DATA(lv_before) = lines( lt_content ).
      CLEAR lv_error.
      git( )->objects_delete(
        EXPORTING it_objects = lt_content i_trkorr = p_trkorr
        CHANGING  ct_messages = lt_messages c_error = lv_error ).
      lv_ghosts += remove_ghosts( CONV #( i_name ) ).
      lt_content = release_content( CONV #( i_name ) ).
      IF lines( lt_content ) >= lv_before.
        EXIT.   " no progress
      ENDIF.
    ENDWHILE.

    SORT lt_messages.
    DELETE ADJACENT DUPLICATES FROM lt_messages.
    DATA(lv_left) = lines( release_content( CONV #( i_name ) ) ).
    " when nothing is left, every abapGit message is about an object that is gone anyway: API
    " release states (APIS) go with their object ("Object id ... does not exist"), DDLX/SRVB fail in
    " the first pass and go in the next - one summary row instead of two per object
    " - the same when only authorization objects that roles still use are left (UNINST_AUTH)
    DATA lt_kept TYPE string_table.
    IF lv_left > 0.
      auth_in_use( EXPORTING i_package = CONV #( i_name ) IMPORTING et_objects = lt_kept ).
    ENDIF.
    IF lv_left = 0.
      " every object is gone: abapGit's messages about objects deleted in a later pass say nothing
    ELSEIF lv_left <= lines( lt_kept ) AND lt_messages IS NOT INITIAL.
      add( i_prio = 2 i_kind = c_install i_category = 'PULL_LOG' i_object = 'DEVC' i_name = i_name
           i_info = |{ lines( lt_messages ) } abapGit message(s) on objects deleted in a later pass | &&
                    |or with their parent object ignored (harmless: nothing left| &&
                    |{ COND string( WHEN lv_left > 0
                                    THEN | but { lv_left } authorization object(s) kept for roles| ) })| ).
    ELSE.
      add_log( i_prio = 2 i_kind = c_install i_category = 'PULL_LOG' i_name = i_name it_lines = lt_messages ).
    ENDIF.
    " decisive is what is left, not abapGit's message about an object that is gone anyway
    r = COND #( WHEN lv_left > 0 THEN fail( |ERROR: { lv_left } object(s) left, { lv_error }| &&
                                           |{ COND string( WHEN lt_messages IS NOT INITIAL THEN ` (see PULL_LOG)` ) }| )
                ELSE |All objects deleted in { lv_pass } pass(es), deletion recorded in | &&
                     |{ COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }| &&
                     COND string( WHEN lv_ghosts > 0 THEN |, { lv_ghosts } left-over directory entr(y/ies) removed| ) ).
  ENDMETHOD.


  METHOD delete_unused_otr.
    " OTR concepts of the package that no object uses (SOTR_USE/SOTR_USEU): whole concept via the
    " OTR API in its master language, recorded in P_TRKORR; a refusal leaves the entry (PULL_LOG)
    DATA lt_concepts TYPE STANDARD TABLE OF sotr_conc WITH EMPTY KEY.
    DATA lt_used     TYPE STANDARD TABLE OF sotr_conc WITH EMPTY KEY.
    DATA lv_langu    TYPE spras.
    " typed like the interface of BTFR_DELETE_SINGLE_TEXT (an inline xsdbool( ) dumps there)
    DATA lv_string   TYPE c LENGTH 1.
    DATA lv_record   TYPE c LENGTH 1.
    DATA lv_now      TYPE c LENGTH 1 VALUE 'X'.
    DATA lv_request  TYPE trkorr.
    lv_string  = i_long.
    lv_request = p_trkorr.
    lv_record  = COND #( WHEN lv_request IS NOT INITIAL THEN 'X' ).
    IF i_long = abap_true.
      SELECT concept FROM sotr_headu WHERE paket = @i_package INTO TABLE @lt_concepts.
      IF lt_concepts IS NOT INITIAL.
        SELECT DISTINCT concept FROM sotr_useu FOR ALL ENTRIES IN @lt_concepts
          WHERE concept = @lt_concepts-table_line INTO TABLE @lt_used.
      ENDIF.
    ELSE.
      SELECT concept FROM sotr_head WHERE paket = @i_package INTO TABLE @lt_concepts.
      IF lt_concepts IS NOT INITIAL.
        SELECT DISTINCT concept FROM sotr_use FOR ALL ENTRIES IN @lt_concepts
          WHERE concept = @lt_concepts-table_line INTO TABLE @lt_used.
      ENDIF.
    ENDIF.
    LOOP AT lt_concepts INTO DATA(lv_concept).
      CHECK NOT line_exists( lt_used[ table_line = lv_concept ] ).
      IF i_long = abap_true.
        SELECT SINGLE crea_lan FROM sotr_headu WHERE concept = @lv_concept INTO @lv_langu.
      ELSE.
        SELECT SINGLE crea_lan FROM sotr_head WHERE concept = @lv_concept INTO @lv_langu.
      ENDIF.
      CALL FUNCTION 'BTFR_DELETE_SINGLE_TEXT'
        EXPORTING
          concept                  = lv_concept
          langu                    = lv_langu
          flag_string              = lv_string
          flag_correction_entry    = lv_record
          corr_num                 = lv_request
          use_korrnum_immediatedly = lv_now
        EXCEPTIONS
          OTHERS                   = 1.
      IF sy-subrc <> 0.
        add( i_prio = 2 i_kind = c_uninst i_category = 'PULL_LOG' i_object = 'DEVC' i_name = CONV #( i_package )
             i_info = |OTR concept { lv_concept } (package { i_package }) not deleted: { sy-msgid } { sy-msgno } | &&
                      |{ sy-msgv1 } { sy-msgv2 }| ).
      ENDIF.
    ENDLOOP.
    COMMIT WORK.
  ENDMETHOD.


  METHOD remove_ghosts.
    " directory entries (TADIR, worklist) in the package tree whose object no longer exists
    DATA(lt_primary) = primary_tables( ).
    LOOP AT release_content( i_package ) INTO DATA(lv_entry).
      SPLIT lv_entry AT '|' INTO DATA(lv_object) DATA(lv_name) DATA(lv_dummy).
      IF lv_object = 'SOTR' OR lv_object = 'SOTU'.
        " OTR texts no object uses any more (e.g. of a deleted exception class): abapGit never
        " deletes them, so the package keeps its SOTR entry - delete them via the OTR API first
        delete_unused_otr( i_package = CONV #( lv_name ) i_long = xsdbool( lv_object = 'SOTU' ) ).
      ENDIF.
      IF lv_object = 'APIS'.
        " API release state: name = object name + type; a ghost when that object is gone
        " (abapGit deletes the object first, then fails on its release state)
        SPLIT condense( lv_name ) AT space INTO DATA(lv_api_name) DATA(lv_api_type).
        SELECT SINGLE @abap_true FROM tadir
          WHERE pgmid = 'R3TR' AND object = @lv_api_type AND obj_name = @lv_api_name AND delflag = @space
          INTO @DATA(lv_api_alive).
        CHECK sy-subrc <> 0.
        CLEAR lv_api_alive.
      ELSE.
        READ TABLE lt_primary INTO DATA(ls_primary) WITH KEY object = CONV trobjtype( lv_object ).
        CHECK sy-subrc = 0.
        CHECK object_exists( i_object = CONV #( lv_object ) i_name = CONV #( lv_name )
                             i_table  = ls_primary-table  i_field = ls_primary-field ) = abap_false.
      ENDIF.
      delete_worklist( i_object = CONV #( lv_object ) i_name = CONV #( lv_name ) i_test = abap_false ).
      " not in an open request: delete the entry via the official API (TR_TADIR_INTERFACE)
      SELECT SINGLE e~trkorr FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
        WHERE e~pgmid = 'R3TR' AND e~object = @lv_object AND e~obj_name = @lv_name
          AND h~trstatus IN ('D','L')
        INTO @DATA(lv_open).
      IF sy-subrc <> 0.
        delete_tadir( i_object = CONV #( lv_object ) i_name = CONV #( lv_name ) i_test = abap_false ).
        IF tadir_exists( i_object = CONV #( lv_object ) i_name = CONV #( lv_name ) ) = abap_false.
          r += 1.     " checked, not just sy-subrc
          CONTINUE.
        ENDIF.
      ENDIF.
      " in an open request TR_TADIR_INTERFACE refuses ("object is locked") and ignores IV_DELFLAG;
      " a release state whose object is gone is refused as well. There is no API for this: only
      " within a critical repair with go the entry is changed directly, the way CTS does it -
      " deletion flag (the request carries the deletion), release state entry removed
      CHECK mv_critical = abap_true.
      IF lv_object = 'APIS'.
        DELETE FROM tadir WHERE pgmid = 'R3TR' AND object = 'APIS' AND obj_name = @lv_name.
      ELSE.
        UPDATE tadir SET delflag = 'X'
          WHERE pgmid = 'R3TR' AND object = @lv_object AND obj_name = @lv_name.
      ENDIF.
      IF sy-subrc = 0.
        r += 1.
      ENDIF.
    ENDLOOP.
    COMMIT WORK.
  ENDMETHOD.


  METHOD record_objects.
    " record objects of recording packages in P_TRKORR when no open request holds them yet
    DATA lv_count TYPE i.
    CHECK p_trkorr IS NOT INITIAL.
    LOOP AT it_objects INTO DATA(ls_object).
      " a worklist entry is a main object (TADIR key) or a sub-object (REPS, a BSP page: application +
      " page name, up to 120 characters - too long for TADIR, the WHERE would dump with
      " SAPSQL_DATA_LOSS): a sub-object records its main object (standard mapping LIMU -> R3TR)
      DATA ls_key TYPE tadir.
      CLEAR ls_key.
      IF strlen( ls_object-obj_name ) <= 40.
        SELECT SINGLE * FROM tadir
          WHERE pgmid = 'R3TR' AND object = @ls_object-object AND obj_name = @ls_object-obj_name
          INTO @ls_key.
      ENDIF.
      IF ls_key IS INITIAL.
        DATA ls_limu TYPE e071.
        ls_limu = VALUE #( pgmid = 'LIMU' object = ls_object-object obj_name = ls_object-obj_name ).
        CALL FUNCTION 'TR_CHECK_TYPE'
          EXPORTING wi_e071  = ls_limu
          IMPORTING we_tadir = ls_key.
        ls_key-obj_name = translate( val = CONV string( ls_key-obj_name ) from = `=` to = `` ).
        CHECK ls_key-obj_name IS NOT INITIAL.
        SELECT SINGLE * FROM tadir
          WHERE pgmid = 'R3TR' AND object = @ls_key-object AND obj_name = @ls_key-obj_name
          INTO @ls_key.
        CHECK sy-subrc = 0.
      ENDIF.
      DATA(lv_devclass) = ls_key-devclass.
      SELECT SINGLE korrflag FROM tdevc WHERE devclass = @lv_devclass INTO @DATA(lv_korrflag).
      CHECK sy-subrc = 0 AND lv_korrflag IS NOT INITIAL.
      SELECT SINGLE e~trkorr FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
        WHERE e~pgmid = 'R3TR' AND e~object = @ls_key-object AND e~obj_name = @ls_key-obj_name
          AND h~trstatus IN ('D','L')
        INTO @DATA(lv_open).
      CHECK sy-subrc <> 0.
      CALL FUNCTION 'RS_CORR_INSERT'
        EXPORTING
          object                   = ls_key-obj_name
          object_class             = ls_key-object
          global_lock              = abap_true
          devclass                 = lv_devclass
          korrnum                  = p_trkorr
          use_korrnum_immediatedly = abap_true
          suppress_dialog          = abap_true
        EXCEPTIONS
          OTHERS                   = 1.
      IF sy-subrc = 0.
        lv_count += 1.
      ENDIF.
    ENDLOOP.
    IF lv_count > 0.
      COMMIT WORK.
      r = |{ lv_count } object(s) recorded in { p_trkorr }; |.
    ENDIF.
  ENDMETHOD.


  METHOD activate_inactive.
    " mass activation of everything inactive below the root in up to 5 passes, as long as the
    " number decreases (solves order problems, e.g. CDS views with virtual elements whose class
    " uses CDS types)
    DATA(lt_objects) = to_activate( ).
    DATA(lv_before) = lines( lt_objects ).
    IF lv_before = 0.
      " found before an earlier step of this run (e.g. the pull) activated the objects
      r = `Nothing inactive any more (activated or discarded by an earlier step of this run)`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |{ lv_before } object(s): record in { COND string( WHEN p_trkorr IS INITIAL THEN `-` ELSE CONV string( p_trkorr ) ) }| &&
          |, mass activation in up to 5 passes while the number decreases|.
      RETURN.
    ENDIF.

    " objects of recording packages that are in no open request (e.g. the request of a failed pull
    " was deleted): record them in P_TRKORR, otherwise the activation stops
    DATA(lv_recorded) = record_objects( lt_objects ).

    DATA(lv_count) = lv_before.
    DATA(lv_pass) = 0.
    WHILE lv_count > 0 AND lv_pass < 5.
      lv_pass += 1.
      " the function module activates either dictionary objects or the others and drops the rest of the
      " list without a message: dictionary first, then classes, programs, ... (it changes its table)
      DO 2 TIMES.
        DATA(lv_ddic) = xsdbool( sy-index = 1 ).
        DATA(lt_activate) = lt_objects.
        CALL FUNCTION 'RS_WORKING_OBJECTS_ACTIVATE'
          EXPORTING
            activate_ddic_objects = lv_ddic
            with_popup            = abap_false
            ui_decoupled          = abap_true
          TABLES
            objects               = lt_activate
          EXCEPTIONS
            OTHERS                = 1.
        COMMIT WORK.
      ENDDO.
      lt_objects = to_activate( ).
      IF lines( lt_objects ) >= lv_count.
        lv_count = lines( lt_objects ).
        EXIT.   " no progress
      ENDIF.
      lv_count = lines( lt_objects ).
    ENDWHILE.
    r = |{ lv_recorded }{ lv_before } -> { lv_count } inactive after { lv_pass } pass(es)|
     && COND string( WHEN lv_count > 0
                     THEN fail( | - ERROR: still inactive: { lt_objects[ 1 ]-object } { lt_objects[ 1 ]-obj_name } of { lt_objects[ 1 ]-uname }| &&
                                |{ COND string( WHEN lv_count > 1 THEN ` ...` ) } - correct and activate it in ADT, or go back to | &&
                                |its active version| ) ).
  ENDMETHOD.


  METHOD fix.
    IF cs_issue-action IS INITIAL OR cs_issue-status = c_done.
      RETURN.
    ENDIF.
    " only chosen steps run: critical ones with an explicit go (P_FULL, click, S_GO), safe ones with
    " P_SAFE or P_FULL. The test run still shows what they would do, so the go can be given on
    " the basis of the test run and EXPLAIN
    IF i_test = abap_false AND may_execute( cs_issue-category ) = abap_false.
      cs_issue-result = COND #( WHEN is_critical( cs_issue-category ) = abap_true
                                THEN |GO NEEDED: critical - see its details, then click Action (click), choose "Run all steps" (P_FULL) or set S_GO { cs_issue-category }|
                                ELSE |NOT SELECTED: choose "Run safe steps" or "Run all steps", or click Action (click)| ).
      cs_issue-status = c_open.
      RETURN.
    ENDIF.
    IF i_test = abap_false AND takeover_unseen( i_category = cs_issue-category i_package = cs_issue-obj_name
         it_switched = mt_switched i_click = xsdbool( mv_round = c_round_click ) ) = abap_true.
      cs_issue-result = |GO NEEDED: this run switched the branch, so its test run could not list these objects. Check the list | &&
                        |(details of this row), then click Action (click) or run again with the same go|.
      cs_issue-status = c_open.
      RETURN.
    ENDIF.
    " direct table changes only with S_TABU_DIS for the tables' authorization groups (authorization
    " gate); after the selection, so an unselected step stays NOT SELECTED; the test run names it too
    IF direct_table_step( cs_issue-category ) = abap_true AND direct_tables_allowed( ) = abap_false.
      cs_issue-result = |NO_AUTH_DEV: this step changes SAP tables directly and needs S_TABU_DIS (activity 02, | &&
                        |groups of TADIR, DD02L, DDDDLSRC in TDDAT and &NC& for tables without group) - | &&
                        |{ COND string( WHEN i_test = abap_true THEN `a real run would not run it` ELSE `not run` ) }. | &&
                        |Hand this step over to someone who has it|.
      cs_issue-status = c_failed.
      RETURN.
    ENDIF.
    " a progress message per step in a dialog run: shows what runs and, as a GUI roundtrip, resets
    " the time limit of the dialog step (rdisp/scheduler/max_runtime)
    IF sy-batch = abap_false.
      mv_step_no += 1.
      cl_progress_indicator=>progress_indicate(
        i_text               = |{ COND string( WHEN i_test = abap_true THEN `Test: ` ) }{ cs_issue-action }: | &&
                               |{ condense( CONV string( cs_issue-obj_name ) ) }|
        i_processed          = mv_step_no
        i_total              = nmax( val1 = mv_step_total val2 = mv_step_no )
        i_output_immediately = abap_true ).
    ENDIF.

    DATA(lv_result) = ``.
    CLEAR mv_failed.
    DATA lv_step_start TYPE timestampl.
    GET TIME STAMP FIELD lv_step_start.
    mv_critical = xsdbool( i_test = abap_false AND is_critical( cs_issue-category ) = abap_true ).
    CASE cs_issue-category.
      WHEN 'PKG_MISSING'.
        lv_result = create_package( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'PKG_ATTR'.
        lv_result = copy_package_attributes( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'PKG_TEXT'.
        lv_result = set_package_text( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'PKG_LANG'.
        lv_result = set_package_language( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'PKG_PARENT' OR 'PKG_REPARENT'.
        lv_result = set_package_parent( i_name = cs_issue-obj_name i_parent = cs_issue-devclass i_test = i_test ).
      WHEN 'PKG_OBSOLETE'.
        lv_result = delete_packages( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'FIORI_AUTH'.
        DATA(lv_fac) = fac_target( cs_issue-devclass ).
        " test run: the target package may come only with this run (PKG_MISSING runs before)
        IF i_test = abap_true AND package_exists( lv_fac ) = abap_false.
          lv_result = |Move to { lv_fac } (created before in the same run, PKG_MISSING)|.
        ELSE.
          lv_result = move_object( i_object = cs_issue-object
                                   i_name   = cs_issue-obj_name
                                   i_target = lv_fac
                                   i_test   = i_test ).
        ENDIF.
        IF i_test = abap_false AND mv_failed = abap_false.
          lv_result = |{ lv_result } / { record_object( i_object = cs_issue-object i_name = cs_issue-obj_name ) }|.
        ENDIF.
      WHEN 'REPO_MISSING'.
        " the kit creates the repository package first (PKG_MISSING): if that failed, abapGit would
        " create it itself - without parent, in component HOME, with the language version of the files
        IF i_test = abap_false AND package_exists( CONV #( cs_issue-obj_name ) ) = abap_false.
          lv_result = fail( |ERROR: package { cs_issue-obj_name } missing - see PKG_MISSING; not registered, otherwise | &&
                      |abapGit would create it without parent| ).
        ELSE.
          lv_result = register_repo( i_name = cs_issue-obj_name i_test = i_test ).
        ENDIF.
        " folders for other releases: excluded right away from the remote file list, before the
        " first pull (the local packages do not exist yet)
        IF mv_failed = abap_false AND i_test = abap_false.
          lv_result = |{ lv_result } / { exclude_release_remote( i_name = cs_issue-obj_name i_test = i_test ) }|.
        ELSEIF mv_failed = abap_false.
          " the test run cannot read the remote file list of an unregistered repository: it names what it can
          DATA(lt_test_other) = other_release_packages( ).
          " after the register text: its deletion candidates come first (the run log keeps 255 characters)
          lv_result = |{ lv_result }{ COND string( WHEN lt_test_other IS NOT INITIAL
                        THEN |. Excludes before the first pull the folders of { concat_lines_of( table = lt_test_other sep = `, ` ) }| ) }|.
        ENDIF.
      WHEN 'TADIR_DELFLAG'.
        lv_result = clear_deletion_flag( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'REPO_RELEASE'.
        lv_result = exclude_release( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'RELEASE_OBJ'.
        lv_result = delete_release_content( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'REPO_PINNED'.
        lv_result = release_pin( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'REPO_BRANCH'.
        lv_result = switch_branch( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'REF_PROJECT'.
        lv_result = install_reference( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'UNINST_REF'.
        lv_result = install_reference( i_name = cs_issue-obj_name i_test = i_test i_uninst = abap_true ).
        mv_gw_cache = xsdbool( mv_gw_cache = abap_true OR i_test = abap_false ).
      WHEN 'REPO_PULL' OR 'REPO_TAKEOVER'.
        lv_result = pull_repo( i_name     = cs_issue-obj_name
                               i_test     = i_test
                               i_takeover = xsdbool( cs_issue-category = 'REPO_TAKEOVER' ) ).
        mv_gw_cache = xsdbool( mv_gw_cache = abap_true OR i_test = abap_false ).
      WHEN 'INACTIVE'.
        lv_result = activate_inactive( i_test ).
      WHEN 'UNINST_OBJ'.
        lv_result = purge_repo( i_name = cs_issue-obj_name i_test = i_test ).
        mv_gw_cache = xsdbool( mv_gw_cache = abap_true OR i_test = abap_false ).
      WHEN 'UNINST_COLLECT'.
        lv_result = merge_own_request( i_request = cs_issue-obj_name i_test = i_test ).
      WHEN 'UNINST_PKG'.
        lv_result = delete_packages( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'UNINST_REPO'.
        lv_result = unregister_repo( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'PKG_RECORD'.
        lv_result = create_record_package( i_name = cs_issue-obj_name i_repo = cs_issue-devclass i_test = i_test ).
      WHEN 'TADIR_STALE'.
        lv_result = delete_tadir( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'ORPHAN_TADIR'.
        lv_result = delete_worklist( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test )
                 && ` / ` && delete_tadir( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'DRAFT_NOTADIR'.
        lv_result = delete_object_tables( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'NO_PACKAGE'.
        lv_result = move_package( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'LANG_DASH'.
        lv_result = set_language_version( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'WORKLIST'.
        lv_result = delete_worklist( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'KIT_UPDATE'.
        lv_result = update_tool_package( i_package = CONV #( cs_issue-obj_name ) i_test = i_test ).
      WHEN 'GIT_EXIT'.
        lv_result = create_git_exit( i_test ).
      WHEN 'LP_CATALOG' OR 'LP_APP' OR 'SU24_MISSING' OR 'SU24_UPDATE' OR 'ROLE_UPDATE' OR 'BCAT_UPDATE' OR 'USER_ASSIGN'.
        lv_result = deployer_item( i_category = cs_issue-category i_object = cs_issue-object
                                   i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'REPO_INITCLASS'.
        lv_result = init_class_run( i_class = cs_issue-obj_name i_package = cs_issue-devclass i_test = i_test ).
      WHEN 'UNINST_JOB'.
        lv_result = delete_jobs( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'UNINST_APPLOG'.
        lv_result = delete_app_logs( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'UNINST_LP'.
        lv_result = delete_lp( i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'G4BA_NOHASH'.
        lv_result = delete_object_tables( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test )
                 && ` / ` && delete_tadir( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN 'SRVB_NO_G4BA' OR 'TO_WORKLIST'.
        lv_result = insert_worklist( i_object = cs_issue-object i_name = cs_issue-obj_name i_test = i_test ).
      WHEN OTHERS.
        " never report "done" for a category without a repair (e.g. a name longer than the field)
        lv_result = fail( |ERROR: no repair implemented for category { cs_issue-category }| ).
    ENDCASE.

    CLEAR mv_critical.
    DATA lv_step_end TYPE timestampl.
    GET TIME STAMP FIELD lv_step_end.
    " duration apart from TY_ISSUE: its structure is the memory export others import (contract)
    DATA(ls_duration) = VALUE ty_duration(
      key      = |{ cs_issue-category } { cs_issue-obj_name }|
      duration = CONV i( cl_abap_tstmp=>subtract( tstmp1 = lv_step_end tstmp2 = lv_step_start ) * 1000 )
      round    = COND #( WHEN i_test = abap_false THEN mv_round ) ).
    MODIFY TABLE mt_durations FROM ls_duration.
    IF sy-subrc <> 0.
      INSERT ls_duration INTO TABLE mt_durations.
    ENDIF.
    cs_issue-result = lv_result.
    IF mv_failed = abap_true.
      cs_issue-status = c_failed.
    ELSEIF i_test = abap_false.
      cs_issue-status = c_done.
    ELSE.
      cs_issue-status = c_tested.
    ENDIF.
  ENDMETHOD.


  METHOD detect_uninstall.
    " Uninstall (P_UNINST): repositories in reverse order of the installation descriptor (e.g.
    " tests, demos, core, tools). A repository waits while repositories that depend on it are
    " installed. One step per repository and round: content (abapGit purge: objects, packages,
    " registration) -> left-over packages -> left-over registration. With all repositories also the
    " rest of the root tree (Fiori and authorization content); the root package stays for a new installation.
    DATA lt_waiting TYPE string_table.

    " the kit itself first (KIT_UPDATE): the app deployer removes the launchpad content
    find_kit( ).
    " the Basis steps delete or change the role: a customizing request first (NO_ROLE_REQ)
    find_role_request( ).
    " the root is the parent of the project's packages: one of them as root would take the whole
    " package (and an abapGit purge of whoever holds it) into the root step - stop before any change
    DATA(lv_root_desc) = root_own_kind( ).
    IF lv_root_desc IS NOT INITIAL.
      add( i_prio = 0 i_kind = c_uninst i_category = 'ROOT_IN_DESC' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = COND string( WHEN lv_root_desc = `P_FAC` OR lv_root_desc = `P_FACNAC`
                      THEN |Nothing changed: if { lv_root_desc } is the project's content package, give a root above it | &&
                           |(P_ALL) or leave P_ALL empty; otherwise leave { lv_root_desc } empty. Root { p_all } is or | &&
                           |lies below the run's { lv_root_desc }|
                      ELSE |Nothing changed: give a package above the project's packages as root (P_ALL), or leave it | &&
                           |empty. Root { p_all } is or lies below a package of the project ({ lv_root_desc })| ) ).
    ENDIF.
    IF line_exists( mt_issues[ prio = 0 ] ).
      RETURN.
    ENDIF.
    IF repo_selected( ) = abap_false.
      add( i_prio = 0 i_kind = c_uninst i_category = 'UNINST_NONE' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = `Uninstall: no repository selected - check the repositories to remove on the screen ` &&
                    `(without dialog: S_REPO names them; empty S_REPO = all)` ).
      RETURN.
    ENDIF.
    LOOP AT mt_repo_added INTO DATA(lv_added).
      add( i_kind = c_uninst i_category = 'UNINST_ADDED' i_object = 'DEVC' i_name = CONV #( p_all ) i_ok = abap_true
           i_info = |Uninstalled as well: { lv_added }| ).
    ENDLOOP.
    IF abapgit_installed( ) = abap_false OR git_pool( ) IS INITIAL.
      add( i_prio = 0 i_kind = c_uninst i_category = 'REPO_ERROR' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = COND #( WHEN mv_pool_error IS NOT INITIAL THEN mv_pool_error
                            ELSE `abapGit developer version missing (github.com/abapGit/abapGit)` ) ).
      RETURN.
    ENDIF.

    " a real uninstall in packages that record changes needs a request: without one abapGit's
    " delete fails on the transport entry after it locked the object (MSAG: RS_ACCESS_PERMISSION,
    " released only on success) - the lock stays for the rest of the job and the next round's purge
    " stops with "is open or being edited by a user", nothing deleted. Stop before, like an installation
    " A test run shows it as a warning and plans on, so it predicts the real run
    find_closed_request( c_uninst ).
    DATA(lv_no_request) = xsdbool( line_exists( mt_issues[ prio = 0 category = 'NO_REQUEST' ] ) ).
    IF p_trkorr IS INITIAL.
      DATA lr_record TYPE RANGE OF devclass.
      lr_record = VALUE #( FOR lv_rec IN root_tree( ) WHERE ( table_line IS NOT INITIAL )
                           ( sign = 'I' option = 'EQ' low = lv_rec ) ).
      IF lr_record IS NOT INITIAL.
        SELECT devclass FROM tdevc WHERE devclass IN @lr_record AND korrflag = @abap_true
          INTO TABLE @DATA(lt_record) UP TO 1 ROWS.
        IF lt_record IS NOT INITIAL AND p_test = abap_true.
          add( i_prio = 2 i_kind = c_uninst i_category = 'NO_REQUEST' i_object = 'DEVC' i_name = CONV #( p_all )
               i_warn = abap_true
               i_info = |Package { lt_record[ 1 ]-devclass } records changes: the real uninstall needs a workbench | &&
                        |request in P_TRKORR (field "Record changes in request"), without one it stops| ).
        ELSEIF lt_record IS NOT INITIAL.
          add( i_prio = 0 i_kind = c_uninst i_category = 'NO_REQUEST' i_object = 'DEVC' i_name = CONV #( p_all )
               i_info = |Package { lt_record[ 1 ]-devclass } records changes: the uninstall records every | &&
                        |deletion - enter a workbench request in P_TRKORR (field "Record changes in request") | &&
                        |or start a test run| ).
          " the other blockers too (used outside, locks, routes - read only), so the user fixes them
          " together, not one after the other; nothing is deleted
          lv_no_request = abap_true.
        ENDIF.
      ENDIF.
    ENDIF.

    " locks in other requests: per repository below (UNINST_LOCKED), it stops before anything is deleted
    " all deployment data before anything is deleted (the purge removes the service bindings and job
    " catalogs that tie it to a repository)
    read_descriptors( ).

    DATA(lt_catalog) = repo_install_order( ).
    SORT lt_catalog BY step DESCENDING.

    " blockers first, for every selected repository: objects outside the project use it, its objects
    " are locked in another open request, or its packages record into another route. Then the
    " uninstall does nothing at all - an error per repository, nothing deleted, no half-uninstalled
    " project: an error, nothing done. Go for UNINST_USED only by
    " S_GO = UNINST_USED (not by "Run all steps")
    DATA(lv_used_go) = abap_false.
    LOOP AT s_go TRANSPORTING NO FIELDS WHERE low = 'UNINST_USED'.
      lv_used_go = abap_true.
    ENDLOOP.
    DATA(lv_blocked) = abap_false.
    LOOP AT lt_catalog INTO DATA(ls_check) WHERE selected = abap_true.
      CHECK package_exists( ls_check-package ) = abap_true.
      " abapGit could not say who holds the package: nothing is uninstalled on a guess (the project's own
      " repositories would look foreign and be left while the run counts them removed)
      IF repo_foreign( ls_check-package ) CS `abapGit could not say`.
        " a blocker (prio 0): the run stops before any change, references included
        add( i_prio = 0 i_kind = c_uninst i_category = 'REPO_FOREIGN' i_object = 'DEVC'
             i_name = CONV #( ls_check-package ) i_error = abap_true
             i_info = |{ ls_check-name }: { repo_foreign( ls_check-package ) } - nothing is uninstalled; run again | &&
                      |when abapGit answers| ).
        lv_blocked = abap_true.
        CONTINUE.
      ENDIF.
      " kept packages (REPO_FOREIGN, REPO_NAMESPACE) are not deleted: nothing of theirs can block
      CHECK repo_foreign( ls_check-package ) IS INITIAL AND foreign_namespace( ls_check-package ) IS INITIAL.
      DATA(lv_check_name) = CONV sobj_name( ls_check-package ).
      " a subpackage that is not the project's (received namespace, another abapGit repository): the
      " abapGit purge of this repository, and the root step after it, would delete it with the rest -
      " the whole uninstall stops before any change
      DATA(lv_kept_sub) = ``.
      LOOP AT subtree( ls_check-package ) INTO DATA(lv_sub_pkg) WHERE table_line <> ls_check-package.
        IF foreign_namespace( lv_sub_pkg ) IS NOT INITIAL OR repo_foreign( lv_sub_pkg ) IS NOT INITIAL.
          lv_kept_sub = |{ lv_kept_sub }{ COND string( WHEN lv_kept_sub IS NOT INITIAL THEN `, ` ) }{ lv_sub_pkg } | &&
                        |({ COND string( WHEN foreign_namespace( lv_sub_pkg ) IS NOT INITIAL
                                         THEN |received namespace { foreign_namespace( lv_sub_pkg ) }|
                                         ELSE repo_foreign( lv_sub_pkg ) ) })|.
        ENDIF.
      ENDLOOP.
      IF lv_kept_sub IS NOT INITIAL.
        " a blocker (prio 0): the run stops before any change, references included
        add( i_prio = 0 i_kind = c_uninst i_category = 'REPO_NAMESPACE' i_object = 'DEVC' i_name = lv_check_name
             i_error = abap_true
             i_info = |{ ls_check-name }: below { ls_check-package } lies { lv_kept_sub }, not known to be the | &&
                      |project's, which would be deleted with it - nothing is uninstalled. Move it out of | &&
                      |{ ls_check-package } first (SE21), then run again; where abapGit could not say who holds it, | &&
                      |just run again| ).
        lv_blocked = abap_true.
        CONTINUE.
      ENDIF.
      " objects locked in another open request: CTS would refuse the deletion object by object. Only
      " your own requests (other users' requests are an error): merged into
      " P_TRKORR first (UNINST_COLLECT, CRITICAL), the deletion follows in the next round
      DATA lt_own     TYPE string_table.
      DATA lv_foreign TYPE abap_bool.
      DATA lv_locks   TYPE string.
      tree_locks( EXPORTING i_package = ls_check-package
                  IMPORTING et_own    = lt_own
                            e_foreign = lv_foreign
                            e_way_out = DATA(lv_way_out)
                  RECEIVING r         = lv_locks ).
      IF lv_locks IS NOT INITIAL AND lv_foreign = abap_false AND p_trkorr IS NOT INITIAL.
        LOOP AT lt_own INTO DATA(lv_own).
          CHECK NOT line_exists( mt_issues[ category = 'UNINST_COLLECT' obj_name = lv_own ] ).
          add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_COLLECT' i_object = 'CORR' i_name = CONV #( lv_own )
               i_devclass = ls_check-package
               i_info = |{ ls_check-name }: { lv_locks }|
               i_action = |Merge into { p_trkorr } (SE09)| ).
        ENDLOOP.
        lv_blocked = abap_true.
      ELSEIF lv_locks IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LOCKED' i_object = 'DEVC' i_name = lv_check_name
             i_error = abap_true
             i_info = |{ ls_check-name }: { lv_locks } - { lv_way_out }| ).
        lv_blocked = abap_true.
      ENDIF.
      " packages that record into another route than P_TRKORR: CTS refuses every deletion
      DATA(lv_route) = transport_mix( ls_check-package ).
      IF lv_route IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_ROUTE' i_object = 'DEVC' i_name = lv_check_name
             i_error = abap_true
             i_info = |{ ls_check-name }: { lv_route }| ).
        lv_blocked = abap_true.
      ENDIF.
      " objects outside the project use it: after the uninstall they cannot be activated, and a new
      " installation of the project fails on them
      " with the go S_GO = UNINST_USED the usages are still read and every one is named in a warning row
      " (run log): they break after the uninstall (e.g. a foreign package using the project's classes)
      DATA(lv_used) = used_outside( i_package = ls_check-package i_all = lv_used_go ).
      IF lv_used IS NOT INITIAL AND lv_used_go = abap_true.
        add( i_prio = 1 i_kind = c_uninst i_category = 'UNINST_IGNORED' i_object = 'DEVC' i_name = lv_check_name
             i_warn = abap_true
             i_info = |{ ls_check-name }: deleted despite usage (go S_GO = UNINST_USED) - these break: { lv_used }| ).
      ELSEIF lv_used IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_USED' i_object = 'DEVC' i_name = lv_check_name
             i_error = abap_true
             i_info = |{ ls_check-name }: { lv_used }| ).
        lv_blocked = abap_true.
      ENDIF.
    ENDLOOP.
    " the rest of the root tree (Fiori and authorization content outside the repository trees) goes
    " when all repositories go: its locks in other requests block as well. The root package
    " itself stays, its own entry does not count
    IF all_selected( ) = abap_true AND package_exists( p_all ) = abap_true.
      DATA lr_repo_trees TYPE ty_devclass_range.
      LOOP AT lt_catalog INTO DATA(ls_cat_repo) WHERE package IS NOT INITIAL.
        LOOP AT subtree( ls_cat_repo-package ) INTO DATA(lv_repo_pkg).
          APPEND VALUE #( sign = 'I' option = 'EQ' low = lv_repo_pkg ) TO lr_repo_trees.
        ENDLOOP.
      ENDLOOP.
      DATA lt_root_own     TYPE string_table.
      DATA lv_root_foreign TYPE abap_bool.
      DATA lv_root_way_out TYPE string.
      DATA(lv_root_locks) = tree_locks( EXPORTING i_package = p_all it_skip = lr_repo_trees i_keep_root = abap_true
                                        IMPORTING et_own = lt_root_own e_foreign = lv_root_foreign
                                                  e_way_out = lv_root_way_out ).
      IF lv_root_locks IS NOT INITIAL AND lv_root_foreign = abap_false AND p_trkorr IS NOT INITIAL.
        LOOP AT lt_root_own INTO DATA(lv_root_own).
          CHECK NOT line_exists( mt_issues[ category = 'UNINST_COLLECT' obj_name = lv_root_own ] ).
          add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_COLLECT' i_object = 'CORR' i_name = CONV #( lv_root_own )
               i_devclass = p_all
               i_info = |Root tree (Fiori and authorization content): { lv_root_locks }|
               i_action = |Merge into { p_trkorr } (SE09)| ).
        ENDLOOP.
        lv_blocked = abap_true.
      ELSEIF lv_root_locks IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LOCKED' i_object = 'DEVC' i_name = CONV #( p_all )
             i_error = abap_true
             i_info = |Root tree (Fiori and authorization content): { lv_root_locks } - { lv_root_way_out }| ).
        lv_blocked = abap_true.
      ENDIF.
    ENDIF.
    " the root step of a whole-project uninstall deletes the packages of the root tree: one with a
    " subpackage that is not the project's could not go (and must not take it along) - stop up front
    IF lv_blocked = abap_false AND all_selected( ) = abap_true AND package_exists( p_all ) = abap_true.
      DATA(lt_root_tree) = subtree( p_all ).
      LOOP AT lt_root_tree INTO DATA(lv_tree_pkg) WHERE table_line <> p_all.
        DATA lt_children TYPE STANDARD TABLE OF devclass WITH EMPTY KEY.
        SELECT devclass FROM tdevc WHERE parentcl = @lv_tree_pkg INTO TABLE @lt_children.
        LOOP AT lt_children INTO DATA(lv_child).
          CHECK NOT line_exists( lt_root_tree[ table_line = lv_child ] ).
          CHECK foreign_namespace( lv_child ) IS NOT INITIAL OR repo_foreign( lv_child ) IS NOT INITIAL.
          DATA(lv_child_why) = COND string( WHEN foreign_namespace( lv_child ) IS NOT INITIAL
                                            THEN |received namespace { foreign_namespace( lv_child ) }|
                                            ELSE repo_foreign( lv_child ) ).
          add( i_prio = 0 i_kind = c_uninst i_category = 'REPO_NAMESPACE' i_object = 'DEVC' i_name = CONV #( lv_tree_pkg )
               i_error = abap_true
               i_info = |Below { lv_tree_pkg } lies { lv_child } ({ lv_child_why }), not known to be the project's - | &&
                        |nothing is uninstalled. Move it out of { lv_tree_pkg } first (SE21), then run again; where | &&
                        |abapGit could not say who holds it, just run again| ).
          lv_blocked = abap_true.
        ENDLOOP.
      ENDLOOP.
      " a package of the project that abapGit could not answer for is left out of the root tree: it would
      " stay while the run ends green - stop instead
      DATA(lt_named) = VALUE string_table( ( CONV string( p_fac ) ) ( CONV string( p_facnac ) )
                                           ( LINES OF VALUE string_table( FOR ls_named_pkg IN zcl_aik_descriptor=>gs-packages
                                                                          ( to_upper( ls_named_pkg-name ) ) ) ) ).
      LOOP AT lt_named INTO DATA(lv_named) WHERE table_line IS NOT INITIAL.
        CHECK package_exists( CONV devclass( lv_named ) ) = abap_true.
        " kept anyway (received namespace, held by another repository): nothing to lose
        CHECK foreign_namespace( lv_named ) IS INITIAL.
        CHECK repo_foreign( lv_named ) IS INITIAL OR repo_foreign( lv_named ) CS `abapGit could not say`.
        " the package itself or a package above it (up to the root) that abapGit could not answer for
        DATA(lv_unknown_pkg) = CONV devclass( lv_named ).
        DATA(lv_walk_pkg) = CONV devclass( lv_named ).
        DATA(lv_unknown) = abap_false.
        DO 30 TIMES.
          IF repo_foreign( lv_walk_pkg ) CS `abapGit could not say`.
            lv_unknown = abap_true.
            lv_unknown_pkg = lv_walk_pkg.
            EXIT.
          ENDIF.
          DATA lv_walk_up TYPE devclass.
          CLEAR lv_walk_up.
          SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_walk_pkg INTO @lv_walk_up.
          IF sy-subrc <> 0 OR lv_walk_up IS INITIAL OR lv_walk_up = p_all.
            EXIT.
          ENDIF.
          lv_walk_pkg = lv_walk_up.
        ENDDO.
        CHECK lv_unknown = abap_true.
        add( i_prio = 0 i_kind = c_uninst i_category = 'REPO_FOREIGN' i_object = 'DEVC' i_name = CONV #( lv_named )
             i_error = abap_true
             i_info = |{ lv_named }: { repo_foreign( lv_unknown_pkg ) } (package { lv_unknown_pkg }) - nothing is | &&
                      |uninstalled; run again when abapGit answers| ).
        lv_blocked = abap_true.
      ENDLOOP.
    ENDIF.
    IF lv_blocked = abap_true OR lv_no_request = abap_true.
      RETURN.
    ENDIF.
    LOOP AT lt_catalog INTO DATA(ls_repo).
      DATA(lv_name)       = CONV sobj_name( ls_repo-package ).
      DATA(lv_registered) = repo_registered( ls_repo-package ).
      DATA(lv_exists)     = package_exists( ls_repo-package ).
      CHECK lv_registered = abap_true OR lv_exists = abap_true.
      " held by another abapGit repository: never deleted by this project's uninstall
      DATA(lv_uninst_foreign) = repo_foreign( ls_repo-package ).
      IF lv_uninst_foreign IS NOT INITIAL.
        IF ls_repo-selected = abap_true.
          add( i_prio = 2 i_kind = c_uninst i_category = 'REPO_FOREIGN' i_object = 'DEVC' i_name = lv_name
               i_warn = abap_true
               i_info = |{ ls_repo-name }: { ls_repo-package } is { lv_uninst_foreign } - not uninstalled| ).
        ENDIF.
        CONTINUE.
      ENDIF.
      " in a namespace this system only receives (SAP's /DMO/, another vendor's): never deleted, also
      " when no other abapGit repository holds it (any more)
      DATA(lv_uninst_ns) = foreign_namespace( ls_repo-package ).
      IF lv_uninst_ns IS NOT INITIAL.
        IF ls_repo-selected = abap_true.
          add( i_prio = 2 i_kind = c_uninst i_category = 'REPO_NAMESPACE' i_object = 'DEVC' i_name = lv_name
               i_warn = abap_true
               i_info = |{ ls_repo-name }: { ls_repo-package } is in namespace { lv_uninst_ns }, which this | &&
                        |system only receives - not uninstalled (delete it in abapGit and SE80 if wanted)| ).
        ENDIF.
        CONTINUE.
      ENDIF.

      IF ls_repo-selected = abap_false.
        IF ls_repo-depends IS NOT INITIAL.
          APPEND LINES OF ls_repo-depends TO lt_waiting.
          add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_KEPT' i_object = 'DEVC' i_name = lv_name
               i_info = |{ ls_repo-name } stay installed, so { concat_lines_of( table = ls_repo-depends sep = `, ` ) } | &&
                        |stays as well (it is used)| ).
        ENDIF.
        CONTINUE.
      ENDIF.
      IF line_exists( lt_waiting[ table_line = ls_repo-name ] ).
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_WAITING' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name } waits: the repositories that use it are uninstalled first| ).
        " what it uses waits as well: a base project went before a project that still used it
        APPEND LINES OF ls_repo-depends TO lt_waiting.
        CONTINUE.
      ENDIF.
      " launchpad content (and the kit's role) first: the class that defines it goes with the purge
      DATA(lv_launchpad) = COND string( WHEN lv_exists = abap_true THEN lp_leftovers( ls_repo-package ) ).
      IF lv_launchpad IS NOT INITIAL.
        content_of( EXPORTING i_root = ls_repo-package IMPORTING es_content = DATA(ls_lp_content) ).
        DATA(lv_role_goes) = role_steps( is_content = ls_lp_content i_uninst = abap_true ).
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LP' i_object = 'DEVC' i_name = lv_name
             " the role goes with the deployer's step Basis: the plan names it
             i_info = |{ ls_repo-name }: { lv_launchpad }{ COND string( WHEN lv_role_goes = abap_true
                                          THEN role_goes_text( i_role = p_role i_request = p_rltrk i_part = xsdbool( all_selected( ) = abap_false ) ) ) } - deleted before the repository|
             i_action = 'Delete launchpad content (API)' ).
        find_deployer( c_uninst ).
        " with the deployer's step Basis the references in the local P_BCAT go in this run (UNINST_BCAT)
        DATA(lv_own_bcat) = COND string( WHEN lv_role_goes = abap_true AND bcat_shared( p_bcat ) = abap_false THEN p_bcat ).
        LOOP AT ls_lp_content-catalogs INTO DATA(ls_lp_catalog).
          DATA(lv_lp_refs) = catalog_references( i_catalog = ls_lp_catalog-id i_broken = abap_false i_without = lv_own_bcat ).
          IF lv_lp_refs IS NOT INITIAL.
            add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LP_REF' i_object = 'UIAC'
                 i_name = CONV #( ls_lp_catalog-id )
                 i_info = |Used by business catalog(s) { lv_lp_refs }: they show nothing for these apps until | &&
                          |the project is installed again (same app IDs, references work again)| ).
          ENDIF.
        ENDLOOP.
        APPEND LINES OF ls_repo-depends TO lt_waiting.
        CONTINUE.
      ENDIF.
      " scheduled jobs and application logs of the repository: before the purge, which deletes the job
      " catalogs, programs and log objects that identify them. A job that runs its code: wait
      IF lv_exists = abap_true.
        DATA(lt_tree_jobs) = tree_jobs( ls_repo-package ).
        DATA(lv_running) = REDUCE i( INIT n = 0 FOR ls_tree_job IN lt_tree_jobs
                                     WHERE ( status = 'R' OR status = 'Y' ) NEXT n = n + 1 ).
        IF lv_running > 0.
          add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_JOB_RUN' i_object = 'DEVC' i_name = lv_name
               i_warn = abap_true
               i_info = |{ ls_repo-name }: { lv_running } job(s) running its code - the uninstall of the repository | &&
                        |waits; start it again when they have ended (SM37)| ).
          APPEND LINES OF ls_repo-depends TO lt_waiting.
          CONTINUE.
        ENDIF.
        IF lt_tree_jobs IS NOT INITIAL.
          add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_JOB' i_object = 'DEVC' i_name = lv_name
               i_info = |{ ls_repo-name }: { lines( lt_tree_jobs ) } scheduled job(s) - deleted before the repository|
               i_action = 'Delete scheduled jobs' ).
          APPEND LINES OF ls_repo-depends TO lt_waiting.
          CONTINUE.
        ENDIF.
        DATA(lr_log_objects) = tree_log_objects( ls_repo-package ).
        IF lr_log_objects IS NOT INITIAL.
          SELECT COUNT(*) FROM balhdr WHERE object IN @lr_log_objects INTO @DATA(lv_logs).
          IF lv_logs > 0.
            add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_APPLOG' i_object = 'DEVC' i_name = lv_name
                 i_info = |{ ls_repo-name }: { lv_logs } application log(s) in client { sy-mandt } - | &&
                          |deleted before the repository|
                 i_action = 'Delete application logs' ).
            APPEND LINES OF ls_repo-depends TO lt_waiting.
            CONTINUE.
          ENDIF.
        ENDIF.
      ENDIF.
      DATA(lv_objects)  = COND i( WHEN lv_exists = abap_true THEN lines( release_content( ls_repo-package ) ) ).
      DATA(lv_packages) = COND i( WHEN lv_exists = abap_true THEN lines( subtree( ls_repo-package ) ) ).
      " only authorization objects left that roles still use: they stay (deleting them is refused
      " and would break the roles); the repository counts as uninstalled
      IF lv_objects > 0.
        auth_in_use( EXPORTING i_package  = ls_repo-package
                     IMPORTING et_objects = DATA(lt_auth_kept) e_users = DATA(lv_auth_users) ).
        " deletion flags of the purge are still there (a run that stopped at the kept objects):
        " UNINST_OBJ runs once more and removes them, otherwise a new installation keeps them
        DATA lr_kept_tree TYPE RANGE OF devclass.
        lr_kept_tree = VALUE #( FOR lv_kept_pkg IN subtree( ls_repo-package ) ( sign = 'I' option = 'EQ' low = lv_kept_pkg ) ).
        SELECT SINGLE @abap_true FROM tadir
          WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_kept_tree AND delflag = 'X'
          INTO @DATA(lv_kept_delflag).
        IF lt_auth_kept IS NOT INITIAL AND lv_objects <= lines( lt_auth_kept ) AND lv_kept_delflag = abap_false.
          add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_AUTH' i_object = 'DEVC' i_name = lv_name
               i_warn = abap_true
               i_info = |{ ls_repo-name }: { concat_lines_of( table = lt_auth_kept sep = `, ` ) } stay, used by | &&
                        |{ lv_auth_users } - the rest of the repository is gone| ).
          " the registration goes all the same: the kept objects are plain objects of the package, a new
          " installation registers the repository again and takes them over
          IF lv_registered = abap_true.
            add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REPO' i_object = 'DEVC' i_name = lv_name
                 i_info = |{ ls_repo-name }: only authorization objects kept for roles left, still registered in abapGit|
                 i_action = 'Unregister in abapGit' ).
          ENDIF.
          CONTINUE.
        ENDIF.
        CLEAR lv_kept_delflag.
      ENDIF.
      " inactive versions of other users: an object that exists only as such a version may survive
      IF lv_objects > 0.
        DATA(lt_inact) = inactive_objects( it_packages = subtree( ls_repo-package ) ).
        DELETE lt_inact WHERE uname = sy-uname.
        IF lt_inact IS NOT INITIAL.
          DATA(lt_inact_names) = VALUE string_table( FOR ls_inact IN lt_inact
                                                     ( |{ ls_inact-object }\|{ ls_inact-obj_name } ({ ls_inact-uname })\|| ) ).
          add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_INACT' i_object = 'DEVC' i_name = lv_name i_warn = abap_true
               i_info = |{ ls_repo-name }: { lines( lt_inact ) } object(s) with an inactive version of another user - | &&
                        |one that was never active may stay after the uninstall: { content_names( lt_inact_names ) }| ).
        ENDIF.
      ENDIF.
      IF lv_objects > 0 OR ( lv_registered = abap_true AND lv_packages > 0 ).
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_OBJ' i_object = 'DEVC' i_name = lv_name
             i_info = COND #( WHEN lv_objects > 0
                              THEN |{ ls_repo-name }: { lv_objects } object(s) in { lv_packages } package(s) - | &&
                                   |deleted with their data|
                              ELSE |{ ls_repo-name }: no objects left, { lv_packages } package(s) and the abapGit | &&
                                   |registration - removed by the purge| )
             i_action = 'Delete content (abapGit)' ).
      ELSEIF lv_packages > 0.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_PKG' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: { lv_packages } empty package(s) left|
             i_action = 'Delete packages' ).
      ELSE.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REPO' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_repo-name }: objects gone, still registered in abapGit|
             i_action = 'Unregister in abapGit' ).
      ENDIF.
      APPEND LINES OF ls_repo-depends TO lt_waiting.
    ENDLOOP.

    " rest of the root tree (Fiori and authorization content): only when no repository of the project
    " stays installed - the selected ones go, an unselected one is not installed (no package of its
    " own; a foreign one is never the project's and keeps nothing of the root content)
    CHECK all_selected( ) = abap_true.
    " ... and none still waits or is stopped (a repository that stays installed keeps the root content)
    LOOP AT mt_issues TRANSPORTING NO FIELDS
         WHERE kind = c_uninst AND ( action IS NOT INITIAL OR category = 'UNINST_WAITING'
            OR category = 'UNINST_LOCKED' OR category = 'UNINST_ROUTE' OR category = 'UNINST_JOB_RUN'
            OR category = 'UNINST_USED' ).
      RETURN.
    ENDLOOP.
    CHECK package_exists( p_all ) = abap_true.
    DATA(lv_root_objects)  = lines( release_content( p_all ) ).
    DATA(lv_root_packages) = lines( subtree( p_all ) ) - 1.
    " catalogs of the installation descriptor that are left go first (launchpad API, like UNINST_LP
    " of a repository; with P_LPBAS/P_LPUSR also the deployer's steps My user and Basis)
    DATA(lv_root_launchpad) = lp_leftovers( p_all ).
    IF lv_root_launchpad IS NOT INITIAL.
      content_of( EXPORTING i_root = p_all IMPORTING es_content = DATA(ls_root_content) ).
      DATA(lv_root_role) = role_steps( is_content = ls_root_content i_uninst = abap_true ).
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LP' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root tree: { lv_root_launchpad }{ COND string( WHEN lv_root_role = abap_true
                                        THEN role_goes_text( i_role = p_role i_request = p_rltrk i_part = abap_false ) ) } - deleted before the rest|
           i_action = 'Delete launchpad content (API)' ).
      find_deployer( c_uninst ).
      RETURN.
    ENDIF.
    " authorization objects kept for roles (UNINST_AUTH) stay with their packages
    " (deletion flags still there: UNINST_OBJ once more, it removes them)
    auth_in_use( EXPORTING i_package = p_all IMPORTING et_objects = DATA(lt_root_kept) ).
    DATA lr_root_tree TYPE RANGE OF devclass.
    lr_root_tree = VALUE #( FOR lv_root_pkg IN subtree( p_all ) WHERE ( table_line <> p_all )
                            ( sign = 'I' option = 'EQ' low = lv_root_pkg ) ).
    DATA lv_root_delflag TYPE abap_bool.
    IF lr_root_tree IS NOT INITIAL.
      SELECT SINGLE @abap_true FROM tadir
        WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @lr_root_tree AND delflag = 'X'
        INTO @lv_root_delflag.
    ENDIF.
    IF lt_root_kept IS NOT INITIAL AND lv_root_objects <= lines( lt_root_kept ).
      CHECK lv_root_delflag = abap_true.
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_OBJ' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root tree: only authorization objects kept for roles left - deletion flags of the request removed|
           i_action = 'Delete content (abapGit)' ).
      RETURN.
    ENDIF.
    IF lv_root_objects > 0.
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_OBJ' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root tree: { lv_root_objects } object(s) in packages of the descriptor outside the repositories | &&
                    |(Fiori and authorization content) - other packages below the root stay|
           i_action = 'Delete content (abapGit)' ).
    ELSEIF lv_root_packages > 0.
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_PKG' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = |Root tree: { lv_root_packages } empty package(s) left (the root package stays)|
           i_action = 'Delete packages' ).
    ENDIF.
  ENDMETHOD.


  METHOD find_references.
    " another project with its own installation descriptor (a cross association - the
    " target has its own descriptor): installed or updated by its own run of the kit, below the root
    " it is installed in (else P_ALL), as a child run in the run log. Its test run says whether
    " anything is to do; an uninstall of this project never touches it
    DATA lr_names TYPE RANGE OF string.
    LOOP AT s_repo INTO DATA(ls_name) WHERE low IS NOT INITIAL.
      APPEND VALUE #( sign = 'I' option = ls_name-option low = to_upper( ls_name-low ) ) TO lr_names.
    ENDLOOP.
    LOOP AT zcl_aik_descriptor=>gs-references INTO DATA(ls_ref).
      DATA(lv_upper) = to_upper( condense( ls_ref-name ) ).
      CHECK ls_ref-optional = abap_false OR ( lr_names IS NOT INITIAL AND lv_upper IN lr_names ).
      DATA(lv_name) = CONV sobj_name( lv_upper ).
      DATA(lv_root) = reference_root( ls_ref ).
      " this run's state of the reference: DONE (installed in this run) or TEST (its test run)
      DATA(lv_state) = ``.
      DATA(lv_status) = ``.
      DATA(lv_text) = ``.
      LOOP AT mt_ref INTO DATA(lv_cached).
        SPLIT lv_cached AT '|' INTO DATA(lv_cached_name) DATA(lv_cached_state) DATA(lv_cached_status) DATA(lv_cached_text).
        IF lv_cached_name = lv_upper.
          lv_state  = lv_cached_state.
          lv_status = lv_cached_status.
          lv_text   = lv_cached_text.
        ENDIF.
      ENDLOOP.
      IF lv_state = `DONE`.
        add( i_prio = 2 i_kind = c_install i_category = 'REF_PROJECT' i_object = 'DEVC' i_name = lv_name
             i_ok = xsdbool( lv_status <> c_red ) i_error = xsdbool( lv_status = c_red )
             i_info = |{ ls_ref-name }: installed by its own run below { lv_root } - { lv_text }| ).
        CONTINUE.
      ENDIF.
      IF lv_state IS INITIAL.
        DATA(lv_result) = reference_run( is_ref = ls_ref i_root = lv_root i_test = abap_true ).
        SPLIT lv_result AT '|' INTO lv_status lv_text.
        APPEND |{ lv_upper }\|TEST\|{ lv_status }\|{ lv_text }| TO mt_ref.
      ENDIF.
      IF lv_status = c_green.
        add( i_prio = 2 i_kind = c_install i_category = 'REF_PROJECT' i_object = 'DEVC' i_name = lv_name
             i_ok = abap_true
             i_info = |{ ls_ref-name } ({ ls_ref-url }, root { lv_root }): up to date - its test run: { lv_text }| ).
      ELSE.
        add( i_prio = 2 i_kind = c_install i_category = 'REF_PROJECT' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_ref-name } ({ ls_ref-url }, root { lv_root }): its test run: { lv_text }|
             i_action = 'Run the kit for it' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_reference_uninstall.
    " option P_UNREF: the projects the descriptor references go with this one - after it, each by its own
    " run of the kit (UNINST_REF), and only when no other installed project names it
    CHECK p_unref = abap_true AND zcl_aik_descriptor=>gs-references IS NOT INITIAL.
    CHECK NOT line_exists( mt_issues[ prio = 0 ] ).
    IF all_selected( ) = abap_false.
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REFKEPT' i_object = 'DEVC' i_name = CONV #( p_all )
           i_info = `References stay: they are uninstalled only with the whole project (all repositories selected)` ).
      RETURN.
    ENDIF.
    " this project first: while one of its steps is open or stopped, the references are only planned
    DATA(lv_project_open) = abap_false.
    LOOP AT mt_issues TRANSPORTING NO FIELDS
         WHERE kind = c_uninst AND category <> 'UNINST_REF' AND category <> 'UNINST_REFKEPT'
           AND ( action IS NOT INITIAL OR category = 'UNINST_WAITING' OR category = 'UNINST_LOCKED'
              OR category = 'UNINST_ROUTE' OR category = 'UNINST_JOB_RUN' OR category = 'UNINST_USED' ).
      lv_project_open = abap_true.
      EXIT.
    ENDLOOP.
    LOOP AT zcl_aik_descriptor=>gs-references INTO DATA(ls_ref).
      DATA(lv_name) = CONV sobj_name( to_upper( condense( ls_ref-name ) ) ).
      " installed: a repository package of its descriptor exists outside a namespace this system only
      " receives (SAP's /DMO/ in a reference proves nothing - the safe side: not taken along)
      zcl_aik_descriptor=>read( EXPORTING i_url = ls_ref-url i_json = `` i_branch = branch_for( ls_ref-url )
                                IMPORTING es = DATA(ls_desc) ).
      DATA(lv_installed) = abap_false.
      LOOP AT ls_desc-repositories INTO DATA(ls_ref_repo) WHERE package IS NOT INITIAL.
        DATA(lv_ref_pkg) = CONV devclass( to_upper( condense( ls_ref_repo-package ) ) ).
        IF package_exists( lv_ref_pkg ) = abap_true AND foreign_namespace( lv_ref_pkg ) IS INITIAL.
          lv_installed = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
      CHECK lv_installed = abap_true.
      " a project that says it is not uninstalled with the kit stays (its own run would stop: NO_UNINSTALL)
      IF ls_desc-uninstallable = abap_false.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REFKEPT' i_object = 'DEVC' i_name = lv_name
             i_warn = abap_true
             i_info = |{ ls_ref-name } ({ ls_ref-url }) stays installed: its descriptor says uninstallable false| ).
        CONTINUE.
      ENDIF.
      " its own run checks S_DEVELOP on its root: checked here before anything is deleted, so a missing
      " authorization keeps the reference instead of stopping after this project is gone
      DATA(lv_ref_root) = reference_root( ls_ref ).
      IF developer_allowed( lv_ref_root ) = abap_false.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REFKEPT' i_object = 'DEVC' i_name = lv_name
             i_warn = abap_true
             i_info = |{ ls_ref-name } ({ ls_ref-url }) stays installed: no authorization S_DEVELOP (DEVC, ACTVT 02) | &&
                      |for its root package { lv_ref_root }| ).
        CONTINUE.
      ENDIF.
      DATA(lv_users) = reference_users( ls_ref-url ).
      IF lv_users IS NOT INITIAL.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REFKEPT' i_object = 'DEVC' i_name = lv_name
             i_warn = abap_true
             i_info = |{ ls_ref-name } ({ ls_ref-url }) stays installed: used by { lv_users }| ).
      ELSEIF lv_project_open = abap_true.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REF' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_ref-name } ({ ls_ref-url }, root { reference_root( ls_ref ) }): uninstalled by its own | &&
                      |run after this project is gone (no other installed project uses it)| ).
      ELSE.
        add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_REF' i_object = 'DEVC' i_name = lv_name
             i_info = |{ ls_ref-name } ({ ls_ref-url }, root { reference_root( ls_ref ) }): no other installed | &&
                      |project uses it - uninstalled by its own run|
             i_action = 'Uninstall it (own run of the kit)' ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD reference_users.
    " the installed projects other than this one and I_URL whose descriptor names I_URL in its repositories
    " or references. Installed: listed in the run log and a repository package of its descriptor exists
    " (also a project an uninstall removed only in part)
    DATA(lv_key)  = replace( val = to_lower( condense( CONV string( i_url ) ) ) pcre = `(\.git)?/?$` with = `` ).
    DATA(lv_self) = replace( val = to_lower( condense( CONV string( p_url ) ) ) pcre = `(\.git)?/?$` with = `` ).
    DATA lt_users TYPE string_table.
    LOOP AT zcl_aik_run_log=>installed_projects( ) INTO DATA(ls_project).
      DATA(lv_project) = replace( val = to_lower( condense( CONV string( ls_project-repo_url ) ) )
                                  pcre = `(\.git)?/?$` with = `` ).
      CHECK lv_project <> lv_key AND lv_project <> lv_self.
      zcl_aik_descriptor=>read( EXPORTING i_url    = ls_project-repo_url i_json = ``
                                          i_branch = COND #( WHEN ls_project-branch IS INITIAL THEN `main`
                                                             ELSE CONV string( ls_project-branch ) )
                                IMPORTING es = DATA(ls_desc) e_error = DATA(lv_error) ).
      " a descriptor that cannot be read may name it: the reference stays (never removed on a guess)
      " (as long as the project is in the installed projects: only a clean uninstall takes it off)
      DATA(lv_named) = xsdbool( lv_error IS NOT INITIAL ).
      IF lv_error IS INITIAL.
        DATA(lv_project_installed) = abap_false.
        LOOP AT ls_desc-repositories INTO DATA(ls_own) WHERE package IS NOT INITIAL.
          IF package_exists( CONV devclass( to_upper( condense( ls_own-package ) ) ) ) = abap_true.
            lv_project_installed = abap_true.
            EXIT.
          ENDIF.
        ENDLOOP.
        IF lv_project_installed = abap_false.
          CLEAR: ls_desc, lv_error.
          CONTINUE.
        ENDIF.
      ENDIF.
      LOOP AT ls_desc-repositories INTO DATA(ls_repo).
        IF replace( val = to_lower( condense( ls_repo-url ) ) pcre = `(\.git)?/?$` with = `` ) = lv_key.
          lv_named = abap_true.
        ENDIF.
      ENDLOOP.
      LOOP AT ls_desc-references INTO DATA(ls_ref).
        IF replace( val = to_lower( condense( ls_ref-url ) ) pcre = `(\.git)?/?$` with = `` ) = lv_key.
          lv_named = abap_true.
        ENDIF.
      ENDLOOP.
      IF lv_named = abap_true.
        APPEND |{ condense( CONV string( ls_project-repo_url ) ) }{ COND string( WHEN lv_error IS NOT INITIAL
                 THEN ` (its descriptor could not be read)` ) }| TO lt_users.
      ENDIF.
      CLEAR: ls_desc, lv_error.
    ENDLOOP.
    r = concat_lines_of( table = lt_users sep = `, ` ).
  ENDMETHOD.


  METHOD reference_root.
    " where the referenced project is installed: the parent of its first installed repository
    " package (its descriptor, read without changing this run's); not installed: P_ALL
    r = p_all.
    zcl_aik_descriptor=>read( EXPORTING i_url = is_ref-url i_json = `` i_branch = branch_for( is_ref-url )
                              IMPORTING es = DATA(ls_desc) ).
    LOOP AT ls_desc-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      DATA(lv_package) = CONV devclass( to_upper( condense( ls_repo-package ) ) ).
      DATA(lv_parent) = above_project( i_package = lv_package is_desc = ls_desc ).
      IF lv_parent IS NOT INITIAL.
        r = lv_parent.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD above_project.
    " a repository package may sit below a package of packages[] (the docs allow it): its parent is
    " then no root (ROOT_IN_DESC) - climb on until the first package the descriptor does not name
    DATA lt_own TYPE SORTED TABLE OF devclass WITH UNIQUE KEY table_line.
    LOOP AT is_desc-packages INTO DATA(ls_pkg) WHERE name IS NOT INITIAL.
      INSERT CONV devclass( to_upper( condense( ls_pkg-name ) ) ) INTO TABLE lt_own.
    ENDLOOP.
    LOOP AT is_desc-repositories INTO DATA(ls_repo) WHERE package IS NOT INITIAL.
      INSERT CONV devclass( to_upper( condense( ls_repo-package ) ) ) INTO TABLE lt_own.
    ENDLOOP.
    INSERT CONV devclass( to_upper( is_desc-fiori_auth_content-abap_cloud ) ) INTO TABLE lt_own.
    INSERT CONV devclass( to_upper( is_desc-fiori_auth_content-standard_abap ) ) INTO TABLE lt_own.
    " the whole chain up: the root is the parent of the topmost own package (an unlisted package between
    " two own ones, e.g. a subpackage of another repository, is part of the project too)
    DATA lt_chain TYPE STANDARD TABLE OF devclass WITH EMPTY KEY.
    DATA(lv_package) = i_package.
    DATA(lv_top) = 0.
    DO 30 TIMES.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_package INTO @DATA(lv_parent).
      IF sy-subrc <> 0 OR lv_parent IS INITIAL OR line_exists( lt_chain[ table_line = lv_parent ] ).
        EXIT.
      ENDIF.
      APPEND lv_parent TO lt_chain.
      IF line_exists( lt_own[ table_line = lv_parent ] ).
        lv_top = lines( lt_chain ).
      ENDIF.
      lv_package = lv_parent.
    ENDDO.
    IF lines( lt_chain ) > lv_top.
      r = lt_chain[ lv_top + 1 ].
    ENDIF.
  ENDMETHOD.


  METHOD reference_run.
    " the kit for the other project, without dialog, as a child of this run (P_PARENT); a real run
    " runs all its steps, the critical ones too (the go is this step's, REF_PROJECT is CRITICAL)
    DATA lt_issues TYPE tt_issue.
    DATA(lv_url)    = CONV string( is_ref-url ).
    DATA(lv_test)   = i_test.
    DATA(lv_full)   = xsdbool( i_test = abap_false ).
    DATA(lv_parent) = mv_run_id.
    " the branch the other project is installed from: P_BRANCH where it has it, else references[].branch -
    " the child run alone would not know that one. No branch named: the child gets P_BRANCH as it is and
    " decides per repository, so that its installed repositories stay on their branches as well
    DATA(lv_branch) = COND string( WHEN branch_named( lv_url ) IS INITIAL THEN condense( CONV string( p_branch ) )
                                   ELSE branch_for( lv_url ) ).
    lv_branch = COND #( WHEN lv_branch = `main` THEN `` ELSE lv_branch ).
    " reference cycle (A references B references A, or a project itself): the projects of the parent
    " runs travel in ABAP memory (shared by SUBMIT AND RETURN); a URL already in the chain would start
    " the same chain again, without end
    DATA lt_chain TYPE string_table.
    IMPORT chain = lt_chain FROM MEMORY ID 'ZAIK_REF_CHAIN'.
    IF lt_chain IS INITIAL.
      lt_chain = VALUE #( ( to_lower( condense( CONV string( p_url ) ) ) ) ).
    ENDIF.
    IF line_exists( lt_chain[ table_line = to_lower( condense( lv_url ) ) ] ).
      r = |{ c_red }\|not run - { lv_url } is already installed higher up in this chain of references | &&
          |(reference cycle); remove the reference from one of the descriptors|.
      RETURN.
    ENDIF.
    DATA(lt_parent_chain) = lt_chain.
    APPEND to_lower( condense( lv_url ) ) TO lt_chain.
    EXPORT chain = lt_chain TO MEMORY ID 'ZAIK_REF_CHAIN'.
    FREE MEMORY ID c_memory.
    " an installation runs at the Fiori level Developer; an uninstall (UNINST_REF) at this run's level,
    " so the referenced project's role goes as well, and with this run's option for its own references
    DATA(lv_inst)  = xsdbool( i_uninst = abap_false ).
    DATA(lv_lpdev) = COND abap_bool( WHEN i_uninst = abap_true THEN p_lpdev ELSE abap_true ).
    DATA(lv_lpbas) = COND abap_bool( WHEN i_uninst = abap_true THEN p_lpbas ELSE abap_false ).
    DATA(lv_lpusr) = COND abap_bool( WHEN i_uninst = abap_true THEN p_lpusr ELSE abap_false ).
    DATA(lv_rltrk) = COND trkorr( WHEN i_uninst = abap_true THEN p_rltrk ).
    DATA(lv_unref) = COND abap_bool( WHEN i_uninst = abap_true THEN p_unref ).
    SUBMIT (c_kit) WITH p_url    = lv_url
                   WITH p_all    = i_root
                   WITH p_trkorr = p_trkorr
                   WITH p_gitdst = p_gitdst
                   WITH p_branch = lv_branch
                   WITH p_inst   = lv_inst
                   WITH p_uninst = i_uninst
                   WITH p_unref  = lv_unref
                   WITH p_lpdev  = lv_lpdev
                   WITH p_lpbas  = lv_lpbas
                   WITH p_lpusr  = lv_lpusr
                   WITH p_rltrk  = lv_rltrk
                   WITH p_test   = lv_test
                   WITH p_init   = p_init
                   WITH p_safe   = abap_false
                   WITH p_full   = lv_full
                   WITH p_nodisp = abap_true
                   WITH p_parent = lv_parent
                   WITH p_kitchk = abap_false
                   WITH p_kitupd = abap_false
                   AND RETURN.
    " the chain as before this child: the next reference of this run starts from it
    IF lines( lt_parent_chain ) = 1.
      FREE MEMORY ID 'ZAIK_REF_CHAIN'.
    ELSE.
      EXPORT chain = lt_parent_chain TO MEMORY ID 'ZAIK_REF_CHAIN'.
    ENDIF.
    IMPORT issues = lt_issues FROM MEMORY ID c_memory.
    FREE MEMORY ID c_memory.
    DATA(ls_summary) = VALUE ty_issue( lt_issues[ category = 'SUMMARY' ] OPTIONAL ).
    IF ls_summary IS INITIAL.
      r = |{ c_red }\|no result - the kit run for { lv_url } did not finish (ST22, run log ZAIK_RUN)|.
      RETURN.
    ENDIF.
    r = |{ ls_summary-status }\|{ replace( val = condense( CONV string( ls_summary-info ) ) sub = `|` with = `/` occ = 0 ) }|.
  ENDMETHOD.


  METHOD install_reference.
    DATA ls_ref TYPE zcl_aik_descriptor=>ty_reference.
    LOOP AT zcl_aik_descriptor=>gs-references INTO DATA(ls_candidate).
      IF CONV sobj_name( to_upper( condense( ls_candidate-name ) ) ) = i_name.
        ls_ref = ls_candidate.
      ENDIF.
    ENDLOOP.
    IF ls_ref IS INITIAL.
      r = fail( |ERROR: reference { i_name } not in the installation descriptor| ).
      RETURN.
    ENDIF.
    DATA(lv_root) = reference_root( ls_ref ).
    IF i_test = abap_true.
      r = |Run of the kit for { ls_ref-url } below { lv_root }, all { COND string( WHEN i_uninst = abap_true
                                                                  THEN `uninstall ` ) }steps (a child run in the run log)|.
      RETURN.
    ENDIF.
    DATA(lv_result) = reference_run( is_ref = ls_ref i_root = lv_root i_test = abap_false i_uninst = i_uninst ).
    SPLIT lv_result AT '|' INTO DATA(lv_status) DATA(lv_text).
    DATA(lv_upper) = to_upper( condense( ls_ref-name ) ).
    DELETE mt_ref WHERE table_line CP |{ lv_upper }\|*|.
    APPEND |{ lv_upper }\|DONE\|{ lv_status }\|{ lv_text }| TO mt_ref.
    IF lv_status = c_red.
      r = fail( |ERROR: { ls_ref-name } - { lv_text }| ).
      RETURN.
    ENDIF.
    r = |{ ls_ref-name }: { lv_text }|.
  ENDMETHOD.


  METHOD root_own_kind.
    " which package of the installation descriptor the root P_ALL is or lies below (empty: none)
    CHECK p_all IS NOT INITIAL.
    DATA(lv_at) = p_all.
    DO 30 TIMES.
      DATA(lv_kind) = ``.
      LOOP AT zcl_aik_descriptor=>gs-packages INTO DATA(ls_own_pkg) WHERE name IS NOT INITIAL.
        IF to_upper( condense( ls_own_pkg-name ) ) = lv_at.
          lv_kind = `packages`.
        ENDIF.
      ENDLOOP.
      LOOP AT zcl_aik_descriptor=>gs-repositories INTO DATA(ls_own_repo) WHERE package IS NOT INITIAL.
        IF to_upper( condense( ls_own_repo-package ) ) = lv_at.
          lv_kind = |repository { ls_own_repo-name }|.
        ENDIF.
      ENDLOOP.
      IF zcl_aik_descriptor=>gs-fiori_auth_content-abap_cloud = lv_at
         OR zcl_aik_descriptor=>gs-fiori_auth_content-standard_abap = lv_at.
        lv_kind = `fioriAuthContent`.
      ENDIF.
      " the packages for Fiori and authorization content of this run (a SUBMIT may set other ones): named
      " as the parameter, so the row can tell a right parameter (change the root) from a wrong one
      IF lv_kind IS NOT INITIAL.
        " a descriptor package (also the default of P_FAC/P_FACNAC): the root is to change
      ELSEIF p_fac IS NOT INITIAL AND p_fac = lv_at.
        lv_kind = `P_FAC`.
      ELSEIF p_facnac IS NOT INITIAL AND p_facnac = lv_at.
        lv_kind = `P_FACNAC`.
      ENDIF.
      IF lv_kind IS NOT INITIAL.
        " a run parameter is returned bare (the rows compare it exactly and name the parameter)
        r = COND #( WHEN lv_at = p_all OR lv_kind = `P_FAC` OR lv_kind = `P_FACNAC` THEN lv_kind
                    ELSE |below { lv_at }, { lv_kind }| ).
        RETURN.
      ENDIF.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_at INTO @DATA(lv_up).
      IF sy-subrc <> 0 OR lv_up IS INITIAL.
        RETURN.
      ENDIF.
      lv_at = lv_up.
      CLEAR lv_up.
    ENDDO.
  ENDMETHOD.


  METHOD check_root_foreign.
    " an installation puts the project's packages below the root: a root that abapGit holds for another
    " repository would take them into that repository (its next pull or uninstall would treat them as its
    " own) - the installation stops before any change. Only the root's own registration counts: a root in a
    " received namespace (a vendor's own, or a reference below its parent's root) is fine, and an uninstall
    " removes only the project's own packages wherever its root lies
    CHECK p_uninst = abap_false AND p_all IS NOT INITIAL.
    DATA(lv_root_why) = repo_foreign( p_all ).
    CHECK lv_root_why IS NOT INITIAL.
    add( i_prio = 0 i_kind = c_struct i_category = 'REPO_FOREIGN' i_object = 'DEVC' i_name = CONV #( p_all )
         i_error = abap_true
         " remedy first: the run log keeps 255 characters
         i_info = |Nothing changed: if the abapGit registration of root { p_all } is not needed, remove it | &&
                  |(Remove, not Uninstall); a new installation can also choose another root (P_ALL); if abapGit | &&
                  |could not answer, run again. Root { p_all } is { lv_root_why }| ).
  ENDMETHOD.


  METHOD foreign_above.
    DATA(lv_at) = CONV devclass( to_upper( condense( CONV string( i_package ) ) ) ).
    DO 30 TIMES.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_at INTO @DATA(lv_up).
      IF sy-subrc <> 0 OR lv_up IS INITIAL OR lv_up = p_all.
        RETURN.
      ENDIF.
      IF repo_foreign( lv_up ) IS NOT INITIAL OR foreign_namespace( lv_up ) IS NOT INITIAL.
        r = abap_true.
        RETURN.
      ENDIF.
      lv_at = lv_up.
    ENDDO.
  ENDMETHOD.


  METHOD foreign_namespace.
    " a vendor's own project lives in its namespace (its entry repository's package): that one is the
    " project's; any other received namespace (TRNSPACE role C) belongs to someone else
    DATA(lv_package) = to_upper( condense( CONV string( i_package ) ) ).
    FIND PCRE `^(/[^/]+/)` IN lv_package SUBMATCHES DATA(lv_namespace).
    CHECK sy-subrc = 0.
    SELECT SINGLE role FROM trnspace WHERE namespace = @lv_namespace INTO @DATA(lv_role).
    CHECK sy-subrc = 0.
    r = namespace_verdict( i_package = lv_package i_role = lv_role i_entry_url = p_url
                           it_own = zcl_aik_descriptor=>gs-repositories ).
  ENDMETHOD.


  METHOD namespace_verdict.
    DATA(lv_package) = to_upper( condense( CONV string( i_package ) ) ).
    FIND PCRE `^(/[^/]+/)` IN lv_package SUBMATCHES DATA(lv_namespace).
    CHECK sy-subrc = 0 AND i_role = 'C'.
    DATA(lv_entry) = replace( val = to_lower( condense( CONV string( i_entry_url ) ) ) pcre = `(\.git)?/?$` with = `` ).
    LOOP AT it_own INTO DATA(ls_entry).
      CHECK replace( val = to_lower( condense( ls_entry-url ) ) pcre = `(\.git)?/?$` with = `` ) = lv_entry.
      IF to_upper( condense( ls_entry-package ) ) CP |{ lv_namespace }*|.
        RETURN.
      ENDIF.
    ENDLOOP.
    r = lv_namespace.
  ENDMETHOD.


  METHOD repo_foreign.
    " a package another abapGit repository holds is not the project's: never pulled, registered a
    " second time, moved or deleted by the kit (/DMO on a trial system: SAP's
    " own registration, or an offline ZIP import). The same repository under another owner name
    " (GitHub forwards a moved repository, e.g. SAP -> SAP-samples) is foreign too: someone else
    " registered it, the kit never takes it over
    DATA(lv_package) = to_upper( condense( CONV string( i_package ) ) ).
    LOOP AT mt_foreign INTO DATA(lv_cached).
      SPLIT lv_cached AT '|' INTO DATA(lv_cached_pkg) DATA(lv_cached_reason).
      IF lv_cached_pkg = lv_package.
        r = lv_cached_reason.
        RETURN.
      ENDIF.
    ENDLOOP.
    " every package is asked, not only repository packages: a "packages" entry, the Fiori and
    " authorization content package or a subpackage that abapGit holds for any repository is someone
    " else's (no repository of the descriptor has it as its package)
    READ TABLE zcl_aik_descriptor=>gs-repositories INTO DATA(ls_desc_repo) WITH KEY package = lv_package.
    IF sy-subrc <> 0.
      CLEAR ls_desc_repo.
    ENDIF.
    DATA(lv_pool) = git_pool( ).
    IF lv_pool IS NOT INITIAL.
      DATA lv_found  TYPE abap_bool.
      DATA lv_url    TYPE string.
      DATA lv_branch TYPE string.
      DATA lv_error  TYPE string.
      DATA(lv_devclass) = CONV devclass( lv_package ).
      git( )->repo_info(
        EXPORTING i_package = lv_devclass
        CHANGING  c_found = lv_found c_url = lv_url c_branch = lv_branch c_error = lv_error ).
      IF lv_found = abap_true.
        DATA(lv_have) = replace( val = to_lower( lv_url ) pcre = `(\.git)?/?$` with = `` ).
        DATA(lv_want) = replace( val = to_lower( ls_desc_repo-url ) pcre = `(\.git)?/?$` with = `` ).
        " no repository of the descriptor for this package: any registration is foreign
        IF lv_want IS INITIAL.
          lv_want = `-`.
        ENDIF.
        " the same repository under another owner (GitHub forwards SAP -> SAP-samples) is a registration
        " someone else made - e.g. SAP's own /DMO on a trial: left as it is, never taken over or moved
        " (SAP repositories on trial systems hold only the backend part; no takeover of SAP content)
        IF lv_have <> lv_want.
          r = COND #( WHEN replace( val = lv_have pcre = `^.*/` with = `` ) = replace( val = lv_want pcre = `^.*/` with = `` )
                      THEN |registered in abapGit for { lv_url } (the same repository under another owner: | &&
                           |installed by someone else)|
                      ELSE |registered in abapGit for { lv_url }| ).
        ENDIF.
      ELSEIF lv_error IS INITIAL.
        git( )->repo_offline(
          EXPORTING i_package = lv_devclass
          CHANGING  c_found = lv_found c_error = lv_error ).
        IF lv_found = abap_true.
          r = `registered in abapGit as an offline repository (ZIP import)`.
        ENDIF.
      ENDIF.
      " abapGit could not answer: not the project's for this run (never deleted on a guess); cached, so every
      " step of the run (blocker check, uninstall loop, run log) sees the same answer
      IF r IS INITIAL AND lv_error IS NOT INITIAL.
        r = |not known to be the project's - abapGit could not say who holds it ({ lv_error })|.
      ENDIF.
    ENDIF.
    APPEND |{ lv_package }\|{ r }| TO mt_foreign.
  ENDMETHOD.


  METHOD github_error.
    " GitHub's chain ends at ISRG Root X1 (Let's Encrypt, checked 2026-12-28)
    r = COND #( WHEN i_error CS `CERT_UNTRUSTED`
                  THEN |the system does not trust GitHub's certificate - STRUST, SSL client (Anonymous): import | &&
                       |ISRG Root X1. { i_error }|
                ELSE i_error ).
  ENDMETHOD.


  METHOD ddic_error.
    DATA lt_lines TYPE string_table.
    SELECT protname FROM ddprh
      WHERE protname LIKE 'ABAPGIT%' AND as4user = @sy-uname
        AND ( as4date > @i_date OR ( as4date = @i_date AND as4time >= @i_time ) )
      ORDER BY as4date, as4time
      INTO TABLE @DATA(lt_logs).
    LOOP AT lt_logs INTO DATA(ls_log).
      SELECT line FROM ddprs WHERE protname = @ls_log-protname ORDER BY ddposition INTO TABLE @DATA(lt_db).
      lt_lines = VALUE #( FOR ls_db IN lt_db ( CONV string( ls_db-line ) ) ).
      r = ddic_error_text( lt_lines ).
      IF r IS NOT INITIAL.
        r = |{ r } (dictionary log { ls_log-protname })|.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD ddic_error_text.
    " a line starts with level, severity, language and message: `3EEDT205 text`, with a long message class
    " `A3EEDD_ABAP_LANG_VERS 013 text`. An X behind the number opens a new object (`3 EDT012XActivate table "T"`)
    DATA lv_heading TYPE string.
    DATA lv_more    TYPE i.
    LOOP AT it_lines INTO DATA(lv_line).
      FIND PCRE `(?-x)^(?:\d(.).\S\S\d{3}|A\d(.).\S+ \d{3})(.)(.*)$` IN lv_line
           SUBMATCHES DATA(lv_short) DATA(lv_long) DATA(lv_flag) DATA(lv_text).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      IF lv_short = `E` OR lv_short = `A` OR lv_long = `E` OR lv_long = `A`.
        IF r IS INITIAL.
          r = |{ COND string( WHEN lv_heading IS NOT INITIAL THEN |{ lv_heading }: | ) }{ condense( lv_text ) }|.
        ELSE.
          lv_more += 1.
        ENDIF.
      ELSEIF lv_flag = `X`.
        " lines of asterisks separate the phases
        lv_heading = COND #( WHEN lv_text CS `***` THEN `` ELSE condense( lv_text ) ).
      ENDIF.
    ENDLOOP.
    r = replace( val = r sub = `"` with = `` occ = 0 ).
    IF lv_more > 0.
      r = |{ r } - and { lv_more } more error(s)|.
    ENDIF.
  ENDMETHOD.


  METHOD no_descriptor_text.
    " an untrusted certificate says nothing about a private repository: a destination does not help
    r = COND #( WHEN i_error CS `CERT_UNTRUSTED` THEN github_error( i_error )
                WHEN i_ask = abap_true
                  THEN |Private repository? Enter the SM59 destination (P_GITDST, F1) - { i_error }|
                ELSE i_error ).
  ENDMETHOD.


  METHOD clears_gw_cache.
    r = xsdbool( i_category = 'REPO_PULL' OR i_category = 'REPO_TAKEOVER' OR i_category = 'UNINST_OBJ'
              OR i_category = 'UNINST_REF' OR i_category = 'REPO_MISSING' OR i_category = 'REPO_BRANCH' ).
  ENDMETHOD.


  METHOD clears_lp_cache.
    r = xsdbool( i_category = 'LP_CATALOG' OR i_category = 'LP_APP' OR i_category = 'ROLE_UPDATE'
              OR i_category = 'BCAT_UPDATE' OR i_category = 'USER_ASSIGN' OR i_category = 'UNINST_LP' ).
  ENDMETHOD.


  METHOD first_names.
    LOOP AT it_names INTO DATA(lv_name) TO 3.
      r = |{ r }{ COND string( WHEN sy-tabix > 1 THEN `, ` ) }{ lv_name }|.
    ENDLOOP.
    IF lines( it_names ) > 3.
      r = |{ r } and { lines( it_names ) - 3 } more|.
    ENDIF.
  ENDMETHOD.


  METHOD not_compared.
    r = COND #( WHEN i_count = 1 THEN `1 repository not compared with GitHub`
                WHEN i_count > 1 THEN |{ i_count } repositories not compared with GitHub| ).
  ENDMETHOD.


  METHOD login_error.
    r = xsdbool( matches( val = to_lower( i_error ) pcre = `(?s).*(\b40[134]\b|unauthori[sz]ed|credential|password).*` ) ).
  ENDMETHOD.


  METHOD repo_elsewhere.
    DATA lt_packages TYPE string_table.
    DATA(lv_pool) = git_pool( ).
    CHECK lv_pool IS NOT INITIAL AND is_repo-url IS NOT INITIAL.
    DATA(lv_url) = git_url( is_repo-url ).
    DATA(lv_package) = CONV devclass( is_repo-package ).
    git( )->repo_url_packages(
      EXPORTING i_url = lv_url i_package = lv_package
      CHANGING  ct_packages = lt_packages ).
    r = concat_lines_of( table = lt_packages sep = `, ` ).
  ENDMETHOD.


  METHOD repo_registered.
    DATA lv_found  TYPE abap_bool.
    DATA lv_url    TYPE string.
    DATA lv_branch TYPE string.
    DATA lv_error  TYPE string.
    DATA(lv_pool) = git_pool( ).
    CHECK lv_pool IS NOT INITIAL.
    git( )->repo_info(
      EXPORTING i_package = i_package
      CHANGING  c_found = lv_found c_url = lv_url c_branch = lv_branch c_error = lv_error ).
    r = lv_found.
  ENDMETHOD.


  METHOD purge_repo.
    " abapGit purge: all objects of the repository (sorted by dependencies) incl. its packages,
    " then the registration. What is left (an object that needs another one gone first) is
    " deleted with the kit's own passes; without registration (or the root tree) only the latter
    DATA lt_messages TYPE string_table.
    DATA(lv_package)    = CONV devclass( i_name ).
    " the root package is never purged with abapGit: a registration there is another repository's
    " (the root is never a package of the project), and its purge would delete that whole repository
    " (a root that is one of the project's packages stops the uninstall before: ROOT_IN_DESC)
    DATA(lv_registered) = xsdbool( lv_package <> p_all AND repo_registered( lv_package ) = abap_true ).
    DATA(lv_before)     = lines( release_content( lv_package ) ).
    IF i_test = abap_true.
      r = |{ COND string( WHEN lv_registered = abap_true THEN `abapGit purge` ELSE `abapGit delete` ) } | &&
          |of { lv_before } object(s){ COND string( WHEN lv_registered = abap_true THEN ` and their packages`
                                                    ELSE ` (the empty packages go afterwards)` ) }| &&
          COND string( WHEN p_trkorr IS NOT INITIAL THEN |, request { p_trkorr }| ).
      RETURN.
    ENDIF.

    DATA(lv_pool)  = git_pool( ).
    DATA(lv_error) = ``.
    DATA lr_tree TYPE RANGE OF devclass.
    " the root package's own entries are not the project's (only its packages are)
    lr_tree = VALUE #( FOR lv_tree IN subtree( lv_package ) WHERE ( table_line <> p_all )
                       ( sign = 'I' option = 'EQ' low = lv_tree ) ).
    " directory entries whose object is already gone (a run that stopped halfway) go first: abapGit
    " cannot delete them and stops the run (WAPA: ASSERT after CL_O2_API_APPLICATION=>LOAD)
    " worklist entries of the repository, read while the directory still ties them to it
    DATA(lt_work) = inactive_objects( it_packages = subtree( lv_package ) ).
    APPEND LINES OF inactive_objects( i_stale = abap_true it_packages = subtree( lv_package ) ) TO lt_work.
    remove_ghosts( lv_package ).
    IF lv_registered = abap_true.
      git( )->repo_purge(
        EXPORTING i_package = lv_package i_trkorr = p_trkorr
        CHANGING  ct_messages = lt_messages c_error = lv_error ).
      add_log( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LOG' i_name = i_name it_lines = lt_messages ).
    ENDIF.

    DATA(lv_rest) = ``.
    IF package_exists( lv_package ) = abap_true AND release_content( lv_package ) IS NOT INITIAL.
      lv_rest = delete_release_content( i_name = i_name i_test = abap_false ).
    ENDIF.
    " entries of deleted objects stay in the worklist (seen: text pools of function groups, another
    " user's) and stopped the next installation
    clean_worklist( lt_work ).
    DATA(lv_left) = COND i( WHEN package_exists( lv_package ) = abap_true
                            THEN lines( release_content( lv_package ) ) ).
    " authorization objects that roles still use stay (UNINST_AUTH): the rest counts as done
    DATA lt_kept TYPE string_table.
    IF lv_left > 0.
      auth_in_use( EXPORTING i_package = lv_package IMPORTING et_objects = lt_kept ).
    ENDIF.
    DATA(lv_kept) = COND i( WHEN lv_left <= lines( lt_kept ) THEN lv_left ).
    " the purge deletes the packages as well, so UNINST_PKG does not run: the TADIR entries with
    " deletion flag of the open request are removed here (the request keeps the deletion).
    " Otherwise a new installation within the same request keeps the flag on objects whose
    " handler does not reset it (AUTH, SUSO) - a transport would delete them in the follow-on system
    IF lv_left = lv_kept AND mv_critical = abap_true AND lr_tree IS NOT INITIAL.
      remove_flagged_tadir( lr_tree ).
    ENDIF.
    " packages the purge deleted: a package that records no changes may keep its directory entry
    " R3TR DEVC without TDEVC: an orphan for the next run. When no open request
    " records the deletion, the entry goes via the official API (TR_TADIR_INTERFACE)
    LOOP AT lr_tree INTO DATA(ls_tree_pkg).
      CHECK package_exists( ls_tree_pkg-low ) = abap_false.
      DATA(lv_pkg_name) = CONV sobj_name( ls_tree_pkg-low ).
      CHECK tadir_exists( i_object = 'DEVC' i_name = lv_pkg_name ) = abap_true.
      SELECT SINGLE @abap_true FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
        WHERE e~pgmid = 'R3TR' AND e~object = 'DEVC' AND e~obj_name = @lv_pkg_name AND h~trstatus IN ('D','L')
        INTO @DATA(lv_pkg_open).
      IF sy-subrc <> 0.
        " a refusal leaves the entry as it was: no reason to fail the purge
        DATA(lv_failed_before) = mv_failed.
        delete_tadir( i_object = 'DEVC' i_name = lv_pkg_name i_test = abap_false ).
        mv_failed = lv_failed_before.
      ENDIF.
      CLEAR lv_pkg_open.
    ENDLOOP.
    IF lv_left > 0 AND lv_left = lv_kept.
      " the delete passes tried the kept objects too: their refusal is expected, not an error
      r = |{ lv_before - lv_left } object(s) deleted, { lv_left } authorization object(s) kept for roles | &&
          |(UNINST_AUTH)|.
      RETURN.
    ENDIF.
    " fewer objects left = progress: the next round goes on (an object may only go once another
    " one is gone, e.g. an authorization field after its authorization object); none = error
    " no object left before: the purge only had the packages and the registration to remove. Check
    " that they are gone - a package locked in another request stays, and the next round would run
    " the same purge again (seen: 15 times "removed", NOT_FINISHED)
    IF lv_before = 0.
      DATA(lv_reg_left)  = repo_registered( lv_package ).
      DATA(lv_pkgs_left) = COND i( WHEN package_exists( lv_package ) = abap_true THEN lines( subtree( lv_package ) ) ).
      IF lv_reg_left = abap_true OR lv_pkgs_left > 0.
        DATA(lv_pkg_locks) = tree_locks( lv_package ).
        r = fail( |ERROR: the purge left { lv_pkgs_left } package(s)| &&
                  COND string( WHEN lv_reg_left = abap_true THEN ` and the abapGit registration` ) &&
                  COND string( WHEN lv_pkg_locks IS NOT INITIAL
                               THEN |: { lv_pkg_locks } - release it in SE09 (or enter it as request)| ) &&
                  COND string( WHEN lv_error IS NOT INITIAL THEN |, { lv_error }| ) &&
                  COND string( WHEN lv_pkg_locks IS INITIAL AND lv_error IS INITIAL THEN ` (see UNINST_LOG)` ) ).
        RETURN.
      ENDIF.
    ENDIF.
    DATA(lv_locks) = COND string( WHEN lv_left >= lv_before AND lv_left > 0 THEN tree_locks( lv_package ) ).
    IF lv_locks IS NOT INITIAL.
      r = fail( |ERROR: nothing deleted - { lv_locks }: release it in SE09 (or enter it as request) and | &&
                |start the uninstall again| ).
      RETURN.
    ENDIF.
    r = COND #( WHEN lv_left >= lv_before AND lv_left > 0
                THEN fail( |ERROR: { lv_left } of { lv_before } object(s) left: { content_names( release_content( lv_package ) ) }| ) &&
                     COND string( WHEN lv_error IS NOT INITIAL THEN |, { lv_error }| ) &&
                     COND string( WHEN lv_rest IS NOT INITIAL THEN |; { lv_rest }| )
                WHEN lv_left > 0
                THEN |{ lv_before } -> { lv_left } object(s), the next round goes on (see UNINST_LOG/PULL_LOG)|
                " no object left before (an earlier round or run deleted them): the purge removed the
                " packages and the registration - not "0 object(s) deleted"
                WHEN lv_before = 0
                THEN |No objects left; packages{ COND string( WHEN lv_registered = abap_true
                                                             THEN ` and abapGit registration` ) } removed| &&
                     COND string( WHEN lv_registered = abap_true THEN ` (abapGit purge)` )
                ELSE |{ lv_before } object(s) deleted| &&
                     COND string( WHEN lv_registered = abap_true THEN ` (abapGit purge)` ) &&
                     COND string( WHEN lv_rest IS NOT INITIAL THEN |; rest: { lv_rest }| ) ).
  ENDMETHOD.


  METHOD delete_packages.
    " left-over packages bottom-up (subpackages before their parent) via the abapGit API;
    " the root package itself stays (a new installation needs it)
    DATA lt_messages TYPE string_table.
    DATA(lt_tree) = subtree( CONV #( i_name ) ).
    DELETE lt_tree WHERE table_line = p_all.
    IF i_test = abap_true.
      r = |Delete { lines( lt_tree ) } package(s) bottom-up|.
      RETURN.
    ENDIF.

    " objects deleted in an open request keep their TADIR entry with deletion flag until the request
    " is released (CTS) - a package with such entries cannot be deleted. On uninstall they go; the
    " request still records the deletion
    DATA lr_tree TYPE ty_devclass_range.
    lr_tree = VALUE #( FOR lv_tree IN lt_tree ( sign = 'I' option = 'EQ' low = lv_tree ) ).
    IF lr_tree IS NOT INITIAL.
      remove_flagged_tadir( lr_tree ).
    ENDIF.

    DATA(lv_pool)  = git_pool( ).
    DATA(lv_error) = ``.
    DATA(lv_index) = lines( lt_tree ).
    WHILE lv_index > 0.
      DATA(lt_list) = VALUE string_table( ( |DEVC\|{ lt_tree[ lv_index ] }\|{ lt_tree[ lv_index ] }| ) ).
      git( )->objects_delete(
        EXPORTING it_objects = lt_list i_trkorr = p_trkorr
        CHANGING  ct_messages = lt_messages c_error = lv_error ).
      lv_index -= 1.
    ENDWHILE.
    SORT lt_messages.
    DELETE ADJACENT DUPLICATES FROM lt_messages.
    LOOP AT lt_messages INTO DATA(lv_message).
      add( i_prio = 2 i_kind = c_uninst i_category = 'UNINST_LOG' i_object = 'DEVC' i_name = i_name
           i_info = lv_message ).
    ENDLOOP.

    DATA(lv_left) = 0.
    LOOP AT lt_tree INTO DATA(lv_pack).
      IF package_exists( lv_pack ) = abap_true.
        lv_left += 1.
        CONTINUE.
      ENDIF.
      " as in PURGE_REPO: a deleted package that records no changes may keep its directory entry
      " R3TR DEVC without TDEVC on some systems - removed via the official API when no open request
      " records the deletion (then the release removes it)
      DATA(lv_gone) = CONV sobj_name( lv_pack ).
      CHECK tadir_exists( i_object = 'DEVC' i_name = lv_gone ) = abap_true.
      SELECT SINGLE @abap_true FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
        WHERE e~pgmid = 'R3TR' AND e~object = 'DEVC' AND e~obj_name = @lv_gone AND h~trstatus IN ('D','L')
        INTO @DATA(lv_gone_open).
      IF sy-subrc <> 0.
        DATA(lv_failed_before) = mv_failed.
        delete_tadir( i_object = 'DEVC' i_name = lv_gone i_test = abap_false ).
        mv_failed = lv_failed_before.
      ENDIF.
      CLEAR lv_gone_open.
    ENDLOOP.
    r = COND #( WHEN lv_left > 0
                THEN fail( |ERROR: { lv_left } of { lines( lt_tree ) } package(s) left| ) &&
                     COND string( WHEN lv_error IS NOT INITIAL THEN |, { lv_error }| )
                ELSE |{ lines( lt_tree ) } package(s) deleted| ).
  ENDMETHOD.


  METHOD unregister_repo.
    IF i_test = abap_true.
      r = `Remove the registration in abapGit (the objects are gone)`.
      RETURN.
    ENDIF.
    DATA(lv_pool)    = git_pool( ).
    DATA(lv_package) = CONV devclass( i_name ).
    DATA(lv_error)   = ``.
    git( )->repo_delete(
      EXPORTING i_package = lv_package
      CHANGING  c_error = lv_error ).
    r = COND #( WHEN lv_error IS NOT INITIAL                THEN fail( |ERROR: { lv_error }| )
                WHEN repo_registered( lv_package ) = abap_true THEN fail( `ERROR: still registered in abapGit` )
                ELSE `Unregistered in abapGit` ).
  ENDMETHOD.


  METHOD find_deletion_flag.
    " Prio 2 - TADIR entry with deletion flag although the object exists (e.g. deleted, the request
    " was cleaned up and a pull created it again): abapGit treats it as missing and wants to pull it
    " on every run. Checked only for types with a known primary table.
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) WHERE ( table_line <> p_all ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    CHECK lr_tree IS NOT INITIAL.
    DATA(lt_primary) = primary_tables( ).
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND delflag = 'X' AND devclass IN @lr_tree
      INTO TABLE @DATA(lt_flagged).
    LOOP AT lt_flagged INTO DATA(ls_flagged).
      READ TABLE lt_primary INTO DATA(ls_primary) WITH KEY object = ls_flagged-object.
      CHECK sy-subrc = 0.
      CHECK object_exists( i_object = ls_flagged-object i_name = ls_flagged-obj_name
                           i_table  = ls_primary-table  i_field = ls_primary-field ) = abap_true.
      add( i_prio = 2 i_kind = c_install i_category = 'TADIR_DELFLAG' i_object = ls_flagged-object
           i_name = ls_flagged-obj_name i_devclass = ls_flagged-devclass
           i_info = |Object exists ({ ls_primary-table }), but its TADIR entry has the deletion flag: | &&
                    |abapGit sees it as missing|
           i_action = 'Clear deletion flag' ).
    ENDLOOP.

    " stale entries: deletion flag, object gone, in no open request (released or deleted). CTS
    " still treats the name as recorded - a new package demands change recording, a new object
    " finds no task. Packages of the tree may be gone already: names from S_PREF as well
    DATA lt_stale LIKE lt_flagged.
    SELECT object, obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND delflag = 'X' AND devclass IN @lr_tree
      INTO TABLE @lt_stale.
    IF s_pref[] IS NOT INITIAL.
      SELECT object, obj_name, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND delflag = 'X' AND obj_name IN @s_pref
        APPENDING TABLE @lt_stale.
    ENDIF.
    SORT lt_stale BY object obj_name.
    DELETE ADJACENT DUPLICATES FROM lt_stale COMPARING object obj_name.
    LOOP AT lt_stale INTO DATA(ls_stale).
      IF ls_stale-object = 'DEVC'.
        CHECK package_exists( CONV #( ls_stale-obj_name ) ) = abap_false.
      ELSE.
        READ TABLE lt_primary INTO DATA(ls_prim) WITH KEY object = ls_stale-object.
        CHECK sy-subrc = 0.        " unknown type: existence not checkable, left alone
        CHECK object_exists( i_object = ls_stale-object i_name = ls_stale-obj_name
                             i_table  = ls_prim-table   i_field = ls_prim-field ) = abap_false.
      ENDIF.
      SELECT SINGLE e~trkorr FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
        WHERE e~pgmid = 'R3TR' AND e~object = @ls_stale-object AND e~obj_name = @ls_stale-obj_name
          AND h~trstatus IN ('D','L')
        INTO @DATA(lv_open_request).
      CHECK sy-subrc <> 0.
      add( i_prio = 2 i_kind = c_install i_category = 'TADIR_STALE' i_object = ls_stale-object
           i_name = ls_stale-obj_name i_devclass = ls_stale-devclass
           i_info = |Object gone, TADIR entry with deletion flag in no open request: CTS still treats | &&
                    |the name as recorded (new package/object would fail)|
           i_action = 'Delete TADIR entry (API)' ).
      CLEAR lv_open_request.
    ENDLOOP.
  ENDMETHOD.


  METHOD find_foreign_locks.
    " objects of the installation locked in another open request than P_TRKORR (a task counts
    " for its request): one hint per request. Objects that exist outside the tree are not ours
    " (e.g. a ZPROJ_* object of another application) and are skipped
    CHECK s_pref[] IS NOT INITIAL.
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN root_tree( ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    SELECT h~trkorr, h~strkorr, e~object, e~obj_name
      FROM e071 AS e INNER JOIN e070 AS h ON h~trkorr = e~trkorr
      WHERE e~pgmid = 'R3TR' AND h~trstatus IN ('D','L') AND e~obj_name IN @s_pref
      INTO TABLE @DATA(lt_locks).
    TYPES: BEGIN OF ty_req,
             request TYPE trkorr,
             count   TYPE i,
             names   TYPE string,
           END OF ty_req.
    DATA lt_req TYPE SORTED TABLE OF ty_req WITH UNIQUE KEY request.
    LOOP AT lt_locks INTO DATA(ls_lock).
      DATA(lv_request) = COND trkorr( WHEN ls_lock-strkorr IS NOT INITIAL THEN ls_lock-strkorr ELSE ls_lock-trkorr ).
      CHECK lv_request <> p_trkorr.
      " APIS: name = object name + type
      DATA(lv_obj_name) = ls_lock-obj_name.
      DATA(lv_object)   = ls_lock-object.
      IF ls_lock-object = 'APIS'.
        SPLIT condense( ls_lock-obj_name ) AT space INTO DATA(lv_api_name) DATA(lv_api_type).
        lv_obj_name = lv_api_name.
        lv_object   = lv_api_type.
      ENDIF.
      SELECT SINGLE devclass, delflag FROM tadir
        WHERE pgmid = 'R3TR' AND object = @lv_object AND obj_name = @lv_obj_name
        INTO @DATA(ls_dir).
      IF sy-subrc = 0 AND ls_dir-delflag IS INITIAL AND lr_tree IS NOT INITIAL.
        CHECK ls_dir-devclass IN lr_tree.
      ENDIF.
      READ TABLE lt_req ASSIGNING FIELD-SYMBOL(<ls_req>) WITH KEY request = lv_request.
      IF sy-subrc <> 0.
        INSERT VALUE #( request = lv_request ) INTO TABLE lt_req ASSIGNING <ls_req>.
      ENDIF.
      <ls_req>-count += 1.
      IF <ls_req>-count <= 3.
        <ls_req>-names = |{ <ls_req>-names }{ COND string( WHEN <ls_req>-names IS NOT INITIAL THEN `, ` ) }| &&
                         |{ ls_lock-object } { condense( ls_lock-obj_name ) }|.
      ENDIF.
      CLEAR: ls_dir, lv_api_name, lv_api_type.
    ENDLOOP.
    LOOP AT lt_req INTO DATA(ls_req).
      SELECT SINGLE as4user FROM e070 WHERE trkorr = @ls_req-request INTO @DATA(lv_owner).
      " your own request is no foreign lock: use it, or release it
      add( i_prio = 2 i_kind = c_follow i_category = 'LOCKED_IN_REQ' i_object = 'TRKO'
           i_name = CONV #( ls_req-request )
           i_info = COND string( WHEN lv_owner = sy-uname
             THEN |Your request { ls_req-request }: { ls_req-count } object(s) of the installation are locked there, | &&
                  |e.g. { ls_req-names } - a real run records their changes there, not in P_TRKORR: enter | &&
                  |{ ls_req-request } as P_TRKORR, or release it (SE09) before (un)installing|
             ELSE |Request { ls_req-request } ({ lv_owner }): { ls_req-count } object(s) of the installation | &&
                  |locked there, e.g. { ls_req-names } - CTS records them only there, not in P_TRKORR. | &&
                  |The owner releases it or merges it into P_TRKORR (SE09) before (un)installing| ) ).
      CLEAR lv_owner.
    ENDLOOP.
  ENDMETHOD.


  METHOD merge_own_request.
    " own open request that locks objects of the project: merged into P_TRKORR (SE09 function, no
    " dialog). A merge moves every object of the request - so only a request that holds nothing
    " outside the project; otherwise an error that names it (merge or release it in SE09 yourself)
    DATA(lv_from) = CONV trkorr( i_request ).
    DATA lr_parts TYPE RANGE OF trkorr.
    SELECT 'I' AS sign, 'EQ' AS option, trkorr AS low FROM e070
      WHERE trkorr = @lv_from OR strkorr = @lv_from
      INTO CORRESPONDING FIELDS OF TABLE @lr_parts.
    IF lr_parts IS INITIAL.
      r = |Request { lv_from } no longer exists|.
      RETURN.
    ENDIF.
    " every entry, sub-objects too (LIMU, e.g. a method of a class outside the project):
    " mapped to their main object; other kinds of entries count as outside
    SELECT DISTINCT pgmid, object, obj_name FROM e071
      WHERE trkorr IN @lr_parts
      INTO TABLE @DATA(lt_raw).
    TYPES: BEGIN OF ty_main, object TYPE trobjtype, obj_name TYPE sobj_name, END OF ty_main.
    DATA lt_main TYPE SORTED TABLE OF ty_main WITH UNIQUE KEY object obj_name.
    DATA(lt_outside) = VALUE string_table( ).
    LOOP AT lt_raw INTO DATA(ls_raw).
      CASE ls_raw-pgmid.
        WHEN 'R3TR'.
          INSERT VALUE #( object = ls_raw-object obj_name = ls_raw-obj_name ) INTO TABLE lt_main.
        WHEN 'LIMU'.
          DATA ls_e071  TYPE e071.
          DATA ls_tadir TYPE tadir.
          ls_e071 = VALUE #( pgmid = ls_raw-pgmid object = ls_raw-object obj_name = ls_raw-obj_name ).
          CLEAR ls_tadir.
          CALL FUNCTION 'TR_CHECK_TYPE'
            EXPORTING
              wi_e071  = ls_e071
            IMPORTING
              we_tadir = ls_tadir.
          ls_tadir-obj_name = translate( val = CONV string( ls_tadir-obj_name ) from = `=` to = `` ).
          IF ls_tadir-obj_name IS INITIAL.
            APPEND |{ ls_raw-pgmid } { ls_raw-object } { ls_raw-obj_name }| TO lt_outside.
          ELSE.
            INSERT VALUE #( object = ls_tadir-object obj_name = ls_tadir-obj_name ) INTO TABLE lt_main.
          ENDIF.
        WHEN OTHERS.
          APPEND |{ ls_raw-pgmid } { ls_raw-object } { ls_raw-obj_name }| TO lt_outside.
      ENDCASE.
    ENDLOOP.
    DATA(lt_tree) = root_tree( ).
    LOOP AT lt_main INTO DATA(ls_entry).
      SELECT SINGLE devclass FROM tadir
        WHERE pgmid = 'R3TR' AND object = @ls_entry-object AND obj_name = @ls_entry-obj_name
        INTO @DATA(lv_devclass).
      IF sy-subrc <> 0 OR NOT line_exists( lt_tree[ table_line = lv_devclass ] ).
        APPEND |{ ls_entry-object } { ls_entry-obj_name }| TO lt_outside.
      ENDIF.
      CLEAR lv_devclass.
    ENDLOOP.
    IF lt_outside IS NOT INITIAL.
      r = fail( |ERROR: { lv_from } also holds { lines( lt_outside ) } object(s) outside the project | &&
                |(e.g. { lt_outside[ 1 ] }): a merge would move them into { p_trkorr } - merge or release it | &&
                |in SE09 yourself| ).
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Merge { lv_from } ({ lines( lt_main ) } object(s) of the project) into { p_trkorr } (TR_MERGE_REQUESTS)|.
      RETURN.
    ENDIF.
    DATA ls_from TYPE trwbo_request.
    DATA ls_to   TYPE trwbo_request.
    ls_from-h-trkorr = lv_from.
    ls_to-h-trkorr   = p_trkorr.
    CALL FUNCTION 'TR_MERGE_REQUESTS'
      EXPORTING
        is_request_from   = ls_from
        is_request_to     = ls_to
        iv_request_choice = space
        iv_with_dialog    = space
      EXCEPTIONS
        OTHERS            = 1.
    r = COND #( WHEN sy-subrc <> 0 THEN fail( |ERROR merge: { last_message( ) }| )
                ELSE |{ lv_from } merged into { p_trkorr } ({ lines( lt_main ) } object(s))| ).
  ENDMETHOD.


  METHOD lock_way_out.
    " objects of the project in more than one request: whichever is entered, the others block
    IF i_others > 1.
      r = |the project's objects are in { i_others } other requests, entering one of them is not enough: | &&
          |release all but one in SE09 and enter that one|.
    ELSEIF i_others = 1 AND i_here > 0.
      r = |release { i_first } in SE09 and keep { i_own } (it holds { i_here } object(s) of the project; | &&
          |with { i_first } entered instead, { i_own } would block)|.
    ELSEIF i_others = 1.
      r = |release { i_first } in SE09 or enter it as request|.
    ENDIF.
  ENDMETHOD.


  METHOD tree_locks.
    " objects of the package tree locked in another open request than P_TRKORR (a task counts for
    " its request): "N object(s) locked in open request X (OWNER)", several requests joined by "; ".
    " The real CTS locks (TLOCK), not the object lists of open requests (E071): an open request may
    " still list an object whose lock is in a task of P_TRKORR - CTS allows the deletion then
    TYPES: BEGIN OF ty_key,
             object   TYPE trobjtype,
             obj_name TYPE trobj_name,
           END OF ty_key.
    TYPES: BEGIN OF ty_req,
             request TYPE trkorr,
             owner   TYPE tr_as4user,
             count   TYPE i,
             names   TYPE string,     " the first objects
           END OF ty_req.
    DATA lv_here TYPE i.               " objects of the tree P_TRKORR itself holds
    DATA lt_keys TYPE STANDARD TABLE OF ty_key WITH EMPTY KEY.
    DATA lt_req  TYPE SORTED TABLE OF ty_req WITH UNIQUE KEY request.
    DATA lr_tree TYPE RANGE OF devclass.
    lr_tree = VALUE #( FOR lv_pack IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    IF it_skip IS NOT INITIAL.
      DELETE lr_tree WHERE low IN it_skip.
    ENDIF.
    CHECK lr_tree IS NOT INITIAL.
    SELECT object, obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND devclass IN @lr_tree AND delflag = @space
      INTO TABLE @DATA(lt_dir).
    IF i_keep_root = abap_true.
      DELETE lt_dir WHERE object = 'DEVC' AND obj_name = i_package.
    ENDIF.
    lt_keys = VALUE #( FOR ls_dir IN lt_dir ( object = ls_dir-object obj_name = ls_dir-obj_name ) ).
    CHECK lt_keys IS NOT INITIAL.
    " the lock key is the object name padded to the length of its type (blanks, null bytes): no
    " match by "=" in the database - all locks of the types, compared by the base name here.
    " The owner is the owner of the request, not of the task (a task of yours in another user's
    " request is not your request)
    DATA lt_key_set TYPE HASHED TABLE OF ty_key WITH UNIQUE KEY object obj_name.
    lt_key_set = VALUE #( FOR ls_k IN lt_keys ( ls_k ) ).
    DATA lr_types TYPE RANGE OF trobjtype.
    lr_types = VALUE #( FOR GROUPS lv_type OF ls_t IN lt_keys GROUP BY ls_t-object
                        ( sign = 'I' option = 'EQ' low = lv_type ) ).
    SELECT l~trkorr, h~strkorr, h~as4user, r~as4user AS req_user, l~object, l~lokey
      FROM tlock AS l INNER JOIN e070 AS h ON h~trkorr = l~trkorr
                      LEFT OUTER JOIN e070 AS r ON r~trkorr = h~strkorr
      WHERE l~object IN @lr_types
      INTO TABLE @DATA(lt_locks).
    LOOP AT lt_locks INTO DATA(ls_lock).
      DATA(lv_lokey) = CONV string( ls_lock-lokey ).
      FIND FIRST OCCURRENCE OF REGEX `^[A-Z0-9_/$]+` IN lv_lokey MATCH LENGTH DATA(lv_lolen).
      CHECK sy-subrc = 0.
      CHECK line_exists( lt_key_set[ object = ls_lock-object obj_name = substring( val = lv_lokey len = lv_lolen ) ] ).
      DATA(lv_request) = COND trkorr( WHEN ls_lock-strkorr IS NOT INITIAL THEN ls_lock-strkorr ELSE ls_lock-trkorr ).
      IF lv_request = p_trkorr.
        lv_here += 1.
        CONTINUE.
      ENDIF.
      READ TABLE lt_req ASSIGNING FIELD-SYMBOL(<ls_req>) WITH KEY request = lv_request.
      IF sy-subrc <> 0.
        INSERT VALUE #( request = lv_request
                        owner   = COND #( WHEN ls_lock-req_user IS NOT INITIAL THEN ls_lock-req_user
                                          ELSE ls_lock-as4user ) ) INTO TABLE lt_req ASSIGNING <ls_req>.
      ENDIF.
      <ls_req>-count += 1.
      IF <ls_req>-count <= 3.
        <ls_req>-names = |{ <ls_req>-names }{ COND string( WHEN <ls_req>-count > 1 THEN `, ` ) }| &&
                         |{ ls_lock-object } { substring( val = lv_lokey len = lv_lolen ) }|.
      ELSEIF <ls_req>-count = 4.
        <ls_req>-names = |{ <ls_req>-names }, ...|.
      ENDIF.
    ENDLOOP.
    CLEAR: et_own, e_foreign, e_way_out.
    e_way_out = lock_way_out( i_others = lines( lt_req ) i_first = VALUE trkorr( lt_req[ 1 ]-request OPTIONAL )
                              i_own = p_trkorr i_here = lv_here ).
    LOOP AT lt_req INTO DATA(ls_own).
      IF ls_own-owner = sy-uname.
        APPEND CONV string( ls_own-request ) TO et_own.
      ELSE.
        e_foreign = abap_true.
      ENDIF.
    ENDLOOP.
    " the rule: a lock in any other request blocks, your own requests too - CTS records an object in
    " one request only. Own request: merge it into P_TRKORR. Duplicate entries in a request block the
    " merge and the removal of single entries ("sort and compress first")
    LOOP AT lt_req INTO DATA(ls_req).
      DATA lr_req_parts TYPE RANGE OF trkorr.
      SELECT 'I' AS sign, 'EQ' AS option, trkorr AS low FROM e070
        WHERE trkorr = @ls_req-request OR strkorr = @ls_req-request
        INTO CORRESPONDING FIELDS OF TABLE @lr_req_parts.
      SELECT trkorr, pgmid, object, obj_name FROM e071
        WHERE trkorr IN @lr_req_parts
        INTO TABLE @DATA(lt_req_all).
      SORT lt_req_all BY trkorr pgmid object obj_name.
      DATA(lt_req_entries) = lt_req_all.
      CLEAR lt_req_entries.
      LOOP AT lt_req_all INTO DATA(ls_req_entry) FROM 2.
        DATA(ls_req_prev) = lt_req_all[ sy-tabix - 1 ].
        IF ls_req_entry = ls_req_prev
           AND ( lt_req_entries IS INITIAL OR lt_req_entries[ lines( lt_req_entries ) ] <> ls_req_entry ).
          APPEND ls_req_entry TO lt_req_entries.
        ENDIF.
      ENDLOOP.
      r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `; ` ) }{ ls_req-count } object(s) locked in open | &&
          |request { ls_req-request } ({ ls_req-owner }): { ls_req-names }| &&
          COND string( WHEN ls_req-owner = sy-uname AND p_trkorr IS INITIAL
                       THEN | - your own request: enter it in P_TRKORR|
                       WHEN ls_req-owner = sy-uname
                       THEN | - your own request: merge it into { p_trkorr } (SE09, Request/Task > Merge) or | &&
                            |enter it as request| ) &&
          COND string( WHEN lt_req_entries IS NOT INITIAL
                       THEN | - it holds { lines( lt_req_entries ) } duplicate entr{ COND string( WHEN lines( lt_req_entries ) = 1
                                                                                     THEN `y` ELSE `ies` ) } | &&
                            |(e.g. { lt_req_entries[ 1 ]-object } { lt_req_entries[ 1 ]-obj_name } in | &&
                            |{ lt_req_entries[ 1 ]-trkorr }): sort and compress it first (SE09, Utilities)| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD used_outside.
    " objects outside the root tree P_ALL that use objects of the package tree I_PACKAGE: after the
    " uninstall they cannot be activated, and a new installation of the project fails on them (its
    " activation re-activates them). Sources: CDS entities in customer namespace (Z*, Y*) - select
    " from, associations (DDCDS_FROMCLAUSE, DDCDS_ASSOC_DEF, read dynamically: not on every release)
    " and value helps by annotation (DDFIELDANNO) - and the where-used index of ABAP types
    " (WBCROSSGT). Not covered: dynamic calls, function group includes, namespaces /XYZ/.
    " Result: "N object(s) outside the project use it: DDLS ZC_X (Z_P), ... and M more" - CDS users first
    TYPES: BEGIN OF ty_ref,
             entity TYPE c LENGTH 30,
             target TYPE c LENGTH 30,
           END OF ty_ref.
    DATA lt_own  TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.
    DATA lt_used TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    DATA lt_refs TYPE STANDARD TABLE OF ty_ref WITH EMPTY KEY.
    DATA lr_root TYPE RANGE OF devclass.
    DATA lr_tree TYPE RANGE OF devclass.
    lr_root = VALUE #( FOR lv_root IN subtree( p_all ) ( sign = 'I' option = 'EQ' low = lv_root ) ).
    lr_tree = VALUE #( FOR lv_pack IN subtree( i_package ) ( sign = 'I' option = 'EQ' low = lv_pack ) ).
    SELECT object, obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND devclass IN @lr_tree AND delflag = @space
        AND object IN ('DDLS','CLAS','INTF','TABL','VIEW','DTEL','DOMA','TTYP')
      INTO TABLE @DATA(lt_dir).
    CHECK lt_dir IS NOT INITIAL.
    LOOP AT lt_dir INTO DATA(ls_dir).
      INSERT CONV string( ls_dir-obj_name ) INTO TABLE lt_own.
    ENDLOOP.
    " CDS entities of the own DDL sources (the entity name may differ from the source name)
    SELECT objectname FROM ddldependency
      FOR ALL ENTRIES IN @lt_dir
      WHERE ddlname = @lt_dir-obj_name AND state = 'A' AND objecttype = 'STOB'
      INTO TABLE @DATA(lt_own_entities).
    LOOP AT lt_own_entities INTO DATA(lv_own_entity).
      DATA(lv_own_name) = to_upper( CONV string( lv_own_entity ) ).
      INSERT lv_own_name INTO TABLE lt_own.
    ENDLOOP.

    " CDS entities outside the project and what they use
    SELECT obj_name, devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object = 'DDLS' AND delflag = @space AND devclass NOT IN @lr_root
        AND ( obj_name LIKE 'Z%' OR obj_name LIKE 'Y%' )
      INTO TABLE @DATA(lt_cds).
    IF lt_cds IS NOT INITIAL.
      SELECT ddlname, objectname FROM ddldependency
        FOR ALL ENTRIES IN @lt_cds
        WHERE ddlname = @lt_cds-obj_name AND state = 'A' AND objecttype = 'STOB'
        INTO TABLE @DATA(lt_cds_entities).
    ENDIF.
    IF lt_cds_entities IS NOT INITIAL.
      DATA(lt_sources) = VALUE string_table( ( `DDCDS_FROMCLAUSE|BASE_OBJ_NAME` ) ( `DDCDS_ASSOC_DEF|ASSOC_TARGET` ) ).
      LOOP AT lt_sources INTO DATA(lv_source).
        SPLIT lv_source AT '|' INTO DATA(lv_table) DATA(lv_field).
        DATA(lv_fields) = |ENTITY_NAME AS ENTITY, { lv_field } AS TARGET|.
        TRY.
            SELECT (lv_fields) FROM (lv_table)
              FOR ALL ENTRIES IN @lt_cds_entities
              WHERE entity_name = @lt_cds_entities-objectname AND as4local = 'A'
              APPENDING CORRESPONDING FIELDS OF TABLE @lt_refs.
          CATCH cx_sy_dynamic_osql_error.
            CONTINUE.   " table not on this release
        ENDTRY.
      ENDLOOP.
      SELECT strucobjn, value FROM ddfieldanno
        FOR ALL ENTRIES IN @lt_cds_entities
        WHERE strucobjn = @lt_cds_entities-objectname AND name LIKE '%ENTITY.NAME'
        INTO TABLE @DATA(lt_annos).
      LOOP AT lt_annos INTO DATA(ls_anno).
        APPEND VALUE #( entity = ls_anno-strucobjn
                        target = to_upper( replace( val = condense( CONV string( ls_anno-value ) ) sub = `'` with = `` occ = 0 ) ) )
          TO lt_refs.
      ENDLOOP.
    ENDIF.
    LOOP AT lt_refs INTO DATA(ls_ref).
      DATA(lv_target) = to_upper( condense( CONV string( ls_ref-target ) ) ).
      CHECK line_exists( lt_own[ table_line = lv_target ] ).
      READ TABLE lt_cds_entities INTO DATA(ls_cds_entity) WITH KEY objectname = ls_ref-entity.
      CHECK sy-subrc = 0.
      READ TABLE lt_cds INTO DATA(ls_cds) WITH KEY obj_name = ls_cds_entity-ddlname.
      CHECK sy-subrc = 0.
      " CDS users first ("1"): they break the next installation; the row has room for few names
      INSERT |1DDLS { ls_cds-obj_name } ({ ls_cds-devclass })| INTO TABLE lt_used.
    ENDLOOP.

    " ABAP: where-used index of types; the include leads to its main object (class pool ZCL_X====CCAU)
    DATA lt_xkeys TYPE STANDARD TABLE OF eu_lname WITH EMPTY KEY.
    lt_xkeys = VALUE #( FOR ls_xkey IN lt_dir ( CONV #( ls_xkey-obj_name ) ) ).
    SELECT name, include FROM wbcrossgt
      FOR ALL ENTRIES IN @lt_xkeys
      WHERE otype = 'TY' AND name = @lt_xkeys-table_line
      INTO TABLE @DATA(lt_xref).
    DATA lt_mains TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    DATA lt_next  TYPE STANDARD TABLE OF eu_lname WITH EMPTY KEY.
    LOOP AT lt_xref INTO DATA(ls_xref).
      SPLIT ls_xref-include AT '=' INTO DATA(lv_main) DATA(lv_rest).
      CHECK lv_main IS NOT INITIAL AND NOT line_exists( lt_mains[ table_line = lv_main ] ).
      INSERT lv_main INTO TABLE lt_mains.
      SELECT SINGLE object, obj_name, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND obj_name = @lv_main AND object IN ('CLAS','INTF','PROG','BDEF','DDLS')
          AND delflag = @space AND devclass NOT IN @lr_root
        INTO @DATA(ls_user).
      CHECK sy-subrc = 0.
      INSERT |2{ ls_user-object } { ls_user-obj_name } ({ ls_user-devclass })| INTO TABLE lt_used.
      IF ls_user-object = 'CLAS' OR ls_user-object = 'INTF'.
        APPEND CONV eu_lname( ls_user-obj_name ) TO lt_next.
      ENDIF.
    ENDLOOP.
    " objects that use those users break with them (e.g. test classes using a class that uses
    " the project) - followed up to three steps, named as indirect
    DO 3 TIMES.
      CHECK lt_next IS NOT INITIAL.
      lt_xkeys = lt_next.
      CLEAR lt_next.
      SELECT name, include FROM wbcrossgt
        FOR ALL ENTRIES IN @lt_xkeys
        WHERE otype = 'TY' AND name = @lt_xkeys-table_line
        INTO TABLE @DATA(lt_xref_next).
      LOOP AT lt_xref_next INTO DATA(ls_xref_next).
        SPLIT ls_xref_next-include AT '=' INTO DATA(lv_main_next) DATA(lv_rest_next).
        CHECK lv_main_next IS NOT INITIAL AND NOT line_exists( lt_mains[ table_line = lv_main_next ] ).
        INSERT lv_main_next INTO TABLE lt_mains.
        SELECT SINGLE object, obj_name, devclass FROM tadir
          WHERE pgmid = 'R3TR' AND obj_name = @lv_main_next AND object IN ('CLAS','INTF','PROG','BDEF','DDLS')
            AND delflag = @space AND devclass NOT IN @lr_root
          INTO @DATA(ls_user_next).
        CHECK sy-subrc = 0.
        INSERT |3{ ls_user_next-object } { ls_user_next-obj_name } ({ ls_user_next-devclass }, indirect)| INTO TABLE lt_used.
        IF ls_user_next-object = 'CLAS' OR ls_user_next-object = 'INTF'.
          APPEND CONV eu_lname( ls_user_next-obj_name ) TO lt_next.
        ENDIF.
      ENDLOOP.
    ENDDO.

    CHECK lt_used IS NOT INITIAL.
    " the error row has room for two names; I_ALL (ignored usages, warning row and run log) names all
    DATA(lv_names) = COND i( WHEN i_all = abap_true THEN lines( lt_used ) ELSE 2 ).
    LOOP AT lt_used INTO DATA(lv_used) TO lv_names.
      lv_used = substring( val = lv_used off = 1 ).
      r = COND #( WHEN r IS INITIAL THEN lv_used ELSE |{ r }, { lv_used }| ).
    ENDLOOP.
    r = |{ lines( lt_used ) } object(s) outside the project use it (directly or through each other): { r }| &&
        |{ COND string( WHEN lines( lt_used ) > lv_names THEN | and { lines( lt_used ) - lv_names } more| ) }|.
  ENDMETHOD.


  METHOD foreign_blockers.
    " activation errors of objects outside the root tree P_ALL ("E DDL Source ZC_X could not be
    " activated"): they use an object of the project that is not there (yet) - often of another
    " product that uses this one. One visible row per object (ACT_FOREIGN) with the missing entities
    " the log names ("Entity 'ZI_Y' ... not found"), instead of only the abapGit details
    DATA lt_missing TYPE string_table.
    DATA lr_root TYPE RANGE OF devclass.
    LOOP AT it_messages INTO DATA(lv_message).
      FIND PCRE `(?-x)Entity '([^']+)'.* not found` IN lv_message SUBMATCHES DATA(lv_missing).
      IF sy-subrc = 0.
        lv_missing = to_upper( lv_missing ).
        IF NOT line_exists( lt_missing[ table_line = lv_missing ] ).
          APPEND lv_missing TO lt_missing.
        ENDIF.
      ENDIF.
    ENDLOOP.
    LOOP AT it_messages INTO lv_message.
      FIND PCRE `(?-x)^[EA]\s.* (\S+) could not be activated` IN lv_message SUBMATCHES DATA(lv_object).
      CHECK sy-subrc = 0.
      IF lr_root IS INITIAL.
        lr_root = VALUE #( FOR lv_root IN subtree( p_all ) ( sign = 'I' option = 'EQ' low = lv_root ) ).
      ENDIF.
      SELECT SINGLE object, devclass FROM tadir
        WHERE pgmid = 'R3TR' AND obj_name = @lv_object AND object <> 'DEVC' AND delflag = @space
        INTO @DATA(ls_dir).
      CHECK sy-subrc = 0 AND ls_dir-devclass NOT IN lr_root.
      CHECK NOT line_exists( mt_issues[ category = 'ACT_FOREIGN' obj_name = CONV sobj_name( lv_object ) ] ).
      add( i_prio = 2 i_kind = c_install i_category = 'ACT_FOREIGN' i_object = ls_dir-object
           i_name = CONV #( lv_object ) i_devclass = ls_dir-devclass i_warn = abap_true
           i_info = |{ ls_dir-object } { lv_object } (package { ls_dir-devclass }, outside { p_all }) cannot be | &&
                    |activated{ COND string( WHEN lt_missing IS NOT INITIAL
                                             THEN |: it uses { concat_lines_of( table = lt_missing sep = `, ` ) } - | &&
                                                  |not installed (yet)| ) }. It blocks the activation of { i_repo } | &&
                    |({ i_name }): uninstall the product of package { ls_dir-devclass } first and install it again | &&
                    |after this project| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD add_log.
    " abapGit messages: one readable summary row (which objects, why, what to do); the messages
    " themselves follow as LOG_DETAIL rows - saved with the run, shown only by a double-click on the summary row
    CHECK it_lines IS NOT INITIAL.
    add( i_prio = i_prio i_kind = i_kind i_category = i_category i_object = 'DEVC' i_name = i_name
         i_info = log_summary( it_lines ) ).
    LOOP AT it_lines INTO DATA(lv_line).
      add( i_prio = i_prio i_kind = i_kind i_category = 'LOG_DETAIL' i_object = 'DEVC' i_name = i_name
           i_info = lv_line ).
    ENDLOOP.
  ENDMETHOD.


  METHOD log_summary.
    " abapGit messages look like "E BDEF ZR_X Deletion of object ZR_X failed": count the objects with
    " errors, name three, and give the cause - for a lock in another request with what to do
    DATA lt_objects TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    DATA lv_request TYPE trkorr.
    DATA lv_cause   TYPE string.
    DATA lv_first   TYPE string.
    DATA lv_errors  TYPE i.
    LOOP AT it_lines INTO DATA(lv_line) WHERE table_line CP 'E *' OR table_line CP 'A *'.
      lv_errors += 1.
      FIND PCRE `(?-x)^[EA] ([A-Z0-9]{4}) (\S+) (.*)$` IN lv_line SUBMATCHES DATA(lv_type) DATA(lv_name) DATA(lv_text).
      IF sy-subrc = 0.
        INSERT |{ lv_type } { lv_name }| INTO TABLE lt_objects.
      ELSE.
        lv_text = lv_line+2.
      ENDIF.
      IF lv_request IS INITIAL.
        FIND PCRE `(?-x)locked in request (\w+)` IN lv_line SUBMATCHES DATA(lv_locked).
        IF sy-subrc = 0.
          lv_request = lv_locked.
        ENDIF.
      ENDIF.
      " the generic "Deletion of object ... failed" names no cause: prefer the first specific text
      IF lv_cause IS INITIAL AND lv_text NP '*of object * failed*'.
        lv_cause = lv_text.
      ENDIF.
      IF lv_first IS INITIAL.
        lv_first = lv_text.
      ENDIF.
      CLEAR: lv_type, lv_name, lv_text, lv_locked.
    ENDLOOP.
    DATA(lv_details) = |(double-click the row: { lines( it_lines ) } abapGit message(s))|.
    IF lv_errors = 0.
      r = |abapGit: no errors { lv_details }|.
      RETURN.
    ENDIF.
    DATA(lv_examples) = ``.
    LOOP AT lt_objects INTO DATA(lv_object) TO 3.
      lv_examples = |{ lv_examples }{ COND string( WHEN lv_examples IS NOT INITIAL THEN `, ` ) }{ lv_object }|.
    ENDLOOP.
    DATA(lv_what) = COND string( WHEN lt_objects IS NOT INITIAL
                                 THEN |{ lines( lt_objects ) } object(s) failed (e.g. { lv_examples })|
                                 ELSE |{ lv_errors } error(s)| ).
    IF lv_request IS NOT INITIAL.
      " a task counts for its request
      SELECT SINGLE strkorr, as4user FROM e070 WHERE trkorr = @lv_request INTO @DATA(ls_request).
      IF ls_request-strkorr IS NOT INITIAL.
        lv_request = ls_request-strkorr.
      ENDIF.
      r = |{ lv_what }: locked in open request { lv_request } ({ ls_request-as4user }) - release it in SE09 | &&
          |(or enter it as request) and start the run again { lv_details }|.
      RETURN.
    ENDIF.
    " request of the wrong route (local packages, transportable request): what to do instead of the CTS text
    IF lv_cause CS 'is not a local request'.
      r = |{ lv_what }: the packages record into local requests, the request has a target - enter a local | &&
          |request and start the run again { lv_details }|.
      RETURN.
    ENDIF.
    r = |{ lv_what }: { COND string( WHEN lv_cause IS NOT INITIAL THEN lv_cause ELSE lv_first ) } { lv_details }|.
  ENDMETHOD.


  METHOD clear_deletion_flag.
    " via TR_TADIR_INTERFACE (IV_DELFLAG), then the object goes into P_TRKORR
    CALL FUNCTION 'TR_TADIR_INTERFACE'
      EXPORTING
        wi_test_modus     = i_test
        wi_tadir_pgmid    = 'R3TR'
        wi_tadir_object   = i_object
        wi_tadir_obj_name = i_name
        iv_delflag        = space
      EXCEPTIONS
        OTHERS            = 1.
    IF i_test = abap_true.
      r = |Clear the deletion flag (TR_TADIR_INTERFACE, else directly)| &&
          COND string( WHEN p_trkorr IS NOT INITIAL THEN |, record in { p_trkorr }| ).
      RETURN.
    ENDIF.
    " the API ignores IV_DELFLAG for entries locked in an open request: check the result and set
    " it directly if needed (critical category, runs only with go)
    SELECT SINGLE delflag FROM tadir
      WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name
      INTO @DATA(lv_flag).
    IF lv_flag = abap_true.
      UPDATE tadir SET delflag = @space
        WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name AND delflag = 'X'.
      IF sy-subrc <> 0.
        r = fail( `ERROR: TADIR entry not changed` ).
        RETURN.
      ENDIF.
    ENDIF.
    r = |Deletion flag cleared / { record_object( i_object = i_object i_name = i_name ) }|.
  ENDMETHOD.


  METHOD record_object.
    " record the object in P_TRKORR (like saving it in SE80/ADT) so that a transport landscape
    " gets the same state; objects of local packages ($TMP, no recording) are skipped
    IF p_trkorr IS INITIAL.
      r = `not recorded (no request P_TRKORR)`.
      RETURN.
    ENDIF.
    SELECT SINGLE devclass FROM tadir
      WHERE pgmid = 'R3TR' AND object = @i_object AND obj_name = @i_name
      INTO @DATA(lv_devclass).
    SELECT SINGLE korrflag FROM tdevc WHERE devclass = @lv_devclass INTO @DATA(lv_korrflag).
    IF lv_korrflag IS INITIAL.
      r = `not recorded (local package)`.
      RETURN.
    ENDIF.
    CALL FUNCTION 'RS_CORR_INSERT'
      EXPORTING
        object                   = i_name
        object_class             = i_object
        global_lock              = abap_true
        devclass                 = lv_devclass
        korrnum                  = p_trkorr
        use_korrnum_immediatedly = abap_true
        suppress_dialog          = abap_true
      EXCEPTIONS
        OTHERS                   = 1.
    r = COND #( WHEN sy-subrc = 0 THEN |recorded in { p_trkorr }| ELSE fail( |ERROR record: { last_message( ) }| ) ).
  ENDMETHOD.


  METHOD delete_tadir.
    IF tadir_exists( i_object = i_object i_name = i_name ) = abap_false.
      r = `TADIR: no entry`.
      RETURN.
    ENDIF.
    CALL FUNCTION 'TR_TADIR_INTERFACE'
      EXPORTING
        wi_delete_tadir_entry = abap_true
        wi_test_modus         = i_test
        wi_tadir_pgmid        = 'R3TR'
        wi_tadir_object       = i_object
        wi_tadir_obj_name     = i_name
      EXCEPTIONS
        OTHERS                = 1.
    IF sy-subrc = 0.
      r = COND #( WHEN i_test = abap_true THEN `TADIR: can be deleted` ELSE `TADIR deleted` ).
    ELSE.
      r = fail( |ERROR TADIR: { last_message( ) }| ).
    ENDIF.
  ENDMETHOD.


  METHOD remove_flagged_tadir.
    " TADIR entries with deletion flag (objects deleted in an open request) block the deletion of
    " their package. First the official API (TR_TADIR_INTERFACE); CTS refuses it while the request
    " is open - only then, and only within a CRITICAL step with go, the entry is deleted directly
    " (the request keeps the deletion)
    SELECT object, obj_name FROM tadir
      WHERE pgmid = 'R3TR' AND object <> 'DEVC' AND devclass IN @it_tree AND delflag = 'X'
      INTO TABLE @DATA(lt_flagged).
    LOOP AT lt_flagged INTO DATA(ls_flagged).
      delete_tadir( i_object = ls_flagged-object i_name = ls_flagged-obj_name i_test = abap_false ).
      IF tadir_exists( i_object = ls_flagged-object i_name = ls_flagged-obj_name ) = abap_true AND mv_critical = abap_true.
        DELETE FROM tadir WHERE pgmid = 'R3TR' AND object = @ls_flagged-object AND obj_name = @ls_flagged-obj_name
                            AND delflag = 'X'.
      ENDIF.
      IF tadir_exists( i_object = ls_flagged-object i_name = ls_flagged-obj_name ) = abap_false.
        r += 1.
      ENDIF.
    ENDLOOP.
    COMMIT WORK.
  ENDMETHOD.


  METHOD delete_object_tables.
    " rows of the object's own tables (OBJSL, tables of type L) keyed by its name: the first key
    " field after the client. Table and field come from the dictionary, the name is quoted
    " (cl_abap_dyn_prg); the result names every table and its row count (no CTS recording for
    " table data - the result row is the record)
    DATA lv_count TYPE i.
    DATA lv_total TYPE i.
    DATA lt_done  TYPE string_table.

    SELECT tobj_name FROM objsl
      WHERE objectname = @i_object AND objecttype = 'L' AND tobject = 'TABU'
      INTO TABLE @DATA(lt_tables).
    LOOP AT lt_tables INTO DATA(lv_tobj).
      DATA(lv_table) = CONV tabname( lv_tobj ).
      DATA(lv_field) = VALUE fieldname( ).
      TRY.
          DATA(lo_struct) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( lv_table ) ).
          LOOP AT lo_struct->get_ddic_field_list( ) INTO DATA(ls_field) WHERE keyflag = abap_true.
            CHECK ls_field-datatype <> 'CLNT'.
            lv_field = ls_field-fieldname.
            EXIT.
          ENDLOOP.
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
      CHECK lv_field IS NOT INITIAL.
      TRY.
          DATA(lv_where) = |{ cl_abap_dyn_prg=>check_column_name( lv_field ) } = | &&
                           |{ cl_abap_dyn_prg=>quote( CONV string( i_name ) ) }|.
          IF i_test = abap_true.
            SELECT COUNT(*) FROM (lv_table) WHERE (lv_where) INTO @lv_count.
          ELSE.
            DELETE FROM (lv_table) WHERE (lv_where).
            lv_count = sy-dbcnt.
          ENDIF.
          lv_total += lv_count.
          IF lv_count > 0.
            APPEND |{ lv_table } { lv_count }| TO lt_done.
          ENDIF.
        CATCH cx_sy_dynamic_osql_error cx_abap_invalid_name.
      ENDTRY.
      CLEAR lv_count.
    ENDLOOP.

    r = |{ lv_total } row(s) { COND string( WHEN i_test = abap_true THEN `to delete` ELSE `deleted` ) }| &&
        COND string( WHEN lt_done IS NOT INITIAL THEN | ({ concat_lines_of( table = lt_done sep = `, ` ) })| )
     && ` / ` && delete_worklist( i_object = i_object i_name = i_name i_test = i_test ).
  ENDMETHOD.


  METHOD delete_worklist.
    SELECT COUNT(*) FROM dwinactiv
      WHERE object = @i_object AND obj_name = @i_name
      INTO @DATA(lv_count).
    IF lv_count = 0.
      r = `Worklist: no entry`.
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      r = |Worklist: { lv_count } entry/entries|.
      RETURN.
    ENDIF.
    CALL FUNCTION 'RS_DELETE_FROM_WORKING_AREA'
      EXPORTING
        object                 = i_object
        obj_name               = CONV trobj_name( i_name )
        immediate              = abap_true
        actualize_working_area = abap_true
      EXCEPTIONS
        OTHERS                 = 1.
    r = COND #( WHEN sy-subrc = 0 THEN `Worklist cleaned up` ELSE fail( |ERROR worklist: { sy-subrc }| ) ).
  ENDMETHOD.


  METHOD clean_worklist.
    LOOP AT it_rows INTO DATA(ls_row).
      SELECT COUNT(*) FROM dwinactiv
        WHERE object = @ls_row-object AND obj_name = @ls_row-obj_name
        INTO @DATA(lv_there).
      CHECK lv_there > 0.
      " the object itself or its main object (LIMU -> R3TR) still in the directory: not ours to remove
      DATA lv_alive TYPE i.
      CLEAR lv_alive.
      IF strlen( ls_row-obj_name ) <= 40.
        SELECT COUNT(*) FROM tadir
          WHERE pgmid = 'R3TR' AND object = @ls_row-object AND obj_name = @ls_row-obj_name AND delflag = @space
          INTO @lv_alive.
      ENDIF.
      CHECK lv_alive = 0.
      DATA ls_limu TYPE e071.
      DATA ls_main TYPE tadir.
      CLEAR ls_main.
      ls_limu = VALUE #( pgmid = 'LIMU' object = ls_row-object obj_name = ls_row-obj_name ).
      CALL FUNCTION 'TR_CHECK_TYPE'
        EXPORTING wi_e071  = ls_limu
        IMPORTING we_tadir = ls_main.
      ls_main-obj_name = translate( val = CONV string( ls_main-obj_name ) from = `=` to = `` ).
      IF ls_main-obj_name IS NOT INITIAL.
        SELECT COUNT(*) FROM tadir
          WHERE pgmid = 'R3TR' AND object = @ls_main-object AND obj_name = @ls_main-obj_name AND delflag = @space
          INTO @lv_alive.
      ENDIF.
      CHECK lv_alive = 0.
      CALL FUNCTION 'RS_DELETE_FROM_WORKING_AREA'
        EXPORTING
          object                 = ls_row-object
          obj_name               = ls_row-obj_name
          immediate              = abap_true
          actualize_working_area = abap_true
        EXCEPTIONS
          OTHERS                 = 1.
      IF sy-subrc = 0.
        r += 1.
      ENDIF.
    ENDLOOP.
    COMMIT WORK.
  ENDMETHOD.


  METHOD insert_worklist.
    IF i_test = abap_true.
      r = `Will be added to the worklist`.
      RETURN.
    ENDIF.
    CALL FUNCTION 'RS_INSERT_INTO_WORKING_AREA'
      EXPORTING
        object            = i_object
        obj_name          = CONV trobj_name( i_name )
      EXCEPTIONS
        wrong_object_name = 1
        OTHERS            = 2.
    r = COND #( WHEN sy-subrc = 0 THEN `Added to the worklist - activate now` ELSE fail( |ERROR: { last_message( ) }| ) ).
  ENDMETHOD.


  METHOD move_package.
    IF p_target IS INITIAL.
      r = fail( `ERROR: target package P_TARGET missing` ).
      RETURN.
    ENDIF.
    CALL FUNCTION 'TR_TADIR_INTERFACE'
      EXPORTING
        wi_test_modus     = i_test
        wi_tadir_pgmid    = 'R3TR'
        wi_tadir_object   = i_object
        wi_tadir_obj_name = i_name
        wi_tadir_devclass = p_target
      EXCEPTIONS
        OTHERS            = 1.
    IF sy-subrc = 0.
      r = |{ COND string( WHEN i_test = abap_true THEN `Possible:` ELSE `Moved:` ) } { p_target }|.
    ELSE.
      r = fail( |ERROR: { last_message( ) }| ).
    ENDIF.
  ENDMETHOD.


  METHOD set_language_version.
    " static SQL per table (no dynamic WHERE/SET built from names - CVA "SQL injection")
    DATA lv_count TYPE i.
    DATA(lv_table) = SWITCH tabname( i_object WHEN 'TABL' THEN 'DD02L' WHEN 'DDLS' THEN 'DDDDLSRC' ).
    IF lv_table IS INITIAL.
      r = fail( |ERROR: object type { i_object } has no language version table| ).
      RETURN.
    ENDIF.
    IF i_test = abap_true.
      CASE i_object.
        WHEN 'TABL'.
          SELECT COUNT(*) FROM dd02l WHERE tabname = @i_name AND abap_language_version = '-' INTO @lv_count.
        WHEN 'DDLS'.
          SELECT COUNT(*) FROM ddddlsrc WHERE ddlname = @i_name AND abap_language_version = '-' INTO @lv_count.
      ENDCASE.
      r = |{ lv_count } row(s) in { lv_table } to change|.
      RETURN.
    ENDIF.
    CASE i_object.
      WHEN 'TABL'.
        UPDATE dd02l SET abap_language_version = @p_langv
          WHERE tabname = @i_name AND abap_language_version = '-'.
      WHEN 'DDLS'.
        UPDATE ddddlsrc SET abap_language_version = @p_langv
          WHERE ddlname = @i_name AND abap_language_version = '-'.
    ENDCASE.
    r = |{ sy-dbcnt } row(s) in { lv_table } changed - activate or delete the object now|.
  ENDMETHOD.


  METHOD status_text.
    r = SWITCH #( is_issue-status
                  WHEN c_done   THEN `DONE`
                  WHEN c_tested THEN `TESTED`
                  WHEN c_failed THEN `ERROR`
                  WHEN c_hint   THEN `HINT`
                  WHEN c_ok     THEN `OK`
                  WHEN c_warn   THEN `WARNING`
                  WHEN c_green OR c_yellow OR c_red THEN `SUMMARY`
                  ELSE `OPEN` ).
  ENDMETHOD.


  METHOD is_error.
    " explicit: the status a failed repair got (FAIL( ), unit tests, ATC); never read from the text
    r = xsdbool( is_issue-status = c_failed ).
  ENDMETHOD.


  METHOD is_restart.
    " a stop that is no error: nothing is broken, the user only starts the report again - another
    " run holds the lock, or this one created abapGit's exit. Yellow, counted as open.
    " Every other priority-0 row is a blocker: an error (red, counted)
    r = xsdbool( is_issue-prio = 0 AND is_issue-status <> c_failed AND is_issue-status <> c_done
             AND is_issue-status <> c_ok
             AND ( is_issue-category = 'KIT_RUNNING' OR is_issue-category = 'GIT_RESTART' ) ).
  ENDMETHOD.


  METHOD fail.
    " a repair failed: FIX( ) reads MV_FAILED, never the result text (a repository or object name
    " may contain "error", e.g. error-center); the text keeps its ERROR prefix for the reader
    mv_failed = abap_true.
    r = i_text.
  ENDMETHOD.


  METHOD save.
    " findings for callers (SUBMIT ... AND RETURN, e.g. from a test) - also without run log
    " RUN_ID: this run's row in ZAIK_RUN - a caller reads its own run, not the newest one
    EXPORT issues = mt_issues run_id = mv_run_id TO MEMORY ID c_memory.
    " the rows of the list are the rows of the run log: prepared once, here (without run log as well)
    IF i_running = abap_false.
      DATA lv_now TYPE timestampl.
      GET TIME STAMP FIELD lv_now.
      ms_list = VALUE #( test = p_test uninst = p_uninst root = p_all light = mv_light warnings = mv_warnings
                         " a click later on does not make the run longer
                         seconds = COND #( WHEN mv_clicked = abap_true THEN ms_list-seconds
                                           WHEN mv_started IS NOT INITIAL
                                           THEN CONV i( cl_abap_tstmp=>subtract( tstmp1 = lv_now tstmp2 = mv_started ) ) ) ).
      prepare_list( ).
    ENDIF.

    " run log (ZCL_AIK_RUN_LOG: tables ZAIK_RUN, ZAIK_RUN_ITEM): one row per run, one item per finding
    DATA lv_name  TYPE btcjob.
    DATA lv_count TYPE btcjobcnt.
    DATA lt_items TYPE zcl_aik_run_log=>tt_run_item.

    CHECK zcl_aik_run_log=>available( ) = abap_true.
    IF mv_run_id IS INITIAL.
      TRY.
          mv_run_id = cl_system_uuid=>create_uuid_x16_static( ).
        CATCH cx_uuid_error.
          RETURN.
      ENDTRY.
    ENDIF.
    IF sy-batch = abap_true.
      CALL FUNCTION 'GET_JOB_RUNTIME_INFO'
        IMPORTING
          jobname  = lv_name
          jobcount = lv_count
        EXCEPTIONS
          OTHERS   = 1.
    ENDIF.
    DATA lv_end TYPE timestampl.
    IF i_running = abap_false.
      GET TIME STAMP FIELD lv_end.
    ENDIF.
    DATA lv_summary TYPE ty_issue-info.
    lv_summary = COND #( WHEN i_running = abap_true
                         THEN |Running{ COND string( WHEN i_round > 0 THEN | - after round { i_round }| ) } | &&
                              |(no end time yet: a run without one that no longer runs stopped there)|
                         " verdict and the row numbers in full (the list row shows the verdict only)
                         ELSE VALUE #( mt_issues[ category = 'SUMMARY' ]-explain OPTIONAL ) ).
    DATA(ls_run) = VALUE zcl_aik_run_log=>ty_run( run_id      = mv_run_id
                                                  parent_id   = p_parent
                                                  system_id   = sy-sysid
                                                  repo_url    = COND #( WHEN p_kitonl = abap_true THEN kit_url( ) ELSE p_url )
                                                  run_mode    = COND #( WHEN p_kitonl = abap_true THEN 'KIT_UPDATE'
                                                       WHEN p_uninst = abap_true THEN 'UNINSTALL' ELSE 'INSTALL' )
                                 stage       = COND #( WHEN p_lpusr = abap_true THEN 'USR'
                                                       WHEN p_lpbas = abap_true THEN 'BAS' ELSE 'DEV' )
                                 test_run    = p_test
                                 started_at  = mv_started
                                 finished_at = lv_end
                                 verdict     = mv_light
                                 errors      = mv_errors
                                 warnings    = mv_warnings
                                 open_steps  = mv_open
                                 summary     = lv_summary
                                 run_user    = sy-uname
                                 job_name    = lv_name
                                 job_count   = lv_count
                                 trkorr      = p_trkorr
                                 " what "Installed projects" fills the screen with
                                 root_package = p_all
                                 repos       = run_repo_flags( )
                                 git_dest    = p_gitdst
                                 version     = zcl_aik_descriptor=>gs-version
                                 " only what the system now has: not when the entry repository still waits
                                 " for its branch switch or pull
                                 branch      = COND #( WHEN entry_current( ) = abap_true THEN mv_desc_branch )
                                 commit_sha  = COND #( WHEN entry_current( ) = abap_true THEN mv_desc_sha ) ).
    " during the run only the findings so far; at the end every row with its place in the list
    DATA(lt_log) = mt_log.
    IF i_running = abap_true.
      DATA(lt_all) = it_before.
      APPEND LINES OF mt_issues TO lt_all.
      CLEAR lt_log.
      LOOP AT lt_all INTO DATA(ls_issue).
        DATA(lv_line) = sy-tabix.
        DATA(ls_log) = CORRESPONDING ty_row( ls_issue ).
        ls_log-line_no = lv_line.
        APPEND ls_log TO lt_log.
      ENDLOOP.
    ENDIF.
    LOOP AT lt_log INTO ls_log.
      APPEND VALUE zcl_aik_run_log=>ty_run_item(
        run_id      = mv_run_id
        line_no     = ls_log-line_no
        prio        = ls_log-prio
        status      = status_text( CORRESPONDING #( ls_log ) )
        kind        = ls_log-kind
        category    = ls_log-category
        object      = ls_log-object
        obj_name    = ls_log-obj_name
        devclass    = ls_log-devclass
        info        = ls_log-info
        action      = ls_log-action
        result_text = ls_log-result
        risk        = ls_log-risk
        duration_ms = COND #( WHEN ls_log-status = c_done OR ls_log-status = c_failed
                              THEN VALUE #( mt_durations[ key = |{ ls_log-category } { ls_log-obj_name }| ]-duration OPTIONAL ) )
        list_part   = ls_log-part
        seq         = ls_log-seq
        round       = ls_log-round
        parent_no   = ls_log-parent_no
        short_text  = ls_log-short
        full_text   = ls_log-explain ) TO lt_items.
    ENDLOOP.
    zcl_aik_run_log=>write( is_run = ls_run it_items = lt_items ).
  ENDMETHOD.




  METHOD last_message.
    MESSAGE ID sy-msgid TYPE 'S' NUMBER sy-msgno
      WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4 INTO r.
  ENDMETHOD.


  METHOD short_action.
    r = condense( CONV string( i_action ) ).
    CHECK strlen( r ) > 30.
    " longer texts of the app deployer
    IF r CP 'Record the SU24 values*'.
      r = `Record SU24 values`.
      RETURN.
    ELSEIF r CP 'Remove catalogs and jobs from the menu*'.
      r = `Remove from the role menu`.
      RETURN.
    ENDIF.
    " the API in brackets first, then whole words
    DATA(lv_at) = find( val = r sub = ` (` ).
    IF lv_at > 0.
      r = substring( val = r len = lv_at ).
    ENDIF.
    CHECK strlen( r ) > 30.
    lv_at = find( val = substring( val = r len = 29 ) sub = ` ` occ = -1 ).
    r = |{ substring( val = r len = COND #( WHEN lv_at > 0 THEN lv_at ELSE 28 ) ) } …|.
  ENDMETHOD.


  METHOD without_hash.
    " (?-x): ABAP runs PCRE in extended mode, blanks in the pattern would be ignored
    r = replace( val = condense( CONV string( i_text ) ) pcre = `(?-x)( of| for)? hash [0-9A-F]{20,}` with = `` occ = 0 ).
  ENDMETHOD.


  METHOD done_finding.
    CHECK is_issue-status = c_done AND is_issue-action IS NOT INITIAL AND is_issue-result IS NOT INITIAL.
    DATA(lv_result) = without_hash( is_issue-result ).
    IF is_issue-category = 'SU24_MISSING' OR is_issue-category = 'SU24_UPDATE'.
      FIND PCRE `(?-x)(?<!not )recorded in (\w+)` IN lv_result SUBMATCHES DATA(lv_request).
      DATA(lv_recorded) = xsdbool( sy-subrc = 0 ).
      IF lv_result CS 'unchanged' AND lv_recorded = abap_true.
        r = |SU24 values recorded in { lv_request }|.
        RETURN.
      ELSEIF lv_result CP 'Added:*'.
        r = |SU24 values added, { COND string( WHEN lv_recorded = abap_true THEN |recorded in { lv_request }| ELSE `not recorded` ) }|.
        RETURN.
      ENDIF.
    ENDIF.
    " the finding of a repository starts with its name: the root package is not in the object column
    IF is_issue-category CP 'REPO_*' OR is_issue-category CP 'UNINST_*'.
      FIND PCRE `(?-x)^([^:()]{1,40}): ` IN is_issue-info SUBMATCHES DATA(lv_name).
    ENDIF.
    IF is_issue-category = 'REPO_INITCLASS'.
      lv_result = |init class { condense( CONV string( is_issue-obj_name ) ) } ran|.    " its output is in the details
    ENDIF.
    r = short_finding( VALUE #( category = is_issue-category
                                info     = |{ COND string( WHEN lv_name IS NOT INITIAL THEN |{ lv_name }: | ) }{ lv_result }| ) ).
  ENDMETHOD.


  METHOD short_finding.
    " Finding column of the list: a short verdict - lists of authorizations,
    " objects, files or numbers stay in the details of the row and in the run log
    DATA(lv_info) = condense( CONV string( is_issue-info ) ).
    r = lv_info.
    CASE is_issue-category.
      WHEN 'SUMMARY' OR 'SUMMARY_MORE'.
        RETURN.    " the verdict of the run: always in full
      WHEN 'APP_AUTH'.
        " "User X: OK, has all ... (S_START ...)" -> "X: OK"
        FIND PCRE `(?-x)^User (\S+): (OK|MISSING|nothing to check)` IN lv_info SUBMATCHES DATA(lv_user) DATA(lv_word).
        IF sy-subrc = 0.
          r = |{ lv_user }: { SWITCH string( lv_word WHEN `MISSING` THEN `authorizations missing (details)`
                                                    ELSE lv_word ) }|.
          RETURN.
        ENDIF.
    ENDCASE.
    CHECK strlen( lv_info ) > 70.
    " the main statement: up to the first bracket, list or dash after it
    DATA(lv_cut) = strlen( lv_info ).
    LOOP AT VALUE string_table( ( ` (` ) ( `; ` ) ( ` - ` ) ) INTO DATA(lv_sep).
      DATA(lv_pos) = find( val = lv_info sub = lv_sep off = 20 ).
      IF lv_pos >= 20 AND lv_pos < lv_cut.
        lv_cut = lv_pos.
      ENDIF.
    ENDLOOP.
    IF lv_cut < strlen( lv_info ) AND lv_cut <= 90.
      r = |{ substring( val = lv_info len = lv_cut ) } …|.
      RETURN.
    ENDIF.
    " no separator early enough: cut at a word boundary - a text up to 85 characters stays whole
    " (substring with len 85 dumped on 71 to 85 characters)
    CHECK strlen( lv_info ) > 85.
    DATA(lv_space) = find( val = substring( val = lv_info len = 85 ) sub = ` ` occ = -1 ).
    r = |{ substring( val = lv_info len = COND #( WHEN lv_space > 40 THEN lv_space ELSE 85 ) ) } …|.
  ENDMETHOD.


  METHOD list_part.
    " single abapGit messages are details of another row, never a row of the list
    CHECK is_issue-category <> 'LOG_DETAIL'.
    DATA(lv_fine) = xsdbool( is_issue-status = c_done OR is_issue-status = c_ok ).
    IF is_issue-category = 'SUMMARY'.
      r = c_part_open.
    ELSEIF is_issue-category = 'SUMMARY_MORE'.
      r = c_part_done.
    ELSEIF is_issue-category CP 'PRE_*' OR is_issue-category = 'RUN_STALE'
        OR ( is_issue-action IS INITIAL AND is_issue-kind <> 'Kit itself'
             AND ( is_issue-prio = 0 OR is_issue-category CP 'ROOT_*' OR is_issue-category = 'NO_AUTH_DEV'
                   OR is_issue-category = 'NO_REQUEST' OR is_issue-category = 'NO_ROLE_REQ'
                   OR is_issue-category = 'GIT_DEST' OR is_issue-category = 'GIT_EXIT' OR is_issue-category = 'ABAPGIT_ABSENT'
                   OR is_issue-category = 'LOCKED_IN_REQ' OR is_issue-category = 'TRANSPORT_MIX'
                   OR is_issue-category = 'FAC_MISSING' OR is_issue-category = 'REPO_FOREIGN' ) ).
      r = c_part_pre.
    ELSEIF is_issue-category CP 'PLAN_*'.
      " a test run: the plan is what the run would do. A real run: in place, or still missing
      r = COND #( WHEN lv_fine = abap_true OR ( is_issue-category = 'PLAN_WHAT' AND i_test = abap_false ) THEN c_part_done
                  WHEN i_test = abap_true THEN c_part_run
                  ELSE c_part_open ).
    ELSEIF ( is_issue-category = 'PULL_LOG' OR is_issue-category = 'UNINST_LOG' )
           AND is_issue-status <> c_warn AND is_issue-status <> c_failed.
      r = c_part_run.
    ELSE.
      r = COND #( WHEN lv_fine = abap_true THEN c_part_done ELSE c_part_open ).
    ENDIF.
  ENDMETHOD.


  METHOD list_rank.
    r = COND #( WHEN is_issue-category = 'SUMMARY' THEN 0
                WHEN is_restart( is_issue ) = abap_true THEN 2
                WHEN is_issue-status = c_failed
                  OR ( is_issue-prio = 0 AND is_issue-status <> c_done AND is_issue-status <> c_ok ) THEN 1
                WHEN is_issue-status = c_open OR is_issue-status = c_tested THEN 2
                WHEN is_issue-category = 'NO_AUTH' OR is_issue-category = 'REPO_OLDSRC' OR is_issue-category = 'REPO_DATALOSS'
                  OR is_issue-category = 'REPO_ERROR' OR is_issue-category = 'G4BA_NOPUBL' OR is_issue-category = 'REPO_WAITING' THEN 3
                WHEN is_issue-status = c_warn THEN 4
                ELSE 5 ).
  ENDMETHOD.


  METHOD way_out.
    r = SWITCH #( i_category
      WHEN 'REPO_FOREIGN'  THEN `Repair cannot fix this: remove the other registration in abapGit or choose another package`
      WHEN 'ACT_FOREIGN'   THEN `Repair cannot fix this: uninstall that product, install it again after this project`
      WHEN 'LOCKED_IN_REQ' THEN `Repair cannot fix this: release that request (SE09), then run again`
      WHEN 'ROOT_PARENTS'  THEN `Choose the root package they lie below`
      WHEN 'ROOT_IN_DESC' OR 'ROOT_LOCAL' OR 'ROOT_LANG'
                           THEN `Choose another root package, then run again`
      WHEN 'NO_REQUEST'    THEN `Enter a workbench request, then run again`
      WHEN 'NO_AUTH_DEV' OR 'NO_AUTH'
                           THEN `Hand this over to someone who has the authorization`
      WHEN 'GIT_RESTART'   THEN `Start the kit again with the same settings`
      WHEN 'KIT_RUNNING'   THEN `Start again when the other run has ended` ).
  ENDMETHOD.


  METHOD usual_step.
    r = xsdbool( i_category = 'ROLE_UPDATE' OR i_category = 'BCAT_UPDATE' OR i_category = 'USER_ASSIGN' ).
  ENDMETHOD.


  METHOD list_of.
    DATA(lo_list) = NEW lcl_kit( ).
    lo_list->mt_issues    = it_issues.
    lo_list->mt_durations = it_durations.
    lo_list->ms_list      = is_run.
    lo_list->prepare_list( ).
    rt = lo_list->mt_rows.
  ENDMETHOD.


  METHOD log_of.
    DATA(lo_list) = NEW lcl_kit( ).
    lo_list->mt_issues = it_issues.
    lo_list->ms_list   = is_run.
    lo_list->prepare_list( ).
    rt = lo_list->mt_log.
  ENDMETHOD.


  METHOD prepare_list.
    " every finding is a row of the run log; the list shows them grouped in parts. The findings
    " themselves stay as they are: callers and the next click read them
    CLEAR: mt_log, mt_rows.
    DATA(lv_first) = xsdbool( line_exists( mt_issues[ category = 'REPO_MISSING' ] ) ).
    LOOP AT mt_issues INTO DATA(ls_issue).
      DATA(lv_line) = sy-tabix.
      DATA(ls_row) = CORRESPONDING ty_row( ls_issue ).
      ls_row-line_no = lv_line.
      ls_row-part    = list_part( is_issue = ls_issue i_test = ms_list-test ).
      " what repair cannot fix names its way out in the row
      IF ls_row-result IS INITIAL AND ls_row-status <> c_done AND ls_row-status <> c_ok.
        ls_row-result = way_out( ls_row-category ).
      ENDIF.
      ls_row-round   = VALUE #( mt_durations[ key = |{ ls_issue-category } { ls_issue-obj_name }| ]-round OPTIONAL ).
      ls_row-short   = COND #( WHEN ls_issue-category = 'SUMMARY' AND mv_head IS NOT INITIAL THEN mv_head
                               ELSE short_finding( ls_issue ) ).
      DATA(lv_done_text) = done_finding( ls_issue ).
      IF lv_done_text IS NOT INITIAL.
        ls_row-short = lv_done_text.
      ENDIF.
      " "critical" made readers of a first installation stop at steps every one of them has
      IF lv_first = abap_true AND ls_issue-risk = 'CRITICAL' AND usual_step( ls_issue-category ) = abap_true
         AND ls_issue-status <> c_done AND ls_issue-status <> c_failed.
        ls_row-short = |{ condense( CONV string( ls_row-short ) ) } - normal on a first installation|.
      ENDIF.
      APPEND ls_row TO mt_log.
    ENDLOOP.
    combine_rows( ).
    add_headings( ).
    order_rows( ).
  ENDMETHOD.


  METHOD add_parent.
    DATA(ls_row) = is_row.
    ls_row-line_no = lines( mt_log ) + 1.
    " prio 0 is a blocker for every reader of the run log
    ls_row-prio = nmax( val1 = 1 val2 = ls_row-prio ).
    LOOP AT mt_log ASSIGNING FIELD-SYMBOL(<ls_child>) WHERE parent_no = 0.
      CHECK line_exists( it_lines[ table_line = <ls_child>-line_no ] ).
      <ls_child>-parent_no = ls_row-line_no.
    ENDLOOP.
    APPEND ls_row TO mt_log.
  ENDMETHOD.


  METHOD combine_rows.
    " "nothing to do" buried the few rows that matter under ~60 green ones: three or more fine rows of
    " one category, or five or more executed steps (e.g. 28 PKG_ATTR on a fresh installation), are one
    " row. It lists them, the run log keeps each. Rows with something to do or to read always stand alone
    TYPES: BEGIN OF ty_group,
             category TYPE ty_issue-category,
             acted    TYPE abap_bool,
             count    TYPE i,
           END OF ty_group.
    DATA lt_group TYPE SORTED TABLE OF ty_group WITH UNIQUE KEY category acted.
    LOOP AT mt_log INTO DATA(ls_row) WHERE part = c_part_done AND ( status = c_ok OR status = c_done )
                                       AND category <> 'PLAN_WHAT' AND category <> 'REPO_I18N' AND category <> 'REPO_PULL'.
      DATA(ls_new) = VALUE ty_group( category = ls_row-category acted = xsdbool( ls_row-action IS NOT INITIAL ) ).
      READ TABLE lt_group ASSIGNING FIELD-SYMBOL(<ls_group>) WITH TABLE KEY category = ls_new-category acted = ls_new-acted.
      IF sy-subrc <> 0.
        INSERT ls_new INTO TABLE lt_group ASSIGNING <ls_group>.
      ENDIF.
      <ls_group>-count += 1.
    ENDLOOP.
    LOOP AT lt_group INTO DATA(ls_group) WHERE count >= 2.
      " SU24 steps with the same finding are one row from two on
      DATA(lv_same) = ``.
      IF ls_group-acted = abap_true AND ls_group-category CP 'SU24_*'.
        LOOP AT mt_log INTO ls_row WHERE part = c_part_done AND category = ls_group-category AND status = c_done AND action IS NOT INITIAL.
          IF lv_same IS INITIAL.
            lv_same = condense( CONV string( ls_row-short ) ).
          ELSEIF lv_same <> condense( CONV string( ls_row-short ) ).
            CLEAR lv_same.
            EXIT.
          ENDIF.
        ENDLOOP.
      ENDIF.
      CHECK lv_same IS NOT INITIAL OR ( ls_group-acted = abap_false AND ls_group-count >= 3 ) OR ls_group-count >= 5.
      DATA(lt_lines) = VALUE tt_line_no( ).
      DATA(ls_keep)  = VALUE ty_row( ).
      DATA(lv_list)  = ``.
      LOOP AT mt_log INTO ls_row WHERE part = c_part_done AND category = ls_group-category AND ( status = c_ok OR status = c_done ).
        CHECK xsdbool( ls_row-action IS NOT INITIAL ) = ls_group-acted.
        IF lt_lines IS INITIAL.
          ls_keep = ls_row.
        ENDIF.
        INSERT ls_row-line_no INTO TABLE lt_lines.
        IF ls_row-status = c_done.
          ls_keep-status = c_done.    " one of them changed: the row is green
        ENDIF.
        lv_list = |{ lv_list }{ COND string( WHEN lv_list IS NOT INITIAL THEN `; ` ) }| &&
                  |{ condense( CONV string( ls_row-obj_name ) ) }: | &&
                  condense( COND string( WHEN ls_group-acted = abap_true THEN ls_row-result ELSE ls_row-info ) ).
      ENDLOOP.
      DATA(lv_info) = COND string(
        WHEN lv_same IS NOT INITIAL
          THEN |{ lv_same } ({ ls_group-count } apps and job catalogs)|
        WHEN ls_group-acted = abap_true
          THEN |{ ls_group-count } done: { ls_keep-action }| &&
               |{ COND string( WHEN ls_group-category = 'FIORI_AUTH' THEN ` (service bindings the repositories ship)` ) }|
        WHEN ms_list-uninst = abap_true AND ls_group-category CP 'PLAN_*'
          THEN |{ ls_group-count } | && SWITCH string( ls_group-category
                 WHEN 'PLAN_APP'     THEN `apps: launchpad app and SU24 values removed`
                 WHEN 'PLAN_REPO'    THEN `repositories: uninstalled`
                 WHEN 'PLAN_CATALOG' THEN `catalogs: removed`
                 WHEN 'PLAN_JOB'     THEN `job catalogs: SU24 values removed`
                 ELSE |rows { ls_group-category }: gone| )
        ELSE |{ ls_group-count } | && SWITCH string( ls_group-category
                 WHEN 'APP_AUTH'     THEN `apps and job catalogs: the user has all authorizations`
                 WHEN 'PLAN_APP'     THEN `apps: launchpad app and SU24 values as wanted`
                 WHEN 'PLAN_REPO'    THEN `repositories: as wanted`
                 WHEN 'PLAN_CATALOG' THEN `catalogs: as wanted`
                 WHEN 'PLAN_JOB'     THEN `job catalogs: SU24 values as wanted`
                 ELSE |rows { ls_group-category }: fine| ) ).
      " no object of its own: readers of the run log look for a category with a name (LAST_DONE), they
      " must never take this row for the step on the root package
      CLEAR: ls_keep-object, ls_keep-obj_name, ls_keep-devclass.
      ls_keep-info     = lv_info.
      ls_keep-short    = lv_info.
      ls_keep-explain  = |{ lv_list }. { explain( ls_group-category ) }|.
      CLEAR: ls_keep-result, ls_keep-round.
      add_parent( is_row = ls_keep it_lines = lt_lines ).
    ENDLOOP.
    " translations: one row with the count per repository
    CLEAR: lt_lines, ls_keep, lv_list.
    DATA(lv_i18n) = ``.
    LOOP AT mt_log INTO ls_row WHERE category = 'REPO_I18N'.
      IF lt_lines IS INITIAL.
        ls_keep = ls_row.
      ENDIF.
      INSERT ls_row-line_no INTO TABLE lt_lines.
      FIND PCRE `(?-x)^(.+?): (\d+) translation` IN ls_row-info SUBMATCHES DATA(lv_repo) DATA(lv_files).
      lv_i18n = |{ lv_i18n }{ COND string( WHEN lv_i18n IS NOT INITIAL THEN `, ` ) }| &&
                COND string( WHEN sy-subrc = 0 THEN |{ lv_repo } { lv_files }| ELSE condense( CONV string( ls_row-obj_name ) ) ).
      lv_list = |{ lv_list }{ COND string( WHEN lv_list IS NOT INITIAL THEN `; ` ) }{ condense( CONV string( ls_row-info ) ) }|.
    ENDLOOP.
    CHECK lines( lt_lines ) > 1.
    ls_keep-info     = |Translation files not imported by abapGit: { lv_i18n } - these texts stay as they were; maintain them in the system (SE63)|.
    ls_keep-short    = |Translation files not imported by abapGit: { lv_i18n }|.
    ls_keep-explain  = |{ lv_list }. { explain( 'REPO_I18N' ) }|.
    CLEAR: ls_keep-object, ls_keep-obj_name, ls_keep-devclass.
    add_parent( is_row = ls_keep it_lines = lt_lines ).
  ENDMETHOD.


  METHOD add_headings.
    DATA lt_lines TYPE tt_line_no.
    " 1 prerequisites: only one line when all of them are fine
    DATA(lv_total) = 0.
    DATA(lv_fine)  = 0.
    DATA(lv_rest)  = 0.
    DATA(lv_hint)  = ``.
    DATA(lv_failed) = abap_false.
    DATA(lv_list)  = ``.
    LOOP AT mt_log INTO DATA(ls_row) WHERE part = c_part_pre AND parent_no = 0.
      INSERT ls_row-line_no INTO TABLE lt_lines.
      lv_list = |{ lv_list }{ COND string( WHEN lv_list IS NOT INITIAL THEN `; ` ) }{ condense( CONV string( ls_row-info ) ) }|.
      IF ls_row-status = c_ok OR ls_row-status = c_done.
        lv_total += 1.
        lv_fine  += 1.
      ELSEIF ls_row-status = c_hint AND ls_row-prio > 0.
        lv_rest += 1.
        IF lv_hint IS INITIAL.
          lv_hint = condense( |{ topic( ls_row-category ) } { COND string( WHEN ls_row-obj_name <> ms_list-root THEN ls_row-obj_name ) }| ).
        ENDIF.
      ELSE.
        lv_total += 1.
        IF list_rank( CORRESPONDING #( ls_row ) ) = 1.
          lv_failed = abap_true.
        ENDIF.
      ENDIF.
    ENDLOOP.
    IF lt_lines IS NOT INITIAL.
      DATA(lv_text) = COND string( WHEN lv_total = 0 THEN |{ lv_rest } to read|
                                   " "all" only when nothing else stands below it
                                   WHEN lv_fine = lv_total AND lv_rest = 0 THEN |All { lv_total } fine|
                                   WHEN lv_fine = lv_total AND lv_rest = 1 THEN |{ lv_total } fine, 1 hint: { lv_hint }|
                                   WHEN lv_fine = lv_total THEN |{ lv_total } fine, { lv_rest } hints: { lv_hint }, …|
                                   ELSE |{ lv_fine } of { lv_total } fine| ).
      add_parent( is_row   = VALUE #( kind = 'Part' category = 'PART_PRE' part = c_part_pre info = lv_text short = lv_text
                                      status = COND #( WHEN lv_failed = abap_true THEN c_failed
                                                       WHEN lv_fine < lv_total THEN c_warn ELSE c_ok )
                                      explain = |{ lv_list }. { explain( 'PART_PRE' ) }| )
                  it_lines = COND #( WHEN lv_fine = lv_total AND lv_rest = 0 THEN lt_lines ) ).
    ENDIF.

    " 2 the run: one row per round with what it achieved, then the checks
    DATA lt_rounds TYPE SORTED TABLE OF i WITH UNIQUE KEY table_line.
    LOOP AT mt_log INTO ls_row WHERE round > 0.
      INSERT ls_row-round INTO TABLE lt_rounds.
    ENDLOOP.
    LOOP AT lt_rounds INTO DATA(lv_round).
      round_text( EXPORTING i_round = lv_round
                  IMPORTING e_text = lv_text e_failed = DATA(lv_errors) e_details = lv_list ).
      add_parent( VALUE #( kind = 'Run' category = 'RUN_ROUND' part = c_part_run round = lv_round
                           status = COND #( WHEN lv_errors > 0 THEN c_failed ELSE c_done )
                           info = lv_text short = lv_text explain = |{ lv_list }. { explain( 'RUN_ROUND' ) }| ) ).
    ENDLOOP.
    DATA(lv_checks) = ``.
    CLEAR lv_errors.
    DATA(lv_warned) = abap_false.
    LOOP AT VALUE string_table( ( `REPO_INITCLASS` ) ( `VERIFY_UNIT` ) ( `VERIFY_ATC` ) ) INTO DATA(lv_check).
      DATA(lv_seen) = 0.
      DATA(lv_open) = 0.
      LOOP AT mt_log INTO ls_row WHERE category = lv_check AND line_no <= lines( mt_issues ).
        lv_seen += 1.
        IF ls_row-part = c_part_open AND ls_row-status <> c_hint.
          lv_open += 1.
        ENDIF.
        IF ls_row-status = c_failed.
          lv_errors += 1.
        ENDIF.
      ENDLOOP.
      CHECK lv_seen > 0.
      lv_warned = xsdbool( lv_warned = abap_true OR lv_open > 0 ).
      lv_checks = |{ lv_checks }{ COND string( WHEN lv_checks IS NOT INITIAL THEN `, ` ) }| &&
                  SWITCH string( lv_check WHEN 'REPO_INITCLASS' THEN `init classes` WHEN 'VERIFY_UNIT' THEN `unit tests` ELSE `ATC` ) &&
                  COND string( WHEN lv_open > 0 THEN ` (see below)` ELSE ` fine` ).
    ENDLOOP.
    IF lv_checks IS NOT INITIAL AND ms_list-test = abap_false.
      lv_checks = to_upper( substring( val = lv_checks len = 1 ) ) && substring( val = lv_checks off = 1 ).
      add_parent( VALUE #( kind = 'Run' category = 'RUN_CHECKS' part = c_part_run
                           status = COND #( WHEN lv_errors > 0 THEN c_failed WHEN lv_warned = abap_true THEN c_warn ELSE c_done )
                           info = lv_checks short = lv_checks explain = explain( 'RUN_CHECKS' ) ) ).
    ENDIF.
    IF lt_rounds IS NOT INITIAL OR ms_list-test = abap_true OR lv_checks IS NOT INITIAL.
      DELETE lt_rounds WHERE table_line = c_round_click.
      lv_text = |{ COND string( WHEN ms_list-test = abap_true THEN `Test run, the run itself changed nothing`
                                WHEN lines( lt_rounds ) = 1 THEN `1 round`
                                WHEN lt_rounds IS INITIAL THEN `Nothing to do`
                                ELSE |{ lines( lt_rounds ) } rounds| ) }| &&
                COND string( WHEN ms_list-seconds > 0
                             THEN |, { ms_list-seconds DIV 60 WIDTH = 2 ALIGN = RIGHT PAD = '0' }:| &&
                                  |{ ms_list-seconds MOD 60 WIDTH = 2 ALIGN = RIGHT PAD = '0' } min| ).
      add_parent( VALUE #( kind = 'Part' category = 'PART_RUN' part = c_part_run status = c_ok
                           info = lv_text short = lv_text explain = explain( 'PART_RUN' ) ) ).
    ENDIF.

    " 3 the result row is the heading of the open points; what is done and in place comes last
    lv_total = 0.
    LOOP AT mt_log TRANSPORTING NO FIELDS WHERE part = c_part_done AND category <> 'SUMMARY_MORE' AND line_no <= lines( mt_issues ).
      lv_total += 1.
    ENDLOOP.
    CHECK lv_total > 0.
    lv_text = |{ lv_total } done or in place|.
    add_parent( VALUE #( kind = 'Part' category = 'PART_DONE' part = c_part_done status = c_ok
                         info = lv_text short = lv_text explain = explain( 'PART_DONE' ) ) ).
  ENDMETHOD.


  METHOD round_text.
    " what one round achieved: pulled repositories by name, packages as a number, other steps by their action
    TYPES: BEGIN OF ty_step,
             action TYPE string,
             count  TYPE i,
             name   TYPE string,
           END OF ty_step.
    DATA lt_steps TYPE STANDARD TABLE OF ty_step WITH EMPTY KEY.
    DATA lt_parts TYPE string_table.
    DATA(lv_packages) = 0.
    CLEAR: e_text, e_failed, e_details.
    LOOP AT mt_log INTO DATA(ls_row) WHERE round = i_round AND category NP 'RUN_*' AND line_no <= lines( mt_issues ).
      e_details = |{ e_details }{ COND string( WHEN e_details IS NOT INITIAL THEN `; ` ) }| &&
                  |{ condense( CONV string( ls_row-action ) ) } { condense( CONV string( ls_row-obj_name ) ) }: { condense( CONV string( ls_row-result ) ) }|.
      IF ls_row-status = c_failed.
        e_failed += 1.
        CONTINUE.
      ENDIF.
      CHECK ls_row-status = c_done.
      CASE ls_row-category.
        WHEN 'REPO_PULL' OR 'REPO_TAKEOVER'.
          APPEND |"{ repo_label( CONV #( ls_row-obj_name ) ) }" pulled| TO lt_parts.
        WHEN 'PKG_MISSING'.
          lv_packages += 1.
        WHEN OTHERS.
          READ TABLE lt_steps ASSIGNING FIELD-SYMBOL(<ls_step>) WITH KEY action = CONV string( ls_row-action ).
          IF sy-subrc <> 0.
            APPEND VALUE #( action = ls_row-action name = condense( CONV string( ls_row-obj_name ) ) ) TO lt_steps ASSIGNING <ls_step>.
          ENDIF.
          <ls_step>-count += 1.
      ENDCASE.
    ENDLOOP.
    IF lv_packages > 0.
      INSERT |{ lv_packages } package{ COND string( WHEN lv_packages > 1 THEN `s` ) } created| INTO lt_parts INDEX 1.
    ENDIF.
    SORT lt_steps BY count DESCENDING action.
    LOOP AT lt_steps INTO DATA(ls_step).
      APPEND |{ ls_step-action }{ COND string( WHEN ls_step-count > 1 THEN | ({ ls_step-count })| ELSE |: { ls_step-name }| ) }| TO lt_parts.
    ENDLOOP.
    LOOP AT lt_parts INTO DATA(lv_part) TO 4.
      e_text = |{ e_text }{ COND string( WHEN e_text IS NOT INITIAL THEN `, ` ) }{ lv_part }|.
    ENDLOOP.
    IF lines( lt_parts ) > 4.
      e_text = |{ e_text }, { lines( lt_parts ) - 4 } more|.
    ENDIF.
    IF lt_parts IS INITIAL AND e_failed = 0.
      e_text = `no step completed`.
    ENDIF.
    IF e_failed > 0.
      e_text = |{ e_text }{ COND string( WHEN e_text IS NOT INITIAL THEN `, ` ) }{ e_failed } failed|.
    ENDIF.
  ENDMETHOD.


  METHOD order_rows.
    " prerequisites, run, result with the open points, then what is done - the place of every row is
    " stored with it
    TYPES: BEGIN OF ty_sort,
             part TYPE i,
             rank TYPE i,
             prio TYPE i,
             no   TYPE i,
           END OF ty_sort.
    DATA lt_sort TYPE STANDARD TABLE OF ty_sort WITH EMPTY KEY.
    LOOP AT mt_log INTO DATA(ls_row) WHERE part <> space AND parent_no = 0.
      DATA(ls_sort) = VALUE ty_sort( prio = ls_row-prio no = ls_row-line_no ).
      ls_sort-part = SWITCH #( ls_row-part WHEN c_part_pre THEN 1 WHEN c_part_run THEN 2 WHEN c_part_open THEN 3 ELSE 4 ).
      ls_sort-rank = COND #( WHEN ls_row-category CP 'PART_*' THEN -1
                             WHEN ls_row-category = 'RUN_ROUND'    THEN ls_row-round
                             WHEN ls_row-category = 'RUN_CHECKS'   THEN 50
                             WHEN ls_row-category = 'PLAN_WHAT'    THEN 0
                             WHEN ls_row-part = c_part_run         THEN 60
                             WHEN ls_row-category = 'SUMMARY_MORE' THEN 99
                             WHEN ls_row-part = c_part_done        THEN COND #( WHEN ls_row-kind = 'Kit itself' THEN 90
                                                                                ELSE story_rank( CORRESPONDING #( ls_row ) ) )
                             ELSE list_rank( CORRESPONDING #( ls_row ) ) ).
      APPEND ls_sort TO lt_sort.
    ENDLOOP.
    SORT lt_sort BY part rank prio no.
    LOOP AT lt_sort INTO ls_sort.
      DATA(lv_seq) = sy-tabix.
      READ TABLE mt_log ASSIGNING FIELD-SYMBOL(<ls_log>) INDEX ls_sort-no.    " LINE_NO is the index
      <ls_log>-seq = lv_seq.
      row_look( CHANGING cs_row = <ls_log> ).
      APPEND <ls_log> TO mt_rows.
    ENDLOOP.
  ENDMETHOD.


  METHOD row_look.
    " icon, colour, topic and the step to click: always from the stored fields of the row, so a run
    " opened later looks the same. Errors red, open steps and warnings yellow, changes green
    DATA(ls_issue) = CORRESPONDING ty_issue( cs_row ).
    DATA(ls_color) = VALUE lvc_s_colo( ).
    CLEAR: cs_row-click, cs_row-t_color, cs_row-about.
    " the finding of a done step says it already: not twice (the details keep the full result)
    cs_row-shown = COND #( WHEN cs_row-short IS INITIAL OR cs_row-short <> done_finding( ls_issue )
                           THEN without_hash( cs_row-result ) ).
    cs_row-icon  = cs_row-status.
    cs_row-topic = COND #( WHEN cs_row-category <> 'RUN_ROUND'    THEN topic( cs_row-category )
                           WHEN cs_row-round = c_round_click      THEN `By click`
                           ELSE |Round { cs_row-round }| ).
    IF cs_row-category CP 'PART_*'.
      ls_color = VALUE #( col = col_key int = 1 ).
      IF cs_row-category <> 'PART_PRE'.
        CLEAR cs_row-icon.
      ENDIF.
    ELSEIF cs_row-category = 'SUMMARY'.
      " warnings make a green result yellow; the run log verdict stays G
      DATA(lv_yellow) = xsdbool( ms_list-light = 'Y' OR ( ms_list-light = 'G' AND ms_list-warnings > 0 ) ).
      ls_color = VALUE #( col = COND #( WHEN ms_list-light = 'R'      THEN col_negative
                                        WHEN lv_yellow = abap_true THEN col_total
                                        ELSE col_positive )
                          int = 1 ).
      " a LED, not the traffic light: that one was unreadable on the coloured row
      cs_row-icon = COND #( WHEN ms_list-light = 'R' THEN '@5C@' WHEN lv_yellow = abap_true THEN c_waiting ELSE c_done ).
    ELSEIF is_restart( ls_issue ) = abap_true.
      " nothing broken, start again: yellow like an open step
      ls_color = VALUE #( col = col_total ).
      cs_row-icon = c_waiting.
    ELSEIF list_rank( ls_issue ) = 1.
      " a blocker is an error: red with the error icon, as counted in the summary
      ls_color = VALUE #( col = col_negative ).
      cs_row-icon = c_failed.
    ELSEIF ( ls_issue-category = 'PKG_MISSING' OR ls_issue-category = 'REPO_MISSING' OR ls_issue-category = 'REPO_WAITING' )
           AND ls_issue-result NS 'GO NEEDED' AND ls_issue-status <> c_done.
      " the plan of a fresh installation, no problem: no warning color, the plan icon
      cs_row-icon = c_plan.
    ELSEIF ls_issue-category CP 'PLAN_*' AND ls_issue-status = c_hint.
      " a plan row that the run changes is no hint to read: no icon, the text says what happens
      CLEAR cs_row-icon.
    ELSEIF ls_issue-status = c_open OR ls_issue-status = c_warn.
      " an open step waits (yellow LED); red stays for errors
      ls_color = VALUE #( col = col_total ).
      IF ls_issue-status = c_open.
        cs_row-icon = c_waiting.
      ENDIF.
    ELSEIF ls_issue-status = c_done.
      " green only where the run created, changed or fixed something; "already there" stays neutral
      ls_color = VALUE #( col = col_positive ).
    ENDIF.
    IF ls_color IS NOT INITIAL.
      cs_row-t_color = VALUE #( ( color = ls_color ) ).
    ENDIF.
    " the action only where a click runs it: an open step, never one that is done
    IF cs_row-part = c_part_open AND ls_issue-status <> c_done.
      cs_row-click = ls_issue-action.
    ENDIF.
    IF cs_row-click IS INITIAL AND ( cs_row-category = 'SU24_DIFFERS' OR cs_row-category = 'SU24_EMPTY' )
       AND cs_row-obj_name IS NOT INITIAL.
      cs_row-click = c_su24.
    ENDIF.
    " the root package on almost every row says nothing: the object only where it informs
    IF ls_issue-obj_name <> ms_list-root OR ls_issue-category CP 'ROOT_*'.
      cs_row-about = ls_issue-obj_name.
    ENDIF.
  ENDMETHOD.


  METHOD list_title.
    " a title keeps about 70 characters: the short verdict first, the kit after it when it fits
    r = COND #( WHEN mv_head IS NOT INITIAL THEN mv_head ELSE mv_verdict ).
    DATA(lv_kit) = | - abapGit Installation Kit { c_version }|.
    IF strlen( r ) + strlen( lv_kit ) <= 70.
      r = r && lv_kit.
    ENDIF.
  ENDMETHOD.


  METHOD add_prerequisites.
    " what is fine, so the part says what was checked; what is not has its own row (NO_REQUEST, ...)
    CHECK p_kitonl = abap_false AND NOT line_exists( mt_issues[ category = 'KIT_RUNNING' ] ).
    IF abapgit_installed( ) = abap_true.
      add( i_kind = c_install i_category = 'PRE_ABAPGIT' i_object = 'CLAS' i_name = 'ZCL_ABAPGIT_REPO_SRV' i_ok = abap_true
           i_info = `abapGit developer version installed` ).
    ENDIF.
    IF mv_desc_sha IS NOT INITIAL AND NOT line_exists( mt_issues[ category = 'REPO_ERROR' ] ).
      add( i_kind = c_install i_category = 'PRE_GITHUB' i_object = 'DEVC' i_name = CONV #( p_all ) i_ok = abap_true
           i_info = `GitHub reachable, installation descriptor read` ).
    ENDIF.
    IF p_all IS NOT INITIAL AND NOT line_exists( mt_issues[ category = 'NO_AUTH_DEV' ] ) AND developer_allowed( ) = abap_true.
      add( i_kind = c_install i_category = 'PRE_AUTH' i_object = 'DEVC' i_name = CONV #( p_all ) i_ok = abap_true
           i_info = |You may develop in { p_all }| ).
    ENDIF.
    IF p_trkorr IS NOT INITIAL AND NOT line_exists( mt_issues[ category = 'NO_REQUEST' ] ).
      IF request_open( ) = abap_true.
        add( i_kind = c_install i_category = 'PRE_REQUEST' i_object = 'TRKO' i_name = CONV #( p_trkorr ) i_ok = abap_true
             i_info = |Request { p_trkorr } open| ).
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD display.
    " the result list may stay open for long: other runs may start meanwhile (a click locks again)
    unlock_run( ).
    IF mt_rows IS INITIAL.
      prepare_list( ).
    ENDIF.
    IF sy-batch = abap_true.
      build_list( ).    " background: the list alone (spool)
      RETURN.
    ENDIF.
    " dialog: the list above, the details of the chosen row below (screen 2000, see LIST_OUTPUT)
    go_list = me.
    t_list = list_title( ).
    CALL SELECTION-SCREEN 2000.
    IF mo_dock IS BOUND.
      mo_dock->free( EXCEPTIONS OTHERS = 1 ).
    ENDIF.
    CLEAR: mo_dock, mo_html, mo_alv, go_list.
  ENDMETHOD.


  METHOD clean_text.
    " verdict texts of runs saved before 4754559
    r = replace( val = i_text sub = ` - see the warnings` with = `` occ = 0 ).
    r = replace( val = r sub = ` - see the open steps` with = `` occ = 0 ).
  ENDMETHOD.


  METHOD story_rank.
    " rows that need attention first (0), then the story of the project in place
    " a run that completes a stopped one says so right below the result
    IF is_issue-action IS NOT INITIAL OR is_issue-status = c_failed OR is_issue-status = c_open
       OR is_issue-status = c_warn OR is_issue-prio = 0 OR is_issue-category = 'RUN_STALE'.
      r = 0.
      RETURN.
    ENDIF.
    r = SWITCH #( topic( is_issue-category )
                  WHEN `Plan`           THEN 1
                  WHEN `Root package`   THEN 2
                  WHEN `Repositories`   THEN 3
                  WHEN `Apps`           THEN 4
                  WHEN `Job catalogs`   THEN 5
                  WHEN `Catalog`        THEN 6
                  WHEN `Authorizations` THEN 7
                  WHEN `Launchpad`      THEN 8
                  WHEN `Uninstall`      THEN 9
                  WHEN `Transport`      THEN 10
                  WHEN `Unit tests`     THEN 12
                  WHEN `ATC`            THEN 13
                  WHEN `Translations`   THEN 14
                  ELSE 11 ).
  ENDMETHOD.


  METHOD topic.
    " readable label of a category for the list; the technical key stays in the column Category
    " (hidden in the dialog, shown with the layout) and in the run log
    r = SWITCH #( i_category
          WHEN 'SUMMARY'      THEN `Result`
          WHEN 'SUMMARY_MORE' THEN `Run details`
          WHEN 'RUN_STALE'    THEN `Previous run`
          WHEN 'PART_PRE'     THEN `Prerequisites`
          WHEN 'PART_RUN'     THEN `Run`
          WHEN 'PART_DONE'    THEN `In place`
          WHEN 'RUN_CHECKS'   THEN `Checks`
          WHEN 'PRE_ABAPGIT'  THEN `abapGit`
          WHEN 'PRE_GITHUB'   THEN `GitHub`
          WHEN 'PRE_AUTH'     THEN `Authorizations`
          WHEN 'PRE_REQUEST'  THEN `Transport`
          WHEN 'PLAN_WHAT'    THEN `Plan`
          WHEN 'PLAN_APP'     THEN `Apps`
          WHEN 'PLAN_JOB' OR 'UNINST_JOB' OR 'UNINST_JOB_RUN' THEN `Job catalogs`
          WHEN 'PLAN_CATALOG' OR 'LP_CATALOG' OR 'BCAT_UPDATE' OR 'UNINST_BCAT' THEN `Catalog`
          WHEN 'APP_AUTH' OR 'FIORI_AUTH' OR 'AUTH_REQUEST' OR 'NO_AUTH' OR 'UNINST_AUTH' OR 'SU24_EMPTY'
            OR 'SU24_MISSING' OR 'SU24_UPDATE' OR 'SU24_DIFFERS' OR 'SU24_WAITING' THEN `Authorizations`
          WHEN 'DEPLOYER' OR 'CONTENT' OR 'CONTENT_ERROR' OR 'FAC_MISSING' OR 'ROLE_UPDATE' OR 'USER_ASSIGN'
            OR 'GW_CACHE' OR 'LP_APP_HIDDEN' OR 'ROLE_NEXT' OR 'NO_ROLE_REQ' OR 'UNINST_LP' OR 'UNINST_LP_REF' OR 'UNINST_ROLE' OR 'UNINST_USER'
            OR 'UNINST_MENU' OR 'SRVB_NO_G4BA' OR 'G4BA_NOHASH' OR 'G4BA_NOPUBL' THEN `Launchpad`
          WHEN 'VERIFY_UNIT' THEN `Unit tests`
          WHEN 'VERIFY_ATC'  THEN `ATC`
          WHEN 'REPO_I18N'   THEN `Translations`
          WHEN 'DESC_ROOT'   THEN `Root package`
          WHEN 'DESC_OLDNAMES' THEN `Descriptor`
          WHEN 'NO_REQUEST' OR 'REQUEST_SHARED' OR 'TRANSPORT_MIX' OR 'LOCKED_IN_REQ' OR 'RELEASE_OBJ' OR 'WORKLIST'
            OR 'TO_WORKLIST' OR 'LOCK_ORPHAN' OR 'PKG_RECORD' THEN `Transport`
          WHEN 'PLAN_REPO' OR 'PULL_LOG' OR 'ABAPGIT_ABSENT' OR 'GIT_DEST' OR 'GIT_EXIT' OR 'UNINST_REPO'
            OR 'UNINST_PKG' THEN `Repositories` ).
    CHECK r IS INITIAL.
    r = COND #( WHEN i_category CP 'ROOT_*'   THEN `Root package`
                WHEN i_category CP 'REPO_*' OR i_category CP 'PKG_*' THEN `Repositories`
                WHEN i_category CP 'KIT_*'    THEN `Kit`
                WHEN i_category CP 'UNINST_*' THEN `Uninstall`
                ELSE `Checks` ).
  ENDMETHOD.


  METHOD build_list.
    " the list: full screen without parent (background), else in the upper part of screen 2000
    TRY.
        IF io_parent IS BOUND.
          cl_salv_table=>factory( EXPORTING r_container  = io_parent
                                  IMPORTING r_salv_table = mo_alv
                                  CHANGING  t_table      = mt_rows ).
        ELSE.
          cl_salv_table=>factory( IMPORTING r_salv_table = mo_alv
                                  CHANGING  t_table      = mt_rows ).
        ENDIF.
      CATCH cx_salv_msg.
        RETURN.
    ENDTRY.

    mo_alv->get_functions( )->set_all( abap_true ).
    mo_alv->get_display_settings( )->set_list_header( CONV #( list_title( ) ) ).
    mo_alv->get_display_settings( )->set_striped_pattern( abap_true ).

    DATA(lo_columns) = mo_alv->get_columns( ).
    lo_columns->set_optimize( abap_true ).
    TRY.
        lo_columns->set_color_column( 'T_COLOR' ).
      CATCH cx_salv_data_error.
    ENDTRY.
    TRY.
        DATA(lo_status) = CAST cl_salv_column_table( lo_columns->get_column( 'ICON' ) ).
        lo_status->set_icon( abap_true ).
        lo_status->set_long_text( 'Status' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'PRIO' ) )->set_long_text( 'Prio' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'KIND' ) )->set_long_text( 'Kind' ).
        DATA(lo_category) = CAST cl_salv_column_table( lo_columns->get_column( 'CATEGORY' ) ).
        lo_category->set_long_text( 'Category' ).
        DATA(lo_topic) = CAST cl_salv_column_table( lo_columns->get_column( 'TOPIC' ) ).
        lo_topic->set_long_text( 'Topic' ).
        lo_topic->set_medium_text( 'Topic' ).
        lo_topic->set_short_text( 'Topic' ).
        DATA(lv_position) = 0.
        LOOP AT VALUE string_table( ( `ICON` ) ( `TOPIC` ) ( `SHORT` ) ( `CLICK` ) ( `SHOWN` ) ( `RESULT` ) ( `ABOUT` ) ) INTO DATA(lv_column).
          lv_position += 1.
          lo_columns->set_column_position( columnname = CONV #( lv_column ) position = lv_position ).
        ENDLOOP.
        DATA(lo_about) = CAST cl_salv_column_table( lo_columns->get_column( 'ABOUT' ) ).
        lo_about->set_long_text( 'Object' ).
        lo_about->set_medium_text( 'Object' ).
        lo_about->set_short_text( 'Object' ).
        " technical fields of the run log row: never in the list
        LOOP AT VALUE string_table( ( `STATUS` ) ( `PART` ) ( `SEQ` ) ( `LINE_NO` ) ( `PARENT_NO` ) ( `ROUND` ) ) INTO lv_column.
          lo_columns->get_column( CONV #( lv_column ) )->set_technical( abap_true ).
        ENDLOOP.
        CAST cl_salv_column_table( lo_columns->get_column( 'INFO' ) )->set_long_text( 'Full finding' ).
        DATA(lo_info) = CAST cl_salv_column_table( lo_columns->get_column( 'SHORT' ) ).
        lo_info->set_long_text( 'Finding' ).
        lo_info->set_medium_text( 'Finding' ).
        lo_info->set_short_text( 'Finding' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'RESULT' ) )->set_long_text( 'Full result' ).
        DATA(lo_shown) = CAST cl_salv_column_table( lo_columns->get_column( 'SHOWN' ) ).
        lo_shown->set_long_text( 'Result' ).
        lo_shown->set_medium_text( 'Result' ).
        lo_shown->set_short_text( 'Result' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'RISK' ) )->set_long_text( 'Risk' ).
        CAST cl_salv_column_table( lo_columns->get_column( 'EXPLAIN' ) )->set_long_text( 'Explanation (effect, transport)' ).
        " the list says what each row is about; the rest is in the details below (columns can be
        " shown again with the layout). In the background (no details) all columns stay
        IF io_parent IS BOUND.
          lo_category->set_cell_type( if_salv_c_cell_type=>hotspot ).
          lo_info->set_cell_type( if_salv_c_cell_type=>hotspot ).
          lo_topic->set_cell_type( if_salv_c_cell_type=>hotspot ).
          " the readable topic instead of the technical category; the Action and Result
          " columns go when no row has one
          DATA(lt_hide) = VALUE string_table( ( `PRIO` ) ( `KIND` ) ( `OBJECT` ) ( `DEVCLASS` ) ( `RISK` ) ( `EXPLAIN` )
                                              ( `CATEGORY` ) ( `INFO` ) ( `ACTION` ) ( `OBJ_NAME` ) ( `RESULT` ) ).
          LOOP AT mt_rows TRANSPORTING NO FIELDS WHERE click IS NOT INITIAL.
            EXIT.
          ENDLOOP.
          IF sy-subrc <> 0.
            APPEND `CLICK` TO lt_hide.
          ENDIF.
          LOOP AT mt_rows TRANSPORTING NO FIELDS WHERE shown IS NOT INITIAL.
            EXIT.
          ENDLOOP.
          IF sy-subrc <> 0.
            APPEND `SHOWN` TO lt_hide.
          ENDIF.
        ELSE.
          " a spool has no details: the full columns, not their short forms
          lt_hide = VALUE #( ( `SHORT` ) ( `CLICK` ) ( `ABOUT` ) ( `SHOWN` ) ).
        ENDIF.
        LOOP AT lt_hide INTO DATA(lv_hide).
          lo_columns->get_column( CONV #( lv_hide ) )->set_visible( abap_false ).
        ENDLOOP.
        CAST cl_salv_column_table( lo_columns->get_column( 'ACTION' ) )->set_long_text( 'Step' ).
        DATA(lo_action) = CAST cl_salv_column_table( lo_columns->get_column( 'CLICK' ) ).
        " a stored run is for reading: it names the open steps, but none can be clicked
        DATA(lv_action) = COND string( WHEN mv_read_only = abap_true THEN `Open step` ELSE `Action (click)` ).
        lo_action->set_long_text( CONV #( lv_action ) ).
        lo_action->set_medium_text( CONV #( lv_action ) ).
        lo_action->set_short_text( COND #( WHEN mv_read_only = abap_true THEN `Step` ELSE `Action` ) ).
        IF mv_read_only = abap_false.
          lo_action->set_cell_type( if_salv_c_cell_type=>hotspot ).
        ENDIF.
      CATCH cx_salv_not_found.
    ENDTRY.

    " no ALV sort: ORDER_ROWS orders the rows - a sort by prio, kind and category pushed the summary
    " down and the kit's rows up
    SET HANDLER on_link_click FOR mo_alv->get_event( ).
    SET HANDLER on_double_click FOR mo_alv->get_event( ).
    mo_alv->display( ).
  ENDMETHOD.


  METHOD list_output.
    " screen 2000 is only a frame: no execute or variant functions, the controls once per list
    DATA lt_exclude TYPE STANDARD TABLE OF sy-ucomm WITH EMPTY KEY.
    lt_exclude = VALUE #( ( 'ONLI' ) ( 'PRIN' ) ( 'SPOS' ) ( 'SJOB' ) ( 'GET' ) ( 'VDEL' ) ( 'VSHO' ) ( 'LVUV' ) ).
    CALL FUNCTION 'RS_SET_SELSCREEN_STATUS'
      EXPORTING
        p_status  = sy-pfkey
      TABLES
        p_exclude = lt_exclude.
    IF go_list IS NOT BOUND OR go_list->mo_dock IS BOUND.
      RETURN.
    ENDIF.
    go_list->mo_dock = NEW #( repid = sy-repid dynnr = '2000'
                              side  = cl_gui_docking_container=>dock_at_top ratio = 95 ).
    DATA(lo_split) = NEW cl_gui_splitter_container( parent = go_list->mo_dock rows = 2 columns = 1 ).
    lo_split->set_row_height( EXPORTING id = 1 height = 60 EXCEPTIONS OTHERS = 1 ).
    go_list->build_list( lo_split->get_container( row = 1 column = 1 ) ).
    go_list->mo_html = NEW #( parent = lo_split->get_container( row = 2 column = 1 ) ).
    go_list->show_detail( line_index( go_list->mt_rows[ category = 'SUMMARY' ] ) ).
  ENDMETHOD.


  METHOD list_input.
    " clicks in the list (hotspot, double-click) reach the event handlers
    cl_gui_cfw=>dispatch( ).
  ENDMETHOD.


  METHOD show_detail.
    " lower part of screen 2000: everything about one row - what it is about first, then the step,
    " its result and risk, what it does (EXPLAIN), the object, and the abapGit messages behind it
    TYPES ty_raw TYPE x LENGTH 255.
    DATA lt_raw TYPE STANDARD TABLE OF ty_raw WITH EMPTY KEY.
    DATA lv_url TYPE c LENGTH 250.
    DATA lv_body TYPE string.
    IF mo_html IS NOT BOUND.
      RETURN.
    ENDIF.
    IF i_row < 1 OR i_row > lines( mt_rows ).
      lv_body = |<p>Click a row of the list to see its details here.</p>|.
    ELSE.
      DATA(ls_issue) = mt_rows[ i_row ].
      DATA(lv_state) = COND string( WHEN ls_issue-category CP 'PART_*' THEN `Part of the list` ELSE SWITCH #( ls_issue-status
                         WHEN c_done OR c_ok THEN `Success`
                         WHEN c_open        THEN COND #( WHEN mv_read_only = abap_true THEN `Open` ELSE `Open - click the action to run this step` )
                         WHEN c_tested      THEN `Test run - this step would run`
                         WHEN c_failed      THEN `Error`
                         WHEN c_warn        THEN `Warning`
                         WHEN c_hint        THEN `Information`
                         ELSE                    `Summary of the run` ) ).
      DATA(lv_messages) = ``.
      " details of a summary row: abapGit messages (PULL_LOG, UNINST_LOG) or the files that still
      " differ after a pull (REPO_DIFFSTAYS) or the objects a pull would replace (REPO_TAKEOVER) - told
      " apart by the text the kit writes for the latter two
      IF ls_issue-category = 'PULL_LOG' OR ls_issue-category = 'UNINST_LOG' OR ls_issue-category = 'REPO_DIFFSTAYS'
         OR ls_issue-category = 'REPO_TAKEOVER' OR ls_issue-category = 'REPO_OLDSRC' OR ls_issue-category = 'REPO_LOCAL'
         OR ls_issue-category = 'REPO_DATALOSS'.
        LOOP AT mt_log INTO DATA(ls_detail) WHERE category = 'LOG_DETAIL' AND obj_name = ls_issue-obj_name.
          CHECK xsdbool( ls_detail-info CP 'differs after the pull*' )
              = xsdbool( ls_issue-category = 'REPO_DIFFSTAYS' ).
          CHECK xsdbool( ls_detail-info CP 'takeover: *' ) = xsdbool( ls_issue-category = 'REPO_TAKEOVER' ).
          CHECK xsdbool( ls_detail-info CP 'table not pulled: *' ) = xsdbool( ls_issue-category = 'REPO_DATALOSS' ).
          CHECK xsdbool( ls_detail-info CP 'source in the system: *' )
              = xsdbool( ls_issue-category = 'REPO_OLDSRC' OR ls_issue-category = 'REPO_LOCAL' ).
          lv_messages = |{ lv_messages }<li>{ escape( val = CONV string( ls_detail-info ) format = cl_abap_format=>e_html_text ) }</li>|.
        ENDLOOP.
      ENDIF.
      lv_body = |<h3>{ escape( val = |{ ls_issue-topic }: { ls_issue-category } { ls_issue-obj_name }| format = cl_abap_format=>e_html_text ) }</h3>| &&
                |<p style="font-size:11pt"><b>{ escape( val = CONV string( ls_issue-info ) format = cl_abap_format=>e_html_text ) }</b></p>| &&
                |<table cellpadding="3">| &&
                |<tr><td valign="top"><b>Status</b></td><td>{ lv_state }</td></tr>| &&
                COND string( WHEN ls_issue-action IS NOT INITIAL
                  THEN |<tr><td valign="top"><b>Step</b></td><td>{ escape( val = CONV string( ls_issue-action ) format = cl_abap_format=>e_html_text ) }| &&
                       | ({ ls_issue-risk })</td></tr>| ) &&
                COND string( WHEN ls_issue-result IS NOT INITIAL
                  THEN |<tr><td valign="top"><b>Result</b></td><td>{ escape( val = CONV string( ls_issue-result ) format = cl_abap_format=>e_html_text ) }</td></tr>| ) &&
                COND string( WHEN ls_issue-explain IS NOT INITIAL
                  THEN |<tr><td valign="top"><b>What it does</b></td><td>{ escape( val = ls_issue-explain format = cl_abap_format=>e_html_text ) }</td></tr>| ) &&
                " the summary: the run details in full
                COND string( WHEN ls_issue-category = 'SUMMARY' AND line_exists( mt_log[ category = 'SUMMARY_MORE' ] )
                  THEN |<tr><td valign="top"><b>Run details</b></td><td><ul>| &&
                       REDUCE string( INIT h = `` FOR ls_more IN mt_log WHERE ( category = 'SUMMARY_MORE' )
                                      NEXT h = |{ h }<li>{ escape( val = ls_more-explain format = cl_abap_format=>e_html_text ) }</li>| ) &&
                       |</ul></td></tr>| ) &&
                |<tr><td valign="top"><b>Object</b></td><td>{ COND #( WHEN ls_issue-obj_name IS INITIAL THEN `-` ELSE ls_issue-object ) } { escape( val = CONV string( ls_issue-obj_name ) format = cl_abap_format=>e_html_text ) }| &&
                COND string( WHEN ls_issue-devclass IS NOT INITIAL THEN |, package { ls_issue-devclass }| ) &&
                COND string( WHEN ls_issue-kind IS NOT INITIAL THEN |, area { ls_issue-kind }| ) &&
                |, priority { ls_issue-prio }</td></tr>| &&
                COND string( WHEN lv_messages IS NOT INITIAL
                  THEN |<tr><td valign="top"><b>{ COND string( WHEN ls_issue-category = 'REPO_DIFFSTAYS'
                                                              THEN `Files that still differ`
                                                              WHEN ls_issue-category = 'REPO_OLDSRC' OR ls_issue-category = 'REPO_LOCAL'
                                                              THEN `Sources that differ`
                                                              WHEN ls_issue-category = 'REPO_DATALOSS'
                                                              THEN `Tables left as they are`
                                                              WHEN ls_issue-category = 'REPO_TAKEOVER'
                                                              THEN `Objects the pull replaces` ELSE `abapGit messages` ) }</b></td>| &&
                       |<td><ul>{ lv_messages }</ul></td></tr>| ) &&
                |</table>|.
    ENDIF.
    DATA(lv_html) = cl_abap_codepage=>convert_to(
      |<html><head><meta charset="utf-8"></head><body style="font-family:Arial,sans-serif;font-size:10pt">{ lv_body }</body></html>| ).
    DATA(lv_size) = xstrlen( lv_html ).
    DATA(lv_off) = 0.
    WHILE lv_off < lv_size.
      DATA(lv_len) = nmin( val1 = 255 val2 = lv_size - lv_off ).
      APPEND lv_html+lv_off(lv_len) TO lt_raw.
      lv_off += 255.
    ENDWHILE.
    mo_html->load_data( EXPORTING type = 'text' subtype = 'html' size = lv_size
                        IMPORTING assigned_url = lv_url
                        CHANGING  data_table   = lt_raw
                        EXCEPTIONS OTHERS      = 1 ).
    IF sy-subrc = 0.
      mo_html->show_url( EXPORTING url = lv_url EXCEPTIONS OTHERS = 1 ).
    ENDIF.
  ENDMETHOD.


  METHOD package_api_change.
    " one sequence for every package change (PKG_ATTR, PKG_LANG, PKG_TEXT, PKG_PARENT):
    " - fresh from the database; a package an earlier step of this run left changed in the buffer
    "   (PAK 141 "already changed in the buffer") is taken from there
    " - a lock an earlier round still holds ("already locked") does not stop it: the attribute change
    "   reports the real reason if it fails, together with the lock message
    " - the caller flags only what changes: CTS checks every flagged attribute again (component HOME
    "   demands change recording even when HOME stays HOME)
    DATA lo_package TYPE REF TO if_package.
    cl_package_factory=>load_package( EXPORTING  i_package_name = i_pack
                                                 i_force_reload = abap_true
                                      IMPORTING  e_package      = lo_package
                                      EXCEPTIONS OTHERS         = 1 ).
    IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
      cl_package_factory=>load_package( EXPORTING  i_package_name = i_pack
                                        IMPORTING  e_package      = lo_package
                                        EXCEPTIONS OTHERS         = 1 ).
    ENDIF.
    IF sy-subrc <> 0 OR lo_package IS NOT BOUND.
      r = |load: { last_message( ) }|.
      RETURN.
    ENDIF.
    lo_package->set_changeable( EXPORTING  i_changeable = abap_true i_suppress_dialog = abap_true
                                EXCEPTIONS OTHERS = 1 ).
    DATA(lv_lock_error) = COND string( WHEN sy-subrc <> 0 THEN |lock: { last_message( ) } / | ).
    DATA(ls_data) = is_data.
    ls_data-devclass = i_pack.
    lo_package->set_all_attributes( EXPORTING  i_package_data = ls_data
                                               i_data_sign    = is_sign
                                    EXCEPTIONS OTHERS         = 1 ).
    IF sy-subrc <> 0.
      r = |{ lv_lock_error }attributes: { last_message( ) }|.
    ELSE.
      lo_package->save( EXPORTING  i_transport_request = p_trkorr i_suppress_dialog = abap_true
                        EXCEPTIONS OTHERS              = 1 ).
      IF sy-subrc <> 0.
        r = |{ lv_lock_error }save: { last_message( ) }|.
      ENDIF.
    ENDIF.
    lo_package->set_changeable( EXPORTING i_changeable = abap_false EXCEPTIONS OTHERS = 1 ).
  ENDMETHOD.


  METHOD uninstall_request.
    " the uninstall's own request: open, it blocks the next installation (its deletions are locked
    " there); entries CTS cannot resolve stop its release
    CHECK p_trkorr IS NOT INITIAL.
    DATA lr_parts TYPE RANGE OF trkorr.
    SELECT 'I' AS sign, 'EQ' AS option, trkorr AS low FROM e070
      WHERE ( trkorr = @p_trkorr OR strkorr = @p_trkorr ) AND trstatus IN ('D','L')
      INTO CORRESPONDING FIELDS OF TABLE @lr_parts.
    CHECK lr_parts IS NOT INITIAL.
    SELECT DISTINCT object, obj_name FROM e071
      WHERE trkorr IN @lr_parts AND pgmid = 'R3TR'
      INTO TABLE @DATA(lt_entries).
    CHECK lt_entries IS NOT INITIAL.
    DATA lt_stop TYPE string_table.
    LOOP AT lt_entries INTO DATA(ls_entry).
      IF ls_entry-object = 'APIS'.
        " release state of an object: without directory entry the release fails
        IF tadir_exists( i_object = 'APIS' i_name = CONV #( ls_entry-obj_name ) ) = abap_false.
          APPEND |APIS\|{ ls_entry-obj_name } (no directory entry)\|| TO lt_stop.
        ENDIF.
      ELSE.
        SELECT COUNT(*) FROM dwinactiv
          WHERE object = @ls_entry-object AND obj_name = @ls_entry-obj_name
          INTO @DATA(lv_inactive).
        IF lv_inactive > 0.
          APPEND |{ ls_entry-object }\|{ ls_entry-obj_name } (inactive version)\|| TO lt_stop.
        ENDIF.
      ENDIF.
    ENDLOOP.
    add( i_prio = 1 i_kind = c_uninst i_category = 'UNINST_REQUEST' i_object = 'CORR' i_name = CONV #( p_trkorr )
         i_warn = xsdbool( lt_stop IS NOT INITIAL )
         i_info = |Release request { p_trkorr } (SE09) when the uninstall is complete: while it is open, a new installation | &&
                  |with another request is blocked| &&
                  COND string( WHEN lt_stop IS NOT INITIAL
                               THEN |. { lines( lt_stop ) } entr(y/ies) can stop the release: { content_names( lt_stop ) }| ) ).
  ENDMETHOD.


  METHOD uninstall_left.
    " the goal of an uninstall: every selected repository gone. One that stays (waits for a running
    " job, a step failed, ...) is an error, so a caller that reads only the verdict never believes the
    " project is gone. Authorization objects kept for roles (UNINST_AUTH) do not count
    CHECK NOT line_exists( mt_issues[ category = 'NOT_FINISHED' ] ).
    DATA lt_left TYPE string_table.
    LOOP AT repo_catalog( ) INTO DATA(ls_repo) WHERE selected = abap_true.
      CHECK repo_foreign( ls_repo-package ) IS INITIAL.   " not the project's (REPO_FOREIGN)
      CHECK foreign_namespace( ls_repo-package ) IS INITIAL.   " never deleted (REPO_NAMESPACE)
      DATA(lv_objects) = COND i( WHEN package_exists( ls_repo-package ) = abap_true
                                 THEN lines( release_content( ls_repo-package ) ) ).
      IF lv_objects > 0.
        auth_in_use( EXPORTING i_package = ls_repo-package IMPORTING et_objects = DATA(lt_kept) ).
        lv_objects = lv_objects - lines( lt_kept ).
      ENDIF.
      IF lv_objects > 0 OR repo_registered( ls_repo-package ) = abap_true.
        APPEND |{ ls_repo-name }{ COND string( WHEN lv_objects > 0
                 THEN | ({ lv_objects } object(s): { content_names( release_content( ls_repo-package ) ) })| ) }| TO lt_left.
      ENDIF.
    ENDLOOP.
    CHECK lt_left IS NOT INITIAL.
    " critical steps that wait for the go (safe steps chosen): the plan of the user, no error - the row
    " names the way on (not red "the rows say why" while one step only waited for a go)
    DATA(lv_go) = 0.
    LOOP AT mt_issues INTO DATA(ls_go) WHERE result CS 'GO NEEDED' AND status <> c_done.
      lv_go += 1.
    ENDLOOP.
    IF lv_go > 0.
      add( i_prio = 1 i_kind = c_uninst i_category = 'NOT_FINISHED' i_object = 'DEVC' i_name = CONV #( p_all )
           i_warn = abap_true
           i_info = |Uninstall not complete: { concat_lines_of( table = lt_left sep = `, ` ) } still installed - | &&
                    |{ lv_go } critical step(s) wait for your go: click them (column Action (click)), or run again with "Run all steps"| ).
      RETURN.
    ENDIF.
    add( i_prio = 1 i_kind = c_uninst i_category = 'NOT_FINISHED' i_object = 'DEVC' i_name = CONV #( p_all )
         i_error = abap_true
         i_info = |Uninstall not complete: { concat_lines_of( table = lt_left sep = `, ` ) } still installed - | &&
                  |the rows of these repositories say why| ).
  ENDMETHOD.


  METHOD not_finished.
    " the last detection found nothing open: the run reached its goal, however often a step ran (a
    " takeover that needs three pulls while activation errors resolve is no error)
    IF i_finished = abap_true.
      RETURN.
    ENDIF.
    " the same step executed in 3 or more rounds and its last two executions found the same difference:
    " the step has no lasting effect (e.g. a file on GitHub that differs from what the system writes
    " back). A step whose difference still changes (757 files, then 4, then 2) is progress, not a loop
    TYPES: BEGIN OF ty_count,
             key   TYPE string,
             count TYPE i,
             last  TYPE string,
             same  TYPE abap_bool,
           END OF ty_count.
    DATA lt_count TYPE SORTED TABLE OF ty_count WITH UNIQUE KEY key.
    DATA lt_steps TYPE string_table.
    DATA(lt_all) = it_history.
    APPEND LINES OF mt_issues TO lt_all.
    LOOP AT lt_all INTO DATA(ls_step) WHERE action IS NOT INITIAL AND status = c_done.
      DATA(lv_key) = |{ ls_step-category } { ls_step-obj_name }|.
      READ TABLE lt_count ASSIGNING FIELD-SYMBOL(<ls_count>) WITH TABLE KEY key = lv_key.
      IF sy-subrc = 0.
        <ls_count>-count += 1.
        <ls_count>-same = xsdbool( ls_step-info = <ls_count>-last ).
        <ls_count>-last = ls_step-info.
      ELSE.
        INSERT VALUE #( key = lv_key count = 1 last = ls_step-info ) INTO TABLE lt_count.
      ENDIF.
    ENDLOOP.
    " why: the finding of the last execution says what was still different (REPO_PULL names the files)
    DATA(lv_pull) = abap_false.
    LOOP AT lt_count INTO DATA(ls_count) WHERE count >= 3 AND same = abap_true.
      DATA(lv_last) = ``.
      LOOP AT lt_all INTO ls_step WHERE action IS NOT INITIAL AND status = c_done.
        IF |{ ls_step-category } { ls_step-obj_name }| = ls_count-key.
          lv_last = ls_step-info.
          IF ls_step-category = 'REPO_PULL' OR ls_step-category = 'REPO_TAKEOVER'.
            lv_pull = abap_true.
          ENDIF.
        ENDIF.
      ENDLOOP.
      APPEND |step { ls_count-key } ran { ls_count-count } times and found the same difference each time ({ lv_last })|
        TO lt_steps.
    ENDLOOP.
    " abort without repetition: the steps still open (a CRITICAL step waiting for a go is no error, it
    " stays yellow with GO NEEDED and the summary asks for the go)
    DATA lt_open TYPE string_table.
    LOOP AT mt_issues INTO DATA(ls_open) WHERE action IS NOT INITIAL AND status <> c_done.
      IF ls_open-result CS 'GO NEEDED'.
        CONTINUE.
      ENDIF.
      APPEND |{ ls_open-category } { ls_open-obj_name }: { ls_open-info }| &&
             COND string( WHEN ls_open-result IS NOT INITIAL THEN | - { ls_open-result }| ) TO lt_open.
    ENDLOOP.
    IF lt_steps IS INITIAL AND ( i_finished = abap_true OR lt_open IS INITIAL ).
      RETURN.
    ENDIF.
    " objects outside the project that could not be activated (ACT_FOREIGN): the cause, named here too
    DATA lt_foreign TYPE string_table.
    LOOP AT lt_all INTO DATA(ls_foreign) WHERE category = 'ACT_FOREIGN'.
      DATA(lv_foreign) = |{ ls_foreign-object } { ls_foreign-obj_name } (package { ls_foreign-devclass })|.
      IF NOT line_exists( lt_foreign[ table_line = lv_foreign ] ).
        APPEND lv_foreign TO lt_foreign.
      ENDIF.
    ENDLOOP.
    add( i_prio = 1 i_kind = c_install i_category = 'NOT_FINISHED' i_object = 'DEVC' i_name = CONV #( p_all )
         i_info = COND string(
           WHEN lt_steps IS NOT INITIAL
           THEN |Not complete - the kit cannot fix this by itself: { concat_lines_of( table = lt_steps sep = `; ` ) }. | &&
                |What to do: read that step's details, fix the cause by hand, then run again| &&
                COND string( WHEN lv_pull = abap_true
                             THEN |. Likely cause: these files on GitHub are not written the way abapGit writes them | &&
                                  |back (line endings, byte order mark, missing fields such as PACKKIND) - serialize | &&
                                  |them with abapGit and push again| )
           ELSE |Not complete - after { i_rounds } round(s) the run made no further progress. Still open: | &&
                |{ concat_lines_of( table = lt_open sep = `; ` ) }. What to do: read these rows, fix what they name, | &&
                |then run again| ) &&
           COND string( WHEN lt_foreign IS NOT INITIAL
                        THEN |. Blocked by object(s) outside the project (rows ACT_FOREIGN): | &&
                             |{ concat_lines_of( table = lt_foreign sep = `, ` ) }| ) ).
    " an error of the run: red row, red summary - the goal was not reached
    mt_issues[ lines( mt_issues ) ]-status = c_failed.
  ENDMETHOD.


  METHOD count_objects.
    " inventory: repository objects (TADIR, without packages) of the project below the root package
    " P_ALL (the packages the installation descriptor names) - read fresh each time, a new
    " installation creates the packages during the run
    CHECK package_exists( p_all ) = abap_true.
    r = lines( release_content( p_all ) ).
  ENDMETHOD.


  METHOD display_missing.
    " file name: <object>.<type>.<...>; only types S_DEVELOP knows by their directory type
    DATA lt_types TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    LOOP AT it_files INTO DATA(lv_file).
      FIND PCRE `\.(clas|intf|prog|fugr|tabl|dtel|doma|ddls|dcls|ddlx|bdef|srvd|srvb|wapa|sicf)\.` IN lv_file SUBMATCHES DATA(lv_type).
      IF sy-subrc = 0.
        INSERT to_upper( lv_type ) INTO TABLE lt_types.
      ENDIF.
    ENDLOOP.
    LOOP AT lt_types INTO lv_type.
      DATA(lv_objtype) = CONV trobjtype( lv_type ).
      AUTHORITY-CHECK OBJECT 'S_DEVELOP'
        ID 'DEVCLASS' DUMMY
        ID 'OBJTYPE'  FIELD lv_objtype
        ID 'OBJNAME'  DUMMY
        ID 'P_GROUP'  DUMMY
        ID 'ACTVT'    FIELD '03'.
      IF sy-subrc <> 0.
        r = |{ r }{ COND string( WHEN r IS NOT INITIAL THEN `, ` ) }{ lv_type }|.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD file_list.
    " the first files by name, the rest as a number: enough to find the cause, short enough for a row
    LOOP AT it_files INTO DATA(lv_file) TO 5.
      r = COND #( WHEN r IS INITIAL THEN lv_file ELSE |{ r }, { lv_file }| ).
    ENDLOOP.
    IF lines( it_files ) > 5.
      r = |{ r } and { lines( it_files ) - 5 } more|.
    ENDIF.
  ENDMETHOD.


  METHOD on_double_click.
    " any row: its details in the lower part (with the abapGit messages of a summary row)
    show_detail( row ).
  ENDMETHOD.


  METHOD on_link_click.
    " category or finding: show the details; action: run the step
    IF column <> 'CLICK'.
      show_detail( row ).
      RETURN.
    ENDIF.
    run_step( row ).
  ENDMETHOD.


  METHOD open_su24.
    " like the app deployer: the application by its hash, then the editor of SU24 (table set C)
    SELECT SINGLE name, type FROM usobhash
      WHERE pgmid = 'R3TR' AND object = @is_row-object AND obj_name = @is_row-obj_name
      INTO @DATA(ls_hash).
    IF sy-subrc <> 0.
      MESSAGE `SU24 does not know this application yet - activate it first` TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    CALL FUNCTION 'AUTHORITY_CHECK_TCODE'
      EXPORTING
        tcode  = 'SU24'
      EXCEPTIONS
        OTHERS = 1.
    IF sy-subrc <> 0.
      MESSAGE `No authorization for transaction SU24` TYPE 'S' DISPLAY LIKE 'E'.
      RETURN.
    ENDIF.
    CALL FUNCTION 'SU2X_MAINTAIN_SINGLE'
      EXPORTING
        i_name      = ls_hash-name
        i_type      = ls_hash-type
        i_table_set = 'C'
      EXCEPTIONS
        OTHERS      = 1.
    IF sy-subrc <> 0.
      MESSAGE `SU24 does not open this application - start transaction SU24` TYPE 'S' DISPLAY LIKE 'E'.
    ENDIF.
  ENDMETHOD.


  METHOD run_step.
    DATA lv_answer TYPE c LENGTH 1.
    " no step of the kit: also in the list of an earlier run
    DATA(ls_row) = VALUE ty_row( mt_rows[ i_row ] OPTIONAL ).
    IF ls_row-click = c_su24.
      open_su24( ls_row ).
      RETURN.
    ENDIF.
    IF mv_read_only = abap_true.
      MESSAGE `Result of an earlier run, for reading: to run its steps, load the project and start a test run`
              TYPE 'I'.
      RETURN.
    ENDIF.
    " a row of the list that stands for one finding: its number is the index of the finding
    IF ls_row-click IS INITIAL.
      RETURN.
    ENDIF.
    ASSIGN mt_issues[ ls_row-line_no ] TO FIELD-SYMBOL(<issue>).
    IF sy-subrc <> 0 OR <issue>-action IS INITIAL OR <issue>-status = c_done.
      RETURN.
    ENDIF.
    " an init class runs only in a real run: the test run's state (its POSTPONED object checks, pulls
    " not done) is not the state the class would run on - a hint, the row stays as it is
    IF p_test = abap_true AND <issue>-category = 'REPO_INITCLASS'.
      MESSAGE `Init classes run only in a real run: start one with "Run all steps", or with "Run safe steps" ` &&
              `and click this row there` TYPE 'I'.
      RETURN.
    ENDIF.

    " a step clicked in a test-run list is a real change: it needs the request like a real run (NO_REQUEST)
    IF p_trkorr IS INITIAL.
      DATA lr_tree TYPE RANGE OF devclass.
      lr_tree = VALUE #( FOR lv_pack IN root_tree( ) WHERE ( table_line IS NOT INITIAL )
                         ( sign = 'I' option = 'EQ' low = lv_pack ) ).
      IF lr_tree IS NOT INITIAL.
        SELECT SINGLE devclass FROM tdevc WHERE devclass IN @lr_tree AND korrflag = @abap_true
          INTO @DATA(lv_recording).
        IF sy-subrc = 0.
          MESSAGE |Package { lv_recording } records changes: enter a workbench request in "Record changes in | &&
                  |request" and start the test run again| TYPE 'I'.
          RETURN.
        ENDIF.
      ENDIF.
    ENDIF.

    " test run first, then confirm
    DATA(ls_test) = <issue>.
    fix( EXPORTING i_test = abap_true CHANGING cs_issue = ls_test ).

    " the action first: the popup may show only the start of the text; CRITICAL goes into the title
    DATA lv_popup_title TYPE c LENGTH 70.
    lv_popup_title = COND #( WHEN <issue>-risk = 'CRITICAL' THEN `CRITICAL step` ELSE `abapGit Installation Kit` ).
    DATA(lv_question) = |{ <issue>-action } ({ <issue>-obj_name })? Test run: { ls_test-result }|.
    CALL FUNCTION 'POPUP_TO_CONFIRM'
      EXPORTING
        titlebar              = lv_popup_title
        text_question         = lv_question
        text_button_1         = 'Execute'
        text_button_2         = 'Cancel'
        display_cancel_button = abap_false
      IMPORTING
        answer                = lv_answer
      EXCEPTIONS
        OTHERS                = 1.
    IF sy-subrc <> 0 OR lv_answer <> '1'.
      RETURN.
    ENDIF.

    " authorization gate also for a click in the list of a test run
    IF developer_allowed( ) = abap_false.
      MESSAGE |NO_AUTH_DEV: no authorization S_DEVELOP (activity 02, object type DEVC) for the root package { p_all } - | &&
              |step not run| TYPE 'I'.
      RETURN.
    ENDIF.
    " any uninstall step: the uninstall ends with direct TADIR changes - as in a real run, it does not
    " start without S_TABU_DIS (jobs, role or launchpad content would be gone, the objects not)
    IF ( direct_table_step( <issue>-category ) = abap_true OR <issue>-category CP 'UNINST_*' )
       AND direct_tables_allowed( ) = abap_false.
      MESSAGE |NO_AUTH_DEV: this step needs S_TABU_DIS (activity 02, for the groups of TADIR, DD02L, DDDDLSRC in TDDAT) - step not run|
              TYPE 'I'.
      RETURN.
    ENDIF.
    " another run started while the list was open: it would disturb this step
    DATA(lv_holder) = lock_run( ).
    IF lv_holder IS NOT INITIAL.
      MESSAGE |Another run of { c_kit } is active ({ lv_holder }) - try again when it has ended| TYPE 'I'.
      RETURN.
    ENDIF.
    " the confirmation is the explicit go for this category
    IF may_execute( <issue>-category ) = abap_false.
      APPEND VALUE #( sign = 'I' option = 'EQ' low = <issue>-category ) TO mr_go.
    ENDIF.
    mv_round = c_round_click.
    mv_clicked = abap_true.
    fix( EXPORTING i_test = abap_false CHANGING cs_issue = <issue> ).
    CLEAR mv_round.
    COMMIT WORK.
    " a launchpad step clicked alone: its caches cleared now, as at the end of a run
    IF <issue>-status = c_done AND clears_lp_cache( <issue>-category ) = abap_true.
      lp_cache_once( i_click = abap_true ).
    ENDIF.
    " verdict, title, list and run log follow the click
    add_summary( ).
    save( ).
    unlock_run( ).
    t_list = list_title( ).
    IF mo_alv IS BOUND.
      mo_alv->get_display_settings( )->set_list_header( CONV #( list_title( ) ) ).
      mo_alv->refresh( ).
    ENDIF.
    " the row may have moved; a done step can be part of a row that stands for several
    DATA(lv_at) = line_index( mt_rows[ category = ls_row-category obj_name = ls_row-obj_name ] ).
    show_detail( COND #( WHEN lv_at > 0 THEN lv_at ELSE line_index( mt_rows[ category = 'SUMMARY' ] ) ) ).
    cl_gui_cfw=>set_new_ok_code( 'LISTNEW' ).    " the window title is drawn with the next screen output
  ENDMETHOD.


  METHOD repo_label.
    r = condense( CONV string( i_package ) ).
    CHECK i_package IS NOT INITIAL.
    DATA(lt_repos) = repo_catalog( ).
    CHECK lt_repos IS NOT INITIAL.
    DATA(lv_pkg) = i_package.
    DO 12 TIMES.
      READ TABLE lt_repos INTO DATA(ls_repo) WITH KEY package = lv_pkg.
      IF sy-subrc = 0.
        r = |{ ls_repo-name } ({ ls_repo-package })|.
        RETURN.
      ENDIF.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_pkg INTO @lv_pkg.
      IF sy-subrc <> 0 OR lv_pkg IS INITIAL.
        RETURN.
      ENDIF.
    ENDDO.
  ENDMETHOD.


  METHOD lock_run.
    " two runs at once disturb each other (one pulls objects the other purges): generic lock E_TABLE
    " on the report name, cross-client like the repository. _SCOPE 1: the lock belongs to this
    " program, the many COMMIT WORK of a run keep it; released before the result list, at the end
    " of the run or with the program. Re-entrant for the same session (a caller running the kit twice)
    CALL FUNCTION 'ENQUEUE_E_TABLE'
      EXPORTING
        mode_rstable   = 'E'
        tabname        = CONV tabname( c_kit )
        _scope         = '1'
      EXCEPTIONS
        foreign_lock   = 1
        system_failure = 2
        OTHERS         = 3.
    r = SWITCH #( sy-subrc WHEN 0 THEN ``
                           WHEN 1 THEN |user { sy-msgv1 }|
                           ELSE |lock server not reached, rc { sy-subrc }| ).
  ENDMETHOD.


  METHOD stale_holder.
    " the lock is held: is the run behind it still alive? Only judged when every open run log head
    " (no end time, not this run) belongs to a background job and none of these jobs runs: status not
    " R in TBTCO, or R without its work process on its server (a restart leaves R).
    " Dialog runs cannot be judged - then empty (the lock counts as active)
    DATA lt_open TYPE STANDARD TABLE OF zcl_aik_run_log=>ty_run WITH EMPTY KEY.
    SELECT run_id, job_name, job_count FROM (zcl_aik_run_log=>c_run_tab)
      WHERE finished_at IS INITIAL AND run_id <> @mv_run_id
      INTO CORRESPONDING FIELDS OF TABLE @lt_open.
    CHECK lt_open IS NOT INITIAL.
    DATA lt_dead TYPE string_table.
    DATA lt_wp   TYPE STANDARD TABLE OF wpinfo WITH EMPTY KEY.
    LOOP AT lt_open INTO DATA(ls_open).
      IF ls_open-job_name IS INITIAL OR ls_open-job_count IS INITIAL.
        CLEAR r.
        RETURN.
      ENDIF.
      SELECT SINGLE status, wpprocid, btcsysreax FROM tbtco
        WHERE jobname = @ls_open-job_name AND jobcount = @ls_open-job_count
        INTO @DATA(ls_job).
      IF sy-subrc = 0 AND ls_job-status = 'R'.
        CLEAR lt_wp.
        CALL FUNCTION 'TH_WPINFO'
          EXPORTING
            srvname = CONV msxxlist-name( ls_job-btcsysreax )
          TABLES
            wplist  = lt_wp
          EXCEPTIONS
            OTHERS  = 1.
        IF sy-subrc <> 0 OR lt_wp IS INITIAL.
          " server not reached: cannot judge
          CLEAR r.
          RETURN.
        ENDIF.
        IF line_exists( lt_wp[ wp_pid = condense( CONV string( ls_job-wpprocid ) ) ] ).
          CLEAR r.
          RETURN.      " alive
        ENDIF.
        APPEND |job { ls_open-job_name } ({ ls_open-job_count }) shows "active" without a work process| TO lt_dead.
      ELSE.
        APPEND |job { ls_open-job_name } ({ ls_open-job_count }) is not running| &&
               |{ COND string( WHEN sy-subrc = 0 THEN | (status { ls_job-status })| ) }| TO lt_dead.
      ENDIF.
      CLEAR ls_job.
    ENDLOOP.
    r = concat_lines_of( table = lt_dead sep = `, ` ).
  ENDMETHOD.


  METHOD unlock_run.
    CALL FUNCTION 'DEQUEUE_E_TABLE'
      EXPORTING
        mode_rstable = 'E'
        tabname      = CONV tabname( c_kit )
        _scope       = '1'.
  ENDMETHOD.

ENDCLASS.


INITIALIZATION.
  lcl_kit=>restart_check( ).
  lcl_kit=>set_texts( ).

AT SELECTION-SCREEN OUTPUT.
  IF sy-dynnr = '2000'.
    lcl_kit=>list_output( ).    " result list with details
  ELSE.
    " defaults from the installation descriptor, only the fields of the chosen mode
    lcl_kit=>screen_output( ).
  ENDIF.

AT SELECTION-SCREEN.
  IF sy-dynnr = '2000'.
    lcl_kit=>list_input( ).
  ELSE.
    lcl_kit=>screen_check( ).
  ENDIF.

" F1: what happens, critical, reversible, transported
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_gitdst.
  lcl_kit=>f4_git_destination( ).

AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_trkorr.
  lcl_kit=>f4_request( EXPORTING i_functions = 'KS' CHANGING c_request = p_trkorr ).

AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_rltrk.
  lcl_kit=>f4_request( EXPORTING i_functions = 'W' CHANGING c_request = p_rltrk ).

AT SELECTION-SCREEN ON HELP-REQUEST FOR p_inst.
  lcl_kit=>show_help( 'P_INST' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_uninst.
  lcl_kit=>show_help( 'P_UNINST' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_url.
  lcl_kit=>show_help( 'P_URL' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_all.
  lcl_kit=>show_help( 'P_ALL' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_trkorr.
  lcl_kit=>show_help( 'P_TRKORR' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_test.
  lcl_kit=>show_help( 'P_TEST' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_safe.
  lcl_kit=>show_help( 'P_SAFE' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_init.
  lcl_kit=>show_help( 'P_INIT' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_full.
  lcl_kit=>show_help( 'P_FULL' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_gitdst.
  lcl_kit=>show_help( 'P_GITDST' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_lpdev.
  lcl_kit=>show_help( 'P_LPDEV' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_lpbas.
  lcl_kit=>show_help( 'P_LPBAS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_lpusr.
  lcl_kit=>show_help( 'P_LPUSR' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_rltrk.
  lcl_kit=>show_help( 'P_RLTRK' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_r1.
  lcl_kit=>show_help( 'P_REPOS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_r2.
  lcl_kit=>show_help( 'P_REPOS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_r3.
  lcl_kit=>show_help( 'P_REPOS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_r4.
  lcl_kit=>show_help( 'P_REPOS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_r5.
  lcl_kit=>show_help( 'P_REPOS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_r6.
  lcl_kit=>show_help( 'P_REPOS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_r7.
  lcl_kit=>show_help( 'P_REPOS' ).
AT SELECTION-SCREEN ON HELP-REQUEST FOR p_r8.
  lcl_kit=>show_help( 'P_REPOS' ).

START-OF-SELECTION.
  IF p_shwrun IS NOT INITIAL.
    lcl_kit=>show_last_run( p_shwrun ).
    RETURN.
  ENDIF.
  DATA(go_kit) = NEW lcl_kit( ).
  go_kit->run( ).
  go_kit->unlock_run( ).
  gv_proj_read = abap_true.    " back on the screen: the run may have installed or removed a project
  " back on the screen the kit is checked again, block and lock from the same check
  CLEAR gv_kit_state.
  " back on the screen after a real run, the execution mode is a test run again: a second real run
  " is always chosen on purpose
  IF p_test = abap_false AND sy-batch = abap_false AND p_nodisp = abap_false.
    EXPORT real_run = abap_true TO MEMORY ID 'ZAIK_REAL_RUN'.
  ENDIF.

"! Received namespaces (TRNSPACE role C) are never the project's, except the entry repository's own
CLASS ltc_foreign_namespace DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS received_is_foreign FOR TESTING.
    METHODS own_namespace_is_kept FOR TESTING.
    METHODS other_entry_url_is_foreign FOR TESTING.
    METHODS not_received_is_kept FOR TESTING.
    METHODS customer_package_is_kept FOR TESTING.
ENDCLASS.

CLASS ltc_foreign_namespace IMPLEMENTATION.
  METHOD received_is_foreign.
    cl_abap_unit_assert=>assert_equals(
      act = lcl_kit=>namespace_verdict( i_package = `/xyz/sub` i_role = `C` i_entry_url = `https://github.com/a/b`
                                        it_own = VALUE #( ) )
      exp = `/XYZ/` ).
  ENDMETHOD.

  METHOD own_namespace_is_kept.
    cl_abap_unit_assert=>assert_initial( lcl_kit=>namespace_verdict(
      i_package = `/XYZ/SUB` i_role = `C` i_entry_url = `https://github.com/vendor/project.git`
      it_own = VALUE #( ( url = `https://github.com/Vendor/project/` package = `/XYZ/MAIN` ) ) ) ).
  ENDMETHOD.

  METHOD other_entry_url_is_foreign.
    cl_abap_unit_assert=>assert_equals(
      act = lcl_kit=>namespace_verdict( i_package = `/XYZ/SUB` i_role = `C` i_entry_url = `https://github.com/someone/else`
              it_own = VALUE #( ( url = `https://github.com/vendor/project` package = `/XYZ/MAIN` ) ) )
      exp = `/XYZ/` ).
  ENDMETHOD.

  METHOD not_received_is_kept.
    cl_abap_unit_assert=>assert_initial( lcl_kit=>namespace_verdict(
      i_package = `/XYZ/SUB` i_role = `P` i_entry_url = `https://github.com/a/b` it_own = VALUE #( ) ) ).
  ENDMETHOD.

  METHOD customer_package_is_kept.
    cl_abap_unit_assert=>assert_initial( lcl_kit=>namespace_verdict(
      i_package = `ZPROJECT_SUB` i_role = `C` i_entry_url = `https://github.com/a/b` it_own = VALUE #( ) ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_init_class DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS unchanged_is_not_needed FOR TESTING.
    METHODS pull_or_install_is_needed FOR TESTING.
    METHODS forced_is_needed FOR TESTING.
    METHODS pending_is_needed FOR TESTING.
    METHODS first_install_is_needed FOR TESTING.
    METHODS waiting_alone_is_not_needed FOR TESTING.
    METHODS other_package_is_not_needed FOR TESTING.
    METHODS open_critical_step_waits FOR TESTING.
    METHODS done_steps_do_not_wait FOR TESTING.
    METHODS branch_open_class_not_judged FOR TESTING.
    METHODS branch_test_names_release FOR TESTING.
    METHODS foreign_class_is_error FOR TESTING.
    METHODS complete_own_class_may_run FOR TESTING.
ENDCLASS.

CLASS ltc_init_class IMPLEMENTATION.
  METHOD unchanged_is_not_needed.
    cl_abap_unit_assert=>assert_false( lcl_kit=>init_class_needed(
      it_issues = VALUE #( ( prio = 3 category = 'REPO_DONE' obj_name = 'ZPKG' ) ) i_package = `ZPKG` i_forced = abap_false ) ).
  ENDMETHOD.

  METHOD first_install_is_needed.
    cl_abap_unit_assert=>assert_true( lcl_kit=>init_class_needed(
      it_issues = VALUE #( ( prio = 2 category = 'REPO_WAITING' obj_name = 'ZPKG' ) ) i_package = `ZPKG` i_forced = abap_false
      i_first = abap_true ) ).
  ENDMETHOD.

  METHOD waiting_alone_is_not_needed.
    cl_abap_unit_assert=>assert_false( lcl_kit=>init_class_needed(
      it_issues = VALUE #( ( prio = 2 category = 'REPO_WAITING' obj_name = 'ZPKG' ) ) i_package = `ZPKG` i_forced = abap_false ) ).
  ENDMETHOD.

  METHOD pull_or_install_is_needed.
    cl_abap_unit_assert=>assert_true( lcl_kit=>init_class_needed(
      it_issues = VALUE #( ( prio = 2 category = 'REPO_PULL' obj_name = 'ZPKG' ) ) i_package = `ZPKG` i_forced = abap_false ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>init_class_needed(
      it_issues = VALUE #( ( prio = 2 category = 'REPO_MISSING' obj_name = 'ZPKG' ) ) i_package = `ZPKG` i_forced = abap_false ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>init_class_needed(
      it_issues = VALUE #( ( prio = 2 category = 'REPO_TAKEOVER' obj_name = 'ZPKG' ) ) i_package = `ZPKG` i_forced = abap_false ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>init_class_needed(
      it_issues = VALUE #( ( prio = 2 category = 'REPO_BRANCH' obj_name = 'ZPKG' ) ) i_package = `ZPKG` i_forced = abap_false ) ).
  ENDMETHOD.

  METHOD forced_is_needed.
    cl_abap_unit_assert=>assert_true( lcl_kit=>init_class_needed( it_issues = VALUE #( ) i_package = `ZPKG` i_forced = abap_true ) ).
  ENDMETHOD.

  METHOD pending_is_needed.
    " e.g. the last change ran with "Run safe steps" and no click, or the class failed
    cl_abap_unit_assert=>assert_true( lcl_kit=>init_class_needed( it_issues = VALUE #( ) i_package = `ZPKG`
                                                                  i_forced = abap_false i_pending = abap_true ) ).
  ENDMETHOD.

  METHOD other_package_is_not_needed.
    cl_abap_unit_assert=>assert_false( lcl_kit=>init_class_needed(
      it_issues = VALUE #( ( prio = 2 category = 'REPO_PULL' obj_name = 'ZOTHER' ) ) i_package = `ZPKG` i_forced = abap_false ) ).
  ENDMETHOD.

  METHOD open_critical_step_waits.
    cl_abap_unit_assert=>assert_equals( exp = `REF_PROJECT ZREF` act = lcl_kit=>init_class_waits( VALUE #(
      ( prio = 2 category = 'REF_PROJECT' obj_name = 'ZREF' action = 'Install project' status = '@5C@' )
      ( prio = 2 category = 'REPO_INITCLASS' action = 'Run init class' status = '@5C@' ) ) ) ).
  ENDMETHOD.

  METHOD done_steps_do_not_wait.
    " done steps, rows without an action, the init class rows themselves, notes (prio 3) and an empty
    " package that waits for its go (#267) do not count
    cl_abap_unit_assert=>assert_initial( lcl_kit=>init_class_waits( VALUE #(
      ( prio = 1 category = 'PKG_OBSOLETE' obj_name = 'ZEMPTY' action = 'Delete package(s)' status = '@5C@' )
      ( prio = 2 category = 'REPO_PULL' action = 'Pull' status = '@5B@' )
      ( prio = 2 category = 'REPO_INITCLASS' action = 'Run init class' status = '@5C@' )
      ( prio = 1 category = 'DESC_ROOT' status = '@AH@' )
      ( prio = 3 category = 'WORKLIST' action = 'Add' status = '@5C@' ) ) ) ).
  ENDMETHOD.

  METHOD branch_test_names_release.
    " F1: a test run with a branch switch names the release exclusion the real run does after it
    DATA(lv_text) = lcl_kit=>branch_switch_text( i_repo = `UX test` i_branch = `kit-0.3`
                                                 it_other = VALUE #( ( `ZABAP_UXT_R2023` ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_text exp = `*ZABAP_UXT_R2023*REPO_RELEASE*` ).
    cl_abap_unit_assert=>assert_char_np( act = lcl_kit=>branch_switch_text( i_repo = `UX test` i_branch = `kit-0.3`
                                                                            it_other = VALUE #( ) )
                                         exp = `*REPO_RELEASE*` ).
  ENDMETHOD.

  METHOD branch_open_class_not_judged.
    " I13: the class only comes with the branch switch that waits for its go - a step (O), not an error
    DATA lv_level TYPE char1.
    lcl_kit=>init_class_verdict( EXPORTING it_issues = VALUE #(
                                             ( prio = 2 category = 'REPO_BRANCH' obj_name = 'ZPKG' action = 'Switch branch' status = '@5C@' ) )
                                           i_package = `ZPKG` i_class = `ZCL_INIT` i_foreign = abap_false
                                           i_complete = abap_true i_own = abap_false i_runnable = abap_false
                                 IMPORTING e_level = lv_level ).
    cl_abap_unit_assert=>assert_equals( act = lv_level exp = 'O' ).
  ENDMETHOD.

  METHOD foreign_class_is_error.
    DATA lv_level TYPE char1.
    lcl_kit=>init_class_verdict( EXPORTING it_issues = VALUE #( ( prio = 2 category = 'REPO_PULL' obj_name = 'ZPKG' status = '@5B@' ) )
                                           i_package = `ZPKG` i_class = `ZCL_OTHER` i_foreign = abap_false
                                           i_complete = abap_true i_own = abap_false i_runnable = abap_true
                                 IMPORTING e_level = lv_level ).
    cl_abap_unit_assert=>assert_equals( act = lv_level exp = 'E' ).
  ENDMETHOD.

  METHOD complete_own_class_may_run.
    DATA lv_reason TYPE string.
    lcl_kit=>init_class_verdict( EXPORTING it_issues = VALUE #( ( prio = 2 category = 'REPO_BRANCH' obj_name = 'ZPKG' status = '@5B@' ) )
                                           i_package = `ZPKG` i_class = `ZCL_INIT` i_foreign = abap_false
                                           i_complete = abap_true i_own = abap_true i_runnable = abap_true
                                 IMPORTING e_reason = lv_reason ).
    cl_abap_unit_assert=>assert_initial( lv_reason ).
  ENDMETHOD.
ENDCLASS.


"! Which branch a repository is read from when P_BRANCH is given (#238), and how URLs are compared
CLASS ltc_branch DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS wanted_where_github_has_it FOR TESTING.
    METHODS descriptor_before_installed FOR TESTING.
    METHODS installed_branch_stays FOR TESTING.
    METHODS new_or_gone_is_main FOR TESTING.
    METHODS urls_are_normalised FOR TESTING.
ENDCLASS.

CLASS ltc_branch IMPLEMENTATION.
  METHOD wanted_where_github_has_it.
    cl_abap_unit_assert=>assert_equals( exp = `feature` act = lcl_kit=>branch_choice(
      i_want = `feature` i_has = abap_true i_named = `release` i_installed = `old` ) ).
  ENDMETHOD.

  METHOD descriptor_before_installed.
    cl_abap_unit_assert=>assert_equals( exp = `release` act = lcl_kit=>branch_choice(
      i_want = `feature` i_has = abap_false i_named = `release` i_installed = `old` ) ).
  ENDMETHOD.

  METHOD installed_branch_stays.
    cl_abap_unit_assert=>assert_equals( exp = `old` act = lcl_kit=>branch_choice(
      i_want = `feature` i_has = abap_false i_named = `` i_installed = `old` ) ).
  ENDMETHOD.

  METHOD new_or_gone_is_main.
    cl_abap_unit_assert=>assert_equals( exp = `main` act = lcl_kit=>branch_choice(
      i_want = `feature` i_has = abap_false i_named = `` i_installed = `` ) ).
  ENDMETHOD.

  METHOD urls_are_normalised.
    DATA(lv_exp) = `https://github.com/owner/name`.
    cl_abap_unit_assert=>assert_equals( exp = lv_exp act = lcl_kit=>git_url( ` https://GitHub.com/Owner/Name.git` ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_exp act = lcl_kit=>git_url( `https://github.com/owner/name.git/` ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_exp act = lcl_kit=>git_url( lv_exp ) ).
  ENDMETHOD.
ENDCLASS.


"! Which table changes of a repository can lose data (#247)
CLASS ltc_table_loss DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS ddic IMPORTING i_datatype TYPE string i_leng TYPE i i_decimals TYPE i DEFAULT 0
                 RETURNING VALUE(r) TYPE zcl_aik_abapgit=>ty_field_type.
    METHODS keeps IMPORTING is_old TYPE zcl_aik_abapgit=>ty_field_type is_new TYPE zcl_aik_abapgit=>ty_field_type
                  RETURNING VALUE(r) TYPE abap_bool.
    METHODS new_element_same_type FOR TESTING.
    METHODS other_element_same_type FOR TESTING.
    METHODS same_element_is_not_judged FOR TESTING.
    METHODS removed_field FOR TESTING.
    METHODS shorter_field FOR TESTING.
    METHODS unknown_element FOR TESTING.
    METHODS longer_types FOR TESTING.
    METHODS changed_types FOR TESTING.
    METHODS many_fields_are_cut FOR TESTING.
ENDCLASS.

CLASS ltc_table_loss IMPLEMENTATION.
  METHOD ddic.
    r = VALUE #( known = abap_true datatype = i_datatype leng = i_leng decimals = i_decimals ).
  ENDMETHOD.

  METHOD keeps.
    r = zcl_aik_abapgit=>type_keeps_data( is_old = is_old is_new = is_new ).
  ENDMETHOD.

  METHOD new_element_same_type.
    " the case of #247: CHAR 10 without data element gets one of CHAR 10
    cl_abap_unit_assert=>assert_initial( zcl_aik_abapgit=>table_loss( VALUE #(
      ( field = `ID` new_element = `ZID` old_type = ddic( i_datatype = `CHAR` i_leng = 10 )
        new_type = ddic( i_datatype = `CHAR` i_leng = 10 ) ) ) ) ).
  ENDMETHOD.

  METHOD other_element_same_type.
    cl_abap_unit_assert=>assert_initial( zcl_aik_abapgit=>table_loss( VALUE #(
      ( field = `ID` old_element = `ZOLD` new_element = `ZNEW` old_type = ddic( i_datatype = `DEC` i_leng = 10 i_decimals = 2 )
        new_type = ddic( i_datatype = `DEC` i_leng = 10 i_decimals = 2 ) ) ) ) ).
  ENDMETHOD.

  METHOD same_element_is_not_judged.
    " the types are not read for an unchanged data element
    cl_abap_unit_assert=>assert_initial( zcl_aik_abapgit=>table_loss( VALUE #(
      ( field = `ID` old_element = `ZID` new_element = `ZID` ) ) ) ).
  ENDMETHOD.

  METHOD removed_field.
    cl_abap_unit_assert=>assert_equals( exp = `field NOTE removed`
      act = zcl_aik_abapgit=>table_loss( VALUE #( ( field = `NOTE` gone = abap_true ) ) ) ).
  ENDMETHOD.

  METHOD shorter_field.
    " also without data elements, abapGit does not report that one
    cl_abap_unit_assert=>assert_equals( exp = `field ID: CHAR 20,0 to CHAR 10,0`
      act = zcl_aik_abapgit=>table_loss( VALUE #(
        ( field = `ID` old_type = ddic( i_datatype = `CHAR` i_leng = 20 ) new_type = ddic( i_datatype = `CHAR` i_leng = 10 ) ) ) ) ).
  ENDMETHOD.

  METHOD unknown_element.
    " not known is never "safe"
    cl_abap_unit_assert=>assert_char_cp( exp = `field ID: type of data element ZNEW not known`
      act = zcl_aik_abapgit=>table_loss( VALUE #(
        ( field = `ID` new_element = `ZNEW` old_type = ddic( i_datatype = `CHAR` i_leng = 10 ) ) ) ) ).
  ENDMETHOD.

  METHOD longer_types.
    cl_abap_unit_assert=>assert_true( keeps( is_old = ddic( i_datatype = `CHAR` i_leng = 10 ) is_new = ddic( i_datatype = `CHAR` i_leng = 20 ) ) ).
    cl_abap_unit_assert=>assert_true( keeps( is_old = ddic( i_datatype = `INT4` i_leng = 10 ) is_new = ddic( i_datatype = `INT8` i_leng = 19 ) ) ).
    cl_abap_unit_assert=>assert_false( keeps( is_old = ddic( i_datatype = `INT8` i_leng = 19 ) is_new = ddic( i_datatype = `INT4` i_leng = 10 ) ) ).
    " a longer key of bytes is another key
    cl_abap_unit_assert=>assert_false( keeps( is_old = ddic( i_datatype = `RAW` i_leng = 16 ) is_new = ddic( i_datatype = `RAW` i_leng = 32 ) ) ).
  ENDMETHOD.

  METHOD changed_types.
    cl_abap_unit_assert=>assert_false( keeps( is_old = ddic( i_datatype = `CHAR` i_leng = 10 ) is_new = ddic( i_datatype = `NUMC` i_leng = 10 ) ) ).
    " more decimals in the same length leave fewer digits before the point
    cl_abap_unit_assert=>assert_false( keeps( is_old = ddic( i_datatype = `DEC` i_leng = 10 i_decimals = 2 )
                                              is_new = ddic( i_datatype = `DEC` i_leng = 10 i_decimals = 4 ) ) ).
  ENDMETHOD.

  METHOD many_fields_are_cut.
    cl_abap_unit_assert=>assert_char_cp( exp = `*field C removed and 1 more`
      act = zcl_aik_abapgit=>table_loss( VALUE #( gone = abap_true ( field = `A` ) ( field = `B` ) ( field = `C` ) ( field = `D` ) ) ) ).
  ENDMETHOD.
ENDCLASS.


"! Texts and words of single rows: login hint (#196), lasting differences (#202), plan (#196), locks (#196)
"! The result list (#179): the rules of the parts and the rows a run stores and shows
CLASS ltc_list DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    CONSTANTS: c_done   TYPE c LENGTH 4 VALUE '@5B@',
               c_open   TYPE c LENGTH 4 VALUE '@5C@',
               c_failed TYPE c LENGTH 4 VALUE '@03@',
               c_hint   TYPE c LENGTH 4 VALUE '@0S@',
               c_ok     TYPE c LENGTH 4 VALUE '@01@',
               c_warn   TYPE c LENGTH 4 VALUE '@AH@'.
    METHODS blocker_is_a_prerequisite FOR TESTING.
    METHODS plan_is_the_run_of_a_test FOR TESTING.
    METHODS messages_are_no_rows FOR TESTING.
    METHODS errors_before_warnings FOR TESTING.
    METHODS warning_above_done_steps FOR TESTING.
    METHODS fine_prerequisites_are_folded FOR TESTING.
    METHODS missing_one_unfolds_them FOR TESTING.
    METHODS round_says_what_it_did FOR TESTING.
    METHODS combined_row_keeps_its_rows FOR TESTING.
    METHODS every_finding_is_stored FOR TESTING.
    METHODS no_new_blocker_rows FOR TESTING.
    METHODS way_out_is_in_the_row FOR TESTING.
    METHODS done_step_has_no_click FOR TESTING.
    METHODS usual_critical_step_says_so FOR TESTING.
    METHODS next_step_without_role FOR TESTING.
    METHODS optional_in_the_same_request FOR TESTING.
    METHODS su24_opens_from_its_row FOR TESTING.
    METHODS done_row_says_what_was_done FOR TESTING.
    METHODS hint_is_named_beside_fine FOR TESTING.
    METHODS action_is_never_cut FOR TESTING.
ENDCLASS.

CLASS ltc_list IMPLEMENTATION.
  METHOD blocker_is_a_prerequisite.
    cl_abap_unit_assert=>assert_equals( exp = lcl_kit=>c_part_pre
      act = lcl_kit=>list_part( is_issue = VALUE #( prio = 0 category = 'ROOT_MISSING' status = c_failed ) i_test = abap_false ) ).
    " a warning of the run is none
    cl_abap_unit_assert=>assert_equals( exp = lcl_kit=>c_part_open
      act = lcl_kit=>list_part( is_issue = VALUE #( prio = 3 category = 'VERIFY_ATC' status = c_warn ) i_test = abap_false ) ).
  ENDMETHOD.

  METHOD plan_is_the_run_of_a_test.
    DATA(ls_plan) = VALUE lcl_kit=>ty_issue( prio = 3 category = 'PLAN_APP' status = c_hint ).
    cl_abap_unit_assert=>assert_equals( exp = lcl_kit=>c_part_run
      act = lcl_kit=>list_part( is_issue = ls_plan i_test = abap_true ) ).
    cl_abap_unit_assert=>assert_equals( exp = lcl_kit=>c_part_open
      act = lcl_kit=>list_part( is_issue = ls_plan i_test = abap_false ) ).
  ENDMETHOD.

  METHOD messages_are_no_rows.
    cl_abap_unit_assert=>assert_initial(
      lcl_kit=>list_part( is_issue = VALUE #( prio = 2 category = 'LOG_DETAIL' status = c_hint ) i_test = abap_false ) ).
  ENDMETHOD.

  METHOD errors_before_warnings.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( ( prio = 3 category = 'VERIFY_ATC' status = c_warn )
                           ( prio = 2 category = 'NO_AUTH' status = c_hint )
                           ( prio = 2 category = 'REPO_PULL' status = c_open action = 'Pull' )
                           ( prio = 3 category = 'LP_APP' status = c_failed action = 'Create' )
                           ( prio = 9 category = 'SUMMARY' ) )
      is_run = VALUE #( light = 'R' ) ).
    DATA(lv_order) = REDUCE string( INIT t = `` FOR ls_row IN lt_rows WHERE ( part = lcl_kit=>c_part_open )
                                    NEXT t = |{ t }{ ls_row-category } | ).
    cl_abap_unit_assert=>assert_equals( act = lv_order exp = `SUMMARY LP_APP REPO_PULL NO_AUTH VERIFY_ATC ` ).
  ENDMETHOD.

  METHOD warning_above_done_steps.
    " a done step with an action stood above the warnings
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( ( prio = 1 category = 'PKG_ATTR' status = c_done action = 'Set' )
                           ( prio = 3 category = 'VERIFY_ATC' status = c_warn ) )
      is_run = VALUE #( light = 'G' ) ).
    cl_abap_unit_assert=>assert_true( xsdbool(
      line_index( lt_rows[ category = 'VERIFY_ATC' ] ) < line_index( lt_rows[ category = 'PKG_ATTR' ] ) ) ).
  ENDMETHOD.

  METHOD fine_prerequisites_are_folded.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( ( prio = 3 category = 'PRE_ABAPGIT' status = c_ok ) ( prio = 3 category = 'PRE_AUTH' status = c_ok ) )
      is_run = VALUE #( light = 'G' ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_rows ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ 1 ]-short ) exp = `All 2 fine` ).
  ENDMETHOD.

  METHOD missing_one_unfolds_them.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( ( prio = 3 category = 'PRE_ABAPGIT' status = c_ok ) ( prio = 0 category = 'NO_REQUEST' status = c_failed ) )
      is_run = VALUE #( light = 'R' ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_rows ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ 1 ]-short ) exp = `1 of 2 fine` ).
  ENDMETHOD.

  METHOD round_says_what_it_did.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( ( prio = 1 category = 'PKG_MISSING' obj_name = 'ZA' status = c_done action = 'Create package' )
                           ( prio = 1 category = 'PKG_MISSING' obj_name = 'ZB' status = c_done action = 'Create package' )
                           ( prio = 2 category = 'LP_APP' obj_name = 'ZAPP' status = c_failed action = 'Create app' ) )
      it_durations = VALUE #( ( key = `PKG_MISSING ZA` round = 1 ) ( key = `PKG_MISSING ZB` round = 1 ) ( key = `LP_APP ZAPP` round = 2 ) )
      is_run = VALUE #( light = 'R' seconds = 250 ) ).
    cl_abap_unit_assert=>assert_equals( exp = `2 rounds, 04:10 min`
      act = CONV string( lt_rows[ category = 'PART_RUN' ]-short ) ).
    cl_abap_unit_assert=>assert_equals( exp = `2 packages created`
      act = CONV string( lt_rows[ category = 'RUN_ROUND' round = 1 ]-short ) ).
    cl_abap_unit_assert=>assert_equals( exp = `1 failed`
      act = CONV string( lt_rows[ category = 'RUN_ROUND' round = 2 ]-short ) ).
  ENDMETHOD.

  METHOD combined_row_keeps_its_rows.
    DATA(lo_kit) = lcl_kit=>log_of(
      it_issues = VALUE #( ( prio = 3 category = 'APP_AUTH' obj_name = 'A' status = c_ok )
                           ( prio = 3 category = 'APP_AUTH' obj_name = 'B' status = c_ok )
                           ( prio = 3 category = 'APP_AUTH' obj_name = 'C' status = c_ok ) )
      is_run = VALUE #( light = 'G' ) ).
    DATA(lv_parent) = lo_kit[ 1 ]-parent_no.
    cl_abap_unit_assert=>assert_equals( act = lv_parent exp = 4 ).
    cl_abap_unit_assert=>assert_equals( act = lo_kit[ 3 ]-parent_no exp = lv_parent ).
    cl_abap_unit_assert=>assert_initial( lo_kit[ 1 ]-seq ).
    cl_abap_unit_assert=>assert_not_initial( lo_kit[ lv_parent ]-seq ).
  ENDMETHOD.

  METHOD every_finding_is_stored.
    " the kit reads its own log later: findings keep number and content
    DATA(lt_issues) = VALUE lcl_kit=>tt_issue( ( prio = 2 category = 'LOG_DETAIL' obj_name = 'X' status = c_hint info = 'message' )
                                               ( prio = 2 category = 'REPO_PULL' obj_name = 'X' status = c_done action = 'Pull' ) ).
    DATA(lt_log) = lcl_kit=>log_of( it_issues = lt_issues is_run = VALUE #( light = 'G' ) ).
    LOOP AT lt_issues INTO DATA(ls_issue).
      DATA(lv_line) = sy-tabix.
      DATA(ls_stored) = lt_log[ lv_line ].
      cl_abap_unit_assert=>assert_equals( act = ls_stored-line_no exp = lv_line ).
      cl_abap_unit_assert=>assert_equals( act = CORRESPONDING lcl_kit=>ty_issue( ls_stored ) exp = ls_issue ).
    ENDLOOP.
  ENDMETHOD.

  METHOD no_new_blocker_rows.
    " prio 0 in the log means: a blocker stopped the run
    LOOP AT lcl_kit=>log_of( it_issues = VALUE #( ( prio = 3 category = 'PRE_AUTH' status = c_ok ) ) is_run = VALUE #( test = abap_true ) )
         INTO DATA(ls_row).
      cl_abap_unit_assert=>assert_differs( act = ls_row-prio exp = 0 ).
    ENDLOOP.
  ENDMETHOD.

  METHOD way_out_is_in_the_row.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( ( prio = 2 category = 'LOCKED_IN_REQ' status = c_hint ) )
      is_run = VALUE #( light = 'G' ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `Repair cannot fix this: release*`
      act = CONV string( lt_rows[ category = 'LOCKED_IN_REQ' ]-result ) ).
  ENDMETHOD.

  METHOD done_step_has_no_click.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( ( prio = 2 category = 'REPO_PULL' obj_name = 'X' status = c_done action = 'Pull' )
                           ( prio = 2 category = 'REPO_PULL' obj_name = 'Y' status = c_open action = 'Pull' ) )
      is_run = VALUE #( light = 'Y' ) ).
    cl_abap_unit_assert=>assert_initial( lt_rows[ obj_name = 'X' ]-click ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ obj_name = 'Y' ]-click ) exp = `Pull` ).
  ENDMETHOD.

  METHOD usual_critical_step_says_so.
    DATA(lt_issues) = VALUE lcl_kit=>tt_issue(
      ( prio = 2 category = 'ROLE_UPDATE' obj_name = 'R' status = c_open action = 'Role' risk = 'CRITICAL' info = 'Role R' )
      ( prio = 2 category = 'REPO_TAKEOVER' obj_name = 'T' status = c_open action = 'Pull' risk = 'CRITICAL' info = 'Objects' ) ).
    " an update: nothing is usual about a critical step
    DATA(lt_rows) = lcl_kit=>list_of( it_issues = lt_issues is_run = VALUE #( light = 'Y' ) ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ obj_name = 'R' ]-short ) exp = `Role R` ).
    " a first installation: only the role, never the objects a pull would overwrite
    APPEND VALUE #( prio = 2 category = 'REPO_MISSING' obj_name = 'P' status = c_open action = 'Register' ) TO lt_issues.
    lt_rows = lcl_kit=>list_of( it_issues = lt_issues is_run = VALUE #( light = 'Y' ) ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ obj_name = 'R' ]-short )
                                        exp = `Role R - normal on a first installation` ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ obj_name = 'T' ]-short ) exp = `Objects` ).
  ENDMETHOD.

  METHOD next_step_without_role.
    cl_abap_unit_assert=>assert_char_cp( act = lcl_kit=>role_next_text( i_role = `ZROLE` i_exists = abap_false )
                                         exp = `No role at level Developer. Next: *Basis*ZROLE*` ).
    cl_abap_unit_assert=>assert_initial( lcl_kit=>role_next_text( i_role = `ZROLE` i_exists = abap_true ) ).
    cl_abap_unit_assert=>assert_initial( lcl_kit=>role_next_text( i_role = `` i_exists = abap_false ) ).
  ENDMETHOD.

  METHOD optional_in_the_same_request.
    DATA(lt_core)  = VALUE string_table( ( `Core` ) ).
    DATA(lt_demos) = VALUE string_table( ( `Demos` ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `Same request X1 for Demos (optional) and Core: *second run*`
      act = lcl_kit=>shared_request_text( it_required = lt_core it_optional = lt_demos i_request = `X1` ) ).
    " installed one after the other, or without request: nothing to say
    cl_abap_unit_assert=>assert_initial(
      lcl_kit=>shared_request_text( it_required = VALUE #( ) it_optional = lt_demos i_request = `X1` ) ).
    cl_abap_unit_assert=>assert_initial(
      lcl_kit=>shared_request_text( it_required = lt_core it_optional = VALUE #( ) i_request = `X1` ) ).
    cl_abap_unit_assert=>assert_initial(
      lcl_kit=>shared_request_text( it_required = lt_core it_optional = lt_demos i_request = `` ) ).
  ENDMETHOD.

  METHOD done_row_says_what_was_done.
    DATA(lv_hash) = `096E05C902C4314665475192DED5B9`.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( status = c_done action = 'Record SU24 values'
                           ( category = 'SU24_UPDATE' obj_name = 'A' info = 'In no request' result = |SU24 values of hash { lv_hash } unchanged, recorded in A4HK900548| )
                           ( category = 'SU24_UPDATE' obj_name = 'B' result = |SU24 values of hash { lv_hash } unchanged, recorded in A4HK900548| )
                           ( category = 'REPO_PULL' obj_name = 'X' info = 'Core: 2 file(s) differ' result = 'Pulled' ) )
      is_run = VALUE #( light = 'G' ) ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ category = 'SU24_UPDATE' ]-short )
                                        exp = `SU24 values recorded in A4HK900548 (2 apps and job catalogs)` ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ category = 'SU24_UPDATE' ]-topic ) exp = `Authorizations` ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ category = 'REPO_PULL' ]-short ) exp = `Core: Pulled` ).
    " not twice in the list, but still there for the details
    cl_abap_unit_assert=>assert_initial( lt_rows[ category = 'REPO_PULL' ]-shown ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ category = 'REPO_PULL' ]-result ) exp = `Pulled` ).
    " a step a test run would do: no hash in the list
    lt_rows = lcl_kit=>list_of(
      it_issues = VALUE #( ( category = 'SU24_UPDATE' obj_name = 'A' status = '@5D@' action = 'Record SU24 values'
                             result = |SU24 values of hash { lv_hash } unchanged, record in A4HK900548| ) )
      is_run = VALUE #( light = 'G' test = abap_true ) ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ category = 'SU24_UPDATE' ]-shown )
                                        exp = `SU24 values unchanged, record in A4HK900548` ).
  ENDMETHOD.

  METHOD hint_is_named_beside_fine.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( prio = 3 ( category = 'PRE_ABAPGIT' status = c_ok ) ( category = 'PRE_AUTH' status = c_ok )
                           ( category = 'LOCKED_IN_REQ' obj_name = 'A4HK900550' status = c_hint ) )
      is_run = VALUE #( light = 'G' ) ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ 1 ]-short ) exp = `2 fine, 1 hint: Transport A4HK900550` ).
  ENDMETHOD.

  METHOD action_is_never_cut.
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>short_action( `Record the SU24 values in P_TRKORR (CTS API), no value changes` )
                                        exp = `Record SU24 values` ).
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>short_action( `Set language version (package API)` ) exp = `Set language version` ).
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>short_action( `Create (launchpad API)` ) exp = `Create (launchpad API)` ).
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>short_action( `Move to ZABAP_PRC_FIORI_AUTH_NAC_LONG` ) exp = `Move to …` ).
  ENDMETHOD.

  METHOD su24_opens_from_its_row.
    DATA(lt_rows) = lcl_kit=>list_of(
      it_issues = VALUE #( ( prio = 3 category = 'SU24_DIFFERS' object = 'G4BA' obj_name = 'X' status = c_hint )
                           ( prio = 3 category = 'ROLE_OPEN' object = 'ACGR' obj_name = 'R' status = c_hint ) )
      is_run = VALUE #( light = 'G' ) ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ obj_name = 'X' ]-click ) exp = `Open SU24` ).
    cl_abap_unit_assert=>assert_initial( lt_rows[ obj_name = 'R' ]-click ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_verdict DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    CONSTANTS: c_done   TYPE c LENGTH 4 VALUE '@5B@',
               c_open   TYPE c LENGTH 4 VALUE '@5C@',
               c_failed TYPE c LENGTH 4 VALUE '@03@',
               c_hint   TYPE c LENGTH 4 VALUE '@0S@',
               c_ok     TYPE c LENGTH 4 VALUE '@01@',
               c_warn   TYPE c LENGTH 4 VALUE '@AH@'.
    METHODS red_names_the_first_error FOR TESTING.
    METHODS blocker_stops_the_run FOR TESTING.
    METHODS test_run_names_next_step FOR TESTING.
    METHODS critical_steps_are_named_once FOR TESTING.
    METHODS real_run_waits_for_the_go FOR TESTING.
    METHODS green_only_without_open FOR TESTING.
    METHODS unread_repository_not_green FOR TESTING.
    METHODS unpublished_app_not_green FOR TESTING.
    METHODS missing_atc_is_not_green FOR TESTING.
    METHODS request_alone_is_no_warning FOR TESTING.
    METHODS same_step_without_effect FOR TESTING.
    METHODS shrinking_difference_goes_on FOR TESTING.
    METHODS open_step_is_not_finished FOR TESTING.
    METHODS waiting_for_go_is_no_error FOR TESTING.
ENDCLASS.

CLASS ltc_verdict IMPLEMENTATION.
  METHOD red_names_the_first_error.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( ) it_issues = VALUE #(
      ( prio = 1 category = 'REPO_PULL' obj_name = 'ZA' status = c_done )
      ( prio = 1 category = 'REPO_PULL' obj_name = 'ZB' status = c_failed )
      ( prio = 1 category = 'VERIFY_UNIT' obj_name = 'ZC' status = c_failed ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-light exp = 'R' ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-errors exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-head exp = `REAL RUN: 2 error(s)` ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_v-text exp = `REAL RUN: 2 error(s) - start with the error REPO_PULL ZB:*` ).
  ENDMETHOD.

  METHOD blocker_stops_the_run.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( test = abap_true ) it_issues = VALUE #(
      ( prio = 0 category = 'ROOT_MISSING' obj_name = 'ZA' status = c_open ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-light exp = 'R' ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-head exp = `TEST RUN: blocked, 1 error(s)` ).
  ENDMETHOD.

  METHOD test_run_names_next_step.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( test = abap_true ) it_issues = VALUE #(
      ( prio = 1 category = 'REPO_MISSING' obj_name = 'ZA' status = c_open action = 'Install' ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-light exp = 'Y' ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-head exp = `TEST RUN: 1 step(s) would run` ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_v-text exp = `*run again with "Run safe steps" (1 step(s))*` ).
  ENDMETHOD.

  METHOD critical_steps_are_named_once.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( test = abap_true ) it_issues = VALUE #(
      ( prio = 1 category = 'REPO_TAKEOVER' obj_name = 'ZA' status = c_open action = 'Pull and overwrite' )
      ( prio = 1 category = 'REPO_TAKEOVER' obj_name = 'ZB' status = c_open action = 'Pull and overwrite' ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_v-text
      exp = `*"Run all steps" (2 step(s), 2 CRITICAL: pull and overwrite)*` ).
  ENDMETHOD.

  METHOD real_run_waits_for_the_go.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( ) it_issues = VALUE #(
      ( prio = 1 category = 'REPO_TAKEOVER' obj_name = 'ZA' status = c_open action = 'Pull' result = 'GO NEEDED' )
      ( prio = 1 category = 'REPO_PULL' obj_name = 'ZB' status = c_done ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-light exp = 'Y' ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-open exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-head exp = `REAL RUN: 1 step(s) wait for your go` ).
  ENDMETHOD.

  METHOD green_only_without_open.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( ) it_issues = VALUE #(
      ( prio = 1 category = 'REPO_PULL' obj_name = 'ZA' status = c_done )
      ( prio = 3 category = 'VERIFY_UNIT' obj_name = 'ZA' status = c_ok ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-light exp = 'G' ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-head exp = `REAL RUN: all fine` ).
    ls_v = lcl_kit=>verdict_of( is_run = VALUE #( test = abap_true uninst = abap_true ) it_issues = VALUE #( ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-head exp = `TEST RUN (uninstall): all fine, nothing to do` ).
  ENDMETHOD.

  METHOD unread_repository_not_green.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( ) it_issues = VALUE #(
      ( prio = 2 category = 'REPO_ERROR' obj_name = 'ZA' status = c_warn )
      ( prio = 3 category = 'REPO_WAITING' obj_name = 'ZB' status = c_hint ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-light exp = 'Y' ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-head exp = `REAL RUN: 2 repositories not compared with GitHub` ).
  ENDMETHOD.

  METHOD unpublished_app_not_green.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( ) it_issues = VALUE #(
      ( prio = 2 category = 'G4BA_NOPUBL' obj_name = 'ZA' status = c_warn ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-light exp = 'Y' ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_v-text exp = `*not everything done: 1 service(s) of the apps not published*` ).
  ENDMETHOD.

  METHOD missing_atc_is_not_green.
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( ) it_issues = VALUE #(
      ( prio = 3 category = 'VERIFY_ATC' obj_name = 'ZA' status = c_warn info = 'ATC NOT VERIFIED: no variant' ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-light exp = 'Y' ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_v-text exp = `*; ATC not verified*` ).
  ENDMETHOD.

  METHOD request_alone_is_no_warning.
    " a test run without any step: the request a real run would need is no warning
    DATA(ls_v) = lcl_kit=>verdict_of( is_run = VALUE #( test = abap_true ) it_issues = VALUE #(
      ( prio = 2 category = 'NO_REQUEST' status = c_warn ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-warnings exp = 0 ).
    ls_v = lcl_kit=>verdict_of( is_run = VALUE #( test = abap_true ) it_issues = VALUE #(
      ( prio = 2 category = 'NO_REQUEST' status = c_warn )
      ( prio = 1 category = 'REPO_PULL' obj_name = 'ZA' status = c_open action = 'Pull' ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_v-warnings exp = 1 ).
  ENDMETHOD.

  METHOD same_step_without_effect.
    " three rounds, the same difference each time: the kit cannot fix it
    DATA(lt_rows) = lcl_kit=>rounds_end( i_finished = abap_false i_rounds = 3
      it_history = VALUE #( ( category = 'REPO_PULL' obj_name = 'ZA' status = c_done action = 'Pull' info = '2 files' )
                            ( category = 'REPO_PULL' obj_name = 'ZA' status = c_done action = 'Pull' info = '2 files' ) )
      it_issues  = VALUE #( ( category = 'REPO_PULL' obj_name = 'ZA' status = c_done action = 'Pull' info = '2 files' ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lt_rows[ category = 'NOT_FINISHED' ]-status exp = c_failed ).
    cl_abap_unit_assert=>assert_char_cp( act = CONV string( lt_rows[ category = 'NOT_FINISHED' ]-info )
      exp = `*step REPO_PULL ZA ran 3 times*` ).
  ENDMETHOD.

  METHOD shrinking_difference_goes_on.
    DATA(lt_rows) = lcl_kit=>rounds_end( i_finished = abap_false i_rounds = 3
      it_history = VALUE #( ( category = 'REPO_PULL' obj_name = 'ZA' status = c_done action = 'Pull' info = '757 files' )
                            ( category = 'REPO_PULL' obj_name = 'ZA' status = c_done action = 'Pull' info = '4 files' ) )
      it_issues  = VALUE #( ( category = 'REPO_PULL' obj_name = 'ZA' status = c_done action = 'Pull' info = '2 files' ) ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_rows[ category = 'NOT_FINISHED' ] ) ) ).
  ENDMETHOD.

  METHOD open_step_is_not_finished.
    DATA(lt_open) = VALUE lcl_kit=>tt_issue(
      ( category = 'PKG_LANG' obj_name = 'ZA' status = c_open action = 'Set' info = 'wrong' )
      ( category = 'ACT_FOREIGN' object = 'CLAS' obj_name = 'ZX' devclass = 'ZF' status = c_warn ) ).
    DATA(lt_rows) = lcl_kit=>rounds_end( i_finished = abap_false i_rounds = 2 it_history = VALUE #( ) it_issues = lt_open ).
    cl_abap_unit_assert=>assert_char_cp( act = CONV string( lt_rows[ category = 'NOT_FINISHED' ]-info )
      exp = `*after 2 round(s)*PKG_LANG ZA: wrong*` ).
    " the last detection found nothing: the goal is reached, whatever ran before
    lt_rows = lcl_kit=>rounds_end( i_finished = abap_true i_rounds = 2 it_history = VALUE #( ) it_issues = lt_open ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_rows[ category = 'NOT_FINISHED' ] ) ) ).
  ENDMETHOD.

  METHOD waiting_for_go_is_no_error.
    DATA(lt_rows) = lcl_kit=>rounds_end( i_finished = abap_false i_rounds = 1 it_history = VALUE #( )
      it_issues = VALUE #( ( category = 'REPO_TAKEOVER' obj_name = 'ZA' status = c_open action = 'Pull' result = 'GO NEEDED' ) ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_rows[ category = 'NOT_FINISHED' ] ) ) ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_rows DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS login_error_found FOR TESTING.
    METHODS untrusted_names_the_root FOR TESTING.
    METHODS other_error_stays_as_it_is FOR TESTING.
    METHODS untrusted_is_not_private FOR TESTING.
    METHODS not_compared_is_counted FOR TESTING.
    METHODS other_error_is_no_login FOR TESTING.
    METHODS diff_row_found_by_its_start FOR TESTING.
    METHODS diff_row_fits_the_log FOR TESTING.
    METHODS own_state_is_read_back FOR TESTING.
    METHODS failed_activation_stays FOR TESTING.
    METHODS open_pull_is_not_all_there FOR TESTING.
    METHODS last_pull_row_counts FOR TESTING.
    METHODS draft_is_found_by_object FOR TESTING.
    METHODS catalog_of_unselected FOR TESTING.
    METHODS catalog_not_promised FOR TESTING.
    METHODS business_catalog_stays FOR TESTING.
    METHODS uninstall_first_round FOR TESTING.
    METHODS standard_abap_is_blank FOR TESTING.
    METHODS overwritten_source FOR TESTING.
    METHODS failed_pull_resolved FOR TESTING.
    METHODS left_out_is_not_settled FOR TESTING.
    METHODS unknown_type_is_no_loss FOR TESTING.
    METHODS newest_pull_counts FOR TESTING.
    METHODS long_own_row_is_left_out FOR TESTING.
    METHODS own_state_needs_no_go FOR TESTING.
    METHODS changed_since_the_pull FOR TESTING.
    METHODS one_changed_file_is_enough FOR TESTING.
    METHODS no_record_needs_a_go FOR TESTING.
    METHODS derived_cds_file_is_no_change FOR TESTING.
    METHODS draft_or_move_needs_a_go FOR TESTING.
    METHODS removed_file_needs_a_go FOR TESTING.
    METHODS deleted_part_needs_a_go FOR TESTING.
    METHODS plan_of_an_installation FOR TESTING.
    METHODS plan_of_an_uninstall FOR TESTING.
    METHODS one_foreign_request FOR TESTING.
    METHODS own_request_holds_objects FOR TESTING.
    METHODS several_requests FOR TESTING.
    METHODS no_lock_no_text FOR TESTING.
    METHODS translations_are_pulled_once FOR TESTING.
    METHODS other_files_decide_the_pull FOR TESTING.
    METHODS translation_row_is_counted FOR TESTING.
    METHODS catalog_fills_the_role FOR TESTING.
    METHODS jobs_alone_fill_the_role FOR TESTING.
    METHODS jobs_wait_for_the_catalog FOR TESTING.
    METHODS role_stays_for_other_jobs FOR TESTING.
    METHODS part_keeps_the_role FOR TESTING.
    METHODS takeover_after_branch_switch FOR TESTING.
    METHODS each_test_counts_once FOR TESTING.
    METHODS skip_reasons_with_number FOR TESTING.
    METHODS caches_are_announced FOR TESTING.
    METHODS names_are_cut FOR TESTING.
    METHODS stacks_decide_the_release FOR TESTING.
    METHODS ddic_log_names_the_object FOR TESTING.
    METHODS ddic_log_of_a_view FOR TESTING.
    METHODS ddic_log_without_error FOR TESTING.
    METHODS created_exit_is_no_error FOR TESTING.
ENDCLASS.

CLASS ltc_rows IMPLEMENTATION.
  METHOD catalog_fills_the_role.
    cl_abap_unit_assert=>assert_true( lcl_kit=>fills_role(
      i_catalogs = 1 i_jobs = 0 i_project = 1 ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>fills_role(
      i_catalogs = 0 i_jobs = 0 i_project = 0 ) ).
  ENDMETHOD.

  METHOD jobs_alone_fill_the_role.
    " #158: a project without apps got no role
    cl_abap_unit_assert=>assert_true( lcl_kit=>fills_role(
      i_catalogs = 0 i_jobs = 2 i_project = 0 ) ).
  ENDMETHOD.

  METHOD jobs_wait_for_the_catalog.
    " the descriptor names a catalog, but no app for it exists yet - or another repository uses it
    cl_abap_unit_assert=>assert_false( lcl_kit=>fills_role(
      i_catalogs = 0 i_jobs = 2 i_project = 1 ) ).
  ENDMETHOD.

  METHOD role_stays_for_other_jobs.
    cl_abap_unit_assert=>assert_false( lcl_kit=>fills_role(
      i_catalogs = 0 i_jobs = 1 i_project = 0 i_others = abap_true ) ).
  ENDMETHOD.

  METHOD part_keeps_the_role.
    " #254: the uninstall of one repository deleted the role of the whole project
    cl_abap_unit_assert=>assert_equals( exp = `, only the entries of this part in role ZR, the role stays (request -)`
      act = lcl_kit=>role_goes_text( i_role = `ZR` i_request = `` i_part = abap_true ) ).
    cl_abap_unit_assert=>assert_equals( exp = `, role ZR with its user assignments if the deployer created it (request X1)`
      act = lcl_kit=>role_goes_text( i_role = `ZR` i_request = `X1` i_part = abap_false ) ).
    cl_abap_unit_assert=>assert_initial( lcl_kit=>role_goes_text( i_role = `` i_request = `` i_part = abap_true ) ).
  ENDMETHOD.

  METHOD takeover_after_branch_switch.
    " #221: the go of a run covered objects no test run had listed
    DATA(lt_switched) = VALUE string_table( ( `ZPKG` ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>takeover_unseen(
      i_category = `REPO_TAKEOVER` i_package = `ZPKG` it_switched = lt_switched i_click = abap_false ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>takeover_unseen(
      i_category = `REPO_TAKEOVER` i_package = `ZPKG` it_switched = lt_switched i_click = abap_true ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>takeover_unseen(
      i_category = `REPO_TAKEOVER` i_package = `ZOTHER` it_switched = lt_switched i_click = abap_false ) ).
    " a pull that overwrites nothing goes on
    cl_abap_unit_assert=>assert_false( lcl_kit=>takeover_unseen(
      i_category = `REPO_PULL` i_package = `ZPKG` it_switched = lt_switched i_click = abap_false ) ).
  ENDMETHOD.

  METHOD each_test_counts_once.
    " #252: a test that skipped itself counted as passed as well
    DATA(lo_count) = NEW lcl_aunit_listener( ).
    lo_count->begin_method( `PASSES` ).
    lo_count->end_method( ).
    lo_count->begin_method( `SKIPS` ).
    lo_count->report( i_skip = abap_true i_text = `Only 2025` ).
    lo_count->end_method( ).
    " skipped in SETUP: the method never starts
    lo_count->report( i_skip = abap_true i_text = `Only 2025` ).
    " two failures of one method are one failed test
    lo_count->begin_method( `FAILS` ).
    lo_count->report( i_skip = abap_false i_text = `A` ).
    lo_count->report( i_skip = abap_false i_text = `B` ).
    lo_count->end_method( ).
    cl_abap_unit_assert=>assert_equals( act = lo_count->mv_methods  exp = 4 ).
    cl_abap_unit_assert=>assert_equals( act = lo_count->mv_passed   exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lo_count->mv_skipped  exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = lo_count->mv_failures exp = 2 ).
  ENDMETHOD.

  METHOD ddic_log_names_the_object.
    " lines of a log on 2023 (#261)
    cl_abap_unit_assert=>assert_equals(
      act = lcl_kit=>ddic_error_text( VALUE #( ( `1 EDO533X*** Activate objects at level "1"` )
                                               ( `3 EDT012XActivate table "ZAIK_RUN"` )
                                               ( `3 EDT037 Table "ZAIK_RUN" was activated` )
                                               ( `3 EDT012XActivate table "ZAIK_RUN_ITEM"` )
                                               ( `3EEDT205 "PART" is a reserved word (choose another field name)` )
                                               ( `3 EDT013 Table "ZAIK_RUN_ITEM" was not activated` ) ) )
      exp = `Activate table ZAIK_RUN_ITEM: PART is a reserved word (choose another field name)` ).
  ENDMETHOD.

  METHOD ddic_log_of_a_view.
    cl_abap_unit_assert=>assert_equals(
      act = lcl_kit=>ddic_error_text( VALUE #( ( `A3 EDDLS 030XActivate DDL source "ZI_X"` )
                                               ( `A1EESDDL_PARSER_MSG 010 The column "SIMULATION" is unknown` )
                                               ( `A1EESDDL_PARSER_MSG 010 The column "TEST" is unknown` ) ) )
      exp = `Activate DDL source ZI_X: The column SIMULATION is unknown - and 1 more error(s)` ).
  ENDMETHOD.

  METHOD created_exit_is_no_error.
    cl_abap_unit_assert=>assert_true( lcl_kit=>is_restart( VALUE #( prio = 0 category = 'GIT_RESTART' ) ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>is_restart( VALUE #( prio = 0 category = 'NO_DESCRIPTOR' ) ) ).
  ENDMETHOD.

  METHOD ddic_log_without_error.
    cl_abap_unit_assert=>assert_initial(
      lcl_kit=>ddic_error_text( VALUE #( ( `1 ED0314` )
                                         ( `3 EDT012XActivate table "ZAIK_RUN"` )
                                         ( `3 EDT037 Table "ZAIK_RUN" was activated` ) ) ) ).
  ENDMETHOD.

  METHOD skip_reasons_with_number.
    DATA(lo_count) = NEW lcl_aunit_listener( ).
    lo_count->begin_method( `M1` ).
    lo_count->report( i_skip = abap_true i_text = `Only 2025` ).
    lo_count->end_method( ).
    lo_count->begin_method( `M2` ).
    lo_count->report( i_skip = abap_true i_text = `Only 2025` ).
    lo_count->end_method( ).
    lo_count->begin_method( `M3` ).
    lo_count->report( i_skip = abap_true i_text = `No data` ).
    lo_count->end_method( ).
    cl_abap_unit_assert=>assert_equals( act = lo_count->skip_text( )
                                        exp = `2x Only 2025 (->M1, ...) / 1x No data (->M3)` ).
  ENDMETHOD.

  METHOD caches_are_announced.
    " #251: the test run did not say that the real run clears caches of all users
    cl_abap_unit_assert=>assert_true( lcl_kit=>clears_gw_cache( `REPO_PULL` ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>clears_gw_cache( `REPO_MISSING` ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>clears_gw_cache( `PKG_TEXT` ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>clears_lp_cache( `LP_APP` ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>clears_lp_cache( `REPO_PULL` ) ).
  ENDMETHOD.

  METHOD stacks_decide_the_release.
    " #180: the year in a name decides nothing any more, only key stacks of the descriptor
    DATA(lt_packages) = VALUE zcl_aik_descriptor=>ty_descriptor-packages(
      ( name = `Z_ANY` )
      ( name = `Z_NAME_ONLY_2025` )
      ( name = `Z_OLD` stacks = VALUE #( ( `2023` ) ) )
      ( name = `z_new` stacks = VALUE #( ( `2025` ) ( `2026` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>not_for_year( it_packages = lt_packages i_year = `2023` )
                                        exp = VALUE string_table( ( `Z_NEW` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>not_for_year( it_packages = lt_packages i_year = `2026` )
                                        exp = VALUE string_table( ( `Z_OLD` ) ) ).
    " a release the kit does not know: nothing is left out
    cl_abap_unit_assert=>assert_initial( lcl_kit=>not_for_year( it_packages = lt_packages i_year = `` ) ).
  ENDMETHOD.

  METHOD names_are_cut.
    cl_abap_unit_assert=>assert_equals( exp = `A, B, C`
      act = lcl_kit=>first_names( VALUE #( ( `A` ) ( `B` ) ( `C` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A, B, C and 2 more`
      act = lcl_kit=>first_names( VALUE #( ( `A` ) ( `B` ) ( `C` ) ( `D` ) ( `E` ) ) ) ).
  ENDMETHOD.

  METHOD translations_are_pulled_once.
    " #248: a repository with only new translations was never pulled
    cl_abap_unit_assert=>assert_true( lcl_kit=>i18n_pull_needed(
      i_files = 0 i_i18n = 6 i_known = abap_false i_pulled = abap_false ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>i18n_pull_needed(
      i_files = 0 i_i18n = 6 i_known = abap_false i_pulled = abap_true ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>i18n_pull_needed(
      i_files = 0 i_i18n = 6 i_known = abap_true i_pulled = abap_false ) ).
  ENDMETHOD.

  METHOD other_files_decide_the_pull.
    cl_abap_unit_assert=>assert_false( lcl_kit=>i18n_pull_needed(
      i_files = 2 i_i18n = 6 i_known = abap_false i_pulled = abap_false ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>i18n_pull_needed(
      i_files = 0 i_i18n = 0 i_known = abap_false i_pulled = abap_false ) ).
  ENDMETHOD.

  METHOD translation_row_is_counted.
    " the row of all repositories reads name and number from this start
    cl_abap_unit_assert=>assert_char_cp( exp = `Demos: 2 translation file(s)*`
      act = lcl_kit=>i18n_text( i_repo = `Demos` it_files = VALUE #( ( `/src/a.msag.i18n.de.po` ) ( `/src/b.msag.i18n.de.po` ) ) ) ).
  ENDMETHOD.

  METHOD untrusted_names_the_root.
    " #256: the row asked for a private repository; the way out comes before the long error text
    DATA(lv_text) = lcl_kit=>github_error( `HTTP error 421 (SSSLERR_PEER_CERT_UNTRUSTED)` ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_text exp = `*STRUST*ISRG Root X1*SSSLERR_PEER_CERT_UNTRUSTED*` ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>login_error( lv_text ) ).
  ENDMETHOD.

  METHOD untrusted_is_not_private.
    " #256: the first run asked for a destination although the certificate was the cause
    DATA(lv_text) = lcl_kit=>no_descriptor_text( i_error = `SSSLERR_PEER_CERT_UNTRUSTED` i_ask = abap_true ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_text exp = `*STRUST*ISRG Root X1*` ).
    cl_abap_unit_assert=>assert_char_np( act = lv_text exp = `*Private repository*` ).
    cl_abap_unit_assert=>assert_char_cp( act = lcl_kit=>no_descriptor_text( i_error = `HTTP 404` i_ask = abap_true )
                                         exp = `Private repository*HTTP 404` ).
  ENDMETHOD.

  METHOD other_error_stays_as_it_is.
    cl_abap_unit_assert=>assert_equals( exp = `HTTP 404` act = lcl_kit=>github_error( `HTTP 404` ) ).
  ENDMETHOD.

  METHOD not_compared_is_counted.
    cl_abap_unit_assert=>assert_initial( lcl_kit=>not_compared( 0 ) ).
    cl_abap_unit_assert=>assert_equals( exp = `1 repository not compared with GitHub` act = lcl_kit=>not_compared( 1 ) ).
    cl_abap_unit_assert=>assert_equals( exp = `2 repositories not compared with GitHub` act = lcl_kit=>not_compared( 2 ) ).
  ENDMETHOD.

  METHOD login_error_found.
    cl_abap_unit_assert=>assert_true( lcl_kit=>login_error( `HTTP 401` ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>login_error( `Unauthorized access to resource. Check your credentials` ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>login_error( |first line\n(HTTP 404)| ) ).
  ENDMETHOD.

  METHOD other_error_is_no_login.
    cl_abap_unit_assert=>assert_false( lcl_kit=>login_error( `Could not convert lang DE to ISO` ) ).
    " a number that only contains 404 is no HTTP status
    cl_abap_unit_assert=>assert_false( lcl_kit=>login_error( `Object 14045 is locked` ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>login_error( `` ) ).
  ENDMETHOD.

  METHOD diff_row_found_by_its_start.
    " DIFF_KNOWN searches the run log with the start of the row (LIKE start%)
    DATA(lv_start) = lcl_kit=>diff_text( i_sha = `abc123` ).
    DATA(lv_row) = lcl_kit=>diff_text( i_sha = `abc123` i_file = `/src/x.sicf.xml` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_start act = substring( val = lv_row len = strlen( lv_start ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_row exp = `*/src/x.sicf.xml` ).
  ENDMETHOD.

  METHOD diff_row_fits_the_log.
    DATA(lv_row) = lcl_kit=>diff_text( i_sha = `abc123` i_file = repeat( val = `x` occ = 400 ) ).
    cl_abap_unit_assert=>assert_equals( exp = 255 act = strlen( lv_row ) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_row exp = `*...` ).
  ENDMETHOD.

  METHOD failed_pull_resolved.
    DATA(lt_pkg) = VALUE string_table( ( `ZPKG` ) ).
    " #269: the next round could not compare the repository (lock)
    cl_abap_unit_assert=>assert_false( lcl_kit=>pull_resolved( i_package = `ZPKG` it_compared = VALUE #( ( `ZOTHER` ) )
                                                               it_left_out = VALUE #( ) it_later = VALUE #( ) ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>pull_resolved( i_package = `ZPKG` it_compared = lt_pkg
                                                              it_left_out = VALUE #( ) it_later = VALUE #( ) ) ).
    " compared, but tables left out: only with a later pull that worked
    cl_abap_unit_assert=>assert_false( lcl_kit=>pull_resolved( i_package = `ZPKG` it_compared = lt_pkg it_left_out = lt_pkg
      it_later = VALUE #( ( category = 'REPO_PULL' obj_name = 'ZPKG' status = '@03@' ) ) ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>pull_resolved( i_package = `ZPKG` it_compared = lt_pkg it_left_out = lt_pkg
      it_later = VALUE #( ( category = 'REPO_PULL' obj_name = 'ZPKG' status = '@5B@' ) ) ) ).
  ENDMETHOD.

  METHOD overwritten_source.
    DATA(lt_lines) = VALUE string_table( ( `overwrite CLAS ZCL_X - differs in the system (last changed by DEV)` ) ( `PROG /NS/REP` ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>file_listed( i_file = `/src/a/zcl_x.clas.testclasses.abap` it_lines = lt_lines ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>file_listed( i_file = `/src/#ns#rep.prog.abap` it_lines = lt_lines ) ).
    " another object whose name starts the same
    cl_abap_unit_assert=>assert_false( lcl_kit=>file_listed( i_file = `/src/zcl.clas.abap` it_lines = lt_lines ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>file_listed( i_file = `/src/zcl_x2.clas.abap` it_lines = lt_lines ) ).
  ENDMETHOD.

  METHOD catalog_not_promised.
    " #196: first installation without the optional repository - at the end compared by the plain name
    cl_abap_unit_assert=>assert_equals( exp = `catalog ZC (only if a selected repository uses it)` act = lcl_kit=>catalog_maybe( `ZC` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `catalog ZC` act = lcl_kit=>plan_entry( lcl_kit=>catalog_maybe( `ZC` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `repository Base` act = lcl_kit=>plan_entry( `repository Base` ) ).
  ENDMETHOD.

  METHOD standard_abap_is_blank.
    cl_abap_unit_assert=>assert_equals( exp = `' ' (blank, Standard ABAP)` act = lcl_kit=>language_version_value( ` ` ) ).
    " as the check calls it: one character
    cl_abap_unit_assert=>assert_equals( exp = `' ' (blank, Standard ABAP)` act = lcl_kit=>language_version_value( VALUE trdir-uccheck( ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `' ' (blank, Standard ABAP)` act = lcl_kit=>language_version_value( CONV trdir-uccheck( 'X' ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `5` act = lcl_kit=>language_version_value( `5` ) ).
  ENDMETHOD.

  METHOD uninstall_first_round.
    cl_abap_unit_assert=>assert_true( lcl_kit=>before_repo_delete( 'UNINST_LP' ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>before_repo_delete( 'UNINST_LP_REF' ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>before_repo_delete( 'LP_APP' ) ).
  ENDMETHOD.

  METHOD business_catalog_stays.
    cl_abap_unit_assert=>assert_char_cp( exp = `business catalog ZBC stays without the apps*FLPCM#_CUST*`
                                         act = lcl_kit=>bcat_stays_text( i_bcat = `ZBC` i_shared = abap_false ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `business catalog ZBC stays with its references*FLPCM#_CONF*`
                                         act = lcl_kit=>bcat_stays_text( i_bcat = `ZBC` i_shared = abap_true ) ).
  ENDMETHOD.

  METHOD catalog_of_unselected.
    " K10 of #196: installed repositories selected, the optional one with its catalog not
    cl_abap_unit_assert=>assert_false( lcl_kit=>catalog_comes( i_used = abap_false i_all = abap_false i_new = abap_false ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>catalog_comes( i_used = abap_true i_all = abap_false i_new = abap_false ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>catalog_comes( i_used = abap_false i_all = abap_true i_new = abap_false ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>catalog_comes( i_used = abap_false i_all = abap_false i_new = abap_true ) ).
  ENDMETHOD.

  METHOD last_pull_row_counts.
    DATA(lt_issues) = VALUE lcl_kit=>tt_issue( ( category = 'REPO_MISSING' obj_name = 'ZPKG' status = '@5B@' )
                                               ( category = 'REPO_PULL' obj_name = 'ZPKG' status = '@03@' ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>pull_open( it_issues = lt_issues i_package = `ZPKG` ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>pull_open( it_issues = lt_issues i_package = `ZOTHER` ) ).
    APPEND VALUE #( category = 'REPO_PULL' obj_name = 'ZPKG' status = '@5B@' ) TO lt_issues.
    cl_abap_unit_assert=>assert_false( lcl_kit=>pull_open( it_issues = lt_issues i_package = `ZPKG` ) ).
  ENDMETHOD.


  METHOD open_pull_is_not_all_there.
    cl_abap_unit_assert=>assert_equals( exp = `Nothing to install: everything is there` act = lcl_kit=>nothing_to_install( VALUE #( ) ) ).
    DATA(lt_issues) = VALUE lcl_kit=>tt_issue( ( category = 'REPO_PULL' obj_name = 'ZA' status = '@03@' )
                                               ( category = 'REPO_PULL' obj_name = 'ZA' status = '@5B@' ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Nothing to install: everything is there` act = lcl_kit=>nothing_to_install( lt_issues ) ).
    APPEND VALUE #( category = 'REPO_TAKEOVER' obj_name = 'ZB' status = '@5C@' ) TO lt_issues.
    cl_abap_unit_assert=>assert_char_cp( exp = `*a pull is open*` act = lcl_kit=>nothing_to_install( lt_issues ) ).
    APPEND VALUE #( category = 'REPO_PULL' obj_name = 'ZC' status = '@03@' ) TO lt_issues.
    cl_abap_unit_assert=>assert_char_cp( exp = `*a pull failed*` act = lcl_kit=>nothing_to_install( lt_issues ) ).
  ENDMETHOD.


  METHOD draft_is_found_by_object.
    DATA(lt_drafts) = VALUE string_table( ( `CLAS ZCL_X DEV1, DEV2` ) ( `PROG ZCL_X2 DEV3` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `DEV1, DEV2`
                                        act = zcl_aik_abapgit=>draft_users( i_type = 'CLAS' i_name = 'ZCL_X' it_drafts = lt_drafts ) ).
    cl_abap_unit_assert=>assert_initial( zcl_aik_abapgit=>draft_users( i_type = 'CLAS' i_name = 'ZCL_X2' it_drafts = lt_drafts ) ).
    cl_abap_unit_assert=>assert_initial( zcl_aik_abapgit=>draft_users( i_type = 'CLAS' i_name = 'ZCL' it_drafts = lt_drafts ) ).
  ENDMETHOD.


  METHOD failed_activation_stays.
    " #269: the second pull of the run had no error, the table of the first one is still not active
    DATA(lt_issues) = VALUE lcl_kit=>tt_issue( ( category = 'REPO_TAKEOVER' obj_name = 'ZPKG' status = '@5B@' result = 'Pulled (status S)' )
                                               ( category = 'REPO_PULL' obj_name = 'ZOTHER' status = '@5B@' ) ).
    DATA(lt_failed) = VALUE lcl_kit=>tt_act_failed( ( package = 'ZPKG' text = `Table ZKEEP: PART is a reserved word` ) ).
    lcl_kit=>activation_stays( EXPORTING it_failed = lt_failed CHANGING ct_issues = lt_issues ).
    cl_abap_unit_assert=>assert_equals( exp = '@03@' act = lt_issues[ 1 ]-status ).
    cl_abap_unit_assert=>assert_char_cp( exp = `ERROR: Table ZKEEP: PART is a reserved word*` act = lt_issues[ 1 ]-result ).
    cl_abap_unit_assert=>assert_equals( exp = '@5B@' act = lt_issues[ 2 ]-status ).
    " no pull row left in the list: a row of its own
    CLEAR lt_issues.
    lcl_kit=>activation_stays( EXPORTING it_failed = lt_failed CHANGING ct_issues = lt_issues ).
    cl_abap_unit_assert=>assert_equals( exp = 'REPO_ERROR' act = lt_issues[ 1 ]-category ).
    cl_abap_unit_assert=>assert_equals( exp = '@03@' act = lt_issues[ 1 ]-status ).
  ENDMETHOD.

  METHOD left_out_is_not_settled.
    DATA(lv_failed) = `Activate table ZKEEP: PART is a reserved word`.
    cl_abap_unit_assert=>assert_false( lcl_kit=>activation_settled( i_failed = lv_failed
      it_messages = VALUE #( ( `W TABL ZKEEP skipped: data loss - field A removed` ) ) ) ).
    " another table, also one whose name is part of it
    cl_abap_unit_assert=>assert_true( lcl_kit=>activation_settled( i_failed = lv_failed
      it_messages = VALUE #( ( `W TABL ZKEE skipped: data loss - field A removed` ) ) ) ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>activation_settled( i_failed = lv_failed it_messages = VALUE #( ) ) ).
  ENDMETHOD.

  METHOD unknown_type_is_no_loss.
    cl_abap_unit_assert=>assert_true( lcl_kit=>types_unknown( VALUE #( ( `ZKEEP: field CODE: type of data element ZCODE not known` ) ) ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>types_unknown( VALUE #(
      ( `ZKEEP: field CODE: type of data element ZCODE not known, field A removed` ) ) ) ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>types_unknown( VALUE #( ( `ZKEEP: field CODE: CHAR 000010,000000 to CHAR 000005,000000` ) ) ) ).
  ENDMETHOD.

  METHOD own_state_is_read_back.
    DATA(lt_files) = VALUE string_table( ( |{ repeat( val = `a` occ = 40 ) } /src/x y.sajc.json| ) ( `missing /src/x.i18n.de.po` ) ).
    cl_abap_unit_assert=>assert_equals( exp = lt_files
      act = lcl_kit=>own_read( lcl_kit=>own_rows( i_at = `20261229143012` it_files = lt_files ) ) ).
  ENDMETHOD.

  METHOD newest_pull_counts.
    DATA(lt_rows) = lcl_kit=>own_rows( i_at = `20261229143012` it_files = VALUE #( ( `missing /src/old` ) ) ).
    APPEND LINES OF lcl_kit=>own_rows( i_at = `20261228143012` it_files = VALUE #( ( `missing /src/older` ) ) ) TO lt_rows.
    cl_abap_unit_assert=>assert_equals( exp = VALUE string_table( ( `missing /src/old` ) ) act = lcl_kit=>own_read( lt_rows ) ).
    " a later pull without any difference makes the older rows void
    APPEND LINES OF lcl_kit=>own_rows( i_at = `20261230143012` it_files = VALUE #( ) ) TO lt_rows.
    cl_abap_unit_assert=>assert_initial( lcl_kit=>own_read( lt_rows ) ).
  ENDMETHOD.

  METHOD long_own_row_is_left_out.
    DATA(lt_rows) = lcl_kit=>own_rows( i_at = `20261229143012`
      it_files = VALUE #( ( |missing /{ repeat( val = `x` occ = 300 ) }| ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( lt_rows ) ).
  ENDMETHOD.

  METHOD own_state_needs_no_go.
    " the file also has a new version on GitHub: still nobody's change here
    cl_abap_unit_assert=>assert_true( zcl_aik_abapgit=>unchanged_since_pull(
      it_files = VALUE #( ( file = `/src/x.sajc.json` sha = `a1` lstate = 'M' rstate = 'M' )
                          ( file = `/src/x.sajc.i18n.de.po` lstate = 'D' )
                          ( file = `/src/x.other` sha = `c3` rstate = 'M' ) )
      it_own   = VALUE #( ( `a1 /src/x.sajc.json` ) ( `missing /src/x.sajc.i18n.de.po` ) ) ) ).
  ENDMETHOD.

  METHOD changed_since_the_pull.
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull(
      it_files = VALUE #( ( file = `/src/x.sajc.json` sha = `b2` lstate = 'M' ) )
      it_own   = VALUE #( ( `a1 /src/x.sajc.json` ) ) ) ).
  ENDMETHOD.

  METHOD one_changed_file_is_enough.
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull(
      it_files = VALUE #( ( file = `/src/x.clas.xml` sha = `a1` lstate = 'M' )
                          ( file = `/src/x.clas.testclasses.abap` sha = `b2` lstate = 'A' ) )
      it_own   = VALUE #( ( `a1 /src/x.clas.xml` ) ) ) ).
  ENDMETHOD.

  METHOD no_record_needs_a_go.
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull(
      it_files = VALUE #( ( file = `/src/x.sajc.json` sha = `a1` lstate = 'M' ) ) it_own = VALUE #( ) ) ).
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull( it_files = VALUE #( ) it_own = VALUE #( ) ) ).
  ENDMETHOD.

  METHOD derived_cds_file_is_no_change.
    cl_abap_unit_assert=>assert_true( zcl_aik_abapgit=>unchanged_since_pull(
      it_files = VALUE #( ( file = `/src/z.ddls.baseinfo` sha = `a1` lstate = 'A' ) ) it_own = VALUE #( ) ) ).
    " the source itself was changed
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull(
      it_files = VALUE #( ( file = `/src/z.ddls.baseinfo` sha = `a1` lstate = 'M' )
                          ( file = `/src/z.ddls.asddls` sha = `b2` lstate = 'M' ) ) it_own = VALUE #( ) ) ).
  ENDMETHOD.

  METHOD draft_or_move_needs_a_go.
    DATA(lt_own) = VALUE string_table( ( `a1 /src/x` ) ).
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull( it_own = lt_own
      it_files = VALUE #( ( file = `/src/x` sha = `a1` lstate = 'M' inactive = abap_true ) ) ) ).
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull( it_own = lt_own
      it_files = VALUE #( ( file = `/src/x` sha = `a1` lstate = 'M' moved = abap_true ) ) ) ).
  ENDMETHOD.

  METHOD removed_file_needs_a_go.
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull(
      it_files = VALUE #( ( file = `/src/x` sha = `a1` lstate = 'M' rstate = 'D' ) ) it_own = VALUE #( ( `a1 /src/x` ) ) ) ).
  ENDMETHOD.

  METHOD deleted_part_needs_a_go.
    " deleted in the system after the pull had written it
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>unchanged_since_pull(
      it_files = VALUE #( ( file = `/src/x` lstate = 'D' ) ) it_own = VALUE #( ( `a1 /src/x` ) ) ) ).
  ENDMETHOD.

  METHOD plan_of_an_installation.
    cl_abap_unit_assert=>assert_equals( exp = `to be created` act = lcl_kit=>plan_word(
      i_uninst = abap_false i_exists = abap_false i_want = abap_true i_noun = `exists` i_verb = `created` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `exists` act = lcl_kit=>plan_word(
      i_uninst = abap_false i_exists = abap_true i_want = abap_true i_noun = `exists` i_verb = `created` ) ).
  ENDMETHOD.

  METHOD plan_of_an_uninstall.
    " K10: an uninstall of a part never says that it creates something
    cl_abap_unit_assert=>assert_equals( exp = `not there` act = lcl_kit=>plan_word(
      i_uninst = abap_true i_exists = abap_false i_want = abap_true i_noun = `exists` i_verb = `created` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `to be removed` act = lcl_kit=>plan_word(
      i_uninst = abap_true i_exists = abap_true i_want = abap_false i_noun = `exists` i_verb = `created` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `gone` act = lcl_kit=>plan_word(
      i_uninst = abap_true i_exists = abap_false i_want = abap_false i_noun = `exists` i_verb = `created` ) ).
  ENDMETHOD.

  METHOD one_foreign_request.
    cl_abap_unit_assert=>assert_char_cp( exp = `release ABCK900001*or enter it*`
      act = lcl_kit=>lock_way_out( i_others = 1 i_first = `ABCK900001` i_own = `` i_here = 0 ) ).
  ENDMETHOD.

  METHOD own_request_holds_objects.
    " entering the other request would only turn the lock around
    DATA(lv_text) = lcl_kit=>lock_way_out( i_others = 1 i_first = `ABCK900001` i_own = `ABCK900002` i_here = 3 ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_text exp = `release ABCK900001*keep ABCK900002*` ).
    cl_abap_unit_assert=>assert_char_np( act = lv_text exp = `*or enter it*` ).
  ENDMETHOD.

  METHOD several_requests.
    cl_abap_unit_assert=>assert_char_cp( exp = `*release all but one*`
      act = lcl_kit=>lock_way_out( i_others = 2 i_first = `ABCK900001` i_own = `ABCK900002` i_here = 3 ) ).
  ENDMETHOD.

  METHOD no_lock_no_text.
    cl_abap_unit_assert=>assert_initial( lcl_kit=>lock_way_out( i_others = 0 i_first = `` i_own = `ABCK900002` i_here = 3 ) ).
  ENDMETHOD.
ENDCLASS.


"! Source for the syntax check before the kit's own update (#187)
CLASS ltc_descriptor DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    "! error text of a descriptor with these packages and repositories, empty = accepted
    METHODS error_of IMPORTING i_packages TYPE string DEFAULT ``
                               i_repos    TYPE string DEFAULT `{"name":"Core","url":"https://github.com/o/core","package":"ZCORE"}`
                               i_more     TYPE string DEFAULT ``
                     RETURNING VALUE(r) TYPE string.
    METHODS minimum_is_enough FOR TESTING.
    METHODS broken_json_is_named FOR TESTING.
    METHODS unknown_key_is_named FOR TESTING.
    METHODS wrong_language_version FOR TESTING.
    METHODS stacks_are_checked FOR TESTING.
    METHODS package_cycle FOR TESTING.
    METHODS repository_cycle FOR TESTING.
    METHODS unknown_dependency FOR TESTING.
    METHODS only_github_urls FOR TESTING.
    METHODS names_become_upper_case FOR TESTING.
ENDCLASS.


CLASS ltc_descriptor IMPLEMENTATION.
  METHOD error_of.
    zcl_aik_descriptor=>read( EXPORTING i_url  = ``
                                        i_json = |\{"schemaVersion":1,"packages":[{ i_packages }],"repositories":[{ i_repos }]{ i_more }\}|
                              IMPORTING e_error = r ).
  ENDMETHOD.


  METHOD minimum_is_enough.
    cl_abap_unit_assert=>assert_initial( error_of( ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*repositories missing*` act = error_of( i_repos = `` ) ).
  ENDMETHOD.


  METHOD broken_json_is_named.
    zcl_aik_descriptor=>read( EXPORTING i_url = `` i_json = `{"schemaVersion":1,"repositories":[` IMPORTING e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_not_initial( lv_error ).
    zcl_aik_descriptor=>read( EXPORTING i_url = `` i_json = `{"schemaVersion":2}` IMPORTING e_error = lv_error ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*schemaVersion 2 not supported*` act = lv_error ).
  ENDMETHOD.


  METHOD unknown_key_is_named.
    cl_abap_unit_assert=>assert_char_cp( exp = `*unknown key(s) lanchpad*` act = error_of( i_more = `,"lanchpad":{}` ) ).
  ENDMETHOD.


  METHOD wrong_language_version.
    cl_abap_unit_assert=>assert_initial( error_of( i_packages = `{"name":"ZA","parent":"ROOT","languageVersion":"NAC"}` ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*package ZA: languageVersion 'XY' - expected AC or NAC`
                                         act = error_of( i_packages = `{"name":"ZA","parent":"ROOT","languageVersion":"XY"}` ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*rootLanguageVersion 'XY'*` act = error_of( i_more = `,"rootLanguageVersion":"XY"` ) ).
  ENDMETHOD.


  METHOD stacks_are_checked.
    cl_abap_unit_assert=>assert_initial( error_of( i_packages = `{"name":"ZA","parent":"ROOT","stacks":["2023",2025,"cloud"]}` ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*package ZA: stacks '1899'*`
                                         act = error_of( i_packages = `{"name":"ZA","parent":"ROOT","stacks":["1899"]}` ) ).
    " Standard ABAP never runs on a cloud system
    cl_abap_unit_assert=>assert_char_cp( exp = `*NAC package*`
                                         act = error_of( i_packages = `{"name":"ZA","parent":"ROOT","languageVersion":"NAC","stacks":["CLOUD"]}` ) ).
  ENDMETHOD.


  METHOD package_cycle.
    cl_abap_unit_assert=>assert_char_cp( exp = `*package ZA is its own parent*`
                                         act = error_of( i_packages = `{"name":"ZA","parent":"ZB"},{"name":"ZB","parent":"ZA"}` ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*needs name and parent` act = error_of( i_packages = `{"name":"ZA"}` ) ).
  ENDMETHOD.


  METHOD repository_cycle.
    cl_abap_unit_assert=>assert_char_cp( exp = `*dependsOn cycle between A, B*`
      act = error_of( i_repos = `{"name":"A","url":"https://github.com/o/a","package":"ZA","dependsOn":["B"]},` &&
                                `{"name":"B","url":"https://github.com/o/b","package":"ZB","dependsOn":["A"]},` &&
                                `{"name":"C","url":"https://github.com/o/c","package":"ZC"}` ) ).
  ENDMETHOD.


  METHOD unknown_dependency.
    cl_abap_unit_assert=>assert_char_cp( exp = `*repository A: dependsOn 'X' is no repository*`
      act = error_of( i_repos = `{"name":"A","url":"https://github.com/o/a","package":"ZA","dependsOn":["X"]}` ) ).
  ENDMETHOD.


  METHOD only_github_urls.
    " the URL goes into generated code
    cl_abap_unit_assert=>assert_char_cp( exp = `*repository A: url*`
      act = error_of( i_repos = `{"name":"A","url":"https://github.com/o/a' && x","package":"ZA"}` ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*repository A: url*`
      act = error_of( i_repos = `{"name":"A","url":"https://example.com/o/a","package":"ZA"}` ) ).
  ENDMETHOD.


  METHOD names_become_upper_case.
    zcl_aik_descriptor=>read( EXPORTING i_url  = ``
                                        i_json = `{"schemaVersion":1,"packages":[{"name":" za ","parent":"root"}],` &&
                                                 `"repositories":[{"name":"Core","url":"https://github.com/o/core","package":"zcore"}]}`
                              IMPORTING es = DATA(ls_desc) e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_initial( lv_error ).
    cl_abap_unit_assert=>assert_equals( exp = `ZA` act = ls_desc-packages[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `ROOT` act = ls_desc-packages[ 1 ]-parent ).
    cl_abap_unit_assert=>assert_equals( exp = `ZCORE` act = ls_desc-repositories[ 1 ]-package ).
    " without the key: ABAP Cloud, uninstall offered
    cl_abap_unit_assert=>assert_equals( exp = `AC` act = ls_desc-root_language_version ).
    cl_abap_unit_assert=>assert_true( ls_desc-uninstallable ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_kit_check_source DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS classes_become_local FOR TESTING.
    METHODS other_files_are_left_out FOR TESTING.
    METHODS no_report_no_source FOR TESTING.
    METHODS new_object_is_found FOR TESTING.
    METHODS file IMPORTING i_path   TYPE string DEFAULT `/src/`
                           i_name   TYPE string
                           i_source TYPE string
                 RETURNING VALUE(r) TYPE zcl_aik_descriptor=>ty_git_file.
    METHODS report RETURNING VALUE(r) TYPE zcl_aik_descriptor=>ty_git_file.
ENDCLASS.

CLASS ltc_kit_check_source IMPLEMENTATION.
  METHOD file.
    r = VALUE #( path = i_path filename = i_name data = cl_abap_codepage=>convert_to( i_source ) ).
  ENDMETHOD.

  METHOD report.
    r = file( i_name = `zaik_install_and_repair.prog.abap` i_source = |* head\nREPORT zaik_install_and_repair.\nWRITE 'x'.| ).
  ENDMETHOD.

  METHOD classes_become_local.
    DATA(lt_source) = lcl_kit=>kit_check_source( VALUE #(
      ( file( i_name   = `zcl_aik_x.clas.abap`
              i_source = |CLASS zcl_aik_x DEFINITION PUBLIC FINAL.\nENDCLASS.\nCLASS zcl_aik_x IMPLEMENTATION.\nENDCLASS.| ) )
      ( report( ) ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lt_source exp = VALUE string_table(
      ( `* head` )
      ( `REPORT zaik_install_and_repair.` )
      ( `CLASS zcl_aik_x DEFINITION FINAL.` )
      ( `ENDCLASS.` )
      ( `WRITE 'x'.` )
      ( `CLASS zcl_aik_x IMPLEMENTATION.` )
      ( `ENDCLASS.` ) ) ).
  ENDMETHOD.

  METHOD other_files_are_left_out.
    DATA(lt_source) = lcl_kit=>kit_check_source( VALUE #(
      ( report( ) )
      ( file( i_name = `zaik_regression.prog.abap` i_source = `REPORT zaik_regression.` ) )
      ( file( i_path = `/installer/` i_name = `zcl_aik_y.clas.abap` i_source = `CLASS zcl_aik_y DEFINITION PUBLIC FINAL.` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_source ) exp = 3 ).
  ENDMETHOD.

  METHOD no_report_no_source.
    cl_abap_unit_assert=>assert_initial( lcl_kit=>kit_check_source( VALUE #(
      ( file( i_name = `zcl_aik_x.clas.abap` i_source = `CLASS zcl_aik_x DEFINITION PUBLIC FINAL.` ) ) ) ) ).
  ENDMETHOD.

  METHOD new_object_is_found.
    " SAP objects every system has; the package file is no object of its own here
    DATA(lt_files) = VALUE zcl_aik_descriptor=>tt_git_file( ( file( i_name = `package.devc.xml` i_source = `` ) )
                                                            ( file( i_name = `t000.tabl.xml` i_source = `` ) )
                                                            ( file( i_path = `/installer/` i_name = `zif_aik_none.intf.abap` i_source = `` ) ) ).
    cl_abap_unit_assert=>assert_initial( lcl_kit=>kit_new_object( lt_files ) ).
    APPEND file( i_name = `zif_aik_none.intf.abap` i_source = `` ) TO lt_files.
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>kit_new_object( lt_files ) exp = `INTF ZIF_AIK_NONE` ).
  ENDMETHOD.
ENDCLASS.
