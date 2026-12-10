# abapGit Installation Kit

**Install a project that consists of one or more abapGit repositories into an ABAP development system in one run –
and remove it again – safely, repeatably and recorded in your transport request.**

Beta: feedback and bug reports are welcome as [GitHub issues](https://github.com/brandeis-consulting/abapgit-installation-kit/issues).

## Quickstart: install a project

Install a project that ships an installation descriptor (e.g. the ABAP Processing Center) in four steps.
Requirements: an on-premise or private cloud ABAP system with the
[abapGit developer version](docs/abapgit-developer-version.md) (installed with `ZABAPGIT_STANDALONE`), which then
installs the kit.

1. **Install the kit with abapGit:** run `ZABAPGIT` → *New Online* → URL
   `https://github.com/brandeis-consulting/abapgit-installation-kit`, new local package `$ZAIK`, branch `main` →
   *Clone online repo*, *Pull*. Result: report `ZAIK_INSTALL_AND_REPAIR` and its run log in `$ZAIK` – local
   objects, not transported, never deleted by an uninstall. Every run pulls the kit first, so it stays up to date.
2. **Create the root package** of the project with the ABAP language version its descriptor names (ABAP
   Processing Center: ABAP for Cloud Development), with a name you choose, e.g. `ZABAP_PROCESSING_CENTER_ALL`; enter
   it on the screen. The kit never creates or changes it; it creates the project's packages below it.
3. **Start the report:** entry repository of the project (e.g. `https://github.com/brandeis-consulting/abap-prc`), **Load**, your
   transport request, F8. The test run changes nothing and shows every step.
4. **Run it:** choose **Run all steps – including critical ones**, F8 again. Green = installed.

Details, updates and uninstall: [Install a project](docs/install-a-project.md). Want your own project installed
like this? [Make your project installable](docs/make-your-project-installable.md).

## Why

abapGit installs one repository at a time. A real project is more: several repositories that depend on each other,
a package tree with ABAP Cloud and Standard ABAP side by side, different transport routes, differences between
releases, and parts abapGit cannot deliver at all – launchpad catalogs and apps, SU24 default values. Installing
or updating such a project by hand took hours: pulls in the right order, CDS views that stay inactive because the
ABAP code they need comes later, packages created with the wrong language version, and after an interrupted run a
half-installed system that only someone who knows the project could repair.

The kit turns this into one run:

- **One description, one run:** the project describes itself in an installation descriptor (JSON in its
  repository); the kit brings the system from whatever state it is in to that state – or back to clean.
- **Safe in a customer's development system:** test run first, official APIs, every change in your transport
  request; critical steps only with an explicit go.
- **Repairs instead of instructions:** known broken states are detected and fixed by the kit, not described in a
  wiki – see [problems the kit solves](docs/problems-it-solves.md).
- **Says what happened:** every run ends with a verdict and a log, for a human and for an AI.

It uses abapGit and does not replace it; the descriptor names the repositories, there is no dependency resolver.
Launchpad and SU24 content is deployed by the
[ABAP Fiori Deployer](https://github.com/brandeis-consulting/abap-fiori-deployer), which the kit pulls as a local
tool – usable on its own for single apps without an installable project.

## Modes

- **Install / update / repair** – one engine: an installation is a repair of an empty system.
- **Uninstall** – repositories in reverse order, launchpad content, scheduled jobs and application logs first.

F1 on every field explains what happens, whether it is critical, reversible and transported.

## Regression run

`ZAIK_REGRESSION` installs, uninstalls or reinstalls a whole project without dialog, as a background job
by default - for a sandbox check of your installation set, run by hand or scheduled. Test run is the default; a
real mode needs the go `P_GO` and runs all steps, the critical ones included. Before a real mode it checks that no
other kit run is active; a reinstall installs only after a green or yellow uninstall. Each kit run lands in the
run log (`ZAIK_RUN`) with the regression run as parent, the job spool lists the verdicts. Use it only on
sandboxes and development systems you own.

## Limitations

- Tested on the SAP S/4HANA 2023 and 2025 developer trials (on-premise). Other releases and private cloud
  systems are expected to work but are not tested yet.
- Beta: the screen, the descriptor format and the run log may still change; the CHANGELOG marks what you must act on
  with `[BREAKING]`.

## More

- [Install a project](docs/install-a-project.md) – the screen, reading the result, uninstall, updating the kit,
  run log, [call without the screen](docs/install-a-project.md#call-without-the-screen-submit-job-ai) (SUBMIT
  parameters, run id for scripts and AI)
- [abapGit developer version](docs/abapgit-developer-version.md) – once per system
- [Make your project installable](docs/make-your-project-installable.md) – steps and installation descriptor
- [Private repositories](docs/private-repositories.md) – one-time setup per system
- [Problems the kit solves](docs/problems-it-solves.md)
