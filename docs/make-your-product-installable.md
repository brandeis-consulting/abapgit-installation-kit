# I want to make my product installable

You develop a product in several abapGit repositories and want your users to install it in one run instead of
a page of instructions. Your repositories need no object of the kit: you describe the product in one JSON file,
the installation descriptor, and the kit does the rest.

1. **Split the product into repositories** below one root package, each with its own package.
2. **Write the installation descriptor** `installer/installation-descriptor.json` in the entry repository: root
   package, packages whose ABAP language version differs from their parent, repositories in installation order
   with their dependencies, packages for Fiori and authorization content – [Use it for your own
   project](../README.md#use-it-for-your-own-project) and [Installation descriptor](../README.md#installation-descriptor).
3. **Add what abapGit cannot deliver:** launchpad apps, catalogs and SU24 values of your service bindings and job
   catalogs – [Deployment data](../README.md#deployment-data-apps-and-jobcatalogs).
4. **Test it** with a test run, then a real installation and an uninstall in a trial system; the run log shows
   every step – [Run log](../README.md#run-log).
5. **Tell your users:** link to [I want to install a product](install-a-product.md) and name your entry
   repository.

Example: the descriptor of the
[ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc/blob/main/installer/installation-descriptor.json).
