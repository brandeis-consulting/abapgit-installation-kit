# ABAP Installation Kit

**Install a product that consists of several abapGit repositories into an ABAP development system in one run –
and remove it again – safely, repeatably and recorded in your transport request.**

## Quickstart: install a product

Install a product that ships an installation descriptor (e.g. the ABAP Processing Center) in four steps.
Requirements: an on-premise or private cloud ABAP system with the
[abapGit developer version](docs/abapgit-developer-version.md).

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

Details, updates and uninstall: [Using the kit](docs/using-the-kit.md). Want your own product installed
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

## Modes

- **Install / update / repair** – one engine: an installation is a repair of an empty system.
- **Uninstall** – repositories in reverse order, launchpad content, scheduled jobs and application logs first.

F1 on every field explains what happens, whether it is critical, reversible and transported.

## More

- [Using the kit](docs/using-the-kit.md) – the screen, reading the result, uninstall, updating the kit,
  run log
- [abapGit developer version](docs/abapgit-developer-version.md) – once per system
- [Make your product installable](docs/make-your-product-installable.md) – steps and installation descriptor
- [Private repositories](docs/private-repositories.md) – one-time setup per system
- [Problems the kit solves](docs/problems-it-solves.md)
