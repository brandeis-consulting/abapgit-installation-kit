# abapGit developer version

For the basis administrator, or a developer with authorization for STRUST and SE38, once per system.

The kit needs the abapGit developer version (report `ZABAPGIT` plus the classes `ZCL_ABAPGIT_*`), not only the
standalone report `ZABAPGIT_STANDALONE`: it calls abapGit's global classes. Without them it stops with
"abapGit developer version missing" (row `ABAPGIT_ABSENT`, in an uninstall `REPO_ERROR`). Once per system, local
objects only, nothing transported:

1. **SSL (STRUST):** the system must reach `github.com`, `codeload.github.com` and `raw.githubusercontent.com`
   over HTTPS. For all three the root certificate is **ISRG Root X1** (Let's Encrypt; checked on 2026-12-28). Import
   it into **SSL client Anonymous** (`ANONYM`) and
   **SSL client Standard** (`DFAULT`), save; it is listed under
   [Let's Encrypt: certificates](https://letsencrypt.org/certificates/). Behind a proxy: maintain the proxy in
   abapGit's settings. Step by step: [SSL setup](https://docs.abapgit.org/user-guide/setup/ssl-setup.html).

   **Error `SSSLERR_PEER_CERT_UNTRUSTED`:** the root certificate is missing, or GitHub changed its issuer. Your
   browser shows the current one for each address. Import only a certificate you know: one of a public certificate
   authority (compare the fingerprint on its website) or the one of your company's proxy.
2. **Install abapGit** in this order, as described in the
   [abapGit installation](https://docs.abapgit.org/user-guide/getting-started/install.html): the standalone version
   first, with it the developer version from `https://github.com/abapGit/abapGit` into the local package
   `$ZABAPGIT`, then activate everything that stayed inactive (ADT: Activate Inactive Objects). Result: report
   `ZABAPGIT` and the classes `ZCL_ABAPGIT_*`.
3. **Update later:** [Upgrading abapGit](https://docs.abapgit.org/user-guide/getting-started/upgrade.html). If the
   pull ends with the dump `LOAD_PROGRAM_INTF_MISMATCH` (seen in background jobs), pull again and check `$ZABAPGIT`
   for inactive objects.
The standalone report can stay; the kit uses only the developer version.

**Check:** start `ZABAPGIT` and add a public GitHub repository with *New Online*: abapGit reads it without an SSL
error. Next: the [quickstart](../README.md#quickstart-install-a-project).
