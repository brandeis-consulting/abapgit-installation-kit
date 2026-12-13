# Make your project installable

You develop a project in one or more abapGit repositories and want your users to install it in one run instead of
a page of instructions. Your repositories need no object of the kit: you describe the project in one JSON file,
the [installation descriptor](#installation-descriptor-reference), and the kit does the rest.

Example: the descriptor of the
[ABAP Processing
Center](https://github.com/brandeis-consulting/abap-prc/blob/main/installer/installation-descriptor.json).

## Steps

1. **Split the project into repositories,** each with its own package. Your users choose one root package; the
   kit creates the repository packages below it (ABAP Processing Center: Core, Tools, Demos, Tests). The kit
   takes the starting folder and folder logic from each repository's `.abapgit.xml`. A repository that holds a
   package for some releases only (`stacks`, below) needs the folder logic **FULL** (`<FOLDER_LOGIC>FULL`), so
   that the package's folder carries the package name.
2. **Write the installation descriptor** `installer/installation-descriptor.json` in the entry repository, branch
   `main`: the language version the root package must have, the repositories with their dependencies, the
   packages whose language version differs from their parent, the packages for Fiori and authorization content,
   and the version of your project – see the [reference](#installation-descriptor-reference) and
   [how the kit treats your packages](#how-the-kit-treats-your-packages). The entry repository only has to hold the
   descriptor; it is installed only if `repositories` lists it.
3. **Add the deployment data** for what abapGit cannot deliver – keys `apps` and `jobCatalogs`, see
   [Deployment data](#deployment-data-apps-and-jobcatalogs). The kit creates launchpad apps and SU24 values after
   the pull and deletes them on uninstall.
4. **Run the kit** with your entry repository as **Entry repository (GitHub)**. Before the descriptor is on
   `main`, call the kit from your own code ([`SUBMIT`](install-a-project.md#call-without-the-screen-submit-job-ai))
   with `P_BRANCH = '<your branch>'` (kit 0.3: the descriptor and every repository that has that branch are read
   from it), or pass the descriptor as JSON: `SUBMIT zaik_install_and_repair WITH p_desc = <json> ...`.
5. **Test it** with a test run, then a real installation and an uninstall in a sandbox system; the
   [run log](install-a-project.md#read-the-run-log) shows every step. A correct test run shows your repositories in
   the plan and a `REF_PROJECT` row and a child run for each reference it installs. A package of another release
   shows as a `REPO_RELEASE` row only once its repository is registered; on a first installation the registration
   (`REPO_MISSING`) excludes its folder: the test run's row says it excludes folders for a newer release
   (suffix `_YYYY`) and those of the descriptor's packages for other releases, after any subpackages it may
   delete – a long row can be cut at 255 characters; the real run excludes only the folders it finds in that
   repository and says "Excluded before the first pull: …".
   A `REPO_DIFFSTAYS` warning after the real run means abapGit writes some files differently from what is in
   your repository: click it for the files, bring them in line in Git (serialize them from the system or
   write them with the `abapgit-files` tool), otherwise every later run pulls that repository again.
6. **Tell your users:** link to [Install a project](install-a-project.md), name your entry repository and the
   language version of the root package. Private repositories need a one-time setup per system:
   [Private repositories](private-repositories.md).

## How the kit treats your packages

- **Root package:** a precondition. Your users create it with the language version of `rootLanguageVersion` and
  enter it on the screen (`P_ALL`); for an installed project the kit proposes the root it is installed below. The
  kit never creates or changes it: a missing root (`ROOT_MISSING`), another language version (`ROOT_LANG`) or a
  local root with a request (`ROOT_LOCAL`) stops an installation, update or repair before anything is changed; a
  root that is or lies below a package of your descriptor – in `packages`, a repository package or a
  `fioriAuthContent` package (`ROOT_IN_DESC`) – stops every run, the uninstall too. The root is only the parent:
  the kit creates only the packages the descriptor names below it – or, with the parent `NONE`, as a
  top package. An uninstall removes them with every package below them; a package there that another abapGit
  repository holds or that is in a namespace this system only receives stops it before any change
  (`REPO_NAMESPACE`).
- **No `rootPackage` key:** the descriptor names no root package. In `packages`, a package directly below the root
  has the parent `ROOT`. An older descriptor that still has `rootPackage` is read, the key is ignored with the hint
  `DESC_ROOT`; a package whose parent is that old root name is rejected – write `ROOT`.
- **Repository packages:** the kit creates them before the pull, directly below the root – or below the parent
  given in `packages`. It never lets abapGit create one: abapGit would create it without parent in software
  component `HOME`.
- **Packages with another language version:** abapGit creates every subpackage with the language version of its
  parent. List a package in `packages` when it differs (ABAP Processing Center: the `_NAC` packages with
  Standard ABAP below ABAP Cloud); the kit creates it before the pull. A package you list gets its own
  `languageVersion`, default `AC` – it does not inherit its parent's: in a Standard ABAP tree, give every listed
  package (also one listed only for `stacks` or a parent) `"languageVersion": "NAC"`.
- **Parents:** a package of the descriptor found without parent is moved below its parent (`PKG_PARENT`); one
  below another package is moved only with a go (`PKG_REPARENT`, critical). A repository package or an entry of
  `packages` that abapGit holds for another repository (or as an offline repository) is never created or moved
  (`REPO_FOREIGN`). An entry of `packages` that is not a repository package and lies below a package held
  so, or below one in a namespace the system only receives that is not your project's own – in the system, or by
  its `parent` – is not your project's: the kit never creates, moves or changes it (`PKG_ATTR`, `PKG_LANG`,
  `PKG_TEXT`), never moves content out of it (`FIORI_AUTH`) and an uninstall never deletes it. So a `parent` that
  is a repository package another abapGit repository holds takes your entry out of the project. The root package
  itself never counts for this: it is the parent the user chose for your project, so your packages directly
  below it (entries with `parent` `ROOT`, the `fioriAuthContent` packages) are your project's: installed there
  also when the root is in a namespace the system only receives, and deleted by a whole-project uninstall in that
  case and also when abapGit holds the root for another repository (an installation, update or repair then stops
  with `REPO_FOREIGN`; the uninstall never purges the root itself). Only
  the packages between the root and an
  entry count. The kit checks the packages above the entry as they stand in the system, and in the descriptor
  one level only: the entry's direct `parent` (with the packages above that parent in the system), not the
  `parent` of that parent. An entry whose `parent` is another entry the kit leaves so is not left itself while
  that entry does not exist in the system – give it the package that is not your project's as its `parent`. A
  repository package is your project's by its abapGit registration, wherever it lies: the kit registers it and
  pulls into it, and an uninstall purges it like any repository package. When you do not list it in `packages`,
  the kit also moves it below its parent when it sits below another package (`PKG_REPARENT`). When you list it in
  `packages` and it
  lies below, or has as its `parent`, a package another abapGit repository holds or one in a namespace the
  system only receives that is not your project's own (or a package below one), the kit leaves it where it is:
  no `PKG_REPARENT`, `PKG_ATTR`, `PKG_LANG` or `PKG_TEXT`, and it is not part of the root package's tree – it is
  still registered, pulled and purged. A package below a repository package that is not your project's is never
  touched – it stops the uninstall (`REPO_NAMESPACE`). Give a repository package no `parent` that is not your
  project's. An existing package in a
  namespace the system only receives (role C in `TRNSPACE`, e.g. `/DMO/FLIGHT`) that is not your project's own is
  never moved either – but when it is a repository package and abapGit holds it for no repository, the
  installation registers your repository on it and pulls into it; objects the pull would overwrite or move from
  other packages need the user's go (`REPO_TAKEOVER`, critical).
- **Software component and transport layer** of new packages come from the root package (Standard ABAP: `HOME`
  if the root's component allows ABAP Cloud only). `templates` (one package per language version) override that.
- **Fiori and authorization content** that is in no repository – launchpad catalogs and apps, service groups, SU22
  values – needs packages outside the repository packages (`fioriAuthContent`); otherwise abapGit would try to
  delete the content on every pull. The kit creates these packages below the root when the descriptor does not list
  them (the `NAC` one below the `AC` one when both are set), and moves such content found elsewhere in the
  project's packages there (`FIORI_AUTH`). Objects a repository
  delivers itself (in its files) stay where abapGit puts them. Choose `fioriAuthContent` packages that are your
  project's own: when one (or the user's `P_FAC`, `P_FACNAC`) is held by another abapGit repository, is in a
  namespace the system only receives that is not your project's own, or lies below such a package, the
  installation stops before any change (error `REPO_FOREIGN`) until the user chooses another package or moves it
  (SE21); when abapGit could not say who holds it, running again is enough.
- **Without `fioriAuthContent`,** the kit stops when such content lies in a repository package (`FAC_MISSING`) and
  warns when the repositories contain service bindings.
- **Packages for some releases only** (e.g. code that runs only on ABAP Platform 2025): list the package in
  `packages` with its `parent` (the repository package or a package below it) and `stacks`, e.g.
  `"stacks": ["2025"]`. Each value is one release, matched exactly: `["2025"]` leaves the package out on 2023
  **and on the release after 2025** – list every release the package is for. On other releases the kit does not
  create the package and does not pull its folder (on a first installation in the registration `REPO_MISSING`,
  later `REPO_RELEASE`); the repository needs folder logic FULL (step
  1), otherwise the folder is not found and the package is pulled on every release.
  The kit knows the releases by their `SAP_BASIS` version: 7.55 (2020), 7.56 (2021), 7.57 (2022), 7.58 (2023),
  8.16 (2025) and 8.17 (the release after 2025, taken as `"2026"`). On a system with another `SAP_BASIS` version
  (older or newer) the kit ignores `stacks` and installs every package; a value for a later year than 2026 never
  matches a known release.
- **Package names that end with `_` and four digits** mean "this release or newer" for every package of every
  repository, listed or not: `_2020` to `_2023`, `_2025` and later years. On an older release the kit leaves such a
  package out like a `stacks` package. This works with folder logic FULL, and with PREFIX unless the package's
  name is its parent's name plus the year (e.g. `Z_MY_DEMO_2025` below `Z_MY_DEMO`): its folder is then only the
  year, the kit does not find it before the first pull, and a first installation on an older release pulls the
  package (later runs only warn, `RELEASE_OBJ`). Use FULL, or a word before the year (e.g. `Z_MY_DEMO_NEW_2025`,
  folder `new_2025`). A year after 2026 counts as 2026, the newest release the kit knows: such a package is
  installed from `SAP_BASIS` 8.17 on. `_2024` and years before 2020 mean any release. Do not end other package
  names like that. With `stacks` as well, both rules apply.
- **Packages nothing asks for any more** (e.g. of an earlier name, empty after `FIORI_AUTH`): the kit offers to
  delete them (`PKG_OBSOLETE`, critical) – never one with a package below it that another abapGit repository
  holds or that is in a namespace the system only receives.
- **Object names:** no name patterns needed – the kit takes the project's object names from the file lists of the
  repositories.

## Use another project (references)

If your project needs another project that ships its own installation descriptor, list it in `references`
instead of copying its repositories. The kit installs or updates it by its own run (critical step `REF_PROJECT`, a
child run in the run log) before the repositories that name it in `dependsOn`.

- The go for `REF_PROJECT` runs **every step of the other project's run, its critical ones too** (e.g.
  `REPO_TAKEOVER`, `PKG_OBSOLETE`); the child's test run lists them first. Tell your users.
- It goes below the root package the other project is installed in; without an installed copy below your user's
  root package. Then both projects need the same `rootLanguageVersion`, else the child run stops (`ROOT_LANG`).
- It is installed from `references[].branch` (default `main`), or from `P_BRANCH` where it has that branch.
- Only the other project's required repositories are installed, at the Fiori level **Developer**. Its optional
  repositories, role and role assignment need a run of the kit with its own entry repository – tell your users.
- An optional reference is installed only when `S_REPO` (the repositories of a
  [`SUBMIT` or job](install-a-project.md#call-without-the-screen-submit-job-ai)) names it: the screen has no check
  box for a reference, and `dependsOn` does not select it. Make a reference your repositories need
  `"optional": false`.
- A reference cycle (A references B, B references A, or a project references itself) is not rejected by the
  descriptor check; at run time the kit does not start a project that is already higher up in the chain of runs
  and shows the `REF_PROJECT` row red ("reference cycle").
- An uninstall of your project keeps its references, unless the user checks **Also uninstall referenced projects
  no other project uses** (`P_UNREF`, default off) and uninstalls the whole project: then each installed reference
  goes after your project by its own run of the kit (critical step `UNINST_REF`, all its uninstall steps) – only
  when no other installed project names its entry repository in its `repositories` or `references`, its descriptor
  does not say `"uninstallable": false` and the user has `S_DEVELOP` for its root package, else it stays
  (`UNINST_REFKEPT`); see [Uninstall](install-a-project.md#uninstall). That run removes every installed
  repository of the reference, its optional ones too (although `REF_PROJECT` installed only its required ones),
  and usages of it outside stop that run (`UNINST_USED`: the go is not passed on). Without the option, or when that
  run
  stops, uninstall a reference with its own entry repository. The repositories of your descriptor go with your
  project, also those
  from other GitHub repositories – except a package another abapGit repository holds (`REPO_FOREIGN`), and a
  package in a namespace the system only receives (role C in `TRNSPACE`, e.g. SAP's `/DMO/`) unless the package of
  your entry repository is in that namespace (`REPO_NAMESPACE`; the root package the user chooses does not count,
  and with a raw descriptor URL or `P_DESC` no such namespace is your project's own): both stay as they are. The
  same holds for an entry of `packages` or a `fioriAuthContent` package held so or in such a namespace (e.g.
  `/DMO/FLIGHT`), and for every package below them, also an entry of `packages`: an uninstall of your project
  never deletes them. When a selected repository's package has such a subpackage – or, when the whole project
  goes, another package of your project has one – the uninstall deletes nothing at all, no reference either
  (error `REPO_NAMESPACE`), until the user moves the subpackage out (SE21): keep packages that are not yours out
  of your packages. When abapGit cannot say who holds a `fioriAuthContent` package or an entry of `packages` (or a
  package
  above it), an
  uninstall of the whole project deletes nothing either (error `REPO_FOREIGN`) until a run where abapGit answers.

## Installation descriptor reference

JSON, keys in camelCase. The kit checks the file before it does anything and stops the run with a message that
names the entry when:

- the file is no valid JSON or cannot be read;
- a key name is unknown anywhere in the format (for example a typo). The kit does not check that a key stands in
  the right place: a key of another entry type (e.g. `stacks` on a repository) is ignored;
- `schemaVersion` is not `1`, or `repositories` is empty;
- `rootLanguageVersion` or a `languageVersion` is not `AC` or `NAC`;
- `uninstallable` is not `true` or `false` without quotes;
- a repository lacks `name` or `package`, its `url` is not `https://github.com/<owner>/<repository>`, or its name
  is longer than 40 characters;
- a repository's `initClass` is no ABAP class name (letters, digits, `_` and `/`, at most 30 characters);
- a `dependsOn` names neither a repository nor a reference, or a `dependsOn` chain leads back to a repository
  (a cycle: a repository that depends on itself or on a repository that depends on it); a reference ends a chain;
- a reference lacks `name` or `url`, its URL is not a GitHub repository URL, its name is longer than 40
  characters, or it is also a repository (same name or URL);
- a package lacks `name` or `parent`, its `parent` chain within `packages` leads back to it, it has the old
  `rootPackage` as parent, or it has a `stacks` value that is not allowed;
- the same setting has an old and a new key (e.g. `abapCloud` and `AC` in `fioriAuthContent`).

| Key | Type | Required / default | Meaning |
| --- | --- | --- | --- |
| `schemaVersion` | number | required, `1` | Version of this format. |
| `version` | string | – | Version of your project, e.g. `1.2.0`, at most 30 characters (longer values are cut). Stored with every real installation and shown in **Installed projects** next to the version on GitHub: raise it with every release, so users see that an update is available. Needs kit 0.2 – older kits reject the key. |
| `rootLanguageVersion` | string | `AC` | Language version the chosen root package must have: `AC` (ABAP for Cloud Development) or `NAC` (Standard ABAP). |
| `uninstallable` | boolean | `true` | `false`: the screen offers no mode Uninstall, and a call with `P_UNINST` stops (`NO_UNINSTALL`) before anything is checked or changed. A project that references yours and is uninstalled with `P_UNREF` keeps yours (`UNINST_REFKEPT`). |
| `repositories` | array | required, at least one | The repositories of the project. The screen shows at most 8 of them; a ninth or later one can be chosen only with `S_REPO` (`SUBMIT`, job). **Installed projects** tracks only the first 8 repositories, by their position in the descriptor: a ninth or later one is not tracked, so when uninstalls removed the first 8 the project leaves the list – and no longer counts as a user of its references for `P_UNREF` of another project – even though a later one stays. A changed order of the repositories between installation and uninstall mixes up the tracked positions in the same way: add new repositories at the end. |
| `repositories[].name` | string | required | Name on the screen and in `S_REPO`, at most 40 characters; `dependsOn` refers to it. |
| `repositories[].url` | string | required | `https://github.com/<owner>/<repository>`, no trailing slash (a `.git` at the end is accepted and ignored). |
| `repositories[].package` | string | required | Package of the repository. Starting folder and folder logic come from the repository's `.abapgit.xml`. |
| `repositories[].optional` | boolean | `false` | Optional repositories are a check box on the screen; required ones are always installed. |
| `repositories[].dependsOn` | array of names | empty | Repositories or references this one needs, names exactly as in `name` (case counts). The pull order is the descriptor order, except that a repository waits for those it depends on; an uninstall goes the reverse way. Installing a repository also installs the repositories it depends on, optional ones included. An uninstall that removes a repository also removes the ones that depend on it. |
| `repositories[].initClass` | string | empty | ABAP class name, at most 30 characters (case does not matter): a class of this repository's package tree, e.g. to fill sample data or customizing after the pull. It must implement `IF_OO_ADT_CLASSRUN` itself (not only by inheritance), be instantiable from outside and have a constructor without mandatory parameters. A real run that installs, pulls or takes over the repository – and every later real run until the class has run successfully since that change – creates it and calls `main` once, after the pulls and before the checks – classes of several repositories in installation order (`dependsOn`) – and then commits. The step is critical (`REPO_INITCLASS`): it runs with **Run all steps** or a click in a real run's result, not with **Run safe steps** alone. Once it ran after a change, a run that changes nothing in the repository does not call it (`S_GO` `REPO_INITCLASS` calls it anyway, without the screen), so a repair or a rerun stays `all fine, nothing to do`. What it writes with `out->write` becomes the row's result (`REPO_INITCLASS`: several writes joined with ` \| `, a `name` as `name: `, structures and tables as JSON; shown as `Output: ` and up to 245 characters of its output (longer: the first 242 and `...`)). An exception rolls back the open database LUW and shows as an error – what the class committed, explicitly or implicitly (RFC, `WAIT`, `SUBMIT`, a started job), stays, so do not commit in the class; a runtime error (dump) or a `MESSAGE` of type W, E, A or X ends the whole run (in a dialog an I message opens a popup) – send no messages. No dialog: no popups or screens – it may run in a background job. Example: `"initClass": "ZCL_MY_INIT"` with a class `ZCL_MY_INIT` that has `INTERFACES if_oo_adt_classrun.` and fills its data in `main`. It runs with the installing user and that user's authorizations, and the kit passes it no request: what the class writes is not transported unless the class itself puts it in a request – ship content that must be transported as repository objects, not through the init class. It runs again with every such run: make it safe to run again. Document how to undo what it does: an uninstall removes only the project's objects. A test run only names it; users can switch it off for a run (`P_INIT`). Kit 0.3 or later – older kits reject the key. |
| `repositories[].description` | string | empty | Text next to the check box, after the name, "(required)" or "(optional)" and the state; the line holds 75 characters, a longer description is cut. |
| `repositories[].branch` | string | `main` | Branch the repository is installed from, e.g. `release-2025`. `P_BRANCH` of a run wins where the repository has that branch. When you change it in a new release, a repository your users installed before is switched only with the go for `REPO_BRANCH` (critical; **Run all steps** gives it) – without it the pull stays on the old branch. Tell your users. Kit 0.3 or later. |
| `references` | array | empty | Other projects with their own installation descriptor, see [Use another project](#use-another-project-references). Kit 0.3 or later. |
| `references[].name`, `.url` | string | required | Name, at most 40 characters (`dependsOn` of a repository may name it), and the entry repository `https://github.com/<owner>/<repository>` of the other project. |
| `references[].branch` | string | `main` | Branch the other project's descriptor is read from and the project is installed from; `P_BRANCH` wins where it has that branch. |
| `references[].optional` | boolean | `false` | `false`: installed with every run; `true`: installed only when `S_REPO` names it (no check box on the screen). |
| `references[].description` | string | empty | Free text; kit 0.3 does not show it. |
| `packages` | array | empty | Packages the kit creates in addition to the repository packages – needed for a package whose language version differs from its parent, a package for some releases only (`stacks`), a top package without parent (`NONE`), or to give a repository package another parent. |
| `packages[].name` | string | required | Package name. |
| `packages[].parent` | string | required | `ROOT` for the root package the user chooses, `NONE` for a top package without parent (e.g. a namespace package such as `/DMO/FLIGHT`, which an uninstall keeps when the system only receives that namespace and it is not your project's own; kit 0.3 – kit 0.2 reads `NONE` as a package name), or another package (e.g. a repository package or another entry of `packages`). When the parent is held by another abapGit repository, is in a namespace the system only receives and not your project's own, or lies below such a package, an entry that is not a repository package is not your project's: the kit leaves it as it is. The root package itself never counts: an entry with parent `ROOT` is your project's: installed there also when the root is in such a namespace, and deleted by a whole-project uninstall in that case and also when abapGit holds the root for another repository (an installation, update or repair then stops with `REPO_FOREIGN`; the uninstall never purges the root itself); only the packages between the root and the entry count. The descriptor is checked one level: the direct `parent`, not its own `parent`. A repository package with such a `parent` is left as it is too (not moved, no package attributes or texts), but stays your project's by its abapGit registration: registered, pulled and purged (see **Parents** above). |
| `packages[].languageVersion` | string | `AC` | `AC` or `NAC`. Not inherited from the parent: a listed package in a Standard ABAP tree needs `"NAC"`. |
| `packages[].description` | string | empty | Package short text. |
| `packages[].stacks` | array | empty = every stack | The stacks the package is for, each matched exactly. Values: the year of an ABAP release of an on-premise or private cloud system – `"2020"`, `"2021"`, `"2022"`, `"2023"`, `"2025"` or a later year (`"2024"` and years before 2020 are rejected) – or `"CLOUD"`. `CLOUD` marks a package for SAP BTP, ABAP environment and SAP S/4HANA Cloud Public Edition, where the kit does not run: on every system of a release the kit knows (below), a package with only `CLOUD` is left out. Case does not matter; a year may also be written as a number. On a system of another release the kit does not create the package and does not pull its folder (excluded in the local abapGit settings, row `REPO_RELEASE`; on a first installation by the registration `REPO_MISSING`) – the repository needs folder logic FULL. The kit applies `stacks` only on the releases it knows (`SAP_BASIS` 7.55 to 7.58, 8.16 and 8.17, see [How the kit treats your packages](#how-the-kit-treats-your-packages)); on any other release it installs every package. Content found in such a package from earlier is named in a warning (`RELEASE_OBJ`) and not deleted – only a run with the go `S_GO = RELEASE_OBJ` ([without the screen](install-a-project.md#call-without-the-screen-submit-job-ai)) deletes it. A `NAC` package cannot name `CLOUD`. Kit 0.3 or later. |
| `fioriAuthContent.AC`, `.NAC` | string | empty | Packages for Fiori and authorization content per language version. The earlier key `manualContent` is still read, but only when `fioriAuthContent` is missing. |
| `templates.AC`, `.NAC` | string | empty | Template packages: new packages of that language version take software component and transport layer from them. |
| `launchpad.catalogs[].id` | string | – | Technical catalog of the launchpad apps. |
| `launchpad.catalogs[].titles[]` | `langu`, `title` | – | Catalog title per language (`E`, `D`, …). |
| `launchpad.role`, `.roleDescription` | string | empty | Proposal for the PFCG role of the Fiori level **Basis**. |
| `launchpad.businessCatalog` | string | empty | Proposal for the business catalog of the Fiori level **Basis**. |
| `apps`, `jobCatalogs` | array | empty | Deployment data, see below. |

**Names of the language versions (kit 0.3):** `AC` and `NAC` (write them in upper case). Kit 0.3 still reads the
earlier names `abapCloud` and `standardAbap` (values and keys) and shows the hint row `DESC_OLDNAMES`; kit 0.2
knows only the earlier names and rejects `AC` / `NAC`. So rename them in your descriptor once your users have
kit 0.3. An old and a new key for the same setting (e.g. `abapCloud` and `AC` in `fioriAuthContent`) is an error.

`rootPackage` is no longer part of the format: the user chooses the root package. A descriptor that still names it
is read, the key is ignored.

A short descriptor in the shape of the ABAP Processing Center:

```json
{
  "schemaVersion": 1,
  "version": "1.2.0",
  "rootLanguageVersion": "AC",
  "fioriAuthContent": { "AC": "ZABAP_PRC_FIORI_AUTH", "NAC": "ZABAP_PRC_FIORI_AUTH_NAC" },
  "packages": [
    { "name": "ZABAP_PRC_NAC", "parent": "ZABAP_PROCESSING_CENTER", "languageVersion": "NAC",
      "description": "ABAP-PRC: Core - Standard ABAP (on-premise only)" }
  ],
  "repositories": [
    { "name": "Core", "url": "https://github.com/brandeis-consulting/abap-prc", "package": "ZABAP_PROCESSING_CENTER",
      "optional": false, "dependsOn": [], "description": "Required." },
    { "name": "Demos", "url": "https://github.com/brandeis-consulting/abap-prc-demo", "package": "ZABAP_PROCESSING_CENTER_DEMO",
      "optional": true, "dependsOn": ["Core"], "description": "Optional: recommended for evaluation." }
  ],
  "launchpad": {
    "catalogs": [ { "id": "ZABAP_PROCESSING_CENTER", "titles": [ { "langu": "E", "title": "ABAP Processing Center" } ] } ],
    "role": "ZABAP_PROCESSING_CENTER",
    "roleDescription": "ABAP Processing Center",
    "businessCatalog": "ZBC_ABAP_PROCESSING_CENTER"
  }
}
```

A project that builds on another project and has a package for some releases only (names are examples):

```json
{
  "schemaVersion": 1,
  "version": "0.1.0",
  "rootLanguageVersion": "AC",
  "packages": [
    { "name": "Z_MY_DEMO_NEW", "parent": "Z_MY_DEMO", "stacks": ["2025"],
      "description": "My demo: code for ABAP Platform 2025 only" }
  ],
  "references": [
    { "name": "ABAP Processing Center", "url": "https://github.com/brandeis-consulting/abap-prc", "optional": false }
  ],
  "repositories": [
    { "name": "Demo", "url": "https://github.com/<owner>/<my-demo>", "package": "Z_MY_DEMO",
      "dependsOn": ["ABAP Processing Center"] }
  ]
}
```

### Deployment data: apps and jobCatalogs

What abapGit cannot deliver is described in the installation descriptor: one `jobCatalogs` entry per job catalog,
one `apps` entry per app:

| Key | Object (key field) | Describes |
| --- | --- | --- |
| `apps` | Service binding (`serviceBinding`) | `launchpadApp`: `catalog`, `semanticObject`, `action`, `ui5AppId`, `bsp`, `texts` (`langu`, `title`, `subtitle`); `su24`: SU24 values of the service group |
| `jobCatalogs` | Application job catalog (`jobCatalog`) | `su24`: SU24 values of the job catalog |

A service binding with several apps (e.g. a list report and a custom page on one service) has one `apps` entry per
app, each with the same `serviceBinding`; every entry gets its launchpad content. The SU24 values of the binding
are read from the first `apps` entry of that binding only – put `su24` there; the kit ignores `su24` in later
entries of the same binding without a warning. In the result list the plan row of a later app of the binding says
"SU24 values with the first app of the binding".

`su24` has `object` (`G4BA` or `SAJC`), `name` and `authorizations` – per authorization object `object`, `okflag`
and optional `fields` (`field`, `values`). `launchpadApp` is optional (an app with SU24 values only). The catalog of
a launchpad app must be listed in `launchpad.catalogs`. An entry counts only when its service binding or job
catalog exists below the root package – or, for an app whose service binding is not part of the project (e.g. an
SAP demo service in a foreign package), when that binding exists in the system and `launchpadApp.bsp` names a BSP
application of the project. Such an app gets launchpad content only and belongs to the repository of its BSP
application; its `su24` is ignored: the SU24 values of the binding stay with its owner, the kit neither writes nor
deletes them. Example:

```json
"apps": [
  {
    "serviceBinding": "ZUI_PRC_PROCESSED_MESSAGES_O4",
    "launchpadApp": {
      "catalog": "ZABAP_PROCESSING_CENTER",
      "semanticObject": "ABAP_PRC_ProcessedMessage",
      "action": "show",
      "ui5AppId": "abap.processing_center.processed_message",
      "bsp": "ZUIPRCPROCMSG",
      "texts": [ { "langu": "E", "title": "Processing Center", "subtitle": "Processed Message" } ]
    },
    "su24": {
      "object": "G4BA",
      "name": "ZUI_PRC_PROCESSED_MESSAGES_O4",
      "authorizations": [
        { "object": "S_START", "okflag": "X" },
        { "object": "ZPRC_PROC", "okflag": "Y",
          "fields": [ { "field": "ACTVT", "values": [ "03", "16" ] }, { "field": "ZPRCNAME", "values": [ "*" ] } ] }
      ]
    }
  }
],
"jobCatalogs": [
  {
    "jobCatalog": "ZAJC_PRC_CLEANUP_JOB",
    "su24": { "object": "SAJC", "name": "ZAJC_PRC_CLEANUP_JOB", "authorizations": [ { "object": "S_START", "okflag": "X" } ] }
  }
]
```

The kit creates this content after the pull, once the service binding or job catalog exists below the root
package (for an app on a binding outside the project: once its BSP application exists in the project), and deletes
it on uninstall. Check: after a real installation the plan rows of the result list show the
apps and job catalogs, and the launchpad app opens.
