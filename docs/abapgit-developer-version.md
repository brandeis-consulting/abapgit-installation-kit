# abapGit developer version

For the basis administrator, or a developer with authorization for STRUST and SE38, once per system.

The kit needs the abapGit developer version (report `ZABAPGIT` plus the classes `ZCL_ABAPGIT_*`), not only the
standalone report `ZABAPGIT_STANDALONE`: it calls abapGit's global classes. Without them it stops with
"abapGit developer version missing" (row `ABAPGIT_ABSENT`, in an uninstall `REPO_ERROR`). Once per system, local objects only, nothing transported:

1. **SSL (STRUST):** the system must reach `github.com`, `codeload.github.com` and `raw.githubusercontent.com`
   over HTTPS. Import the root certificate of their chain (shown in the browser) into **SSL client Anonymous**
   (`ANONYM`) and **SSL client Standard** (`DFAULT`), save. Behind a proxy: maintain it in abapGit's settings.
2. **Standalone version:** SE38 – create report `ZABAPGIT_STANDALONE` in `$TMP`, paste
   [`zabapgit_standalone.prog.abap`](https://raw.githubusercontent.com/abapGit/build/main/zabapgit_standalone.prog.abap),
   activate.
3. **Developer version:** run `ZABAPGIT_STANDALONE` – *New Online* – URL `https://github.com/abapGit/abapGit`,
   new local package `$ZABAPGIT`, branch `main` – *Create Online Repo*, then *Pull*. Activate everything that stays
   inactive (ADT: Activate Inactive Objects). Result: report `ZABAPGIT` and the classes in `$ZABAPGIT`.
4. **Update later:** run `ZABAPGIT` (or the standalone version), open the repository `$ZABAPGIT`, *Pull*.
5. **The kit:** with `ZABAPGIT` the same way – *New Online*, URL
   `https://github.com/brandeis-consulting/abapgit-installation-kit`, new local package `$ZAIK`, branch `main`,
   *Create Online Repo*, *Pull* ([quickstart](../README.md#quickstart-install-a-project)).

The standalone report can stay; the kit uses only the developer version. Details:
[abapGit installation](https://docs.abapgit.org/user-guide/getting-started/install.html).

**Check:** start `ZAIK_INSTALL_AND_REPAIR`, press **Load** for a project and run its test run: no message
"abapGit developer version missing" and no row `ABAPGIT_ABSENT`.
