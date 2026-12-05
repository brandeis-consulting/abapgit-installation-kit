# I want to install a product

You are a developer or administrator and want to install, update or remove a product that ships an
installation descriptor – for example the [ABAP Processing Center](https://github.com/brandeis-consulting/abap-prc).
One run of the kit brings your development system to the state the product describes, whatever state it is in
now: empty, half installed, an older version, or broken by an earlier attempt.

1. **Once per system:** install the abapGit developer version and copy the installer into `$TMP` –
   [Install the kit](../README.md#install-the-kit).
2. **Start a test run** with the product's entry repository. It changes nothing and lists every step it would
   take, with its risk – [Use it](../README.md#use-it--example-abap-processing-center).
3. **Run it for real** with your transport request: "Run safe steps" or "Run all steps". The kit repeats detection
   and repair until nothing is open and ends with a verdict: green, yellow (something waits for you) or red (the
   row says why).
4. **Update or repair later:** the same run again. **Remove:** the same report in mode "Uninstall".

What it takes care of on the way: [problems the kit solves](problems-it-solves.md). Private repositories:
[Private repositories](../README.md#private-repositories). Running it in a job or from a test:
[Without dialog](../README.md#without-dialog-job-tests).
