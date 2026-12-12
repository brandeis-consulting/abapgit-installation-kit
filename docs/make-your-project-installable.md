# Make your project installable

You develop a project in one or more abapGit repositories and want your users to install it in one run instead of
a page of instructions. Your repositories need no object of the kit: you describe the project in one JSON file,
the [installation descriptor](#installation-descriptor-reference), and the kit does the rest.

Example: the descriptor of the
[ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc/blob/main/installer/installation-descriptor.json).

## Steps

1. **Split the project into repositories,** each with its own package. Your users choose one root package; the
   kit creates the repository packages below it (ABAP Processing Center: Core, Tools, Demos, Tests).
2. **Write the installation descriptor** `installer/installation-descriptor.json` in the entry repository, branch
   `main`: the language version the root package must have, the repositories with their dependencies, the
   packages whose language version differs from their parent, the packages for Fiori and authorization content,
   and the version of your project – see the [reference](#installation-descriptor-reference) and
   [how the kit treats your packages](#how-the-kit-treats-your-packages).
3. **Add the deployment data** for what abapGit cannot deliver – keys `apps` and `jobCatalogs`, see
   [Deployment data](#deployment-data-apps-and-jobcatalogs). The kit creates launchpad apps and SU24 values after
   the pull and deletes them on uninstall.
4. **Run the kit** with your entry repository as **Entry repository (GitHub)**. Before the descriptor is on
   `main`, pass it as JSON: `SUBMIT zaik_install_and_repair WITH p_desc = <json> ...`.
5. **Test it** with a test run, then a real installation and an uninstall in a sandbox system; the
   [run log](install-a-project.md#run-log) shows every step.
6. **Tell your users:** link to [Install a project](install-a-project.md), name your entry repository and the
   language version of the root package. Private repositories need a one-time setup per system:
   [Private repositories](private-repositories.md).

## How the kit treats your packages

- **Root package:** a precondition. Your users create it with the language version of `rootLanguageVersion` and
  enter it on the screen (`P_ALL`); for an installed project the kit proposes the root it is installed below. The
  kit never creates or changes it: a missing root (`ROOT_MISSING`), another language version (`ROOT_LANG`) or a
  local root with a request (`ROOT_LOCAL`) stops the run before anything is changed. The root is only the parent:
  the kit creates and removes only the packages the descriptor names below it.
- **No `rootPackage` key:** the descriptor names no root package. In `packages`, a package directly below the root
  has the parent `ROOT`. An older descriptor that still has `rootPackage` is read, the key is ignored with the hint
  `DESC_ROOT`; a package whose parent is that old root name is rejected – write `ROOT`.
- **Repository packages:** the kit creates them before the pull, directly below the root – or below the parent
  given in `packages`. It never lets abapGit create one: abapGit would create it without parent in software
  component `HOME`.
- **Packages with another language version:** abapGit creates every subpackage with the language version of its
  parent. List a package in `packages` only when it differs (ABAP Processing Center: the `_NAC` packages with
  Standard ABAP below ABAP Cloud); the kit creates it before the pull.
- **Parents:** a package of the descriptor found without parent is moved below its parent (`PKG_PARENT`); one
  below another package is moved only with a go (`PKG_REPARENT`, critical).
- **Software component and transport layer** of new packages come from the root package (Standard ABAP: `HOME`
  if the root's component allows ABAP Cloud only). `templates` (one package per language version) override that.
- **Fiori and authorization content** that is in no repository – launchpad catalogs and apps, service groups, SU22
  values – needs packages outside the repository packages (`fioriAuthContent`); otherwise abapGit would try to
  delete the content on every pull. The kit creates these packages below the root when the descriptor does not list
  them, and moves such content found elsewhere in the project's packages there (`FIORI_AUTH`). Objects a repository
  delivers itself (in its files) stay where abapGit puts them.
- **Without `fioriAuthContent`,** the kit stops when such content lies in a repository package (`FAC_MISSING`) and
  warns when the repositories contain service bindings.
- **Packages for one release only** (e.g. code that needs ABAP Platform 2025): list them in `packages` with
  `stacks`, e.g. `"stacks": ["2025"]`. On other releases the kit leaves them out – no package, no pull of their
  folder. A package whose name ends with `_YYYY` (e.g. `_2025`) is treated as "this release or newer" without the key.
- **Packages nothing asks for any more** (e.g. of an earlier name, empty after `FIORI_AUTH`): the kit offers to
  delete them (`PKG_OBSOLETE`, critical).
- **Object names:** no name patterns needed – the kit takes the project's object names from the file lists of the
  repositories.

## Installation descriptor reference

JSON, keys in camelCase. The kit checks the file before it does anything: an unknown key (for example a typo), a
value it does not know, a repository without name, package or GitHub URL, a `dependsOn` that names no repository,
or a package without name and parent or that is its own parent stops the run with a message that names it.

| Key | Type | Required / default | Meaning |
| --- | --- | --- | --- |
| `schemaVersion` | number | required, `1` | Version of this format. |
| `version` | string | – | Version of your project, e.g. `1.2.0`, at most 30 characters. Stored with every real installation and shown in **Installed projects** next to the version on GitHub: raise it with every release, so users see that an update is available. Needs kit 0.2 – older kits reject the key. |
| `rootLanguageVersion` | string | `AC` | Language version the chosen root package must have: `AC` (ABAP for Cloud Development) or `NAC` (Standard ABAP). |
| `uninstallable` | boolean | `true` | `false`: the screen offers no mode Uninstall, and a call with `P_UNINST` stops (`NO_UNINSTALL`) before anything is checked or changed. |
| `repositories` | array | required, at least one | The repositories of the project. |
| `repositories[].name` | string | required | Name on the screen and in `S_REPO`; `dependsOn` refers to it. |
| `repositories[].url` | string | required | `https://github.com/<owner>/<repository>`; the kit uses branch `main`, or the branch in `P_BRANCH` where the repository has it (kit 0.3). |
| `repositories[].package` | string | required | Package of the repository (abapGit starting folder `/src/`). |
| `repositories[].optional` | boolean | `false` | Optional repositories are a check box on the screen; required ones are always installed. |
| `repositories[].dependsOn` | array of names | empty | Repositories this one needs. The pull order is the descriptor order, except that a repository waits for those it depends on; an uninstall goes the reverse way. An uninstall that removes a repository also removes the ones that depend on it. |
| `repositories[].description` | string | empty | Text next to the check box. |
| `repositories[].branch` | string | `main` | Branch the repository is installed from, e.g. `ABAP-platform-2025` of an SAP sample. `P_BRANCH` still wins where the repository has that branch. Kit 0.3 or later. |
| `references` | array | empty | Other projects with their own installation descriptor (e.g. ABAP-PRC in a demo set). Each is installed or updated by its own run of the kit (critical step `REF_PROJECT`, a child run in the run log), below the root package it is installed in, else below the chosen root. An uninstall of your project never removes a reference. Kit 0.3 or later. |
| `references[].name`, `.url` | string | required | Name (`dependsOn` of a repository may name it) and the entry repository `https://github.com/<owner>/<repository>` of the other project. |
| `references[].branch`, `.optional`, `.description` | | `main`, `false`, empty | As for `repositories`; an optional reference is installed when `S_REPO` names it. |
| `packages` | array | empty | Packages the kit creates in addition to the repository packages – needed only for a package whose language version differs from its parent, or to give a repository package another parent. |
| `packages[].name` | string | required | Package name. |
| `packages[].parent` | string | required | `ROOT` for the root package the user chooses, `NONE` for a top package without parent (e.g. a namespace package such as `/DMO/FLIGHT`, kit 0.3), or another package (e.g. a repository package or another entry of `packages`). |
| `packages[].languageVersion` | string | `AC` | `AC` or `NAC`. |
| `packages[].description` | string | empty | Package short text. |
| `packages[].stacks` | array | empty = every stack | The stacks the package is for: `"2023"`, `"2025"` – the ABAP release of an on-premise **or private cloud** system (SAP S/4HANA including Private Cloud Edition, SAP BW/4HANA, ABAP Platform) – or `"CLOUD"` (SAP BTP, ABAP environment and SAP S/4HANA Cloud Public Edition: the same ABAP Cloud stack), e.g. `["2025"]`. Case does not matter; a year may also be written as a number. On a system of another release the kit does not create the package and does not pull its folder (excluded in the local abapGit settings, row `REPO_RELEASE`); content it finds there from earlier is named in a warning (`RELEASE_OBJ`) and not deleted – only a run with the go `S_GO = RELEASE_OBJ` deletes it. A `NAC` package cannot name `CLOUD`. Kit 0.3 or later. |
| `fioriAuthContent.AC`, `.NAC` | string | empty | Packages for Fiori and authorization content per language version (the earlier key `manualContent` is still read). |
| `templates.AC`, `.NAC` | string | empty | Template packages: new packages of that language version take software component and transport layer from them. |
| `launchpad.catalogs[].id` | string | – | Technical catalog of the launchpad apps. |
| `launchpad.catalogs[].titles[]` | `langu`, `title` | – | Catalog title per language (`E`, `D`, …). |
| `launchpad.role`, `.roleDescription` | string | empty | Proposal for the PFCG role of the Fiori level **Basis**. |
| `launchpad.businessCatalog` | string | empty | Proposal for the business catalog of the Fiori level **Basis**. |
| `apps`, `jobCatalogs` | array | empty | Deployment data, see below. |

**Names of the language versions (kit 0.3):** `AC` and `NAC`, in upper case. Kit 0.3 still reads the earlier
names `abapCloud` and `standardAbap` (values and keys) and shows the hint row `DESC_OLDNAMES`; kit 0.2 knows only
the earlier names and rejects `AC` / `NAC`. So rename them in your descriptor once your users have kit 0.3. An old
and a new key for the same setting (e.g. `abapCloud` and `AC` in `fioriAuthContent`) is an error.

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

### Deployment data: apps and jobCatalogs

What abapGit cannot deliver is described in the installation descriptor, one entry per object:

| Key | Object (key field) | Describes |
| --- | --- | --- |
| `apps` | Service binding (`serviceBinding`) | `launchpadApp`: `catalog`, `semanticObject`, `action`, `ui5AppId`, `bsp`, `texts` (`langu`, `title`, `subtitle`); `su24`: SU24 values of the service group |
| `jobCatalogs` | Application job catalog (`jobCatalog`) | `su24`: SU24 values of the job catalog |

`su24` has `object` (`G4BA` or `SAJC`), `name` and `authorizations` – per authorization object `object`, `okflag`
and optional `fields` (`field`, `values`). `launchpadApp` is optional (an app with SU24 values only). The catalog of
a launchpad app must be listed in `launchpad.catalogs`. An entry counts only when its service binding or job
catalog exists below the root package. Example:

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
package, and deletes it on uninstall.
