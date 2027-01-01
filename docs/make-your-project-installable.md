# Make your project installable

You develop a project in one or more abapGit repositories and want your users to install it in one run instead of
a page of instructions. Your repositories need no object of the kit: you describe the project in one JSON file,
the [installation descriptor](#installation-descriptor-reference), and the kit does the rest.

Example: the descriptor of the
[ABAP Processing
Center](https://github.com/brandeis-consulting/abap-prc/blob/main/installer/installation-descriptor.json).

## Steps

1. **Split the project into repositories,** each with its own package. Your users choose one root package; the
   kit creates the repository packages below it (ABAP Processing Center: Core, Tools, Demos, Tests).
2. **Write the installation descriptor** `installer/installation-descriptor.json` in the **entry repository** – the
   one your users enter in the kit – on branch `main`. The smallest one:

   ```json
   { "schemaVersion": 1, "version": "1.0.0", "rootLanguageVersion": "AC",
     "repositories": [ { "name": "Core", "url": "https://github.com/<owner>/<repository>",
                         "package": "Z_MY_CORE" } ] }
   ```

   What more you may need: [how the kit treats your packages](#how-the-kit-treats-your-packages), the
   [reference](#installation-descriptor-reference) and its [examples](#examples). The entry repository is installed
   only if `repositories` lists it.
3. **Add the deployment data** for what abapGit cannot deliver (launchpad apps, SU24 values): keys `apps` and
   `jobCatalogs`, see [Deployment data](#deployment-data-apps-and-jobcatalogs).
4. **Test it in a sandbox system:** start the kit with your entry repository; a test run, a real installation, an
   uninstall. Before the descriptor is on `main`, call the kit from your own code
   ([`SUBMIT`](install-a-project.md#call-without-the-screen-submit-job)) with `P_BRANCH` = your branch, or pass the
   descriptor as JSON in `P_DESC`, together with the other parameters of a run. Check:
   - the plan of the test run shows your repositories and a `REF_PROJECT` row for each reference it installs;
   - after the real run your apps open, and SU24 shows the values of each `su24.name`;
   - no `REPO_DIFFSTAYS` warning after the real run. It means abapGit writes some files differently from what is in
     your repository. Click it for the files and correct them in Git (serialize them from the system, or write them
     with [`abapgit-files`](../tools/abapgit-files/README.md)). Otherwise every later run pulls that repository again.
5. **Tell your users:** link to [Install a project](install-a-project.md), name your entry repository and the
   language version of the root package. Private repositories need a one-time setup per system:
   [Private repositories](private-repositories.md).

## How the kit treats your packages

Names in capitals, e.g. `PKG_PARENT`, are the categories of the rows in the kit's result list. **Critical** steps
run only with the user's **go**: **Run all steps**, or a click in the row
([What a run changes](install-a-project.md#what-a-run-changes)).

- **List only packages that belong to your project alone.** The kit takes an existing package of that name as
  yours, and an uninstall deletes it **with every package below it, all objects and all table data** – also a
  package a user created below one of yours. Tell your users to keep their own packages elsewhere.
- **Root package:** your users create it with the language version of `rootLanguageVersion` and choose it for the
  installation; the kit never creates or changes it. The kit creates the packages the descriptor names below it – or,
  with the parent `NONE`, as a top package. What stops a run because of the root:
  [If a run stops](install-a-project.md#if-a-run-stops).
- **Repository packages** are created before the pull, directly below the root or below the parent given in
  `packages`, with the language version of the root. A repository in the other language version: list its package
  in `packages`, too.
- **Packages with another language version than their parent** must be in `packages` (ABAP Processing Center: the
  `_NAC` packages with Standard ABAP below ABAP Cloud); abapGit would create them like the parent. A listed package
  does not inherit: in a Standard ABAP tree give each one `"languageVersion": "NAC"`.
- **Parents:** a package without parent is moved below its parent (`PKG_PARENT`); one below another package only
  with a go (`PKG_REPARENT`, critical).
- **Software component and transport layer** of new packages come from the root package (Standard ABAP: `HOME`
  if the root's component allows ABAP Cloud only), or from `templates`.
- **Empty packages nothing asks for any more** (e.g. of an earlier name) are offered for deletion (`PKG_OBSOLETE`,
  critical).
- **You take a package or an object out of your project:** delete it on GitHub, for a package also its entry in
  `packages`. The next update of your users names the objects (`REPO_TAKEOVER`) and deletes them with the user's go; a
  table that holds data stays. A package that is empty then is offered for deletion (`PKG_OBSOLETE`), again with a go;
  one that still holds an object stays. Say in your release notes which objects go, that the update waits for a go,
  and what users do with the data of a table that stays.
- **You take a whole repository out of the descriptor:** the kit no longer looks at it. Its objects stay with your
  users, and no row names them. So announce it before you take it out: your users uninstall this repository alone,
  with its data, while your descriptor still names it.
- **Older descriptors:** the key `rootPackage` is ignored (`DESC_ROOT`); write `ROOT` where a `parent` names it.

### Packages for Fiori and authorization content

Your project has launchpad apps or a service binding? Then set `fioriAuthContent.AC` and `.NAC`. These packages
take the content that is in no repository: launchpad catalogs and apps, service groups, SU24 values. In a
repository package abapGit would try to delete it on every pull.

- The kit creates the packages below the root and moves such content from the project's other packages there
  (`FIORI_AUTH`). Objects a repository delivers itself stay where abapGit puts them.
- **With `apps` or `launchpad.catalogs`,** `fioriAuthContent.NAC` is required: without it the kit creates no
  launchpad app and no SU24 values (`CONTENT_ERROR`).
- **Without `fioriAuthContent`,** the kit stops when such content lies in a repository package (`FAC_MISSING`).

### Packages for some releases only (stacks)

For code that runs only on some releases, e.g. only on ABAP Platform 2025. Kit 0.4 or later.

1. List the package in `packages` with its `parent` (the repository package or a package below it) and **every release
   it is for**, e.g. `"stacks": ["2025", "2026"]`. Each value is one release, matched exactly: `["2025"]` leaves the
   package out on 2023 **and on the release after 2025**.
2. Give the repository the folder logic **FULL** (`<FOLDER_LOGIC>FULL` in `.abapgit.xml`), so that the package's
   folder carries the package name. Otherwise the folder is not found and the package is pulled on every release.

On other releases the kit does not create the package and does not pull its folder.

- **Values:** `"2020"`, `"2021"`, `"2022"`, `"2023"`, `"2025"` or a later year, or `"CLOUD"`. `"2024"` and years
  before 2020 are rejected.
- **`CLOUD`** marks a package for SAP BTP, ABAP environment and SAP S/4HANA Cloud Public Edition, where the kit
  does not run: a package with only `CLOUD` is left out. Not possible for a `NAC` package.
- **Releases `stacks` can tell apart,** by `SAP_BASIS`: 7.55 (2020), 7.56 (2021), 7.57 (2022), 7.58 (2023), 8.16 (2025) and
  8.17, which it takes as the release after 2025 with the value `"2026"` – an assumption that can change. On any other
  `SAP_BASIS` version the kit ignores `stacks` and installs every package.
- **Content left in such a package from earlier** is named in a warning (`RELEASE_OBJ`) and deleted only with
  `S_GO = RELEASE_OBJ` ([without the screen](install-a-project.md#call-without-the-screen-submit-job)).

**Check** on a release the package is not for: the row `REPO_MISSING` (first installation) or `REPO_RELEASE` (later)
names the package. If the real run says "Nothing to exclude" for the repository that holds it, check the folder logic.

### Packages that are not your project's

Skip this part if every package of your descriptor belongs to your project alone and none lies in or below a package
of SAP, another vendor or another abapGit repository.

A package is **not yours** when abapGit holds it for another repository (also an offline one), or when it is in a
namespace the system only receives (role C in `TRNSPACE`, e.g. SAP's `/DMO/`) – and so is every package below it. The
root package the user chose does not count.

**You ship in your own namespace?** List the entry repository in `repositories` with a package in that namespace: only
then the kit takes the namespace as yours, and only in a run with that repository in `P_URL` (also with `P_DESC`).

**Keep packages that are not yours out of your descriptor** – in `repositories`, `packages`, `fioriAuthContent` and as
`parent`. Otherwise:

- **Installation:** the kit does not create, move or change such a package and does not pull into it
  (`REPO_FOREIGN`). Exception: into a repository package in a received namespace that abapGit holds for no
  repository it does pull; overwriting objects needs a go (`REPO_TAKEOVER`).
- **A `fioriAuthContent` package that is not yours** stops the run before any change, until the user chooses another
  one (`P_FAC`, `P_FACNAC`) or moves it (SE21).
- **Uninstall:** such a package stays. If it lies below one of your packages that should go, the uninstall deletes
  nothing (`REPO_NAMESPACE`) until the user moves it out (SE21).
- **Your repository package below a package that is not yours** is still yours: it is pulled, and an uninstall deletes
  it.

When abapGit cannot say who holds a package, an installation leaves that package alone and goes on; for a
`fioriAuthContent` package it stops. An uninstall that would remove it deletes nothing. Run again.

## Use another project (references)

If your project needs another project that ships its own installation descriptor, list it in `references`
instead of copying its repositories. The kit installs or updates it by its own run (critical step `REF_PROJECT`)
before the repositories that name it in `dependsOn`. Kit 0.4 or later.

- **The go for `REF_PROJECT` runs every step of the other project's run, its critical ones too** (e.g.
  `REPO_TAKEOVER`). Tell your users: read its test run in the result list before **Run all steps** – it can overwrite
  objects of the other project.
- **Where:** below the root package the other project is installed in, else below your user's root package. Then both
  projects need the same `rootLanguageVersion` (`ROOT_LANG`).
- **Branch:** `references[].branch` (default `main`), or `P_BRANCH` where the other project has that branch.
- **What:** only the other project's required repositories, at the
  [Fiori level](install-a-project.md#install-update-or-repair) **Developer**. Its optional repositories, role and role
  assignment need a run of the kit with its own entry repository – tell your users.
- **An optional reference** is installed only when `S_REPO` names it
  ([without the screen](install-a-project.md#s_repo-choose-the-repositories)); `dependsOn` does not select it. Make a
  reference your repositories need `"optional": false`.
- **Private repositories** (kit 0.4): if the other project is private, the token of the destination needs read access
  to it; a private project that a public one references has to be installed first. See
  [Private repositories](private-repositories.md).
- **A cycle** (A references B, B references A) is found only at run time: `REF_PROJECT` is red.
- **Uninstall:** references stay, unless the user asks for them: [Uninstall](install-a-project.md#uninstall).

## Run a class after the installation (initClass)

`repositories[].initClass` names a class of that repository's package tree, e.g. to fill sample data or
customizing after the pull. Kit 0.4 or later – older kits reject the key.

```json
{ "name": "Core", "url": "https://github.com/<owner>/<repository>", "package": "Z_MY_CORE",
  "initClass": "ZCL_MY_INIT" }
```

**The class** must implement `IF_OO_ADT_CLASSRUN` itself (not only by inheritance), be instantiable from outside
and have a constructor without mandatory parameters. The kit calls its method `main`.

**When it runs:** after the pulls of every real run that installs, updates or takes over the repository – so again
with each update. If it fails or gets no go, the next real run offers it again.

**It needs a go** (`REPO_INITCLASS`, critical). `P_INIT` switches it off for a run; `S_GO` with `REPO_INITCLASS`
runs it also when it is not needed.

Write the class so that it

- **is safe to run again;**
- **does not commit:** the kit commits after `main`. An exception rolls back the open LUW; what the class committed,
  also implicitly (RFC, `WAIT`, `SUBMIT`, a started job), stays;
- **sends no messages and opens no screen:** a `MESSAGE` of type W, E, A or X or a runtime error ends the whole run;
- **writes its result with `out->write`:** the result row and the run log keep up to 245 characters. Write no personal
  or secret data;
- **does not rely on a transport:** it runs with the installing user's authorizations and gets no request. Ship
  content that must be transported as repository objects.

Tell your users how to undo what the class does: an uninstall removes only the project's objects.

## Installation descriptor reference

JSON, keys in camelCase. Keys marked 0.4 need kit 0.4: older kits reject them. Kit 0.2 also rejects the names `AC` and
`NAC`, see [Names of the language versions](#names-of-the-language-versions).

| Key | Type | Required / default | Meaning |
| --- | --- | --- | --- |
| `schemaVersion` | number | required, `1` | Version of this format |
| `version` | string | – | Version of your project, e.g. `1.2.0`, at most 30 characters (longer values are cut). Shown in **Installed projects** next to the version on GitHub: raise it with every release, so users see that an update is available. Needs kit 0.2 |
| `rootLanguageVersion` | string | `AC` | Language version the chosen root package must have: `AC` (ABAP for Cloud Development) or `NAC` (Standard ABAP) |
| `uninstallable` | boolean | `true` | `false`: the screen offers no mode Uninstall, and a call with `P_UNINST` stops (`NO_UNINSTALL`) before anything is checked or changed. A project that references yours keeps yours when it is uninstalled with `P_UNREF` (`UNINST_REFKEPT`) |
| `repositories` | array | required, at least one | The repositories of the project. Add new ones at the end, see [More than 8 repositories](#more-than-8-repositories) |
| `repositories[].name` | string | required | Name on the screen and in `S_REPO`, at most 40 characters; `dependsOn` refers to it |
| `repositories[].url` | string | required | `https://github.com/<owner>/<repository>`, no trailing slash (a `.git` at the end is accepted and ignored) |
| `repositories[].package` | string | required | Package of the repository. Starting folder and folder logic come from the repository's `.abapgit.xml` |
| `repositories[].optional` | boolean | `false` | Optional repositories are a check box on the screen; required ones are always installed |
| `repositories[].dependsOn` | array of names | empty | Repositories or references this one needs, names exactly as in `name` (case counts). The pull order is the descriptor order, except that a repository waits for those it depends on; an uninstall goes the reverse way. Installing a repository also installs the ones it depends on, optional ones included. Uninstalling one also removes the ones that depend on it |
| `repositories[].initClass` | string | empty | 0.4. ABAP class name, at most 30 characters (case does not matter), see [Run a class after the installation](#run-a-class-after-the-installation-initclass) |
| `repositories[].description` | string | empty | Text next to the check box, after the name, "(required)" or "(optional)" and the state. The line holds 75 characters; a longer description is cut |
| `repositories[].branch` | string | `main` | 0.4. Branch the repository is installed from, e.g. `release-2025`. `P_BRANCH` of a run wins where the repository has that branch, see [`P_BRANCH`](install-a-project.md#p_branch-install-from-another-branch). See [Change the branch](#change-the-branch-in-a-new-release) |
| `references` | array | empty | 0.4. Other projects with their own installation descriptor, see [Use another project](#use-another-project-references) |
| `references[].name` | string | required | At most 40 characters; `dependsOn` of a repository may name it |
| `references[].url` | string | required | Entry repository of the other project: `https://github.com/<owner>/<repository>` |
| `references[].branch` | string | `main` | Branch the other project's descriptor is read from and the project is installed from; `P_BRANCH` wins where it has that branch |
| `references[].optional` | boolean | `false` | `false`: installed with every run. `true`: installed only when `S_REPO` names it (no check box on the screen) |
| `references[].description` | string | empty | Free text; kit 0.4 does not show it |
| `packages` | array | empty | Packages the kit creates in addition to the repository packages. Needed for a package whose language version differs from its parent, a package for some releases only (`stacks`), a top package without parent (`NONE`), or to give a repository package another parent |
| `packages[].name` | string | required | Package name. Only packages of your project alone: an uninstall deletes them with their content |
| `packages[].parent` | string | required | `ROOT` for the root package the user chooses; `NONE` for a top package without parent, e.g. a namespace package such as `/DMO/FLIGHT` (kit 0.4 – kit 0.2 reads `NONE` as a package name); or another package, e.g. a repository package or another entry of `packages`. A parent that is not your project's: [Packages that are not your project's](#packages-that-are-not-your-projects) |
| `packages[].languageVersion` | string | `AC` | `AC` or `NAC`. Not inherited from the parent: a listed package in a Standard ABAP tree needs `"NAC"` |
| `packages[].description` | string | empty | Package short text |
| `packages[].stacks` | array | empty = every release | 0.4. The releases the package is for, see [Packages for some releases only](#packages-for-some-releases-only-stacks) |
| `fioriAuthContent.AC`, `.NAC` | string | empty | Packages for Fiori and authorization content per language version. The earlier key `manualContent` is still read, but only when `fioriAuthContent` is missing |
| `templates.AC`, `.NAC` | string | empty | Template packages: new packages of that language version take software component and transport layer from them |
| `launchpad.catalogs[].id` | string | required for `apps` with a launchpad app | Technical catalog of the launchpad apps |
| `launchpad.catalogs[].titles[]` | `langu`, `title` | – | Catalog title per language, one-character SAP language key (`E`, `D`, …) |
| `launchpad.role`, `.roleDescription` | string | empty | The PFCG role of the Fiori levels **Basis** and **My user** and its description. Empty: no role. See [What the role gets](#what-the-role-gets) |
| `launchpad.businessCatalog` | string | empty | The business catalog of the Fiori levels **Basis** and **My user**. Empty: none |
| `apps`, `jobCatalogs` | array | empty | Deployment data, see [below](#deployment-data-apps-and-jobcatalogs) |

### What the kit rejects

The kit checks the file before it does anything and stops the run with a message that names the entry: invalid
JSON, an unknown key, a missing required key, a value, name or URL the table above does not allow, a cycle in
`dependsOn` or `parent`, a reference that is also a repository, or the same setting with its old and its new key.

**Not reported:** a known key in the wrong place (e.g. `stacks` on a repository) is ignored. So check the plan of
the test run.

### Names of the language versions

`AC` and `NAC`, in upper case. Kit 0.4 still reads the earlier names `abapCloud` and `standardAbap` (values and
keys) and shows the hint row `DESC_OLDNAMES`. Kit 0.2 knows only the earlier names: keep them until your users have
kit 0.4.

### More than 8 repositories

The screen shows at most 8 repositories; a later one can be chosen only with `S_REPO` (`SUBMIT`, job).
**Installed projects** tracks only the first 8, by position: keep the order and add new ones at the end. When the
first 8 are uninstalled, the project leaves the list and no longer counts as a user of its references (`P_UNREF`).

### Change the branch in a new release

When you change `repositories[].branch`, an installed repository is switched only with the go for `REPO_BRANCH`
(critical). Without it the repository is not pulled. Tell your users.

### Examples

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

A project that builds on another project and has a package for some releases only (names are examples; the repository
needs folder logic FULL):

```json
{
  "schemaVersion": 1,
  "version": "0.1.0",
  "rootLanguageVersion": "AC",
  "packages": [
    { "name": "Z_MY_DEMO_NEW", "parent": "Z_MY_DEMO", "stacks": ["2025", "2026"],
      "description": "My demo: code from ABAP Platform 2025 on" }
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

What abapGit cannot deliver is described in the installation descriptor: one `apps` entry per app, one
`jobCatalogs` entry per job catalog.

| Key | Type | Required | Meaning |
| --- | --- | --- | --- |
| `apps[].serviceBinding` | string | yes | The service binding of the app |
| `apps[].launchpadApp` | object | – | The launchpad app. An app with SU24 values only needs none |
| `…launchpadApp.catalog` | string | yes | Technical catalog; it must be listed in `launchpad.catalogs` |
| `…launchpadApp.semanticObject`, `.action` | string | yes | Semantic object and action of the launchpad app |
| `…launchpadApp.ui5AppId` | string | yes | `sap.app.id` of the app's `manifest.json` |
| `…launchpadApp.bsp` | string | yes | BSP application of the app. If it is not in the system after the pull, the app is not created (`LP_APP_WAITING`) |
| `…launchpadApp.texts[]` | `langu`, `title`, `subtitle` | `title` | Title and subtitle per language |
| `apps[].su24` | object | – | SU24 values of the service group |
| `jobCatalogs[].jobCatalog` | string | yes | The application job catalog |
| `jobCatalogs[].su24` | object | – | SU24 values of the job catalog |
| `su24.object` | string | yes | `G4BA` (service group) or `SAJC` (job catalog) |
| `su24.name` | string | yes | Name of the service group or job catalog. **A wrong name is skipped without a message** |
| `su24.authorizations[]` | `object`, `okflag`, `fields` | `object`, `okflag` | Per authorization object. `okflag` `Y`: the object and its `fields` are proposed for the role; `X`: only checked, no proposal (use it for `S_START`) |
| `…authorizations[].fields[]` | `field`, `values` | – | The proposed values per field. A field of a `Y` object without `values` stays open, and the role gets no profile, see [What the role gets](#what-the-role-gets) |

- **An entry counts** when its service binding or job catalog exists below the root package.
- **Several apps on one service binding:** one entry per app, each with the same `serviceBinding`. Put `su24` in the
  first: the kit ignores it in the later ones without a warning.
- **An app on a service binding outside the project** (e.g. an SAP demo service) counts when `launchpadApp.bsp`
  names a BSP application of the project. It gets launchpad content only; its `su24` is ignored.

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
          "fields": [ { "field": "ACTVT", "values": [ "03", "16" ] }, { "field": "ZPRCNAME", "values": [] } ] }
      ]
    }
  }
],
"jobCatalogs": [
  {
    "jobCatalog": "ZAJC_PRC_CLEANUP_JOB",
    "su24": {
      "object": "SAJC",
      "name": "ZAJC_PRC_CLEANUP_JOB",
      "authorizations": [
        { "object": "S_START", "okflag": "X" },
        { "object": "ZPRC_PROC", "okflag": "Y",
          "fields": [ { "field": "ACTVT", "values": [ "06" ] }, { "field": "ZPRCNAME", "values": [] } ] }
      ]
    }
  }
]
```

`ZPRCNAME` is empty on purpose: each customer enters its own process names in PFCG.

#### What the role gets

At the Fiori levels **Basis** and **My user** the kit creates or extends the role `launchpad.role` names: with the
business catalog (without one, the technical catalogs) and every job catalog with `su24`, with their SU24 values.

- **One role for app users and job users.** With `su24` on a clean-up job, every user of the role can also delete. To
  keep a job out of the role, leave out its `su24` and tell your users which authorizations the job needs.
- **Give every field the narrowest value that works,** never `*` only to close a field. While one field has no value,
  the kit generates no profile for the role: a new role grants nothing, an existing one keeps its old profile
  (`ROLE_OPEN`). Leave out `values` only when each customer must decide them, and tell your users to enter them in
  PFCG and generate the profile.
- **A job without authorization checks of its own** needs `su24` with `S_START` only. A job with own checks also needs
  them, as in the example above.
- **Only jobs, no app?** Set `launchpad.role` and leave out `launchpad.catalogs` and `launchpad.businessCatalog`.
