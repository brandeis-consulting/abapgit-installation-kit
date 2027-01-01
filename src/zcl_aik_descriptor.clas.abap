"! Installation descriptor (installer/installation-descriptor.json of the entry repository): the
"! contract with the project - the kit itself contains no project-specific values. Part of the
"! abapGit Installation Kit (report ZAIK_INSTALL_AND_REPAIR)
CLASS zcl_aik_descriptor DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    " a value per ABAP language version: keys AC / NAC, the old keys abapCloud /
    " standardAbap are still read (deprecated); after READ the values are in ABAP_CLOUD / STANDARD_ABAP
    TYPES: BEGIN OF ty_pair,
             ac            TYPE string,
             nac           TYPE string,
             abap_cloud    TYPE string,
             standard_abap TYPE string,
           END OF ty_pair,
           BEGIN OF ty_package,
             name             TYPE string,
             parent           TYPE string,    " ROOT = root package, NONE = top package without parent
             language_version TYPE string,    " AC / NAC (old: abapCloud / standardAbap)
             description      TYPE string,
             " years of the ABAP Platform releases the package is for, e.g. 2025; empty = every
             " release. Not listed: not created, its folders not pulled
             stacks           TYPE string_table,
           END OF ty_package,
           BEGIN OF ty_repository,
             name        TYPE string,
             url         TYPE string,
             package     TYPE string,
             optional    TYPE abap_bool,
             depends_on  TYPE string_table,
             description TYPE string,
             " branch of the repository, e.g. ABAP-platform-2025 for SAP samples; empty = main.
             " P_BRANCH still wins where the repository has that branch
             branch      TYPE string,
             " class of the repository the kit runs after its pull (IF_OO_ADT_CLASSRUN, runnable with F9):
             " translations, test data - what it does is the repository's business. Empty = none
             init_class  TYPE string,
             " years of the ABAP Platform releases the repository is for, as in packages; empty = every
             " release. Not listed: left out after reading, neither pulled nor uninstalled (GS_OTHER)
             stacks      TYPE string_table,
           END OF ty_repository,
           " another project with its own installation descriptor (a cross association):
           " installed by its own run of the kit, never uninstalled with this project
           BEGIN OF ty_reference,
             name        TYPE string,
             url         TYPE string,    " entry repository of the other project
             branch      TYPE string,    " empty = main (P_BRANCH wins where it exists)
             optional    TYPE abap_bool,
             description TYPE string,
           END OF ty_reference,
           BEGIN OF ty_title,
             langu    TYPE string,
             title    TYPE string,
             subtitle TYPE string,
           END OF ty_title,
           BEGIN OF ty_catalog,
             id     TYPE string,
             titles TYPE STANDARD TABLE OF ty_title WITH EMPTY KEY,
           END OF ty_catalog,
           BEGIN OF ty_launchpad,
             catalogs         TYPE STANDARD TABLE OF ty_catalog WITH EMPTY KEY,
             role             TYPE string,
             role_description TYPE string,
             business_catalog TYPE string,
           END OF ty_launchpad,
           " deployment data of an app or job catalog (keys apps / jobCatalogs): launchpad app and
           " SU24 default values - what abapGit cannot deliver
           BEGIN OF ty_launchpad_app,
             catalog         TYPE string,
             semantic_object TYPE string,
             action          TYPE string,
             ui5_app_id      TYPE string,
             bsp             TYPE string,
             texts           TYPE STANDARD TABLE OF ty_title WITH EMPTY KEY,
           END OF ty_launchpad_app,
           BEGIN OF ty_field,
             field  TYPE string,
             values TYPE string_table,
           END OF ty_field,
           BEGIN OF ty_authorization,
             object TYPE string,
             okflag TYPE string,
             fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY,
           END OF ty_authorization,
           BEGIN OF ty_su24,
             object         TYPE string,    " G4BA (service group) or SAJC (job catalog)
             name           TYPE string,
             authorizations TYPE STANDARD TABLE OF ty_authorization WITH EMPTY KEY,
           END OF ty_su24,
           BEGIN OF ty_app,
             service_binding TYPE string,
             launchpad_app   TYPE ty_launchpad_app,
             su24            TYPE ty_su24,
             stacks          TYPE string_table,    " as in repositories
           END OF ty_app,
           BEGIN OF ty_job_catalog,
             job_catalog TYPE string,
             su24        TYPE ty_su24,
           END OF ty_job_catalog,
           BEGIN OF ty_descriptor,
             schema_version      TYPE i,
             version             TYPE string,    " optional: the project's version, shown in "Installed projects"
             root_package        TYPE string,
             root_language_version TYPE string,  " AC (default) / NAC (old: abapCloud / standardAbap)
             uninstallable       TYPE abap_bool, " false: the kit offers no uninstall (key missing: true)
             templates           TYPE ty_pair,
             fiori_auth_content  TYPE ty_pair,   " packages for Fiori and authorization content
             manual_content      TYPE ty_pair,   " earlier name of fioriAuthContent (still read)
             packages            TYPE STANDARD TABLE OF ty_package WITH EMPTY KEY,
             repositories        TYPE STANDARD TABLE OF ty_repository WITH EMPTY KEY,
             references          TYPE STANDARD TABLE OF ty_reference WITH EMPTY KEY,
             launchpad           TYPE ty_launchpad,
             apps                TYPE STANDARD TABLE OF ty_app WITH EMPTY KEY,
             job_catalogs        TYPE STANDARD TABLE OF ty_job_catalog WITH EMPTY KEY,
           END OF ty_descriptor.

    CLASS-DATA gs        TYPE ty_descriptor READ-ONLY.
    "! Repositories and apps of the descriptor that are for other releases only (key stacks): not in GS
    CLASS-DATA gs_other  TYPE ty_descriptor READ-ONLY.
    CLASS-DATA gv_error  TYPE string READ-ONLY.
    CLASS-DATA gv_source TYPE string READ-ONLY.   " raw URL or P_DESC
    "! Descriptor read with uninstallable false
    CLASS-DATA gv_no_uninstall TYPE abap_bool READ-ONLY.
    "! Old names the descriptor still uses (abapCloud / standardAbap): a hint, not an error
    CLASS-DATA gv_old_names TYPE string READ-ONLY.

    "! Reads and checks the descriptor: JSON from I_JSON, else via HTTPS from the repository I_URL
    "! I_BRANCH: the branch of the entry repository (P_BRANCH), default main
    CLASS-METHODS load IMPORTING i_url    TYPE csequence
                                 i_json   TYPE string
                                 i_branch TYPE string DEFAULT `main`
                       RETURNING VALUE(r) TYPE abap_bool.
    "! Reads and checks a descriptor like LOAD, without changing GS (e.g. the kit's own descriptor)
    CLASS-METHODS read IMPORTING i_url    TYPE csequence
                                 i_json   TYPE string
                                 i_branch TYPE string DEFAULT `main`
                       EXPORTING es          TYPE ty_descriptor
                                 es_other    TYPE ty_descriptor
                                 e_error     TYPE string
                                 e_source    TYPE string
                                 e_old_names TYPE string.
    "! Language version of the descriptor (AC, NAC, old abapCloud, standardAbap; any case) as AC or
    "! NAC; empty when it is none of them. E_OLD: it was an old name
    CLASS-METHODS language_version IMPORTING i_value  TYPE csequence
                                   EXPORTING e_old    TYPE abap_bool
                                   RETURNING VALUE(r) TYPE string.
    "! https://github.com/owner/repo -> raw URL of installer/installation-descriptor.json (branch
    "! I_BRANCH, default main); a URL ending with .json is taken as it is
    CLASS-METHODS raw_url IMPORTING i_url    TYPE csequence
                                    i_branch TYPE string DEFAULT `main`
                          RETURNING VALUE(r) TYPE string.
    "! Checks the descriptor beyond the JSON syntax: unknown keys (typos), values, references, cycles
    CLASS-METHODS validate IMPORTING i_json TYPE string is_desc TYPE ty_descriptor RETURNING VALUE(r) TYPE string.
    "! Year of the ABAP Platform release of this system (2023, 2025, ...), empty when unknown
    CLASS-METHODS system_year RETURNING VALUE(r) TYPE string.
    "! A stacks list names this year; an empty list names every release
    CLASS-METHODS is_for IMPORTING it_stacks TYPE string_table i_year TYPE csequence RETURNING VALUE(r) TYPE abap_bool.
    "! Two stacks lists have no release in common (an empty list has every release)
    CLASS-METHODS exclude_each_other IMPORTING it_one TYPE string_table it_two TYPE string_table RETURNING VALUE(r) TYPE abap_bool.
    "! Takes the repositories and apps for other releases than I_YEAR out of CS (key stacks), with the packages
    "! that belong to them. Returns the error when the rest does not fit together. No year: nothing is taken out
    CLASS-METHODS for_release IMPORTING i_year TYPE csequence
                              EXPORTING es_other TYPE ty_descriptor
                              CHANGING  cs TYPE ty_descriptor
                              RETURNING VALUE(r) TYPE string.
    "! dependsOn cycle between repositories, empty = none
    CLASS-METHODS cycle_of IMPORTING is_desc TYPE ty_descriptor RETURNING VALUE(r) TYPE string.
    "! A value in stacks that is neither a year of a release nor CLOUD, empty = all are right
    CLASS-METHODS wrong_stack IMPORTING it_stacks TYPE string_table RETURNING VALUE(r) TYPE string.
    "! Rules for stacks on repositories and apps: schemaVersion, values, entries that stand twice
    CLASS-METHODS validate_stacks IMPORTING is_desc TYPE ty_descriptor RETURNING VALUE(r) TYPE string.
    "! All JSON keys the descriptor type knows, in camelCase (derived from TY_DESCRIPTOR via RTTI)
    CLASS-METHODS known_keys IMPORTING io_type TYPE REF TO cl_abap_typedescr CHANGING ct_keys TYPE string_table.
    "! A top-level boolean key of the JSON: `true`, `false`, empty (key missing) or `invalid` (no boolean)
    CLASS-METHODS json_bool IMPORTING i_json TYPE string i_key TYPE string RETURNING VALUE(r) TYPE string.
    "! AC (old abapCloud) -> '5', NAC (old standardAbap) -> ' ' (TDEVC-PACKAGE_KIND)
    CLASS-METHODS package_kind IMPORTING i_language_version TYPE csequence RETURNING VALUE(r) TYPE char1.
    "! A text file via HTTPS (descriptor, source of the app deployer)
    CLASS-METHODS fetch IMPORTING i_url     TYPE string
                                  i_what    TYPE string DEFAULT `Installation descriptor`
                                  i_timeout TYPE i DEFAULT 0    " seconds, 0 = the system default
                        EXPORTING e_json  TYPE string
                                  e_error TYPE string.
    "! A file of the repository (default installer/) via the abapGit API (when HTTPS to
    "! raw.githubusercontent.com is not possible)
    CLASS-METHODS fetch_abapgit IMPORTING i_repo   TYPE string
                                          i_branch TYPE string DEFAULT `main`
                                          i_path   TYPE string DEFAULT `/installer/`
                                          i_file   TYPE string DEFAULT `installation-descriptor.json`
                                EXPORTING e_json   TYPE string
                                          e_error  TYPE string.
    "! Parts of https://raw.githubusercontent.com/<owner>/<repository>/<branch>/<path>/<file>: repository
    "! URL, branch, folder (/path/) and file name - false for any other URL
    CLASS-METHODS split_raw_url IMPORTING i_url       TYPE string
                                EXPORTING e_repo      TYPE string
                                          e_branch    TYPE string
                                          e_path      TYPE string
                                          e_file      TYPE string
                                RETURNING VALUE(r)    TYPE abap_bool.
    TYPES: BEGIN OF ty_git_file,
             path     TYPE string,
             filename TYPE string,
             data     TYPE xstring,
           END OF ty_git_file,
           tt_git_file TYPE STANDARD TABLE OF ty_git_file WITH EMPTY KEY.
    "! All files of a branch via the abapGit API (reads only, changes nothing)
    CLASS-METHODS fetch_abapgit_files IMPORTING i_repo   TYPE string
                                                i_branch TYPE string DEFAULT `main`
                                      EXPORTING et_files TYPE tt_git_file
                                                e_error  TYPE string.
