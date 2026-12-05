# ABAP Installation Kit

**Install a product that consists of several abapGit repositories into an ABAP development system in one run –
and remove it again – safely, repeatably and recorded in your transport request.**

## Quickstart: install a product

Install a product that ships an installation descriptor (e.g. the ABAP Processing Center) in four steps.
Requirements: an on-premise or private cloud ABAP system with the
[abapGit developer version](#abapgit-developer-version).

1. **Put the installer into `$TMP`:** SE38 (or ADT) → create report `ZAIK_INSTALL_AND_REPAIR` as local object
   (`$TMP`), paste the source of
   [`installer/zaik_install_and_repair.abap`](https://raw.githubusercontent.com/brandeis-consulting/abap-installation-kit/main/installer/zaik_install_and_repair.abap)
   (raw file, copy all), activate. It is not transported and never deleted by an uninstall; it updates itself.
2. **Create the root package** of the product with the ABAP language version its descriptor names (ABAP
   Processing Center: `ZABAP_PROCESSING_CENTER_ALL`, ABAP for Cloud Development) – the kit creates everything
   below it.
3. **Start the report:** entry repository of the product (default: the ABAP Processing Center), **Load**, your
   transport request, F8. The test run changes nothing and shows every step.
4. **Run it:** choose **Run all steps – including critical ones**, F8 again. Green = installed.

Details, updates and uninstall: [Install a product](docs/install-a-product.md). Want your own product installed
like this? [Make your product installable](docs/make-your-product-installable.md).

## Why

abapGit installs one repository at a time. A real product is more: several repositories that depend on each other,
a package tree with ABAP Cloud and Standard ABAP side by side, different transport routes, differences between
releases, and parts abapGit cannot deliver at all – launchpad catalogs and apps, SU24 default values. Installing
or updating such a product by hand took hours: pulls in the right order, CDS views that stay inactive because the
ABAP code they need comes later, packages created with the wrong language version, and after an interrupted run a
half-installed system that only someone who knows the product could repair.

The kit turns this into one run:

- **One description, one run:** the product describes itself in an installation descriptor (JSON in its
  repository); the kit brings the system from whatever state it is in to that state – or back to clean.
- **Safe in a customer's development system:** test run first, official APIs, every change in your transport
  request; critical steps only with an explicit go.
- **Repairs instead of instructions:** known broken states are detected and fixed by the kit, not described in a
  wiki – see [problems the kit solves](docs/problems-it-solves.md).
- **Says what happened:** every run ends with a verdict and a log, for a human and for an AI.

It uses abapGit and does not replace it; the descriptor names the repositories, there is no dependency resolver.

## Contents

| Path | What |
| --- | --- |
| [`installer/zaik_install_and_repair.abap`](installer/zaik_install_and_repair.abap) | The installer: one report, no DDIC objects, no text pool. Paste it into `$TMP` and run it. Not an abapGit object, so an uninstall never deletes it. |
| [`src/`](src/) | The kit's tools in abapGit format. The installer pulls them into the local package `$ZAIK` (below `$TMP`, not transported) before every run (step `KIT_UPDATE`). |
| `src/zaik_run.tabl.xml`, `src/zaik_run_item.tabl.xml` | The [run log](#run-log) `ZAIK_RUN` (one row per run) and `ZAIK_RUN_ITEM` (one row per finding). |

## Install the kit

Requirements: an on-premise or private cloud ABAP system (tested on S/4HANA 2023 and 2025) with the [abapGit developer version](https://docs.abapgit.org/user-guide/getting-started/install.html)
(report `ZABAPGIT`, the kit calls its API).

### abapGit developer version

The kit needs the developer version (report `ZABAPGIT` plus the classes `ZCL_ABAPGIT_*`), not only the standalone
report `ZABAPGIT_STANDALONE`: it calls abapGit's classes. Without them it stops with `REPO_ERROR` ("abapGit
developer version missing"). Once per system, local objects only, nothing transported:

1. **SSL (STRUST):** the system must reach `github.com`, `codeload.github.com` and `raw.githubusercontent.com`
   over HTTPS. Import the root certificate of their chain (shown in the browser) into **SSL client Anonymous**
   (`ANONYM`) and **SSL client Standard** (`DFAULT`), save. Behind a proxy: maintain it in abapGit's settings.
2. **Standalone version:** SE38 – create report `ZABAPGIT_STANDALONE` in `$TMP`, paste
   [`zabapgit_standalone.prog.abap`](https://raw.githubusercontent.com/abapGit/build/main/zabapgit_standalone.prog.abap),
   activate.
3. **Developer version:** run `ZABAPGIT_STANDALONE` – *New Online* – URL `https://github.com/abapGit/abapGit`,
   new local package `$ZABAPGIT`, branch `main` – *Clone online repo*, then *Pull*. Activate everything that stays
   inactive (ADT: Activate Inactive Objects). Result: report `ZABAPGIT` and the classes in `$ZABAPGIT`.
4. **Update later:** run `ZABAPGIT` (or the standalone version), open the repository `$ZABAPGIT`, *Pull*.

The standalone report can stay; the kit uses only the developer version. Details:
[abapGit installation](https://docs.abapgit.org/user-guide/getting-started/install.html).

### The kit

1. SE38 (or ADT): create report `ZAIK_INSTALL_AND_REPAIR` in `$TMP`.
2. Paste [`installer/zaik_install_and_repair.abap`](installer/zaik_install_and_repair.abap), activate.
3. Run it. Every field has F1 help. Nothing else is needed: before every run the kit creates the local package
   `$ZAIK` (below `$TMP`, software component `LOCAL`, never transported), registers it in abapGit with this
   repository and pulls [`src/`](src/) into it (step `KIT_UPDATE`): app deployer, run log.
   The installed projects do not depend on these tools. If an earlier kit version installed the package `ZAIK`
   (contract of the former BAdI deployment descriptors), the kit offers to delete it (critical step
   `UNINST_AIK`, hint `KIT_WAITING` until then) – only a hint while objects outside `ZAIK` still use it.

**Update the kit:** the kit compares itself with
[`installer/zaik_install_and_repair.abap`](installer/zaik_install_and_repair.abap) on GitHub. If they differ, it
stops with `KIT_OUTDATED`. The step (safe, runs in a real run) checks the syntax of the GitHub version, writes
it over the report and stops the run – start the report again. Without the step: paste the new version over
the old one, activate, start again. `P_KITCHK = space` switches the comparison off.

## Use it – example ABAP Processing Center

The screen has three blocks, top to bottom: **Project**, **Mode**, **Execution**. Nothing else – all other
settings come from the installation descriptor.

1. Start `ZAIK_INSTALL_AND_REPAIR`.
2. **Project – Entry repository (GitHub):** `https://github.com/brandeis-consulting/abap-prc` (the default),
   then **Load** (or Enter). The kit reads the installation descriptor from there and shows one check box per
   repository below it (required ones are always installed; check optional ones like the demos).
3. **Mode:** **Install, update or repair**.
4. **Execution – Record changes in request:** a workbench request. Packages, pulls, activation, launchpad content
   and SU24 values all go into it, so a transport landscape gets the same state. If a package of the root tree
   records changes, a real run without request stops before changing anything (`NO_REQUEST`).
5. **Execution: Test run – change nothing** (default), F8. The result list starts with a plan (repositories, catalogs, apps, job
   catalogs) and shows every step: what it would do, whether it is critical, reversible and transported
   (column EXPLAIN).
6. The summary row of the test run names the next step. Choose **Run all steps – including critical ones**
   (`p_full`) and press F8 again: no popups, the run executes all steps. **Run safe steps – critical ones wait for
   your click** (`p_safe`) executes the safe steps only; critical ones stay open (GO NEEDED) and run with a click on
   the row. In a system that is not on the state of the repositories
   (e.g. changed by hand), a real run executes every safe step at once: run single steps instead with a click in
   the action column of the test run's list.
7. The title and the summary row show the verdict; light and numbers come from the same rows: red = at least
   one error (a failed step, a blocker that stopped the run, a run that did not complete), yellow = something
   open (a step, a critical step waiting for your go, or "start it again" after the kit replaced itself with
   the GitHub version), green = nothing open. The list above shows per row what it is about (status, category, object, finding,
   action, result); a click on the category or the finding (or a double-click on the row) shows all details
   below: the step and its risk, the result, what the step does, the object and the abapGit messages. Success
   is one green, whether a step was executed or found fine. A real run that stops before its last check finds
   nothing open, or runs the same step in three or more rounds, adds the error `NOT_FINISHED` (summary
   red): the installation is not complete although the rows of the steps are green. The row says why: the
   repeated step with what still differed after its last run (for a pull: the files that differ from GitHub,
   with the likely cause), or the steps still open. A `REPO_PULL` row names the files that differ. The
   summary row also counts the repository objects in the root package tree at the start and at the end of
   the run (`objects in ZROOT: 0 at start, 25 at end (+25)`). After a real installation the kit runs the unit tests (risk level harmless) and ATC with the system
   default check variant for every repository (rows `VERIFY_UNIT`, `VERIFY_ATC`; switch off with `p_verify`).
   If the default variant does not exist, ATC is left out with a warning.

Uninstall works the same way (mode **Uninstall**). In this mode the screen shows for every repository whether
it is installed (objects in its packages: *installed, N object(s)*, *only empty packages*, *not installed*);
installed ones are checked. The Fiori step defaults to the last one (My user), so the uninstall removes
everything the app deployer created – choose a lower step to keep role or assignment. Switching to
Uninstall sets the execution back to *Test run*. A real uninstall in dialog asks for confirmation first
(repositories, what is deleted, the request; *Cancel* is the default); test runs and jobs do not ask. Authorization objects that a role still uses stay (warning `UNINST_AUTH_KEPT`);
everything else of the repositories goes, the kit (the reports in `$TMP`) stays.

If objects of a repository are locked in another open request, CTS cannot record their deletion in your
request. The kit then deletes nothing of that repository (warning `UNINST_LOCKED`, naming the request) and the
repositories it uses wait: release that request in SE09 (or enter it as request) and start the uninstall again.
The same applies when the packages record into another route than your request (`UNINST_ROUTE`): local
packages need a local request, packages with a transport layer a request with that target. Launchpad content
and the rest of the root package go only when no repository stays.

abapGit messages of a pull or purge appear as one row (`PULL_LOG`, `UNINST_LOG`): how many objects failed,
three examples and the cause. The single messages are not in the result list: click the row to see them in
the details below. They are saved with the run as rows `LOG_DETAIL` (table `ZAIK_RUN_ITEM`).

Before the objects of a repository, the uninstall deletes the data that would otherwise be left behind:
scheduled jobs that run its code (`UNINST_JOB` – application jobs of its job catalogs, other jobs with a step
of its programs) and the application logs of its log objects in this client (`UNINST_APPLOG`). While such a job
is running, the repository waits (`UNINST_JOB_RUN`) – start the uninstall again when SM37 shows it finished.
Finished jobs stay for SAP's job reorganization; jobs and logs of other clients and systems stay as well
(nothing is transported – uninstall there too).

## More

- [Make your product installable](docs/make-your-product-installable.md) – steps and installation descriptor
- [Private repositories](docs/private-repositories.md) – one-time setup per system
- [Problems the kit solves](docs/problems-it-solves.md)

## Modes

- **Install / update / repair** – one engine: an installation is a repair of an empty system. It also removes the
  package `ZAIK` of earlier kit versions once nothing uses it any more (`UNINST_AIK`).
- **Uninstall** – repositories in reverse order, launchpad content, scheduled jobs and application logs first.

A single app without Git (e.g. while developing it): the [app deployer](#app-deployer) on its own.

F1 on every field explains what happens, whether it is critical, reversible and transported.

## App deployer

`ZAIK_APP_DEPLOYER` ([`src/zaik_app_deployer.prog.abap`](src/zaik_app_deployer.prog.abap)) deploys one Fiori
app (OData V4 service binding) or application job catalog to the launchpad of an on-premise or private cloud ABAP
system – with SAP's own APIs, the way the role administration would do it by hand. It is a stand-alone tool for
the development system: one report, no text pool, no DDIC objects. The installer brings it into `$ZAIK`; without
the installer copy it into `$TMP` (SE38 or ADT), activate, run. Nothing depends on it. Useful in a sandbox or trial system where the developer is the administrator as well.

### Three steps

Chosen by check box – one per run, one after the other, or all in one run. Each step has its own block of fields;
only the fields of the chosen steps are required. Shared by all steps: service binding or job catalog and the
technical catalog.

| Step | What it does | Fields | Recorded in |
| --- | --- | --- | --- |
| 1 Developer | Technical launchpad catalog (UIAC, created if missing), launchpad app (UIAD: target mapping and tile, stable IDs) and SU24 default values (`S_START`) of the service binding or job catalog | Create catalog if missing, catalog title, semantic object, action, UI5 app ID, BSP application, tile title and subtitle, SU24 `S_START`, **package** (Standard ABAP), **workbench request** | The package and request on the screen |
| 2 Basis | PFCG role (created if missing): technical catalog in the menu, authorizations from SU24, profile generated. Business catalog (created if missing): references to the tiles and target mappings of the technical catalog | Role, create role if missing, role description, **customizing request**, business catalog, create business catalog if missing | Role: the customizing request (roles have no package). Business catalog: customizing of this client – no package, no request, repeat in every client |
| 3 My user | Assigns the role to a user (default: yourself), user comparison, clears the user's launchpad cache | User | – (user master of this client) |

Test run first (default): it lists what is missing and what each step would do (column EXPLAIN: what happens,
transport, reversible). Existing content is never overwritten, with one exception: SU24 values of an object
named in the input that differ are written again from the input (`SU24_UPDATE`; objects only in SU24 stay).

**Authorization values come from SU24 only.** The role gets the SU24 default values of its apps, merged with the
values maintained in PFCG (they stay); the deployer never adds `*`. A field without a default value stays open
(`ROLE_OPEN`) – then the role grants nothing for it until the role administration maintains it. Where every value
is meant (e.g. a monitor over all processes), the installation descriptor delivers `*` as the SU24 default value.
When an open field gets an SU24 value later, the next run merges it into the role.

**Roles of other origin** (not created by the deployer) are extended as well: catalogs into the menu, SU24 values
merged, the role assigned. Uninstall then removes only the catalog nodes from the menu and the assignment – the
role stays (`UNINST_MENU`). A role the deployer created is deleted on uninstall. SAP roles (`SAP_*`, `/SAP*`) are
never changed (`ROLE_FOREIGN`): copy them first. A cross-client business catalog only gets a hint.

**Uninstall** reverses the chosen steps (My user, Basis, Developer): removes the assignment, deletes or reduces the
role as above, removes the app's references from the business catalog, deletes launchpad app, SU24 values and
catalog.

### Authorizations

When the screen is shown, the deployer checks for every step the authorizations that SAP's APIs check (read from
their source). A step without them stays visible but locked, with a line naming what is missing (e.g.
`No authorization: S_USER_AGR ZMY_ROLE activity 22`). The APIs check again at run time; their errors are
`ERROR` results.

| Step | Authorization (checked in advance) | API |
| --- | --- | --- |
| Developer | `S_DEVELOP` object type `UIAC` and `UIAD` in the package, activity 01 (uninstall: 06); `S_DEVELOP` object type `SUSK`, activity 02 (uninstall: 06) | `CL_SUI_TM_CAT_WRITER`, `CL_SUI_TM_APP_WRITER` / `_MODIFIER`; `CL_SU2X_API` |
| Basis | `S_USER_AGR` for the role, activity 02 and 64, 01 if it is created, 21 with a request (uninstall: 06) | `PRGN_RFC_CREATE_AGR_MULTIPLE`, `CL_PFCG_MENU_MODIFY`, `PRGN_AUTO_GENERATE_PROFILE_NEW`, `PRGN_ACTIVITY_GROUP_DELETE` |
| My user | `S_USER_AGR` for the role, activity 22; `S_USER_GRP` for the user's group, activity 22 (or 02, by customizing) | `PRGN_RFC_ADD_USERS` / `PRGN_USER_ASSIGNMENT_CHANGE` |

Not checked in advance: `S_USER_STA` / `S_USER_VAL` for the menu applications and values (PFCG checks them per
value); the business catalog API has no authorization check of its own.

### Example

A new app `ZUI_MY_APP_O4` in your sandbox, everything in one run:

1. Start `ZAIK_APP_DEPLOYER`, check all three steps.
2. Object: service binding `ZUI_MY_APP_O4`, technical catalog `ZMY_CATALOG`.
3. Developer: semantic object `MyObject`, action `display`, UI5 app ID `my.app`, BSP application `ZMYAPP`, tile
   title, package `ZMY_FIORI_NAC` (Standard ABAP), workbench request.
4. Basis: role `ZMY_APP_USER`, business catalog `ZBC_MY_APP` (optional), customizing request (optional).
5. My user: your own user is the default.
6. F8 with **Test run only**, check the list, then again without it.

A program can call the deployer via `SUBMIT` with the content as JSON (`p_json`, several apps and catalogs) and
read its findings from memory ID `ZAIK_APP_DEPLOYER`.

## Run log

Every run of the installer (also a test run) writes one row into `ZAIK_RUN` and one row per finding into
`ZAIK_RUN_ITEM` – if the two tables exist (they come with `$ZAIK`; the installer reads them dynamically, so it also
runs without them). The findings also go to memory ID `ZAIK_INSTALL_AND_REPAIR` as before.

| `ZAIK_RUN` field | Content |
| --- | --- |
| `RUN_ID`, `PARENT_ID` | ID of the run; `P_PARENT` of a caller that groups several runs (e.g. uninstall and install) |
| `SYSTEM_ID`, `REPO_URL`, `RUN_MODE`, `STAGE`, `TEST_RUN` | system, entry repository, `INSTALL` / `UNINSTALL` / `KIT_UPDATE`, Fiori stage `DEV` / `BAS` / `USR`, test run |
| `STARTED_AT`, `FINISHED_AT` | UTC time stamps |
| `VERDICT`, `ERRORS`, `WARNINGS`, `OPEN_STEPS`, `SUMMARY` | `G` green, `Y` yellow, `R` red – as the summary row of the list |
| `RUN_USER`, `JOB_NAME`, `JOB_COUNT`, `TRKORR` | who, which background job, which request |

`ZAIK_RUN_ITEM` holds the rows of the result list (`PRIO`, `STATUS`, `CATEGORY`, object, `INFO`, `ACTION`,
`RESULT_TEXT`, `RISK`).

## License

MIT
