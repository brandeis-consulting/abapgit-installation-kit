# Make your project installable

You develop a project in one or more abapGit repositories and want your users to install it in one run instead of
a page of instructions. Your repositories need no object of the kit: you describe the project in one JSON file,
the [installation descriptor](#installation-descriptor), and the kit does the rest.

Example: the descriptor of the
[ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc/blob/main/installer/installation-descriptor.json).

## Steps

1. **Split the project into repositories** below one root package, each repository with its own package
   (ABAP-PRC: Tools, Core, Demos, Tests below `ZABAP_PROCESSING_CENTER_ALL`).
2. **Write the installation descriptor** `installer/installation-descriptor.json` in the entry repository, branch
   `main` – see [Installation descriptor](#installation-descriptor) and the
   [ABAP-PRC descriptor](https://github.com/brandeis-consulting/abap-prc/blob/main/installer/installation-descriptor.json):
   - `rootPackage` and `rootLanguageVersion` (`abapCloud`, the default, or `standardAbap`): create the root package
     with this language version before the first run (`ROOT_MISSING`, `ROOT_LANG`); the kit creates the package of every repository and the packages for Fiori and authorization content below
     it. `packages` (parent and `languageVersion` `abapCloud` / `standardAbap`) lists only packages whose ABAP
     language version differs from their parent – abapGit would create them with the parent's version (ABAP-PRC:
     the `_NAC` packages with Standard ABAP below ABAP Cloud). The kit creates them before the pull; it never lets
     abapGit create a repository package (abapGit would create it without parent in component `HOME`). A package
     of the structure found without parent is moved below its parent (`PKG_PARENT`; `PKG_REPARENT`, critical,
     when it hangs below another one). New packages take software
     component and transport layer from the root package (Standard ABAP: `HOME` if the root's component allows
     ABAP Cloud only). Optional `templates` (one package per language version) override that.
   - `fioriAuthContent` (`abapCloud`, `standardAbap`): packages for the Fiori and authorization content that is
     in no repository – launchpad catalogs and apps, service groups, SU22 values. They must lie outside the
     repository packages, otherwise abapGit would try to delete the content on every pull. The kit moves such
     content found elsewhere in the root tree there (`FIORI_AUTH`) and offers to delete packages that are empty
     and no longer needed afterwards (`PKG_OBSOLETE`, critical). The earlier key `manualContent` is still read.
     Without this key the kit stops when such content lies in a repository package (`FAC_MISSING`: the next pull
     would try to delete it and fail) and warns when the repositories contain service bindings.
   - `repositories` in installation order with `optional` and `dependsOn`; `launchpad` catalogs (and optionally
     role and business catalog for the Basis steps). No name patterns: the kit takes the project's object
     names from the file lists of the repositories.
3. **Add the deployment data** for what abapGit cannot deliver to the same descriptor – keys `apps` and
   `jobCatalogs`, see [Deployment data](#deployment-data-apps-and-jobcatalogs). Example: the apps of ABAP-PRC,
   one entry per service binding with launchpad app (catalog, semantic object, action, UI5 app, BSP, tile texts
   per language) and the SU24 values of the service group, and the cleanup job catalog with its SU24 values. The
   kit creates them after the pull (once the service binding or job catalog exists below the root package) and
5. **Test it** with a test run, then a real installation and an uninstall in a trial system; the
   [run log](install-a-project.md#run-log) shows every step.
6. **Tell your users:** link to [Install a project](install-a-project.md) and name your entry repository. Private
   repositories need a one-time setup per system: [Private repositories](private-repositories.md).

## Installation descriptor

A file `installer/installation-descriptor.json` in the project's entry repository (branch `main`): root package,
packages for Fiori and authorization content, package structure with the ABAP language version of every package, repositories in
installation order (required or optional), launchpad catalogs, optional template packages, and the deployment data
of apps and job catalogs (`apps`, `jobCatalogs`). Packages that are
repository packages or packages for Fiori and authorization content need not be listed; `packages` is only needed for a package
with another ABAP language version than its parent (abapGit creates subpackages with the parent's version).
Example:
[ABAP-PRC](https://github.com/brandeis-consulting/abap-prc/blob/main/installer/installation-descriptor.json).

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
