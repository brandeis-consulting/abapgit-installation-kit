# abapGit Installation Kit

**Installs a project that consists of one or more abapGit repositories into an ABAP development system, and updates,
repairs or removes it again.**

The kit works on top of [abapGit](https://abapgit.org). The kit is a separate project: not affiliated with or
endorsed by SAP SE or the abapGit project.

Beta: feedback and bug reports are welcome as
[GitHub issues](https://github.com/brandeis-consulting/abapgit-installation-kit/issues).

> [!WARNING]
> **The kit changes your system; you use it at your own risk.** A run can break objects, overwrite your changes or
> delete data, and not everything can be undone. Use it only in development and sandbox systems, never in production.
> Make a test run first and read its steps: the real run can add steps, and steps not marked as critical can cause
> damage, too. Install only projects whose source you trust: the kit does not check their code, and a class of the
> project can run with your user. Provided as is, without warranty: [MIT License](LICENSE).

## Prerequisites

- **System:** an ABAP development or sandbox system – SAP S/4HANA or ABAP Platform, release 2023 or 2025, on-premise or
  private cloud.
- **abapGit:** the [developer version](docs/abapgit-developer-version.md) (`ZABAPGIT`, not only
  `ZABAPGIT_STANDALONE`).
- **Project:** one with an installation descriptor – a JSON file that names the project's repositories, packages and
  apps. The repository that holds it is the **entry repository**. Example:
  [ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc).
- **Authorizations:** those of a developer, for some steps more – see
  [Authorizations of the installing user](docs/install-a-project.md#authorizations-of-the-installing-user).

## Quickstart: install a project

1. **Install the kit:** start `ZABAPGIT` (transaction `SA38`) → *New Online* → URL
   `https://github.com/brandeis-consulting/abapgit-installation-kit`, new local package `$ZAIK`, branch `main` →
   *Create Online Repo*, *Pull*. You get the report `ZAIK_INSTALL_AND_REPAIR` and its helpers as local objects; they
   are not transported.
2. **Create the root package** in ADT (*New → ABAP Package*) or SE21, e.g. `ZABAP_PROCESSING_CENTER_ALL`. Give it your
   software component and transport layer, and the ABAP language version the project needs; ABAP Processing Center needs
   ABAP for Cloud Development. The kit creates the project's packages below it. Keep your own packages out of the
   project's packages: an uninstall deletes them, too, with their data.
3. **Test run:** start `ZAIK_INSTALL_AND_REPAIR`. Enter the entry repository, e.g.
   `https://github.com/brandeis-consulting/abap-prc`, and press **Load**. Enter your root package and, if the package
   records changes, your workbench request. Leave **Test run - change nothing** selected and press F8. The test run
   lists the steps and changes nothing except its run log.
4. **Read the result:** the verdict in the part **Result** names the critical steps, e.g.
   `1 CRITICAL: pull and overwrite`. A click on a row shows the step and its risk.
5. **Real run:** if the steps are what you expect, choose one of the two run modes and press F8 again:
   - **Run all steps** also runs the critical steps, including those the test run could not list yet.
   - **Run safe steps** leaves the critical steps open. A click in the column **Action (click)** of a row runs that step
     for real, after a confirmation.

The verdict of the real run:

- **Green:** installed, nothing left to do.
- **Yellow:** steps are open, or there are warnings.
- **Red:** errors. The verdict names the one to start with.

**No tile in the launchpad?** The field **Fiori apps: deploy up to level** stands on **Developer** by default, which
creates no role. Choose **My user** (creates the role and assigns it to you; needs more authorizations) and run again,
test run first.

Details: [Install a project](docs/install-a-project.md). Your own project:
[Make your project installable](docs/make-your-project-installable.md).

## Why

abapGit handles one repository at a time. A real project is more: repositories that depend on each other, ABAP
Cloud and Standard ABAP packages side by side, transport routes, release differences, and content a pull alone does
not set up – launchpad catalogs and apps, SU24 values.

- **One description, one report:** the project describes itself in a JSON installation descriptor. The kit compares
  the system with it and installs or repairs what differs, or stops and names what you must do first. The same
  report removes the project again: an [uninstall](docs/install-a-project.md#uninstall) deletes the data in the
  project's tables.
- **Test run first:** it changes nothing except the run log. Steps that delete objects or data, overwrite your
  changes, change SAP tables directly, change roles or run code of the project are critical and wait for your go.
  What exactly a run changes, and what "safe" does not promise:
  [What a run changes](docs/install-a-project.md#what-a-run-changes).
- **Your authorizations:** the kit runs with your user and checks the main authorizations before it changes anything.
  SAP checks some others only while a step runs –
  [authorizations](docs/install-a-project.md#authorizations-of-the-installing-user).
- **Repairs instead of instructions:** the kit detects and fixes a list of known broken states –
  [problems the kit solves](docs/problems-it-solves.md),
  [what repair cannot fix](docs/install-a-project.md#what-repair-cannot-fix--and-when-to-uninstall).
- **Says what happened:** every run ends with a verdict and a run log.

Launchpad and SU24 content is deployed by the [ABAP Fiori
Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer), which the kit pulls from GitHub as a
local tool into `$ZFAD` when it is missing – also when you run only the safe steps.

## Limitations

- Not for SAP BTP, ABAP environment and SAP S/4HANA Cloud Public Edition. The kit does not check what kind of system it
  runs in; for which systems it is: [Prerequisites](#prerequisites).
- Beta: the screen, the descriptor format and the run log may still change; the [CHANGELOG](CHANGELOG.md) marks
  what you must act on with `[BREAKING]`.
- The kit installs from branch `main` unless the descriptor or
  [`P_BRANCH`](docs/install-a-project.md#p_branch-install-from-another-branch) names another one.
- ATC runs with the system's default check variant. When it is missing or broken, the kit leaves ATC out (the
  `VERIFY_ATC` row says `ATC NOT VERIFIED`, the run is yellow): set a valid default in transaction ATC.

## More

- [Install a project](docs/install-a-project.md) – screen, result list, what a run changes, update, uninstall,
  updating the kit, run log
- [abapGit developer version](docs/abapgit-developer-version.md) – one-time setup per system
- [Make your project installable](docs/make-your-project-installable.md) – steps and descriptor reference
- [Private repositories](docs/private-repositories.md) – one-time setup per system
- [Problems the kit solves](docs/problems-it-solves.md) – what goes wrong by hand, and what the kit does about it

## License and security

[MIT](LICENSE), Copyright (c) 2026 Brandeis Consulting GmbH. Report vulnerabilities privately as described in
[SECURITY.md](SECURITY.md).

SAP, ABAP, SAP S/4HANA, SAP Fiori and other SAP products and services mentioned are trademarks or
registered trademarks of SAP SE in Germany and other countries.
