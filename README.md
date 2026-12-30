# abapGit Installation Kit

**Install a project that consists of one or more abapGit repositories into an ABAP development system in one run –
update, repair or remove it again – with a test run first and the changes to the project's objects recorded in your
transport request.**

Beta: feedback and bug reports are welcome as
[GitHub issues](https://github.com/brandeis-consulting/abapgit-installation-kit/issues). Not affiliated with or
endorsed by SAP SE or the abapGit project.

## Quickstart: install a project

Requirements:

- an on-premise or private cloud ABAP development or sandbox system with the
  [abapGit developer version](docs/abapgit-developer-version.md) (`ZABAPGIT`, not only `ZABAPGIT_STANDALONE`);
- a project whose source you trust and that ships an **installation descriptor** – a JSON file that names its
  repositories, packages and apps – e.g. the
  [ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc). The repository that holds this file is
  the **entry repository**.

1. **Install the kit:** `ZABAPGIT` → *New Online* → URL
   `https://github.com/brandeis-consulting/abapgit-installation-kit`, new local package `$ZAIK`, branch `main` →
   *Create Online Repo*, *Pull*. Result: the report `ZAIK_INSTALL_AND_REPAIR` and its helpers – local objects, not
   transported.
2. **Create the root package** in ADT (*New → ABAP Package*) or SE21: any name, e.g.
   `ZABAP_PROCESSING_CENTER_ALL`, with the ABAP language version the project needs (ABAP Processing Center: ABAP
   for Cloud Development), your software component and transport layer. The kit creates the project's packages below
   it. Do not put your own packages below the project's packages: an uninstall deletes them, too, with their data.
3. **Start `ZAIK_INSTALL_AND_REPAIR`:** entry repository (e.g. `https://github.com/brandeis-consulting/abap-prc`),
   **Load**, your root package, your workbench request, F8. This is a test run: it changes nothing except its run
   log and lists every step.
4. **Run it:** the verdict in the part **Result** names the critical steps, e.g. `1 CRITICAL: pull and overwrite`;
   a click on a row shows the step and its risk. If you agree, choose **Run all steps – including critical ones** and
   press F8 again. Otherwise choose **Run safe steps** and click in the column **Action (click)** of the critical rows
   you want: that runs the step for real, after a confirmation.

Green = installed. Yellow = read the verdict: a warning, or steps that still wait for your go. No tile yet? The
default level **Developer** creates no role: choose **My user** (role assigned to you) and run again.

Details: [Install a project](docs/install-a-project.md). Your own project:
[Make your project installable](docs/make-your-project-installable.md).

## Why

abapGit installs one repository at a time. A real project is more: repositories that depend on each other, ABAP
Cloud and Standard ABAP packages side by side, transport routes, release differences, and content abapGit cannot
deliver – launchpad catalogs and apps, SU24 values.

- **One description, one run:** the project describes itself in a JSON installation descriptor. The kit reads the
  state of the system and installs or repairs what differs from it – or stops and names what you must do first –
  or removes it again.
- **Test run first:** it changes nothing except the run log. Steps that delete objects or data, overwrite your
  changes, change SAP tables directly, change roles or run code of the project are critical and wait for your go.
  What exactly a run changes, and what "safe" does not promise:
  [What a run changes](docs/install-a-project.md#what-a-run-changes).
- **Your authorizations:** the kit runs with your user and checks the main authorizations before it changes anything;
  some SAP checks only while a step runs –
  [authorizations](docs/install-a-project.md#authorizations-of-the-installing-user).
- **Repairs instead of instructions:** known broken states are detected and fixed –
  [problems the kit solves](docs/problems-it-solves.md).
- **Says what happened:** every run ends with a verdict and a run log, for a human and for an AI.

Launchpad and SU24 content is deployed by the [ABAP Fiori
Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer), which the kit installs as a local tool in
`$ZFAD` when it is missing.

## Without the screen

Scripts, jobs and AI agents call the kit with `SUBMIT` and read the result by its run id from the run log:
[call without the screen](docs/install-a-project.md#call-without-the-screen-submit-job-ai). `ZAIK_REGRESSION`
installs, uninstalls or reinstalls a project as a background job for sandbox checks:
[regression run](docs/install-a-project.md#check-a-project-on-a-sandbox-regression-run).

## Limitations

- Version 0.5.0 Beta is tested on the ABAP Platform 2023 developer trial (`SAP_BASIS` 7.58, on-premise), not yet on a
  2025 release. Version 0.4.0 was tested on SAP S/4HANA 2025 (`SAP_BASIS` 8.16, on-premise): installation, update and
  uninstall, also with packages for 2025 only (`stacks`), but without roles, business catalogs and user assignments.
  Other releases and private cloud systems are not tested.
- The deletion of tables that are gone on GitHub is not tested.
- Beta: the screen, the descriptor format and the run log may still change; the [CHANGELOG](CHANGELOG.md) marks
  what you must act on with `[BREAKING]`.
- The kit installs from branch `main` unless the descriptor or
  [`P_BRANCH`](docs/install-a-project.md#call-without-the-screen-submit-job-ai) names another one.
- ATC runs with the system's default check variant. When it is missing or broken, the kit leaves ATC out (the
  `VERIFY_ATC` row says `ATC NOT VERIFIED`, the run is yellow): set a valid default in transaction ATC.

## More

- [Install a project](docs/install-a-project.md) – screen, result list, what a run changes, update, uninstall,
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
