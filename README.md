# abapGit Installation Kit

**Install a project that consists of one or more abapGit repositories into an ABAP development system in one run –
update, repair or remove it again – with a test run first and the changes to the project's objects recorded in your
transport request.**

Beta: feedback and bug reports are welcome as
[GitHub issues](https://github.com/brandeis-consulting/abapgit-installation-kit/issues). Not affiliated with or
endorsed by SAP SE or the abapGit project.

## Quickstart: install a project

Requirements: an on-premise or private cloud ABAP system with the
[abapGit developer version](docs/abapgit-developer-version.md) (`ZABAPGIT`, not only `ZABAPGIT_STANDALONE`: with
the standalone version alone the kit stops with "abapGit developer version missing"), and a project that ships an installation descriptor, e.g. the [ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc).

1. **Install the kit:** `ZABAPGIT` → *New Online* → URL `https://github.com/brandeis-consulting/abapgit-installation-kit`,
   new local package `$ZAIK`, branch `main` → *Create Online Repo*, *Pull*. Result: report `ZAIK_INSTALL_AND_REPAIR`
   with its helper classes, the report `ZAIK_REGRESSION` and the run log tables, all local objects, never
   transported.
2. **Create the root package** in ADT (*New → ABAP Package*) or SE21: any name, e.g.
   `ZABAP_PROCESSING_CENTER_ALL`, with the ABAP language version the project needs (ABAP Processing Center: ABAP
   for Cloud Development), your software component and transport layer (or a local `$` package for a sandbox,
   then without request). The kit never creates or changes it; it creates the project's packages below it.
3. **Start `ZAIK_INSTALL_AND_REPAIR`:** entry repository (e.g. `https://github.com/brandeis-consulting/abap-prc`),
   **Load**, your root package, your workbench request, F8. The test run changes nothing except its run log and
   lists every step.
4. **Run it:** read the critical steps of the test run (its verdict – the first row and the details below it, shown when the result opens – names them, e.g. `1 CRITICAL: pull and
   overwrite`; a click on a row shows the step and its risk). If you agree, choose
   **Run all steps – including critical ones**, F8 again; otherwise choose **Run safe steps** and click **Action (click)** of the critical
   rows you want. Green = installed; yellow = read the verdict – a warning (yellow row), or steps that still wait
   for your go.

Details: [Install a project](docs/install-a-project.md). Your own project:
[Make your project installable](docs/make-your-project-installable.md).

## Why

abapGit installs one repository at a time. A real project is more: repositories that depend on each other, ABAP
Cloud and Standard ABAP packages side by side, transport routes, release differences, and content abapGit cannot
deliver – launchpad catalogs and apps, SU24 values. By hand this means many manual steps: pulls in the right order,
CDS views that stay inactive, packages with the wrong language version, a half-installed system after an
interrupted run.

- **One description, one run:** the project describes itself in a JSON installation descriptor; the kit reads the
  state of the system and installs or repairs what differs from it – or stops and names what you must do first –
  or removes it again.
- **Test run first:** it changes nothing except the run log. One exception: the first private repository on a
  system needs abapGit's user exit before even a test run can read it
  ([private repositories](docs/private-repositories.md)). Real runs use official APIs where SAP has one and
  record object changes in your request; what is not transportable (jobs, logs, business catalog, user assignment,
  direct table repairs) is named in its row; what an init class changes is up to the class and in a request
  only if the class records it there. Critical steps – deleting objects or data, direct table changes where
  SAP has no API, overwriting objects changed in your system, switching branches, moving packages from below
  another package, installing a referenced project with all its steps, roles, business catalogs and user
  assignments, running a repository's init class (code of the repository, with your user) – run only with an explicit go. "Safe" means only "not in the
  list of critical steps", no promise: safe steps may remove directory and worklist entries of objects that no
  longer exist, delete empty subpackages that block abapGit's registration of a repository (only when the
  repository package records no changes, every one of them can go and `S_TABU_DIS` is granted – none has an
  object entry in or below it, also none with the deletion flag of an open request, none is, has below it or has
  above it up to the root package a package in a namespace the system only receives, one another abapGit
  repository holds or one abapGit cannot say who holds; each goes with its empty subpackages; the first deletion
  that fails stops the deletions and leaves the ones already deleted in your request, and the row names them; the
  test run names these subpackages first), and install a missing tool of the kit (on a
  kit 0.2 system this uninstalls the app deployer's old
  package `$ZAFD`). The checks also
  look for leftovers of the project's object names outside the root package (directory entries without object,
  sources without directory entry) and repair them there. After a pull or uninstall every real run clears the
  gateway cache of the whole system (`/IWFND/R_MED_CACHE_CLEANUP`, all models) and recalculates the UI5 app index
  of the project's apps – no objects change; the first service calls afterwards are slower. After a launchpad change
  it also clears the launchpad caches (with the authorization: of all users in all clients; their next launchpad
  start is slower). A real run needs
  `S_DEVELOP` (`OBJTYPE` = `DEVC`, `DEVCLASS` and `OBJNAME` = the root package, `ACTVT` = `02`; for a
  referenced project also on the root package that project is installed in); an uninstall,
  the direct table changes and the deletion of empty subpackages before a registration (`REPO_MISSING`) also
  `S_TABU_DIS` (`ACTVT` = `02`, `DICBERCLS` = the groups of `TADIR`, `DD02L`,
  `DDDDLSRC` and `&NC&`), both checked by the kit (`NO_AUTH_DEV`): see
  [authorizations](docs/install-a-project.md#authorizations-of-the-installing-user).
- **Repairs instead of instructions:** known broken states are detected and fixed – [problems the kit solves](docs/problems-it-solves.md).
- **Says what happened:** every run ends with a verdict and a run log, for a human and for an AI.

Launchpad and SU24 content is deployed by the [ABAP Fiori Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer),
which the kit installs as a local tool in `$ZFAD` when it is missing.

## On the screen

- **Root package:** you choose it for a new installation; for an installed project the kit proposes the root it is
  installed below. A missing root (`ROOT_MISSING`), another language version (`ROOT_LANG`), a local root together
  with a request (`ROOT_LOCAL`), a root that is or lies below a package of the project (`ROOT_IN_DESC`) or a root that
  abapGit holds for another repository or cannot say who holds (`REPO_FOREIGN`) stops an installation, update or
  repair before anything is changed. For `REPO_FOREIGN`: if that registration is not needed, remove it in abapGit
  (*Remove*, not *Uninstall* – the objects stay) and run again – for an installed project the only way; a new
  installation can also choose another root package. If abapGit cannot say who holds the root, just run again. An
  uninstall also stops on `ROOT_IN_DESC` before anything is changed. For `ROOT_IN_DESC`: give the package above the
  project's packages as root, or for an installed project leave the field empty (the kit then finds the root). When
  the row names `P_FAC` or `P_FACNAC` (set by a `SUBMIT` caller), in every mode: if it is the package the project's
  content is or was installed in, give a root above it (an uninstall can also leave the root `P_ALL`
  empty); otherwise give that parameter a package below the root (installation) or leave it empty (uninstall – it would delete that
  package). The uninstall does not check the root's language version
  or abapGit registration: it removes only the project's own packages, wherever the root lies.
- **Installed projects:** a list at the bottom of the screen with every project installed by the kit, its root
  package, installed version (with branch and commit) and version on GitHub. A double click fills the screen with
  the settings of the last installation.
- **Install, update or repair** is one run; **Uninstall** removes the repositories in reverse order, with their
  launchpad content (catalog and role only when the whole project goes), scheduled jobs and application logs. F1 on
  every field explains what happens.
- **Update kit:** the kit compares itself with GitHub when the screen opens. An outdated kit locks the screen until
  you press **Update kit**: it pulls `$ZAIK` and its tools (`KIT_UPDATE`) and restarts. A job or `SUBMIT` on an old
  kit runs on and warns with `KIT_OUTDATED`.

## Without the screen

Scripts, jobs and AI agents call the kit with `SUBMIT` and read the result by its run id from the run log:
[call without the screen](docs/install-a-project.md#call-without-the-screen-submit-job-ai). `ZAIK_REGRESSION`
installs, uninstalls or reinstalls a project as a background job for sandbox checks:
[regression run](docs/install-a-project.md#check-a-project-on-a-sandbox-regression-run).

## Limitations

- Version 0.3.0 Beta is tested on the SAP ABAP Platform 2025 developer trial (`SAP_BASIS` 8.16, on-premise)
  only; SAP S/4HANA and ABAP Platform 2023 (`SAP_BASIS` 7.58) are not tested in this beta. Other releases and private
  cloud systems are expected to work but are not tested.
- Beta: the screen, the descriptor format and the run log may still change; the [CHANGELOG](CHANGELOG.md) marks
  what you must act on with `[BREAKING]`.
- The descriptor is read from branch `main` of the entry repository (or the branch of `P_BRANCH`); the
  repositories are installed from the branch of `P_BRANCH` where they have it, else from `main` or the branch the
  descriptor names for them.
- ATC runs with the system's default check variant. When it is missing or broken, the kit leaves ATC out (the
  `VERIFY_ATC` row says `ATC NOT VERIFIED`, the run is yellow): set a valid default in transaction ATC.

## More

- [Install a project](docs/install-a-project.md) – screen, result list, installed projects, update, uninstall,
  updating the kit, call without the screen, run log
- [abapGit developer version](docs/abapgit-developer-version.md) – once per system
- [Make your project installable](docs/make-your-project-installable.md) – steps and descriptor reference
- [Private repositories](docs/private-repositories.md) – one-time setup per system
- [Problems the kit solves](docs/problems-it-solves.md)

## License and security

[MIT](LICENSE), provided as is, without warranty. Report vulnerabilities privately as described in
[SECURITY.md](SECURITY.md).

SAP, ABAP, SAP S/4HANA, SAP Fiori, SAP GUI and other SAP products and services mentioned are trademarks or
registered trademarks of SAP SE in Germany and other countries.
