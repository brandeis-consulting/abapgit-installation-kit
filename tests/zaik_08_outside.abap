CLASS ltc_packages_api DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " packages the kit creates and changes through the package API
  PRIVATE SECTION.
    METHODS setup.
    METHODS create IMPORTING i_name TYPE csequence RETURNING VALUE(r) TYPE string.
    METHODS created_below_the_root FOR TESTING.
    METHODS parent_first FOR TESTING.
    METHODS parent_fails FOR TESTING.
    METHODS not_in_the_structure FOR TESTING.
    METHODS already_there FOR TESTING.
    METHODS test_run_creates_nothing FOR TESTING.
    METHODS root_missing FOR TESTING.
    METHODS create_errors FOR TESTING.
    METHODS recording_package FOR TESTING.
    METHODS recording_package_in_buffer FOR TESTING.
    METHODS recording_package_errors FOR TESTING.
    METHODS change_errors FOR TESTING.
    METHODS short_text FOR TESTING.
    METHODS short_text_stays FOR TESTING.
ENDCLASS.

CLASS ltc_packages_api IMPLEMENTATION.
  METHOD setup.
    new_kit( replace( val = json( ) sub = `"packages":[]` with = `"packages":[{"name":"ZUT_NEW","parent":"ROOT","languageVersion":"NAC","description":"New one"},` &&
      `{"name":"ZUT_SUB","parent":"ZUT_NEW","languageVersion":"AC","description":"Sub"}]` ) ).
    p_trkorr = c_req.
  ENDMETHOD.

  METHOD create.
    CLEAR mo->mv_failed.
    r = mo->create_package( i_name = CONV #( i_name ) i_test = abap_false ).
  ENDMETHOD.

  METHOD created_below_the_root.
    text_like( i_text = create( 'ZUT_NEW' ) i_pattern = |Created (Standard ABAP, component *), recorded in { c_req }| ).
    asked( `package ZUT_NEW below ZUT 'New one'*` ).
    cl_abap_unit_assert=>assert_equals( act = mo_out->mo_package->mt_calls[ 2 ] exp = |save { c_req }| ).
    cl_abap_unit_assert=>assert_false( mo->mv_failed ).
    " a second step for the same package says why it exists
    text_like( i_text = create( 'ZUT_NEW' ) i_pattern = `Created in this run*` ).
  ENDMETHOD.

  METHOD parent_first.
    text_like( i_text = create( 'ZUT_SUB' ) i_pattern = `Parent ZUT_NEW: Created (Standard ABAP*)*- then ZUT_SUB: Created (ABAP Cloud*` ).
    text_like( i_text = mo_out->mt_calls[ 1 ] i_pattern = `package ZUT_NEW *` ).
    text_like( i_text = mo_out->mt_calls[ 2 ] i_pattern = `package ZUT_SUB below ZUT_NEW *` ).
  ENDMETHOD.

  METHOD parent_fails.
    mo_out->mv_new_error = `name not allowed`.
    text_like( i_text = create( 'ZUT_SUB' ) i_pattern = `Parent ZUT_NEW: ERROR create: *name not allowed* - then ZUT_SUB: ` ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo_out->mt_calls ) exp = 1 ).
    cl_abap_unit_assert=>assert_true( mo->mv_failed ).
  ENDMETHOD.

  METHOD not_in_the_structure.
    text_like( i_text = create( 'ZOTHER' ) i_pattern = `ERROR: not part of the standard structure` ).
  ENDMETHOD.

  METHOD already_there.
    text_like( i_text = create( c_core ) i_pattern = `Package exists` ).
    cl_abap_unit_assert=>assert_initial( mo_out->mt_calls ).
  ENDMETHOD.

  METHOD test_run_creates_nothing.
    text_like( i_text = mo->create_package( i_name = 'ZUT_SUB' i_test = abap_true ) i_pattern = |Create below ZUT_NEW as ABAP Cloud, request { c_req }| ).
    cl_abap_unit_assert=>assert_initial( mo_out->mt_calls ).
  ENDMETHOD.

  METHOD root_missing.
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_root }'| ).
    text_like( i_text = create( 'ZUT_NEW' ) i_pattern = `ERROR: root package ZUT does not exist - create it first*` ).
    text_like( i_text = mo->create_package( i_name = 'ZUT_NEW' i_test = abap_false i_depth = 31 ) i_pattern = `ERROR: package hierarchy has no end*` ).
  ENDMETHOD.

  METHOD create_errors.
    mo_out->mo_package->mt_failing = VALUE #( ( `ATTRIBUTES` ) ).
    text_like( i_text = create( 'ZUT_NEW' ) i_pattern = `ERROR language version: *component wrong*` ).
    " the lock is given back
    cl_abap_unit_assert=>assert_equals( act = mo_out->mo_package->mt_calls[ lines( mo_out->mo_package->mt_calls ) ] exp = `changeable ` ).
    mo_out->mo_package->mt_failing = VALUE #( ( `SAVE` ) ).
    text_like( i_text = create( 'ZUT_SUB' ) i_pattern = `ERROR save: *request closed*` ).
    cl_abap_unit_assert=>assert_true( mo->mv_failed ).
  ENDMETHOD.

  METHOD recording_package.
    mo_git->mv_parent = c_core.
    DATA(lv_test) = mo->create_record_package( i_name = 'ZUT_CORE_REC' i_repo = c_core i_test = abap_true ).
    text_like( i_text = lv_test i_pattern = |*{ c_req }*| ).
    cl_abap_unit_assert=>assert_initial( mo_out->mt_calls ).
  ENDMETHOD.

  METHOD recording_package_in_buffer.
    " the failed pull left it in the buffer of the package API
    mo_git->mv_parent = c_core.
    mo_out->mv_new_error = `already exists`.
    text_like( i_text = mo->create_record_package( i_name = 'ZUT_CORE_REC' i_repo = c_core i_test = abap_false ) i_pattern = `Created below ZUT_CORE with change recording*` ).
    asked( `load ZUT_CORE_REC*` ).
    mo_out->mo_package->mt_failing = VALUE #( ( `ATTRIBUTES` ) ).
    text_like( i_text = mo->create_record_package( i_name = 'ZUT_CORE_REC' i_repo = c_core i_test = abap_false )
               i_pattern = `ERROR create: *already exists* / buffer: *component wrong*` ).
    mo_out->mv_load_error = `unknown`.
    text_like( i_text = mo->create_record_package( i_name = 'ZUT_CORE_REC' i_repo = c_core i_test = abap_false ) i_pattern = `ERROR create: *already exists*` ).
  ENDMETHOD.

  METHOD recording_package_errors.
    text_like( i_text = mo->create_record_package( i_name = 'ZUT_LOST' i_repo = c_core i_test = abap_false ) i_pattern = `ERROR: parent of ZUT_LOST not found*` ).
    mo_git->mv_parent = c_core.
    mo_out->mo_package->mt_failing = VALUE #( ( `SAVE` ) ).
    text_like( i_text = mo->create_record_package( i_name = 'ZUT_CORE_REC' i_repo = c_core i_test = abap_false ) i_pattern = `ERROR save: *request closed*` ).
    CLEAR mo->mv_pool.
    mo->mv_pool_error = `no pool`.
    text_like( i_text = mo->create_record_package( i_name = 'ZUT_CORE_REC' i_repo = c_core i_test = abap_false ) i_pattern = `ERROR: no pool` ).
  ENDMETHOD.

  METHOD change_errors.
    cl_abap_unit_assert=>assert_initial( mo->package_api_change( i_pack = c_core is_data = VALUE #( ctext = 'New' ) is_sign = VALUE #( ctext = abap_true ) ) ).
    asked( `load ZUT_CORE X` ).
    " a lock alone is no error; together with one it explains it
    mo_out->mo_package->mt_failing = VALUE #( ( `LOCK` ) ).
    cl_abap_unit_assert=>assert_initial( mo->package_api_change( i_pack = c_core is_data = VALUE #( ) is_sign = VALUE #( ) ) ).
    mo_out->mo_package->mt_failing = VALUE #( ( `LOCK` ) ( `ATTRIBUTES` ) ).
    text_like( i_text = mo->package_api_change( i_pack = c_core is_data = VALUE #( ) is_sign = VALUE #( ) ) i_pattern = `lock: *locked by ONE* / attributes: *component wrong*` ).
    mo_out->mo_package->mt_failing = VALUE #( ( `SAVE` ) ).
    text_like( i_text = mo->package_api_change( i_pack = c_core is_data = VALUE #( ) is_sign = VALUE #( ) ) i_pattern = `save: *request closed*` ).
    mo_out->mv_load_error = `gone`.
    text_like( i_text = mo->package_api_change( i_pack = c_core is_data = VALUE #( ) is_sign = VALUE #( ) ) i_pattern = `load: *gone*` ).
  ENDMETHOD.

  METHOD short_text.
    text_like( i_text = mo->set_package_text( i_name = CONV #( c_core ) i_test = abap_false ) i_pattern = `ERROR: no short text*` ).
    " the texts come from the files of the repository, read once
    object( i_object = 'CLAS' i_name = 'ZCL_ABAPGIT_REPO_SRV' i_package = 'ZABAPGIT' ).
    fill( i_table = 'SEOCLASS' i_rows = `CLSNAME=ZCL_ABAPGIT_REPO_SRV` ).
    mo->mv_repo_texts_read = abap_false.
    mo_out->mt_files = VALUE #( repo = `https://github.com/o/core` ( path = `/src/` name = `package.devc.xml` text = `<CTEXT>Core &amp; more</CTEXT>` ) ).
    fill( i_table = 'TDEVCT' i_rows = `DEVCLASS=ZUT_CORE;SPRAS=E;CTEXT=Core & more` ).
    text_like( i_text = mo->set_package_text( i_name = CONV #( c_core ) i_test = abap_true ) i_pattern = |Package API: short text 'Core & more', recorded in { c_req }| ).
    text_like( i_text = mo->set_package_text( i_name = CONV #( c_core ) i_test = abap_false ) i_pattern = |Package API: short text 'Core & more' (language E), recorded in { c_req }| ).
    cl_abap_unit_assert=>assert_equals( act = mo_out->mo_package->mt_calls[ 2 ] exp = `attributes ZUT_CORE Core & more` ).
    mo_out->mo_package->mt_failing = VALUE #( ( `SAVE` ) ).
    text_like( i_text = mo->set_package_text( i_name = CONV #( c_core ) i_test = abap_false ) i_pattern = `ERROR save: *request closed*` ).
  ENDMETHOD.

  METHOD short_text_stays.
    " saved without an error, but the text of the original language is still the old one
    INSERT VALUE #( devclass = c_core ctext = 'New text' ) INTO TABLE mo->mt_repo_texts.
    fill( i_table = 'TDEVCT' i_rows = `DEVCLASS=ZUT_CORE;SPRAS=E;CTEXT=Old text` ).
    text_like( i_text = mo->set_package_text( i_name = CONV #( c_core ) i_test = abap_false ) i_pattern = `ERROR: saved, but *'Old text'*` ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_references DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " referenced projects: own runs of the kit
  PRIVATE SECTION.
    CONSTANTS c_lib TYPE string VALUE `https://github.com/o/lib`.
    METHODS setup.
    METHODS lib RETURNING VALUE(r) TYPE string.
    METHODS summary IMPORTING i_status TYPE csequence i_text TYPE csequence.
    METHODS up_to_date FOR TESTING.
    METHODS steps_open FOR TESTING.
    METHODS installed_by_its_run FOR TESTING.
    METHODS run_failed FOR TESTING.
    METHODS no_result FOR TESTING.
    METHODS cycle FOR TESTING.
    METHODS unknown_reference FOR TESTING.
    METHODS goes_with_the_project FOR TESTING.
    METHODS waits_for_the_project FOR TESTING.
    METHODS stays_when_used FOR TESTING.
    METHODS stays_when_descriptor_unread FOR TESTING.
    METHODS stays_when_not_uninstallable FOR TESTING.
    METHODS stays_with_a_part FOR TESTING.
ENDCLASS.

CLASS ltc_references IMPLEMENTATION.
  METHOD setup.
    FREE MEMORY ID 'ZAIK_REF_CHAIN'.
    p_url = `https://github.com/o/core`.
    new_kit( replace( val = json( ) sub = `"packages":[]` with = `"packages":[],"references":[{"name":"Lib","url":"https://github.com/o/lib"}]` ) ).
    mo_out->mt_answers = VALUE #( ( url = c_lib json = lib( ) ) ).
    fill( i_table = 'DD02L' i_rows = `TABNAME=ZAIK_RUN;AS4LOCAL=A|TABNAME=ZAIK_RUN_ITEM;AS4LOCAL=A` ).
    summary( i_status = lcl_kit=>c_green i_text = `all fine` ).
  ENDMETHOD.

  METHOD lib.
    r = `{"schemaVersion":1,"repositories":[{"name":"Lib","url":"https://github.com/o/lib","package":"ZUT_LIB"}]}`.
  ENDMETHOD.

  METHOD summary.
    mo_out->mt_kit = VALUE #( ( category = 'SUMMARY' status = i_status info = i_text ) ).
  ENDMETHOD.

  METHOD up_to_date.
    mo->find_references( ).
    says( i_category = 'REF_PROJECT' i_name = 'LIB' i_text = `Lib (https://github.com/o/lib, root ZUT): up to date - its test run: all fine` ).
    asked( `kit https://github.com/o/lib ZUT test install` ).
    cl_abap_unit_assert=>assert_initial( row( 'REF_PROJECT' )-action ).
  ENDMETHOD.

  METHOD steps_open.
    put( VALUE tt_tdevc( ( devclass = 'ZLIBROOT' ) ( devclass = 'ZUT_LIB' parentcl = 'ZLIBROOT' ) ) ).
    summary( i_status = lcl_kit=>c_yellow i_text = `2 steps open` ).
    mo->find_references( ).
    " installed elsewhere: its own root package, not the one of this project
    says( i_category = 'REF_PROJECT' i_text = `Lib (*, root ZLIBROOT): its test run: 2 steps open` ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( row( 'REF_PROJECT' )-action ) exp = `Run the kit for it` ).
  ENDMETHOD.

  METHOD installed_by_its_run.
    text_like( i_text = mo->install_reference( i_name = 'LIB' i_test = abap_true ) i_pattern = `Run of the kit for https://github.com/o/lib below ZUT, all steps*` ).
    cl_abap_unit_assert=>assert_equals( act = mo->install_reference( i_name = 'LIB' i_test = abap_false ) exp = `Lib: all fine` ).
    asked( `kit https://github.com/o/lib ZUT real install` ).
    mo->find_references( ).
    says( i_category = 'REF_PROJECT' i_text = `Lib: installed by its own run below ZUT - all fine` ).
  ENDMETHOD.

  METHOD run_failed.
    summary( i_status = lcl_kit=>c_red i_text = `3 errors` ).
    text_like( i_text = mo->install_reference( i_name = 'LIB' i_test = abap_false i_uninst = abap_true ) i_pattern = `ERROR: Lib - 3 errors` ).
    asked( `kit https://github.com/o/lib ZUT real uninstall` ).
    cl_abap_unit_assert=>assert_true( mo->mv_failed ).
  ENDMETHOD.

  METHOD no_result.
    mo_out->mv_no_result = abap_true.
    text_like( i_text = mo->install_reference( i_name = 'LIB' i_test = abap_false ) i_pattern = `ERROR: Lib - no result - the kit run for * did not finish*` ).
  ENDMETHOD.

  METHOD cycle.
    DATA(lt_chain) = VALUE string_table( ( `https://github.com/o/start` ) ( c_lib ) ).
    EXPORT chain = lt_chain TO MEMORY ID 'ZAIK_REF_CHAIN'.
    text_like( i_text = mo->install_reference( i_name = 'LIB' i_test = abap_false ) i_pattern = `ERROR: Lib - not run - *(reference cycle)*` ).
    LOOP AT mo_out->mt_calls TRANSPORTING NO FIELDS WHERE table_line CP `kit *`.
      cl_abap_unit_assert=>fail( `the kit was started in a cycle` ).
    ENDLOOP.
    " a longer chain without the reference comes back as it was
    lt_chain = VALUE #( ( `https://github.com/o/start` ) ( `https://github.com/o/mid` ) ).
    EXPORT chain = lt_chain TO MEMORY ID 'ZAIK_REF_CHAIN'.
    mo->install_reference( i_name = 'LIB' i_test = abap_false ).
    DATA lt_after TYPE string_table.
    IMPORT chain = lt_after FROM MEMORY ID 'ZAIK_REF_CHAIN'.
    cl_abap_unit_assert=>assert_equals( act = lt_after exp = lt_chain ).
    FREE MEMORY ID 'ZAIK_REF_CHAIN'.
  ENDMETHOD.

  METHOD unknown_reference.
    text_like( i_text = mo->install_reference( i_name = 'NONE' i_test = abap_true ) i_pattern = `ERROR: reference NONE not in the installation descriptor` ).
  ENDMETHOD.

  METHOD goes_with_the_project.
    p_unref = abap_true.
    " not installed: nothing to say
    mo->find_reference_uninstall( ).
    none( 'UNINST_REF' ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_LIB' parentcl = c_root ) ) ).
    mo->find_reference_uninstall( ).
    says( i_category = 'UNINST_REF' i_name = 'LIB' i_text = `*no other installed project uses it - uninstalled by its own run` ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( row( 'UNINST_REF' )-action ) exp = `Uninstall it` ).
    CLEAR p_unref.
  ENDMETHOD.

  METHOD waits_for_the_project.
    p_unref = abap_true.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_LIB' parentcl = c_root ) ) ).
    mo->mt_issues = VALUE #( ( prio = 2 kind = lcl_kit=>c_uninst category = 'UNINST_OBJ' action = 'Uninstall' ) ).
    mo->find_reference_uninstall( ).
    says( i_category = 'UNINST_REF' i_text = `*uninstalled by its own run after this project is gone*` ).
    cl_abap_unit_assert=>assert_initial( row( 'UNINST_REF' )-action ).
    CLEAR p_unref.
  ENDMETHOD.

  METHOD stays_when_used.
    p_unref = abap_true.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_LIB' parentcl = c_root ) ( devclass = 'ZOTHER' ) ) ).
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000A;REPO_URL=https://github.com/o/other;RUN_MODE=INSTALL;VERDICT=G;STARTED_AT=20261201120000;FINISHED_AT=20261201120100` ).
    mo_out->mt_answers = VALUE #( BASE mo_out->mt_answers ( url = `*/other`
      json = `{"schemaVersion":1,"references":[{"name":"Lib","url":"https://github.com/o/lib.git"}],"repositories":[{"name":"Other","url":"https://github.com/o/other","package":"ZOTHER"}]}` ) ).
    mo->find_reference_uninstall( ).
    says( i_category = 'UNINST_REFKEPT' i_name = 'LIB' i_text = `*stays installed: used by https://github.com/o/other` ).
    " the other project is not in the system any more
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = 'ZOTHER'| ).
    cl_abap_unit_assert=>assert_initial( mo->reference_users( c_lib ) ).
    CLEAR p_unref.
  ENDMETHOD.

  METHOD stays_when_descriptor_unread.
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000A;REPO_URL=https://github.com/o/other;RUN_MODE=INSTALL;VERDICT=G;STARTED_AT=20261201120000;FINISHED_AT=20261201120100` ).
    cl_abap_unit_assert=>assert_equals( act = mo->reference_users( c_lib ) exp = `https://github.com/o/other (its descriptor could not be read)` ).
  ENDMETHOD.

  METHOD stays_when_not_uninstallable.
    p_unref = abap_true.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_LIB' parentcl = c_root ) ) ).
    mo_out->mt_answers = VALUE #( ( url = c_lib json = replace( val = lib( ) sub = `"schemaVersion":1` with = `"schemaVersion":1,"uninstallable":false` ) ) ).
    mo->find_reference_uninstall( ).
    says( i_category = 'UNINST_REFKEPT' i_text = `*its descriptor says uninstallable false` ).
    CLEAR p_unref.
  ENDMETHOD.

  METHOD stays_with_a_part.
    p_unref = abap_true.
    mo->mt_repo_sel = VALUE #( ( `DEMO` ) ).
    mo->find_reference_uninstall( ).
    says( i_category = 'UNINST_REFKEPT' i_text = `References stay: *` ).
    CLEAR p_unref.
  ENDMETHOD.
ENDCLASS.


CLASS ltc_tools DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION LONG.
  " the kit's own version and its tools
  PRIVATE SECTION.
    CONSTANTS: c_kit TYPE devclass VALUE '$ZUTK',
               c_dep TYPE devclass VALUE '$ZUTD'.
    DATA mv_kitpkg LIKE p_kitpkg.
    METHODS setup.
    METHODS teardown.
    METHODS update IMPORTING i_package TYPE devclass DEFAULT c_dep i_test TYPE abap_bool OPTIONAL PREFERRED PARAMETER i_package RETURNING VALUE(r) TYPE string.
    METHODS kit_is_current FOR TESTING.
    METHODS kit_differs FOR TESTING.
    METHODS kit_through_abapgit FOR TESTING.
    METHODS kit_not_readable FOR TESTING.
    METHODS cached_old_version FOR TESTING.
    METHODS tools_of_the_descriptor FOR TESTING.
    METHODS tools_without_descriptor FOR TESTING.
    METHODS rows_for_the_tools FOR TESTING.
    METHODS tool_not_known FOR TESTING.
    METHODS tool_up_to_date FOR TESTING.
    METHODS tool_test_run FOR TESTING.
    METHODS tool_is_created FOR TESTING.
    METHODS tool_create_errors FOR TESTING.
    METHODS tool_changes_the_branch FOR TESTING.
    METHODS tool_pull_errors FOR TESTING.
    METHODS old_package_goes_first FOR TESTING.
    METHODS broken_kit_is_not_pulled FOR TESTING.
    METHODS update_button FOR TESTING.
ENDCLASS.

CLASS ltc_tools IMPLEMENTATION.
  METHOD setup.
    mv_kitpkg = p_kitpkg.
    p_kitpkg = c_kit.
    p_nodisp = abap_true.
    fill( i_table = 'SEOCLASS' i_rows = `CLSNAME=ZCL_ABAPGIT_REPO_SRV` ).
    object( i_object = 'CLAS' i_name = 'ZCL_ABAPGIT_REPO_SRV' i_package = 'ZABAPGIT' ).
    put( VALUE tt_tdevc( ( devclass = c_kit ) ( devclass = c_dep ) ) ).
    mo_git->mt_repos = VALUE #( branch = `refs/heads/main` ( package = c_kit url = lcl_kit=>c_kit_repo )
                                                            ( package = c_dep url = `https://github.com/o/deployer` ) ).
    mo_out->mt_answers = VALUE #( ( url = lcl_kit=>c_kit_repo json = `{"schemaVersion":1,"repositories":[{"name":"Kit","url":"` && lcl_kit=>c_kit_repo && `","package":"$ZAIK"},` &&
      `{"name":"Deployer","url":"https://github.com/o/deployer","package":"$ZUTD","description":"App deployer"}]}` ) ).
  ENDMETHOD.

  METHOD teardown.
    p_kitpkg = mv_kitpkg.
    p_nodisp = abap_false.
    CLEAR: p_kitonl, gv_kit_state.
    p_kitchk = abap_true.
    p_kitupd = abap_true.
  ENDMETHOD.

  METHOD update.
    CLEAR: mo->mv_failed, mo_git->mt_calls.
    r = mo->update_tool_package( i_package = i_package i_test = i_test ).
  ENDMETHOD.

  METHOD kit_is_current.
    mo_out->mt_answers = VALUE #( ( url = `https://raw.*` json = own_source( ) ) ).
    cl_abap_unit_assert=>assert_initial( mo->kit_state( ) ).
    p_kitchk = abap_true.
    mo->find_kit( ).
    none( 'KIT_OUTDATED' ).
    none( 'KIT_CHECK' ).
  ENDMETHOD.

  METHOD kit_differs.
    mo_out->mt_answers = VALUE #( ( url = `https://raw.*` json = |REPORT x.\n\n| ) ).
    p_kitchk = abap_true.
    mo->find_kit( ).
    says( i_category = 'KIT_OUTDATED' i_text = `*update it first*` ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_kit_src ) exp = 1 ).
  ENDMETHOD.

  METHOD kit_through_abapgit.
    " no HTTPS to GitHub's raw files: the same file through abapGit
    mo_out->mt_answers = VALUE #( ).
    mo_out->mt_git_answers = VALUE #( ( url = `*installation-kit` json = own_source( ) ) ).
    cl_abap_unit_assert=>assert_initial( mo->kit_state( ) ).
    cl_abap_unit_assert=>assert_initial( mo->mv_kit_error ).
    asked( `abapGit *installation-kit main /src/zaik_install_and_repair.prog.abap` ).
  ENDMETHOD.

  METHOD kit_not_readable.
    mo_out->mt_answers = VALUE #( ).
    p_kitchk = abap_true.
    mo->find_kit( ).
    says( i_category = 'KIT_CHECK' i_text = `Version on GitHub not readable (raw.githubusercontent.com: * / via abapGit: *` ).
    new_kit( ).
    mo_out->mt_answers = VALUE #( ( url = `https://raw.*` ) ).
    mo->kit_state( ).
    cl_abap_unit_assert=>assert_equals( act = mo->mv_kit_error exp = `empty file` ).
  ENDMETHOD.

  METHOD cached_old_version.
    " raw.githubusercontent.com still sends the old file, abapGit has the current one
    mo_out->mt_answers = VALUE #( ( url = `https://raw.*` json = `REPORT old.` ) ).
    mo_out->mt_git_answers = VALUE #( ( url = `*installation-kit` json = own_source( ) ) ).
    cl_abap_unit_assert=>assert_initial( mo->kit_state( ) ).
  ENDMETHOD.

  METHOD tools_of_the_descriptor.
    DATA(lt_tools) = mo->kit_tools( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_tools ) exp = 2 ).
    " its own repository goes into the package of this kit
    cl_abap_unit_assert=>assert_equals( act = lt_tools[ 1 ]-package exp = CONV string( c_kit ) ).
  ENDMETHOD.

  METHOD tools_without_descriptor.
    mo_out->mt_answers = VALUE #( ).
    p_kitupd = abap_true.
    mo->find_kit( ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_tools ) exp = 1 ).
    says( i_category = 'KIT_DESCRIPTOR' i_text = `Descriptor of the kit not readable (*) - only * is updated` ).
  ENDMETHOD.

  METHOD rows_for_the_tools.
    p_kitupd = abap_true.
    mo_out->mt_answers[ 1 ]-json = replace( val = mo_out->mt_answers[ 1 ]-json sub = `]}` with = `,{"name":"Wrong","url":"https://github.com/o/wrong","package":"ZWRONG"}]}` ).
    " the first tool differs: the update button, in the kit-only run the step itself
    mo_git->mt_files = VALUE #( ( `/src/a.prog.abap` ) ).
    mo->find_kit( ).
    says( i_category = 'KIT_DESCRIPTOR' i_name = 'ZWRONG' i_text = `Tool Wrong *skipped*` ).
    p_kitonl = abap_true.
    mo_git->mt_repos = VALUE #( ( package = c_kit url = lcl_kit=>c_kit_repo branch = `refs/heads/main` ) ).
    CLEAR mo->mt_issues.
    mo->find_kit( ).
    says( i_category = 'KIT_UPDATE' i_name = c_dep i_text = `Kit part Deployer (App deployer; https://github.com/o/deployer): *not registered in abapGit` ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( row( i_category = 'KIT_UPDATE' i_name = c_dep )-action ) exp = `Create, register, pull` ).
  ENDMETHOD.

  METHOD tool_not_known.
    text_like( i_text = update( 'ZOTHER' ) i_pattern = `ERROR: ZOTHER is no tool of the kit's descriptor` ).
  ENDMETHOD.

  METHOD tool_up_to_date.
    cl_abap_unit_assert=>assert_equals( act = update( ) exp = `Up to date` ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
  ENDMETHOD.

  METHOD tool_test_run.
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_dep }'| ).
    mo_git->mt_repos = VALUE #( ).
    cl_abap_unit_assert=>assert_equals( act = update( i_test = abap_true )
      exp = `Create local package $ZUTD below $TMP, register https://github.com/o/deployer, pull (no request: local objects)` ).
    cl_abap_unit_assert=>assert_initial( mo_out->mo_package->mt_calls ).
  ENDMETHOD.

  METHOD tool_is_created.
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_dep }'| ).
    mo_git->mt_repos = VALUE #( ).
    text_like( i_text = update( ) i_pattern = `Package $ZUTD created / registered / pulled` ).
    asked( `package $ZUTD below $TMP 'App deployer' LOCAL` ).
  ENDMETHOD.

  METHOD tool_create_errors.
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_dep }'| ).
    mo_git->mt_repos = VALUE #( ).
    mo_out->mv_new_error = `not allowed`.
    text_like( i_text = update( ) i_pattern = `ERROR: package $ZUTD not created: *not allowed*` ).
    CLEAR mo_out->mv_new_error.
    mo_out->mo_package->mt_failing = VALUE #( ( `SAVE` ) ).
    text_like( i_text = update( ) i_pattern = `ERROR: package $ZUTD not saved: *` ).
    mo_git->mv_step_error = `HTTP 404`.
    text_like( i_text = update( ) i_pattern = `ERROR: not registered: HTTP 404` ).
    cl_abap_unit_assert=>assert_true( mo->mv_failed ).
  ENDMETHOD.

  METHOD tool_changes_the_branch.
    " the kit is on a feature branch the tool's repository has too
    mo_git->mt_repos[ package = c_kit ]-branch = `refs/heads/kit-next`.
    text_like( i_text = update( ) i_pattern = `branch main -> kit-next / pulled` ).
    mo_git->mt_repos[ package = c_dep ]-branch = `refs/heads/main`.
    mo_git->mv_step_error = `HTTP 500`.
    text_like( i_text = update( ) i_pattern = `ERROR: branch kit-next not set: HTTP 500` ).
  ENDMETHOD.

  METHOD tool_pull_errors.
    mo->kit_tools( ).
    mo_git->mt_files = VALUE #( ( `/src/a.prog.abap` ) ).
    mo_git->mt_repos = VALUE #( ( package = c_dep url = `https://github.com/o/deployer` branch = `refs/heads/main` )
                                ( package = c_kit url = lcl_kit=>c_kit_repo branch = `refs/heads/main` ) ).
    mo_git->mt_messages = VALUE #( ( `E PROG ZFAD: syntax error` ) ( `S fine` ) ).
    text_like( i_text = update( ) i_pattern = `ERROR: pulled with 1 error(s), see PULL_LOG` ).
    says( i_category = 'PULL_LOG' ).
    mo_git->mv_step_error = `timeout`.
    text_like( i_text = update( ) i_pattern = `ERROR: pull: *timeout` ).
    CLEAR mo->mv_pool.
    mo->mv_pool_error = `no pool`.
    text_like( i_text = update( ) i_pattern = `ERROR: no pool` ).
  ENDMETHOD.

  METHOD old_package_goes_first.
    " released kit 0.2 put the deployer into another local package
    put( VALUE tt_tdevc( ( devclass = '$ZAFD' ) ) ).
    mo_git->mt_repos = VALUE #( BASE mo_git->mt_repos ( package = '$ZAFD' url = `https://github.com/o/deployer` branch = `refs/heads/main` ) ).
    text_like( i_text = update( i_test = abap_true ) i_pattern = `Uninstall the old local package $ZAFD*` ).
    text_like( i_text = update( ) i_pattern = `Old local package $ZAFD uninstalled / $ZUTD up to date` ).
    " objects left in it stop the update
    mo_git->mt_repos = VALUE #( BASE mo_git->mt_repos ( package = '$ZAFD' url = `https://github.com/o/deployer` branch = `refs/heads/main` ) ).
    object( i_object = 'PROG' i_name = 'ZAFD_LEFT' i_package = '$ZAFD' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZAFD_LEFT` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZAFD_LEFT` ).
    mo_git->mv_stays = abap_true.
    text_like( i_text = update( ) i_pattern = `ERROR: old local package $ZAFD not uninstalled, 1 object(s) left*` ).
  ENDMETHOD.

  METHOD broken_kit_is_not_pulled.
    object( i_object = 'PROG' i_name = 'ZAIK_INSTALL_AND_REPAIR' i_package = c_kit ).
    mo_out->mt_files = VALUE #( repo = lcl_kit=>c_kit_repo ( path = `/src/` name = `zaik_install_and_repair.prog.abap` text = |REPORT zaik_install_and_repair.\nDATA x TYPE nothing_there.| ) ).
    text_like( i_text = mo->kit_syntax_error( i_url = lcl_kit=>c_kit_repo i_branch = `main` ) i_pattern = `*(DATA x TYPE nothing_there.)` ).
    mo_git->mt_files = VALUE #( ( `/src/a.prog.abap` ) ).
    text_like( i_text = update( c_kit ) i_pattern = `ERROR: not pulled - the kit on GitHub (branch main) has a syntax error here*` ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
    mo_out->mt_files[ 1 ]-text = |REPORT zaik_install_and_repair.\nWRITE 'x'.|.
    cl_abap_unit_assert=>assert_initial( mo->kit_syntax_error( i_url = lcl_kit=>c_kit_repo i_branch = `main` ) ).
  ENDMETHOD.

  METHOD update_button.
    " the update ran but the source is the same: the screen unlocks
    mo_out->mt_kit = VALUE #( ( category = 'SUMMARY' status = lcl_kit=>c_green info = 'fine' ) ).
    gv_kit_state = 'O'.
    lcl_kit=>kit_update_restart( ).
    asked( `kit update` ).
    cl_abap_unit_assert=>assert_equals( act = gv_kit_state exp = 'C' ).
    " it failed: the screen stays locked
    gv_kit_state = 'O'.
    mo_out->mt_kit = VALUE #( ( category = 'SUMMARY' status = lcl_kit=>c_red info = 'not pulled' ) ).
    lcl_kit=>kit_update_restart( ).
    cl_abap_unit_assert=>assert_equals( act = gv_kit_state exp = 'O' ).
    cl_abap_unit_assert=>assert_equals( act = sy-msgty exp = 'S' ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_programs DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " app deployer, caches, destination, init classes, unit tests and ATC of the installed project
  PRIVATE SECTION.
    METHODS setup.
    METHODS teardown.
    METHODS item IMPORTING i_category TYPE csequence DEFAULT 'LP_APP' i_test TYPE abap_bool DEFAULT abap_true PREFERRED PARAMETER i_category RETURNING VALUE(r) TYPE string.
    METHODS core RETURNING VALUE(rs) TYPE lcl_kit=>ty_repo.
    METHODS deployer_missing FOR TESTING.
    METHODS deployer_does_the_step FOR TESTING.
    METHODS deployer_step_fails FOR TESTING.
    METHODS deployer_no_authorization FOR TESTING.
    METHODS deployer_without_result FOR TESTING.
    METHODS launchpad_cache FOR TESTING.
    METHODS launchpad_cache_not_reported FOR TESTING.
    METHODS launchpad_cache_test_run FOR TESTING.
    METHODS gateway_cache_and_index FOR TESTING.
    METHODS cache_errors FOR TESTING.
    METHODS destination_answers FOR TESTING.
    METHODS exit_is_created FOR TESTING.
    METHODS init_class_runs FOR TESTING.
    METHODS init_class_fails FOR TESTING.
    METHODS unit_tests_pass FOR TESTING.
    METHODS unit_tests_fail FOR TESTING.
    METHODS atc_fine FOR TESTING.
    METHODS atc_priority_1 FOR TESTING.
    METHODS atc_no_variant FOR TESTING.
    METHODS verified_after_a_real_run FOR TESTING.
ENDCLASS.

CLASS ltc_programs IMPLEMENTATION.
  METHOD setup.
    install_app( ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZFAD_APP_DEPLOYER` ).
  ENDMETHOD.

  METHOD teardown.
    CLEAR p_gitdst.
    p_test = abap_true.
    p_verify = abap_true.
    FREE MEMORY ID 'ZAIK_LEVELS'.
    FREE MEMORY ID 'ZAIK_GIT_LOGIN'.
  ENDMETHOD.

  METHOD item.
    CLEAR mo->mv_failed.
    r = mo->deployer_item( i_category = i_category i_object = 'UIAD' i_name = 'ZUT_APP' i_test = i_test ).
  ENDMETHOD.

  METHOD core.
    rs = VALUE #( name = `Core` package = c_core selected = abap_true url = `https://github.com/o/core` ).
  ENDMETHOD.

  METHOD deployer_missing.
    go_db->clear_doubles( ).
    text_like( i_text = item( ) i_pattern = `ERROR: Report ZFAD_APP_DEPLOYER missing*` ).
  ENDMETHOD.

  METHOD deployer_does_the_step.
    mo_out->mt_rows = VALUE #( ( category = 'LP_APP' result = `created` ) ).
    cl_abap_unit_assert=>assert_equals( act = item( i_test = abap_false ) exp = `created` ).
    asked( `deployer real LP_APP UIAD ZUT_APP` ).
    cl_abap_unit_assert=>assert_false( mo->mv_failed ).
  ENDMETHOD.

  METHOD deployer_step_fails.
    mo_out->mt_rows = VALUE #( ( category = 'LP_APP' result = `ERROR: locked` failed = abap_true ) ).
    cl_abap_unit_assert=>assert_equals( act = item( i_test = abap_false ) exp = `ERROR: locked` ).
    cl_abap_unit_assert=>assert_true( mo->mv_failed ).
    " it can have created the app: the caches are cleared anyway
    cl_abap_unit_assert=>assert_true( mo->mv_app_index ).
  ENDMETHOD.

  METHOD deployer_no_authorization.
    mo_out->mt_rows = VALUE #( ( category = 'NO_AUTH' step = 'BAS' info = `Basis: S_USER_AGR` ) ).
    text_like( i_text = item( 'ROLE_UPDATE' ) i_pattern = `ERROR: Basis: S_USER_AGR` ).
    " no row for this step at all
    cl_abap_unit_assert=>assert_equals( act = item( ) exp = CONV string( lcl_kit=>c_no_report ) ).
  ENDMETHOD.

  METHOD deployer_without_result.
    mo_out->mv_no_result = abap_true.
    text_like( i_text = item( ) i_pattern = `ERROR: ZFAD_APP_DEPLOYER returned no result*` ).
    mo_out->mv_raise = abap_true.
    text_like( i_text = item( ) i_pattern = `ERROR: ZFAD_APP_DEPLOYER: *` ).
    " the whole list: missing authorizations are marked on the screen
    CLEAR: mo_out->mv_raise, mo_out->mv_no_result.
    mo_out->mt_rows = VALUE #( ( category = 'NO_AUTH' step = 'USR' info = `My user: S_USER_GRP` ) ).
    p_lpusr = abap_false.
    mo->deployer( EXPORTING is_content = mo->content( ) i_test = abap_true IMPORTING e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_initial( lv_error ).
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>level_text( i_step = 'USR' i_text = `My user: role` ) exp = `My user - not with your user: S_USER_GRP` ).
  ENDMETHOD.

  METHOD launchpad_cache.
    p_test = abap_false.
    mo_out->mt_rows = VALUE #( ( category = 'LP_CACHE' object = 'TRAN' obj_name = '/UI2/INVAL_CACHES' info = `Caches` result = `cleared` ) ).
    " nothing changed: nothing is cleared
    mo->lp_cache_once( ).
    none( 'LP_CACHE' ).
    mo->mt_issues = VALUE #( ( category = 'LP_APP' status = lcl_kit=>c_done ) ).
    mo->lp_cache_once( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'LP_CACHE' )-status exp = lcl_kit=>c_done ).
    " again after a click: the same row
    mo->lp_cache_once( i_click = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_issues ) exp = 2 ).
  ENDMETHOD.

  METHOD launchpad_cache_not_reported.
    p_test = abap_false.
    mo->mv_app_index = abap_true.
    mo_out->mv_raise = abap_true.
    mo->lp_cache_once( ).
    says( i_category = 'LP_CACHE' i_text = `Launchpad caches not cleared*` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'LP_CACHE' )-status exp = lcl_kit=>c_warn ).
  ENDMETHOD.

  METHOD launchpad_cache_test_run.
    mo->mt_issues = VALUE #( ( category = 'LP_APP' status = lcl_kit=>c_tested ) ( category = 'REPO_MISSING' status = lcl_kit=>c_tested ) ).
    mo->cache_preview( ).
    says( i_category = 'GW_CACHE' ).
    says( i_category = 'LP_CACHE' i_text = `After the launchpad changes the real run clears*` ).
    " a new repository can bring the binding of an app that is not in the catalog yet
    mo->mt_issues = VALUE #( ( category = 'REPO_MISSING' status = lcl_kit=>c_tested ) ).
    mo_out->mt_rows = VALUE #( ( category = 'LP_CACHE' object = 'TRAN' obj_name = 'X' info = `would clear` ) ).
    mo->cache_preview( ).
    says( i_category = 'LP_CACHE' i_text = `would clear` ).
  ENDMETHOD.

  METHOD gateway_cache_and_index.
    text_like( i_text = mo->refresh_caches( i_index_only = abap_true ) i_pattern = `Gateway cache not touched / UI5 app index of 0 app(s)*` ).
    fill( i_table = 'O2APPL' i_rows = `APPLNAME=ZUT_BSP` ).
    text_like( i_text = mo->refresh_caches( i_index_only = abap_true ) i_pattern = `*ERROR app index ZUT_BSP not recalculated*` ).
    asked( `app index ZUT_BSP` ).
    fill( i_table = '/UI5/APPIDX' i_rows = `BSP_APPL_NAME=ZUT_BSP;UPDATED_ON=99991231235959` ).
    text_like( i_text = mo->refresh_caches( i_index_only = abap_true ) i_pattern = `*UI5 app index of 1 app(s) recalculated*` ).
    ltd_tables=>set( i_table = '/UI5/APPIDX' i_where = |bsp_appl_name = 'ZUT_BSP'| i_field = 'UI5_REP_ERROR' i_value = 'X' ).
    text_like( i_text = mo->refresh_caches( i_index_only = abap_true ) i_pattern = `*app index ZUT_BSP recalculated with errors*` ).
  ENDMETHOD.

  METHOD cache_errors.
    fill( i_table = 'O2APPL' i_rows = `APPLNAME=ZUT_BSP` ).
    mo_out->mv_raise = abap_true.
    text_like( i_text = mo->refresh_caches( i_index_only = abap_false ) i_pattern = `ERROR gateway cache*ERROR app index ZUT_BSP: *` ).
    cl_abap_unit_assert=>assert_true( mo->mv_failed ).
  ENDMETHOD.

  METHOD destination_answers.
    p_gitdst = 'ZUT_DEST'.
    p_url = `https://github.com/o/core`.
    fill( i_table = 'RFCDES' i_rows = `RFCDEST=ZUT_DEST;RFCTYPE=G` ).
    mo_out->mv_destination = `NOT_USABLE`.
    mo->find_git_login( VALUE #( ( `https://github.com/o/core` ) ) ).
    says( i_category = 'GIT_DEST' i_text = `SM59 destination ZUT_DEST not usable (rc 1): *` ).
    CLEAR mo->mt_issues.
    mo_out->mv_destination = `NO_ANSWER`.
    mo->find_git_login( VALUE #( ) ).
    says( i_category = 'GIT_DEST' i_text = `SM59 destination ZUT_DEST: github.com not reached - *ISRG Root X1*` ).
    CLEAR: mo->mt_issues, mo_out->mv_destination.
    mo_out->mv_code = 401.
    mo->find_git_login( VALUE #( ) ).
    says( i_category = 'GIT_DEST' i_text = `*GitHub answers HTTP 401 Reason for o/core - token invalid*` ).
    CLEAR mo->mt_issues.
    mo_out->mv_code = 200.
    mo->find_git_login( VALUE #( ) ).
    none( 'GIT_DEST' ).
    asked( `ask ZUT_DEST /o/core.git/info/refs?service=git-upload-pack` ).
    says( i_category = 'GIT_EXIT' ).
    " the exit of this kit version is there: nothing to say
    CLEAR mo->mt_issues.
    fill( i_table = 'SEOCLASS' i_rows = |CLSNAME={ lcl_kit=>c_git_exit }| ).
    fill( i_table = 'SEOCLASSTX' i_rows = |CLSNAME={ lcl_kit=>c_git_exit };LANGU=E;DESCRIPT=ZAIK: exit| ).
    mo->find_git_login( VALUE #( ) ).
    cl_abap_unit_assert=>assert_initial( mo->mt_issues ).
  ENDMETHOD.

  METHOD exit_is_created.
    fill( i_table = 'SEOCOMPO' i_rows = `CLSNAME=ZIF_ABAPGIT_EXIT;CMPNAME=ALLOW_SAP_OBJECTS;CMPTYPE=1` ).
    DATA(lt_source) = mo->git_exit_source( ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lt_source[ table_line = `  METHOD zif_abapgit_exit~allow_sap_objects.` ] ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lt_source[ lines( lt_source ) ] exp = `ENDCLASS.` ).
    fill( i_table = 'DWINACTIV' i_rows = |OBJECT=CLSD;OBJ_NAME={ lcl_kit=>c_git_exit };UNAME={ sy-uname }| ).
    text_like( i_text = mo->create_git_exit( abap_false ) i_pattern = `Class ZCL_ABAPGIT_USER_EXIT active in $TMP*` ).
    asked( `create ZCL_ABAPGIT_USER_EXIT` ).
    called( `RS_WORKING_OBJECTS_ACTIVATE` ).
    fill( i_table = 'DWINACTIV' i_rows = |OBJECT=CPUB;OBJ_NAME={ lcl_kit=>c_git_exit };UNAME=STAYS| ).
    text_like( i_text = mo->create_git_exit( abap_false ) i_pattern = `ERROR: *created but still inactive*` ).
    mo_out->mv_raise = abap_true.
    text_like( i_text = mo->create_git_exit( abap_false ) i_pattern = `ERROR: *not created*` ).
  ENDMETHOD.

  METHOD init_class_runs.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_INIT' ).
    fill( i_table = 'SEOMETAREL' i_rows = `CLSNAME=ZCL_UT_INIT;REFCLSNAME=IF_OO_ADT_CLASSRUN;VERSION=1` ).
    text_like( i_text = mo->init_class_run( i_class = 'ZCL_UT_INIT' i_package = c_core i_test = abap_true ) i_pattern = `Would run ZCL_UT_INIT*` ).
    cl_abap_unit_assert=>assert_equals( act = mo->init_class_run( i_class = 'ZCL_UT_INIT' i_package = c_core i_test = abap_false ) exp = `No output` ).
    asked( `class ZCL_UT_INIT` ).
    mo_out->mv_output = `3 rows written`.
    text_like( i_text = mo->init_class_run( i_class = 'ZCL_UT_INIT' i_package = c_core i_test = abap_false ) i_pattern = `Output: 3 rows written*` ).
    mo_out->mv_output = repeat( val = `x` occ = 300 ).
    text_like( i_text = mo->init_class_run( i_class = 'ZCL_UT_INIT' i_package = c_core i_test = abap_false ) i_pattern = `Output: xxx*...` ).
  ENDMETHOD.

  METHOD init_class_fails.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_INIT' ).
    text_like( i_text = mo->init_class_run( i_class = 'ZCL_UT_INIT' i_package = c_core i_test = abap_false ) i_pattern = `Not run - *does not implement IF_OO_ADT_CLASSRUN*` ).
    fill( i_table = 'SEOMETAREL' i_rows = `CLSNAME=ZCL_UT_INIT;REFCLSNAME=IF_OO_ADT_CLASSRUN;VERSION=1` ).
    mo_out->mv_raise = abap_true.
    text_like( i_text = mo->init_class_run( i_class = 'ZCL_UT_INIT' i_package = c_core i_test = abap_false ) i_pattern = `failed - *` ).
    cl_abap_unit_assert=>assert_true( mo->mv_failed ).
  ENDMETHOD.

  METHOD unit_tests_pass.
    object( i_object = 'CLAS' i_name = 'ZCL_UT' ).
    mo->verify_unit( core( ) ).
    says( i_category = 'VERIFY_UNIT' i_text = `Core: 0 unit tests*` ).
    CLEAR mo->mt_issues.
    mo_out->mt_tests = VALUE #( ( name = `ONE` ) ( name = `TWO` skip = abap_true text = `no feature` ) ).
    mo->verify_unit( core( ) ).
    asked( `1 object(s) with unit tests` ).
    says( i_category = 'VERIFY_UNIT' i_text = `Core: 1 unit test(s) passed (2 test class(es)), 1 skipped*` ).
    text_like( i_text = row( 'VERIFY_UNIT' )-result i_pattern = `Skipped: *no feature*` ).
  ENDMETHOD.

  METHOD unit_tests_fail.
    mo_out->mt_tests = VALUE #( ( name = `ONE` ) ( name = `TWO` text = `wrong` ) ).
    mo->verify_unit( core( ) ).
    says( i_category = 'VERIFY_UNIT' i_text = `Core: 1 failure(s) in 2 unit test(s)` ).
    text_like( i_text = row( 'VERIFY_UNIT' )-result i_pattern = `ERROR: *wrong*` ).
    CLEAR mo->mt_issues.
    mo_out->mv_raise = abap_true.
    mo->verify_unit( core( ) ).
    says( i_category = 'VERIFY_UNIT' i_text = `Core: unit tests could not run` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'VERIFY_UNIT' )-status exp = lcl_kit=>c_failed ).
  ENDMETHOD.

  METHOD atc_fine.
    object( i_object = 'CLAS' i_name = 'ZCL_UT' ).
    mo_out->mt_findings = VALUE #( ( exemption_status = if_satc_api_result=>exemption_status-unresolved severity = if_ci_atc_check=>finding_severities-warning )
                                   ( exemption_status = if_satc_api_result=>exemption_status-unresolved severity = if_ci_atc_check=>finding_severities-note ) ).
    mo->verify_atc( core( ) ).
    says( i_category = 'VERIFY_ATC' i_text = `Core: ATC OK (check variant ABAP_CLOUD_DEVELOPMENT_DEFAULT); 1 priority 2, 1 priority 3 in * object(s)` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'VERIFY_ATC' )-status exp = lcl_kit=>c_ok ).
  ENDMETHOD.

  METHOD atc_priority_1.
    new_kit( replace( val = json( ) sub = `"packages":[]` with = `"packages":[{"name":"ZUT_STD","parent":"ROOT","languageVersion":"NAC"}]` ) ).
    mo_out->mt_findings = VALUE #( exemption_status = if_satc_api_result=>exemption_status-unresolved severity = if_ci_atc_check=>finding_severities-error
                                   ( package = c_core object = VALUE #( name = 'ZCL_BAD' ) ) ( package = 'ZUT_STD' object = VALUE #( name = 'ZCL_STD' ) ) ).
    mo->verify_atc( core( ) ).
    says( i_category = 'VERIFY_ATC' i_text = `Core: ATC * priority 1 (check variant *` ).
    says( i_category = 'VERIFY_ATC' i_text = `*Standard ABAP objects, not counted*` ).
  ENDMETHOD.

  METHOD atc_no_variant.
    CLEAR mo_out->mv_variant.
    mo->verify_atc( core( ) ).
    says( i_category = 'VERIFY_ATC' i_text = `Core: ATC NOT VERIFIED: no default check variant*` ).
    CLEAR mo->mt_issues.
    mo_out->mv_variant = `BROKEN`.
    mo->verify_atc( core( ) ).
    says( i_category = 'VERIFY_ATC' i_text = `Core: ATC NOT VERIFIED: default check variant BROKEN not usable*` ).
    CLEAR mo->mt_issues.
    mo_out->mv_raise = abap_true.
    mo->verify_atc( core( ) ).
    says( i_category = 'VERIFY_ATC' i_text = `Core: ATC could not run` ).
    text_like( i_text = row( 'VERIFY_ATC' )-result i_pattern = `ERROR: *` ).
  ENDMETHOD.

  METHOD verified_after_a_real_run.
    p_verify = abap_true.
    p_test = abap_false.
    mo->verify( ).
    says( i_category = 'VERIFY_UNIT' i_name = c_core ).
    says( i_category = 'VERIFY_ATC' i_name = c_core ).
    " Demo has no objects
    none( i_category = 'VERIFY_UNIT' i_name = c_demo ).
    CLEAR mo->mt_issues.
    mo->mt_issues = VALUE #( ( category = 'REPO_PULL' obj_name = c_core status = lcl_kit=>c_failed ) ).
    mo->verify( ).
    none( 'VERIFY_UNIT' ).
  ENDMETHOD.
ENDCLASS.