ENDCLASS.


CLASS zcl_aik_descriptor IMPLEMENTATION.

  METHOD load.
    " the descriptor of the project: kept in GS for the whole run
    read( EXPORTING i_url = i_url i_json = i_json i_branch = i_branch
          IMPORTING es = gs es_other = gs_other e_error = gv_error e_source = gv_source e_old_names = gv_old_names ).
    gv_no_uninstall = xsdbool( gv_error IS INITIAL AND gs-uninstallable = abap_false ).
    r = xsdbool( gv_error IS INITIAL ).
  ENDMETHOD.


  METHOD read.
    CLEAR: es, es_other, e_error, e_source, e_old_names.
    DATA(lv_json) = i_json.
    IF lv_json IS INITIAL AND i_url IS INITIAL.
      e_error = `Enter the URL of the project's entry repository (P_URL, e.g. https://github.com/<owner>/<repository>)`.
      RETURN.
    ENDIF.
    IF lv_json IS INITIAL.
      e_source = raw_url( i_url = i_url i_branch = i_branch ).
      IF e_source IS INITIAL.
        e_error = |Repository URL '{ i_url }' is not a GitHub repository (https://github.com/<owner>/<repository>)|.
        RETURN.
      ENDIF.
      GET TIME STAMP FIELD DATA(lv_now).
      fetch( EXPORTING i_url = |{ e_source }{ COND string( WHEN e_source CS '?' THEN `&` ELSE `?` ) }t={ lv_now }|
             IMPORTING e_json = lv_json e_error = e_error ).
      " not readable (e.g. the SSL setup does not trust raw.githubusercontent.com): through abapGit,
      " which reads the repository from github.com like for every pull
      " A raw file URL (P_URL ending .json) is read through abapGit from its repository, branch
      " and folder
      DATA lv_git_error TYPE string.
      DATA(lv_raw_repo) = ``.
      DATA(lv_raw_branch) = ``.
      DATA(lv_raw_path) = ``.
      DATA(lv_raw_file) = ``.
      DATA(lv_is_raw) = abap_false.
      IF e_error IS NOT INITIAL AND to_lower( condense( CONV string( i_url ) ) ) CP '*.json'.
        split_raw_url( EXPORTING i_url    = CONV #( i_url )
                       IMPORTING e_repo   = lv_raw_repo
                                 e_branch = lv_raw_branch
                                 e_path   = lv_raw_path
                                 e_file   = lv_raw_file
                       RECEIVING r        = lv_is_raw ).
      ENDIF.
      IF e_error IS NOT INITIAL AND to_lower( condense( CONV string( i_url ) ) ) NP '*.json'.
        fetch_abapgit( EXPORTING i_repo   = condense( CONV string( i_url ) )
                                 i_branch = i_branch
                       IMPORTING e_json   = lv_json
                                 e_error  = lv_git_error ).
        lv_raw_repo = |{ condense( CONV string( i_url ) ) } (abapGit, branch { i_branch })|.
      ELSEIF lv_is_raw = abap_true.
        fetch_abapgit( EXPORTING i_repo   = lv_raw_repo
                                 i_branch = lv_raw_branch
                                 i_path   = lv_raw_path
                                 i_file   = lv_raw_file
                       IMPORTING e_json   = lv_json
                                 e_error  = lv_git_error ).
        lv_raw_repo = |{ lv_raw_repo } (abapGit, branch { lv_raw_branch }, { lv_raw_path }{ lv_raw_file })|.
      ENDIF.
      IF e_error IS NOT INITIAL AND lv_raw_repo IS NOT INITIAL.
        IF lv_git_error IS INITIAL.
          CLEAR e_error.
          e_source = lv_raw_repo.
        ELSE.
          " the abapGit reason first: the HTTPS text is long and a finding keeps 255 characters
          e_error = |Installation descriptor via abapGit not read: { lv_git_error } / via HTTPS: { e_error }|.
        ENDIF.
      ENDIF.
      IF e_error IS NOT INITIAL.
        RETURN.
      ENDIF.
    ELSE.
      e_source = `P_DESC (JSON)`.
    ENDIF.
    " the keys AC / NAC (upper case) map to the fields AC / NAC - the camelCase mapping of the
    " JSON parser and of the key check (KNOWN_KEYS) knows them in lower case
    lv_json = replace( val = lv_json pcre = `"AC"(\s*):` with = `"ac"$1:` occ = 0 ).
    lv_json = replace( val = lv_json pcre = `"NAC"(\s*):` with = `"nac"$1:` occ = 0 ).
    " a year in stacks written as a JSON number (2023 instead of "2023") counts as the year
    DO 20 TIMES.
      DATA(lv_quoted) = replace( val  = lv_json
                                 pcre = `("stacks"\s*:\s*\[(?:[^\]]*?,)?\s*)(\d{4})(\s*[,\]])`
                                 with = `$1"$2"$3` ).
      IF lv_quoted = lv_json.
        EXIT.
      ENDIF.
      lv_json = lv_quoted.
    ENDDO.
    TRY.
        /ui2/cl_json=>deserialize( EXPORTING json        = lv_json
                                             pretty_name = /ui2/cl_json=>pretty_mode-camel_case
                                   CHANGING  data        = es ).
      CATCH cx_root INTO DATA(lx_json).
        e_error = |Installation descriptor { e_source } is no valid JSON: { lx_json->get_text( ) }|.
        RETURN.
    ENDTRY.
    " uninstallable: a missing key means true - the JSON parser cannot tell missing from false
    DATA(lv_uninstallable) = json_bool( i_json = lv_json i_key = `uninstallable` ).
    es-uninstallable = xsdbool( lv_uninstallable <> `false` ).
    " 2: like 1, with stacks on repositories and apps - an older kit would ignore the key and install every variant
    IF es-schema_version <> 1 AND es-schema_version <> 2.
      e_error = |Installation descriptor { e_source }: schemaVersion { es-schema_version } not supported (expected 1 or 2)|.
    ELSEIF es-repositories IS INITIAL.
      " rootPackage: no longer part of the contract - the user chooses the root; an old
      " descriptor that still names it is read, the key is ignored (the kit shows a hint)
      e_error = |Installation descriptor { e_source }: repositories missing|.
    ELSEIF es-root_language_version IS NOT INITIAL AND language_version( es-root_language_version ) IS INITIAL.
      e_error = |Installation descriptor { e_source }: rootLanguageVersion '{ es-root_language_version }' - | &&
                 |expected AC or NAC|.
    ELSEIF lv_uninstallable = `invalid`.
      e_error = |Installation descriptor { e_source }: uninstallable - expected true or false (without quotes)|.
    ENDIF.
    " the root package's ABAP language version comes from the descriptor; without the key: ABAP Cloud
    IF es-root_language_version IS INITIAL.
      es-root_language_version = `AC`.
    ENDIF.
    IF e_error IS NOT INITIAL.
      CLEAR es.
      RETURN.
    ENDIF.
    " compatibility: old and new names are read, the old ones are named in a hint. The same
    " setting under an old and a new key is an error (which one counts would be a guess)
    DATA lt_old TYPE string_table.
    DATA(lt_pairs) = VALUE string_table( ( `templates` ) ( `fioriAuthContent` ) ( `manualContent` ) ).
    LOOP AT lt_pairs INTO DATA(lv_pair_key).
      ASSIGN COMPONENT SWITCH string( lv_pair_key WHEN `templates` THEN `TEMPLATES`
                                                  WHEN `fioriAuthContent` THEN `FIORI_AUTH_CONTENT`
                                                  ELSE `MANUAL_CONTENT` ) OF STRUCTURE es TO FIELD-SYMBOL(<ls_pair>).
      ASSIGN COMPONENT `AC` OF STRUCTURE <ls_pair> TO FIELD-SYMBOL(<lv_ac>).
      ASSIGN COMPONENT `NAC` OF STRUCTURE <ls_pair> TO FIELD-SYMBOL(<lv_nac>).
      ASSIGN COMPONENT `ABAP_CLOUD` OF STRUCTURE <ls_pair> TO FIELD-SYMBOL(<lv_cloud>).
      ASSIGN COMPONENT `STANDARD_ABAP` OF STRUCTURE <ls_pair> TO FIELD-SYMBOL(<lv_std>).
      IF ( <lv_ac> IS NOT INITIAL AND <lv_cloud> IS NOT INITIAL ) OR ( <lv_nac> IS NOT INITIAL AND <lv_std> IS NOT INITIAL ).
        e_error = |Installation descriptor { e_source }: { lv_pair_key } names the same setting twice | &&
                  |(abapCloud and AC, or standardAbap and NAC) - keep only AC / NAC|.
        CLEAR es.
        RETURN.
      ENDIF.
      IF <lv_cloud> IS NOT INITIAL OR <lv_std> IS NOT INITIAL.
        APPEND |{ lv_pair_key }.abapCloud/standardAbap| TO lt_old.
      ENDIF.
      IF <lv_ac> IS NOT INITIAL.
        <lv_cloud> = <lv_ac>.
      ENDIF.
      IF <lv_nac> IS NOT INITIAL.
        <lv_std> = <lv_nac>.
      ENDIF.
      CLEAR: <lv_ac>, <lv_nac>.
    ENDLOOP.
    DATA lv_old_value TYPE abap_bool.
    es-root_language_version = language_version( EXPORTING i_value = es-root_language_version IMPORTING e_old = lv_old_value ).
    IF lv_old_value = abap_true.
      APPEND `rootLanguageVersion` TO lt_old.
    ENDIF.
    LOOP AT es-packages ASSIGNING FIELD-SYMBOL(<ls_lv_package>) WHERE language_version IS NOT INITIAL.
      DATA(lv_value) = language_version( EXPORTING i_value = <ls_lv_package>-language_version IMPORTING e_old = lv_old_value ).
      CHECK lv_value IS NOT INITIAL.   " VALIDATE names the wrong value
      <ls_lv_package>-language_version = lv_value.
      IF lv_old_value = abap_true AND NOT line_exists( lt_old[ table_line = `packages[].languageVersion` ] ).
        APPEND `packages[].languageVersion` TO lt_old.
      ENDIF.
    ENDLOOP.
    e_old_names = concat_lines_of( table = lt_old sep = `, ` ).
    " package names in upper case, as in TDEVC
    es-root_package = to_upper( condense( es-root_package ) ).
    es-templates-abap_cloud         = to_upper( condense( es-templates-abap_cloud ) ).
    es-templates-standard_abap      = to_upper( condense( es-templates-standard_abap ) ).
    IF es-fiori_auth_content IS INITIAL.
      es-fiori_auth_content = es-manual_content.   " descriptors written before the rename
    ENDIF.
    CLEAR es-manual_content.
    es-fiori_auth_content-abap_cloud    = to_upper( condense( es-fiori_auth_content-abap_cloud ) ).
    es-fiori_auth_content-standard_abap = to_upper( condense( es-fiori_auth_content-standard_abap ) ).
    LOOP AT es-packages ASSIGNING FIELD-SYMBOL(<ls_package>).
      <ls_package>-name   = to_upper( condense( <ls_package>-name ) ).
      <ls_package>-parent = to_upper( condense( <ls_package>-parent ) ).
    ENDLOOP.
    LOOP AT es-repositories ASSIGNING FIELD-SYMBOL(<ls_repo>).
      <ls_repo>-package = to_upper( condense( <ls_repo>-package ) ).
    ENDLOOP.
    LOOP AT es-apps ASSIGNING FIELD-SYMBOL(<ls_app>).
      <ls_app>-service_binding = to_upper( condense( <ls_app>-service_binding ) ).
    ENDLOOP.
    LOOP AT es-job_catalogs ASSIGNING FIELD-SYMBOL(<ls_job>).
      <ls_job>-job_catalog = to_upper( condense( <ls_job>-job_catalog ) ).
    ENDLOOP.
    DATA(lv_invalid) = validate( i_json = lv_json is_desc = es ).
    IF lv_invalid IS INITIAL.
      " the whole descriptor is right: from here on only what is for the release of this system
      lv_invalid = for_release( EXPORTING i_year = system_year( ) IMPORTING es_other = es_other CHANGING cs = es ).
    ENDIF.
    IF lv_invalid IS NOT INITIAL.
      e_error = |Installation descriptor { e_source }: { lv_invalid }|.
      CLEAR: es, es_other.
      RETURN.
    ENDIF.
  ENDMETHOD.


  METHOD system_year.
    SELECT SINGLE release FROM cvers WHERE component = 'SAP_BASIS' INTO @DATA(lv_release).
    CHECK lv_release CO '0123456789 ' AND lv_release IS NOT INITIAL.
    DATA(lv_year) = 2019.
    WHILE lv_year < 2100.
      lv_year += 1.
      IF zcl_aik_abapgit=>release_of_year( |{ lv_year }| ) = CONV i( lv_release ).
        r = |{ lv_year }|.
        RETURN.
      ENDIF.
    ENDWHILE.
  ENDMETHOD.


  METHOD is_for.
    r = xsdbool( it_stacks IS INITIAL ).
    LOOP AT it_stacks INTO DATA(lv_stack).
      IF condense( lv_stack ) = condense( CONV string( i_year ) ).
        r = abap_true.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD exclude_each_other.
    r = xsdbool( it_one IS NOT INITIAL AND it_two IS NOT INITIAL ).
    LOOP AT it_one INTO DATA(lv_one).
      LOOP AT it_two INTO DATA(lv_two).
        IF to_upper( condense( lv_one ) ) = to_upper( condense( lv_two ) ).
          r = abap_false.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD for_release.
    CLEAR es_other.
    IF i_year IS NOT INITIAL.
      LOOP AT cs-repositories INTO DATA(ls_repo).
        IF is_for( it_stacks = ls_repo-stacks i_year = i_year ) = abap_false.
          APPEND ls_repo TO es_other-repositories.
          DELETE cs-repositories.
        ENDIF.
      ENDLOOP.
      LOOP AT cs-apps INTO DATA(ls_app).
        IF is_for( it_stacks = ls_app-stacks i_year = i_year ) = abap_false.
          APPEND ls_app TO es_other-apps.
          DELETE cs-apps.
        ENDIF.
      ENDLOOP.
    ENDIF.
    IF cs-repositories IS INITIAL.
      r = |no repository is for the release of this system ({ i_year }), see key stacks|.
      RETURN.
    ENDIF.
    LOOP AT cs-repositories INTO ls_repo.
      " both variants of a repository are left: only on a release the kit does not know
      DATA(lv_same) = 0.
      LOOP AT cs-repositories INTO DATA(ls_twin) WHERE stacks IS NOT INITIAL.
        IF to_upper( condense( ls_twin-name ) ) = to_upper( condense( ls_repo-name ) ) OR ls_twin-package = ls_repo-package.
          lv_same += 1.
        ENDIF.
      ENDLOOP.
      IF lv_same > 1.
        r = |repository { ls_repo-name } stands there once per release (stacks), but the kit does not know the release of this system|.
        RETURN.
      ENDIF.
      " what it needs has to be there on this release
      LOOP AT ls_repo-depends_on INTO DATA(lv_need).
        CHECK NOT line_exists( cs-repositories[ name = lv_need ] ) AND NOT line_exists( cs-references[ name = lv_need ] ).
        DATA(lt_need) = VALUE string_table( ).
        LOOP AT es_other-repositories INTO DATA(ls_need) WHERE name = lv_need.
          APPEND LINES OF ls_need-stacks TO lt_need.
        ENDLOOP.
        r = |repository { ls_repo-name }: dependsOn '{ lv_need }' is for { concat_lines_of( table = lt_need sep = `, ` ) } only | &&
            |(stacks), this system is { i_year }|.
        RETURN.
      ENDLOOP.
    ENDLOOP.
    LOOP AT cs-apps INTO ls_app WHERE stacks IS NOT INITIAL.
      LOOP AT cs-apps TRANSPORTING NO FIELDS FROM sy-tabix + 1
           WHERE service_binding = ls_app-service_binding AND stacks IS NOT INITIAL
             AND launchpad_app-semantic_object = ls_app-launchpad_app-semantic_object
             AND launchpad_app-action = ls_app-launchpad_app-action.
        r = |app { ls_app-service_binding } stands there once per release (stacks), but the kit does not know the release of this system|.
        RETURN.
      ENDLOOP.
    ENDLOOP.
    r = cycle_of( cs ).
    IF r IS NOT INITIAL.
      RETURN.
    ENDIF.
    " packages[] of a repository that was taken out, and everything below them: not created and not deleted
    DATA lt_out TYPE string_table.
    LOOP AT es_other-repositories INTO ls_repo.
      CHECK NOT line_exists( cs-repositories[ package = ls_repo-package ] ).
      APPEND ls_repo-package TO lt_out.
    ENDLOOP.
    CHECK lt_out IS NOT INITIAL.
    DO lines( cs-packages ) TIMES.
      LOOP AT cs-packages INTO DATA(ls_package).
        IF line_exists( lt_out[ table_line = ls_package-parent ] ) AND NOT line_exists( lt_out[ table_line = ls_package-name ] ).
          APPEND ls_package-name TO lt_out.
        ENDIF.
      ENDLOOP.
    ENDDO.
    LOOP AT cs-packages INTO ls_package.
      CHECK line_exists( lt_out[ table_line = ls_package-name ] ).
      IF line_exists( cs-repositories[ package = ls_package-name ] )
         OR ls_package-name = cs-fiori_auth_content-abap_cloud OR ls_package-name = cs-fiori_auth_content-standard_abap.
        r = |package { ls_package-name }: parent '{ ls_package-parent }' belongs to a repository that is not for the release | &&
            |of this system ({ i_year }, see key stacks) - give it another parent|.
        RETURN.
      ENDIF.
      DELETE cs-packages.
    ENDLOOP.
  ENDMETHOD.


  METHOD wrong_stack.
    LOOP AT it_stacks INTO DATA(lv_stack).
      DATA(lv_year) = to_upper( condense( lv_stack ) ).
      CHECK lv_year <> `CLOUD`.
      IF strlen( lv_year ) <> 4 OR lv_year CN '0123456789' OR zcl_aik_abapgit=>release_of_year( lv_year ) = 0.
        r = |stacks '{ lv_stack }' - valid values: the year of a release | &&
            |(e.g. "2023", "2025": on-premise and private cloud) or "CLOUD" (SAP BTP, ABAP environment; SAP S/4HANA | &&
            |Cloud Public Edition)|.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD validate_stacks.
    " kit 0.5 and older read version 1 and ignore stacks here: they would install every variant
    CONSTANTS c_version TYPE string VALUE `stacks here needs "schemaVersion": 2 (kit 0.6 or later)`.
    LOOP AT is_desc-repositories INTO DATA(ls_repo).
      DATA(lv_index) = sy-tabix.
      IF ls_repo-stacks IS NOT INITIAL AND is_desc-schema_version = 1.
        r = |repository { ls_repo-name }: { c_version }|.
        RETURN.
      ENDIF.
      DATA(lv_wrong) = wrong_stack( ls_repo-stacks ).
      IF lv_wrong IS NOT INITIAL.
        r = |repository { ls_repo-name }: { lv_wrong }|.
        RETURN.
      ENDIF.
      CHECK is_desc-schema_version = 2.
      LOOP AT is_desc-repositories INTO DATA(ls_twin) FROM lv_index + 1.
        CHECK to_upper( condense( ls_twin-name ) ) = to_upper( condense( ls_repo-name ) ) OR ls_twin-package = ls_repo-package.
        IF exclude_each_other( it_one = ls_repo-stacks it_two = ls_twin-stacks ) = abap_false.
          r = |repositories { ls_repo-name } and { ls_twin-name }: same name or package - allowed only when both have | &&
              |stacks and no release is in both|.
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
    LOOP AT is_desc-apps INTO DATA(ls_app).
      lv_index = sy-tabix.
      DATA(lv_app) = |app { ls_app-service_binding } { ls_app-launchpad_app-semantic_object }-{ ls_app-launchpad_app-action }|.
      IF ls_app-stacks IS NOT INITIAL AND is_desc-schema_version = 1.
        r = |{ lv_app }: { c_version }|.
        RETURN.
      ENDIF.
      lv_wrong = wrong_stack( ls_app-stacks ).
      IF lv_wrong IS NOT INITIAL.
        r = |{ lv_app }: { lv_wrong }|.
        RETURN.
      ENDIF.
      CHECK is_desc-schema_version = 2.
      LOOP AT is_desc-apps INTO DATA(ls_app_twin) FROM lv_index + 1
           WHERE service_binding = ls_app-service_binding
             AND launchpad_app-semantic_object = ls_app-launchpad_app-semantic_object
             AND launchpad_app-action = ls_app-launchpad_app-action.
        IF exclude_each_other( it_one = ls_app-stacks it_two = ls_app_twin-stacks ) = abap_false.
          r = |{ lv_app } stands there twice - allowed only when both have stacks and no release is in both|.
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD validate.
    " the JSON parser ignores unknown keys and accepts any value: a typo would silently drop a setting
    DATA lt_known   TYPE string_table.
    DATA lt_unknown TYPE string_table.
    known_keys( EXPORTING io_type = cl_abap_typedescr=>describe_by_data( is_desc ) CHANGING ct_keys = lt_known ).
    TRY.
        DATA(lo_reader) = cl_sxml_string_reader=>create( cl_abap_codepage=>convert_to( i_json ) ).
        DO.
          DATA(lo_node) = lo_reader->read_next_node( ).
          IF lo_node IS INITIAL.
            EXIT.
          ENDIF.
          IF lo_node->type = if_sxml_node=>co_nt_element_open.
            DATA(lo_name) = CAST if_sxml_open_element( lo_node )->get_attribute_value( `name` ).
            IF lo_name IS BOUND.
              DATA(lv_key) = lo_name->get_value( ).
              IF NOT line_exists( lt_known[ table_line = lv_key ] ) AND NOT line_exists( lt_unknown[ table_line = lv_key ] ).
                APPEND lv_key TO lt_unknown.
              ENDIF.
            ENDIF.
          ENDIF.
        ENDDO.
      CATCH cx_root INTO DATA(lx_sxml).
        r = |not readable: { lx_sxml->get_text( ) }|.
        RETURN.
    ENDTRY.
    IF lt_unknown IS NOT INITIAL.
      r = |unknown key(s) { concat_lines_of( table = lt_unknown sep = `, ` ) } - check the spelling (or update the kit)|.
      RETURN.
    ENDIF.

    LOOP AT is_desc-packages INTO DATA(ls_package).
      IF ls_package-name IS INITIAL OR ls_package-parent IS INITIAL.
        r = |packages: every entry needs name and parent|.
        RETURN.
      ENDIF.
      " the root is chosen at installation: a package below it names it ROOT, never a root name
      IF is_desc-root_package IS NOT INITIAL
         AND to_upper( condense( ls_package-parent ) ) = to_upper( condense( is_desc-root_package ) ).
        r = |package { ls_package-name }: parent '{ ls_package-parent }' is the old rootPackage - write "ROOT" | &&
            |and remove rootPackage (the user chooses the root package)|.
        RETURN.
      ENDIF.
      IF ls_package-language_version IS NOT INITIAL AND language_version( ls_package-language_version ) IS INITIAL.
        r = |package { ls_package-name }: languageVersion '{ ls_package-language_version }' - expected AC or NAC|.
        RETURN.
      ENDIF.
      " stacks: the year of the ABAP release of an on-premise or private cloud system (SAP S/4HANA, SAP S/4HANA
      " Cloud Private Edition, SAP BW/4HANA, ABAP Platform) or CLOUD (SAP BTP, ABAP environment and SAP S/4HANA Cloud Public
      " Edition); case does not matter. A NAC package (Standard ABAP) never goes to CLOUD
      LOOP AT ls_package-stacks INTO DATA(lv_stack).
        IF to_upper( condense( lv_stack ) ) = `CLOUD` AND language_version( ls_package-language_version ) = `NAC`.
          r = |package { ls_package-name }: stacks '{ lv_stack }' - a NAC package (Standard ABAP) cannot | &&
              |go to CLOUD (SAP BTP, ABAP environment; SAP S/4HANA Cloud Public Edition)|.
          RETURN.
        ENDIF.
      ENDLOOP.
      DATA(lv_wrong) = wrong_stack( ls_package-stacks ).
      IF lv_wrong IS NOT INITIAL.
        r = |package { ls_package-name }: { lv_wrong }|.
        RETURN.
      ENDIF.
      " parent chain within the list: a cycle would create packages forever
      DATA(lv_parent) = ls_package-parent.
      DO lines( is_desc-packages ) + 1 TIMES.
        READ TABLE is_desc-packages INTO DATA(ls_up) WITH KEY name = lv_parent.
        IF sy-subrc <> 0.
          EXIT.
        ENDIF.
        IF ls_up-name = ls_package-name.
          r = |packages: package { ls_package-name } is its own parent (cycle via parent)|.
          RETURN.
        ENDIF.
        lv_parent = ls_up-parent.
      ENDDO.
    ENDLOOP.

    LOOP AT is_desc-repositories INTO DATA(ls_repo).
      IF ls_repo-name IS INITIAL OR ls_repo-package IS INITIAL.
        r = |repositories: every entry needs name and package|.
        RETURN.
      ENDIF.
      " the name is the key of S_REPO and of the repository choice (40 characters)
      IF strlen( condense( ls_repo-name ) ) > 40.
        r = |repository { ls_repo-name }: name longer than 40 characters|.
        RETURN.
      ENDIF.
      " the URL also goes into generated code (abapGit user exit): GitHub repository URLs only
      FIND PCRE `^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$` IN ls_repo-url.
      IF sy-subrc <> 0.
        r = |repository { ls_repo-name }: url '{ ls_repo-url }' - expected https://github.com/<owner>/<repository>|.
        RETURN.
      ENDIF.
      IF ls_repo-init_class IS NOT INITIAL.
        FIND PCRE `^[A-Za-z0-9_/]{1,30}$` IN condense( ls_repo-init_class ).
        IF sy-subrc <> 0.
          r = |repository { ls_repo-name }: initClass '{ ls_repo-init_class }' is no ABAP class name|.
          RETURN.
        ENDIF.
      ENDIF.
      LOOP AT ls_repo-depends_on INTO DATA(lv_dep).
        IF NOT line_exists( is_desc-repositories[ name = lv_dep ] ) AND NOT line_exists( is_desc-references[ name = lv_dep ] ).
          r = |repository { ls_repo-name }: dependsOn '{ lv_dep }' is no repository or reference of the descriptor|.
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
    r = validate_stacks( is_desc ).
    IF r IS NOT INITIAL.
      RETURN.
    ENDIF.
    " references: other projects with their own descriptor - name and GitHub URL, not one of
    " this project's repositories
    LOOP AT is_desc-references INTO DATA(ls_ref).
      IF ls_ref-name IS INITIAL OR ls_ref-url IS INITIAL.
        r = |references: every entry needs name and url|.
        RETURN.
      ENDIF.
      IF strlen( condense( ls_ref-name ) ) > 40.
        r = |reference { ls_ref-name }: name longer than 40 characters|.
        RETURN.
      ENDIF.
      FIND PCRE `^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$` IN ls_ref-url.
      IF sy-subrc <> 0.
        r = |reference { ls_ref-name }: url '{ ls_ref-url }' - expected https://github.com/<owner>/<repository>|.
        RETURN.
      ENDIF.
      IF line_exists( is_desc-repositories[ name = ls_ref-name ] ) OR line_exists( is_desc-repositories[ url = ls_ref-url ] ).
        r = |reference { ls_ref-name }: also a repository of this descriptor - a project is either included or referenced|.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD cycle_of.
    " dependsOn cycle: remove repositories whose dependencies are all resolved; what is left is a cycle
    DATA lt_open TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    DATA lt_done TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    lt_open = VALUE #( FOR ls_r IN is_desc-repositories ( to_upper( ls_r-name ) ) ).
    LOOP AT is_desc-references INTO DATA(ls_known_ref).
      INSERT to_upper( ls_known_ref-name ) INTO TABLE lt_done.
    ENDLOOP.
    DATA(lv_progress) = abap_true.
    WHILE lv_progress = abap_true AND lt_open IS NOT INITIAL.
      lv_progress = abap_false.
      LOOP AT lt_open INTO DATA(lv_open).
        DATA(lv_open_index) = sy-tabix.
        DATA(ls_open_repo) = VALUE #( is_desc-repositories[ name = lv_open ] OPTIONAL ).
        IF ls_open_repo IS INITIAL.
          LOOP AT is_desc-repositories INTO ls_open_repo WHERE name IS NOT INITIAL.
            IF to_upper( ls_open_repo-name ) = lv_open.
              EXIT.
            ENDIF.
          ENDLOOP.
        ENDIF.
        DATA(lv_all_done) = abap_true.
        LOOP AT ls_open_repo-depends_on INTO DATA(lv_need).
          IF NOT line_exists( lt_done[ table_line = to_upper( lv_need ) ] ).
            lv_all_done = abap_false.
            EXIT.
          ENDIF.
        ENDLOOP.
        IF lv_all_done = abap_true.
          INSERT lv_open INTO TABLE lt_done.
          DELETE lt_open INDEX lv_open_index.
          lv_progress = abap_true.
        ENDIF.
      ENDLOOP.
    ENDWHILE.
    IF lt_open IS NOT INITIAL.
      r = |repositories: dependsOn cycle between { concat_lines_of( table = lt_open sep = `, ` ) } - | &&
          |one of them must not depend on the others|.
      RETURN.
    ENDIF.
  ENDMETHOD.


  METHOD json_bool.
    " JSON-XML of the sXML reader: the top-level object is depth 1, its keys depth 2; a boolean is a
    " <bool name="key">true|false</bool> element, any other element type is no boolean
    DATA(lv_depth) = 0.
    TRY.
        DATA(lo_reader) = cl_sxml_string_reader=>create( cl_abap_codepage=>convert_to( i_json ) ).
        DO.
          DATA(lo_node) = lo_reader->read_next_node( ).
          IF lo_node IS INITIAL.
            EXIT.
          ENDIF.
          IF lo_node->type = if_sxml_node=>co_nt_element_close.
            lv_depth -= 1.
            CONTINUE.
          ENDIF.
          CHECK lo_node->type = if_sxml_node=>co_nt_element_open.
          lv_depth += 1.
          CHECK lv_depth = 2.
          DATA(lo_open) = CAST if_sxml_open_element( lo_node ).
          DATA(lo_name) = lo_open->get_attribute_value( `name` ).
          CHECK lo_name IS BOUND AND lo_name->get_value( ) = i_key.
          IF lo_open->qname-name <> `bool`.
            r = `invalid`.
            RETURN.
          ENDIF.
          DATA(lo_value) = lo_reader->read_next_node( ).
          r = COND #( WHEN lo_value IS BOUND AND lo_value->type = if_sxml_node=>co_nt_value
                      THEN CAST if_sxml_value_node( lo_value )->get_value( )
                      ELSE `invalid` ).
          RETURN.
        ENDDO.
      CATCH cx_root.
        r = `invalid`.
    ENDTRY.
  ENDMETHOD.


  METHOD known_keys.
    " component FIELD_NAME -> JSON key fieldName (as /ui2/cl_json pretty_mode-camel_case)
    CASE io_type->kind.
      WHEN cl_abap_typedescr=>kind_struct.
        LOOP AT CAST cl_abap_structdescr( io_type )->get_components( ) INTO DATA(ls_comp).
          DATA(lv_key) = to_mixed( val = to_lower( ls_comp-name ) case = 'a' ).
          IF NOT line_exists( ct_keys[ table_line = lv_key ] ).
            APPEND lv_key TO ct_keys.
          ENDIF.
          known_keys( EXPORTING io_type = ls_comp-type CHANGING ct_keys = ct_keys ).
        ENDLOOP.
      WHEN cl_abap_typedescr=>kind_table.
        known_keys( EXPORTING io_type = CAST cl_abap_tabledescr( io_type )->get_table_line_type( ) CHANGING ct_keys = ct_keys ).
    ENDCASE.
  ENDMETHOD.


  METHOD raw_url.
    DATA(lv_url) = condense( CONV string( i_url ) ).
    IF to_lower( lv_url ) CP '*.json'.
      r = lv_url.
      RETURN.
    ENDIF.
    FIND PCRE `^https://github\.com/([^/]+)/([^/]+?)(\.git)?/?$` IN lv_url IGNORING CASE
      SUBMATCHES DATA(lv_owner) DATA(lv_repo).
    IF sy-subrc = 0.
      r = |https://raw.githubusercontent.com/{ lv_owner }/{ lv_repo }/{ i_branch }/installer/installation-descriptor.json|.
    ENDIF.
  ENDMETHOD.


  METHOD package_kind.
    r = COND #( WHEN language_version( i_language_version ) = `NAC` THEN space ELSE '5' ).
  ENDMETHOD.


  METHOD language_version.
    CLEAR e_old.
    CASE to_upper( condense( i_value ) ).
      WHEN `AC`.
        r = `AC`.
      WHEN `NAC`.
        r = `NAC`.
      WHEN `ABAPCLOUD`.
        r = `AC`.
        e_old = abap_true.
      WHEN `STANDARDABAP`.
        r = `NAC`.
        e_old = abap_true.
    ENDCASE.
  ENDMETHOD.


  METHOD fetch.
    DATA lo_client  TYPE REF TO if_http_client.
    DATA lv_code    TYPE i.
    DATA lv_reason  TYPE string.
    DATA lv_message TYPE string.
    CLEAR: e_json, e_error.
    cl_http_client=>create_by_url( EXPORTING  url    = i_url
                                   IMPORTING  client = lo_client
                                   EXCEPTIONS OTHERS = 1 ).
    IF sy-subrc <> 0 OR lo_client IS NOT BOUND.
      e_error = |HTTP client for { i_url } not created (rc { sy-subrc })|.
      RETURN.
    ENDIF.
    lo_client->request->set_method( 'GET' ).
    " raw.githubusercontent.com caches a file for some minutes: right after a push the old descriptor
    " came back. A query parameter per call and no-cache ask the CDN for the current version
    lo_client->request->set_header_field( name = 'Cache-Control' value = 'no-cache' ).
    lo_client->request->set_header_field( name = 'Pragma'        value = 'no-cache' ).
    lo_client->send( EXPORTING timeout = i_timeout EXCEPTIONS OTHERS = 1 ).
    IF sy-subrc = 0.
      lo_client->receive( EXCEPTIONS OTHERS = 1 ).
    ENDIF.
    IF sy-subrc <> 0.
      lo_client->get_last_error( IMPORTING message = lv_message ).
      e_error = |{ i_what } not read from { i_url }: { lv_message } (SSL client certificates as | &&
                |for abapGit, STRUST{ COND string( WHEN lv_message CS `CERT_UNTRUSTED` THEN `: import ISRG Root X1` ) })|.
      lo_client->close( EXCEPTIONS OTHERS = 1 ).
      RETURN.
    ENDIF.
    lo_client->response->get_status( IMPORTING code = lv_code reason = lv_reason ).
    e_json = lo_client->response->get_cdata( ).
    lo_client->close( EXCEPTIONS OTHERS = 1 ).
    IF lv_code <> 200.
      e_error = |{ i_what } not found: HTTP { lv_code } { lv_reason } for { i_url }| &&
                COND string( WHEN i_what = `Installation descriptor`
                             THEN | - the repository needs installer/installation-descriptor.json on the branch read (main or P_BRANCH) | &&
                                  |(private repository: SM59 destination with a GitHub token in P_GITDST)| ).
      CLEAR e_json.
    ENDIF.
  ENDMETHOD.


  METHOD fetch_abapgit.
    " a file of folder I_PATH (default installer/) in branch I_BRANCH
    CLEAR: e_json, e_error.
    fetch_abapgit_files( EXPORTING i_repo = i_repo i_branch = i_branch
                         IMPORTING et_files = DATA(lt_files) e_error = e_error ).
    CHECK e_error IS INITIAL.
    READ TABLE lt_files INTO DATA(ls_file) WITH KEY path = i_path filename = i_file.
    IF sy-subrc = 0.
      e_json = cl_abap_codepage=>convert_from( ls_file-data ).
    ELSE.
      e_error = |{ substring_after( val = i_path sub = `/` ) }{ i_file } not in { i_repo } (branch { i_branch })|.
    ENDIF.
  ENDMETHOD.


  METHOD split_raw_url.
    " https://raw.githubusercontent.com/<owner>/<repository>/<branch>/<folder>/.../<file>
    CLEAR: e_repo, e_branch, e_path, e_file.
    DATA(lv_url) = segment( val = condense( i_url ) index = 1 sep = `?` ).
    SPLIT lv_url AT `/` INTO TABLE DATA(lt_part).
    CHECK lines( lt_part ) >= 7 AND to_lower( lt_part[ 3 ] ) = `raw.githubusercontent.com`.
    e_repo   = |https://github.com/{ lt_part[ 4 ] }/{ lt_part[ 5 ] }|.
    e_branch = lt_part[ 6 ].
    e_file   = lt_part[ lines( lt_part ) ].
    e_path   = `/`.
    LOOP AT lt_part INTO DATA(lv_part) FROM 7 TO lines( lt_part ) - 1.
      e_path = |{ e_path }{ lv_part }/|.
    ENDLOOP.
    r = abap_true.
  ENDMETHOD.


  METHOD fetch_abapgit_files.
    " abapGit API (ZCL_ABAPGIT_GIT_PORCELAIN=>PULL_BY_BRANCH), called dynamically: the kit has no
    " static dependency on abapGit. Reads the files of the branch without changing anything
    DATA lr_result TYPE REF TO data.
    DATA(lv_branch) = |refs/heads/{ i_branch }|.
    DATA lv_repo   TYPE string.
    FIELD-SYMBOLS: <ls_result> TYPE any,
                   <lt_files>  TYPE ANY TABLE,
                   <ls_file>   TYPE any,
                   <lv_path>   TYPE any,
                   <lv_name>   TYPE any,
                   <lv_data>   TYPE xstring.
    CLEAR: et_files, e_error.
    lv_repo = i_repo.
    TRY.
        CREATE DATA lr_result TYPE ('ZCL_ABAPGIT_GIT_PORCELAIN=>TY_PULL_RESULT').
        ASSIGN lr_result->* TO <ls_result>.
        DATA(lt_parameters) = VALUE abap_parmbind_tab(
          ( name = 'IV_URL'         kind = cl_abap_objectdescr=>exporting value = REF #( lv_repo ) )
          ( name = 'IV_BRANCH_NAME' kind = cl_abap_objectdescr=>exporting value = REF #( lv_branch ) )
          ( name = 'RS_RESULT'      kind = cl_abap_objectdescr=>receiving value = lr_result ) ).
        CALL METHOD ('ZCL_ABAPGIT_GIT_PORCELAIN')=>('PULL_BY_BRANCH') PARAMETER-TABLE lt_parameters.
        ASSIGN COMPONENT 'FILES' OF STRUCTURE <ls_result> TO <lt_files>.
        IF sy-subrc = 0.
          LOOP AT <lt_files> ASSIGNING <ls_file>.
            ASSIGN COMPONENT 'PATH' OF STRUCTURE <ls_file> TO <lv_path>.
            CHECK sy-subrc = 0.
            ASSIGN COMPONENT 'FILENAME' OF STRUCTURE <ls_file> TO <lv_name>.
            CHECK sy-subrc = 0.
            ASSIGN COMPONENT 'DATA' OF STRUCTURE <ls_file> TO <lv_data>.
            CHECK sy-subrc = 0.
            APPEND VALUE #( path = <lv_path> filename = <lv_name> data = <lv_data> ) TO et_files.
          ENDLOOP.
        ENDIF.
      CATCH cx_root INTO DATA(lx_git).
        e_error = |{ lx_git->get_text( ) } (abapGit developer version needed)|.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
