# Make your project installable

You develop a project in one or more abapGit repositories and want your users to install it in one run instead of
a page of instructions. Your repositories need no object of the kit: you describe the project in one JSON file,
the [installation descriptor](#installation-descriptor-reference), and the kit does the rest.

Example: the descriptor of the
[ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc/blob/main/installer/installation-descriptor.json).

## Steps

1. **Split the project into repositories** below one root package, each repository with its own package
   (ABAP-PRC: Tools, Core, Demos, Tests below `ZABAP_PROCESSING_CENTER_ALL`).
2. **Write the installation descriptor** `installer/installation-descriptor.json` in the entry repository, branch
   `main`: root package and its ABAP language version, the repositories in installation order, the packages whose
   language version differs from their parent, and the packages for Fiori and authorization content – see the
   [reference](#installation-descriptor-reference) and [how the kit treats your packages](#how-the-kit-treats-your-packages).
3. **Add the deployment data** for what abapGit cannot deliver to the same descriptor – keys `apps` and
   `jobCatalogs`, see [Deployment data](#deployment-data-apps-and-jobcatalogs). Example: the apps of ABAP-PRC,
   one entry per service binding with launchpad app (catalog, semantic object, action, UI5 app, BSP, tile texts
   per language) and the SU24 values of the service group, and the cleanup job catalog with its SU24 values. The
   kit creates them after the pull (once the service binding or job catalog exists below the root package) and
   deletes them on uninstall.
4. **Run the kit** with your entry repository as **Entry repository (GitHub)**. Before the descriptor is on
   `main`, you can pass it as JSON: `SUBMIT zaik_install_and_repair WITH p_desc = <json> ...`.
5. **Test it** with a test run, then a real installation and an uninstall in a trial system; the
   [run log](install-a-project.md#run-log) shows every step.
6. **Tell your users:** link to [Install a project](install-a-project.md) and name your entry repository. Private
   repositories need a one-time setup per system: [Private repositories](private-repositories.md).

## How the kit treats your packages

- **Root package:** a precondition – your users create it before the first run, with the language version of
  `rootLanguageVersion`. The kit never creates or changes it: a missing root package (`ROOT_MISSING`) or one with
  another language version (`ROOT_LANG`) stops the run with a message, and nothing is created. It is only the
  parent of the project's packages: the kit creates and removes only the packages the descriptor names below it.
  The descriptor names **no** root package: the user chooses it on the screen (`P_ALL`); a re-run, repair or
  uninstall proposes the root the project is installed below. A package of the descriptor names the root as `ROOT`.
  An older descriptor that still has `rootPackage` is read, the key is ignored with a hint (`DESC_ROOT`).
- **Repository packages:** the kit creates them before the pull, below the root package. It never lets abapGit
  create one – abapGit would create it without parent in software component `HOME`.
- **Packages with another language version:** abapGit creates every subpackage with the language version of its
  parent. List a package in `packages` only when it differs (ABAP-PRC: the `_NAC` packages with Standard ABAP
  below ABAP Cloud); the kit creates it before the pull.
- **Parents:** a package of the structure found without parent is moved below its parent (`PKG_PARENT`); one that
  hangs below another package is moved only with a go (`PKG_REPARENT`, critical).
- **Software component and transport layer** of new packages come from the root package (Standard ABAP: `HOME`
  if the root's component allows ABAP Cloud only). `templates` (one package per language version) override that.
- **Fiori and authorization content** that is in no repository – launchpad catalogs and apps, service groups, SU22
  values – needs packages outside the repository packages (`fioriAuthContent`); otherwise abapGit would try to
  delete the content on every pull. The kit moves such content found elsewhere in the packages of the descriptor there
  (`FIORI_AUTH`) – except objects a repository delivers itself (in its files), which stay where abapGit puts them and offers to delete packages that are empty and no longer needed afterwards (`PKG_OBSOLETE`,
  critical). Without the key the kit stops when such content lies in a repository package (`FAC_MISSING`) and
  warns when the repositories contain service bindings.
- **Object names:** no name patterns needed – the kit takes the project's object names from the file lists of the
  repositories.

## Installation descriptor reference

JSON, keys in camelCase. The kit checks the file before it does anything: an unknown key (for example a typo), a
value it does not know, a `dependsOn` that names no repository or a package that is its own parent stops the run
with a message that names it.

| Key | Type | Required / default | Meaning |
| --- | --- | --- | --- |
| `schemaVersion` | number | required, `1` | Version of this format. |
| `version` | string | – | Version of your project, e.g. `1.2.0` (kit 0.2 and later). The kit stores it with every real installation and shows it in **Installed projects** next to the version on GitHub – raise it with every release, so users see an update is available. Older kits reject the key. |
| `rootLanguageVersion` | string | `abapCloud` | Language version the root package must have: `abapCloud` or `standardAbap`. The user chooses the root package itself (no key for it since kit 0.2). |
| `uninstallable` | boolean | `true` | `false`: the project is not uninstalled with the kit – the screen does not offer the mode Uninstall, and a call with `P_UNINST` stops (`NO_UNINSTALL`) before anything is checked or changed. |
| `repositories` | array | required | The repositories, in installation order. |
| `repositories[].name` | string | required | Name on the screen; `dependsOn` refers to it. |
| `repositories[].url` | string | required | `https://github.com/<owner>/<repository>`; the kit always uses branch `main`. |
| `repositories[].package` | string | required | Package of the repository (abapGit starting folder `/src/`). |
| `repositories[].optional` | boolean | `false` | Optional repositories are a check box on the screen; required ones are always installed. |
| `repositories[].dependsOn` | array of names | empty | Repositories this one needs: installed before it, uninstalled after it. |
| `repositories[].description` | string | empty | Text next to the check box. |
| `packages` | array | empty | Only packages whose language version differs from their parent. |
| `packages[].name` | string | required | Package name. |
| `packages[].parent` | string | required | Parent package of the descriptor, or `ROOT` for the root package (the root is chosen at installation). |
| `packages[].languageVersion` | string | `abapCloud` | `abapCloud` or `standardAbap`. |
| `packages[].description` | string | empty | Package text. |
| `fioriAuthContent.abapCloud`, `.standardAbap` | string | empty | Packages for Fiori and authorization content per language version (earlier key `manualContent` is still read). |
| `templates.abapCloud`, `.standardAbap` | string | empty | Template packages: new packages take software component and transport layer from them. |
| `launchpad.catalogs[].id` | string | – | Technical catalog of the launchpad apps. |
| `launchpad.catalogs[].titles[]` | `langu`, `title` | – | Catalog title per language (`E`, `D`, …). |
| `launchpad.role`, `.roleDescription` | string | empty | Proposal for the PFCG role of the Fiori step **Basis**. |
| `launchpad.businessCatalog` | string | empty | Proposal for the business catalog of the Fiori step **Basis**. |
| `apps`, `jobCatalogs` | array | empty | Deployment data, see below. |

### Deployment data: apps and jobCatalogs

What abapGit cannot deliver is described in the installation descriptor, one entry per object:

| Key | Object (key field) | Describes |
| --- | --- | --- |
| `apps` | Service binding (`serviceBinding`) | `launchpadApp`: `catalog`, `semanticObject`, `action`, `ui5AppId`, `bsp`, `texts` (`langu`, `title`, `subtitle`); `su24`: SU24 values of the service group |
| `jobCatalogs` | Application job catalog (`jobCatalog`) | `su24`: SU24 values of the job catalog |

`su24` has `object` (`G4BA` or `SAJC`), `name` and `authorizations` – per authorization object `object`, `okflag`
and optional `fields` (`field`, `values`). The catalog of a launchpad app must be listed in `launchpad.catalogs`
(id and titles per language). An entry counts only when its service binding or job catalog exists below the root
package. Example:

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
          "fields": [ { "field": "ACTVT", "values": [ "03", "16" ] }, { "field": "ZPRCNAME" } ] }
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
