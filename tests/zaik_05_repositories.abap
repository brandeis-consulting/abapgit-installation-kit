CLASS ltc_repos_db DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " what the comparison with GitHub plans; abapGit is the double LTD_GIT
  PRIVATE SECTION.
    CONSTANTS c_prog TYPE string VALUE `/src/zut_report.prog.abap`.
    METHODS setup.
    METHODS logged IMPORTING i_info TYPE string i_name TYPE csequence DEFAULT c_core.
    METHODS detail IMPORTING i_text TYPE csequence RETURNING VALUE(r) TYPE i.
    METHODS stacks RETURNING VALUE(r) TYPE string.
    METHODS waits_for_a_project FOR TESTING.
    METHODS pool_missing FOR TESTING.
    METHODS other_url_same_repository FOR TESTING.
    METHODS own_pin_is_removed FOR TESTING.
    METHODS branch_without_the_wanted_one FOR TESTING.
    METHODS branch_of_the_descriptor FOR TESTING.
    METHODS folder_of_another_release FOR TESTING.
    METHODS local_folder_other_release FOR TESTING.
    METHODS error_at_the_folders FOR TESTING.
    METHODS short_text_is_no_pull FOR TESTING.
    METHODS mixed_routes_no_pull FOR TESTING.
    METHODS unknown_request_as_test FOR TESTING.
    METHODS tables_not_comparable FOR TESTING.
    METHODS gone_table_with_data_stays FOR TESTING.
    METHODS gone_table_and_a_difference FOR TESTING.
    METHODS gone_table_emptied_later FOR TESTING.
    METHODS stayed_different_is_known FOR TESTING.
    METHODS stays_different_in_this_run FOR TESTING.
    METHODS other_files_are_pulled_again FOR TESTING.
    METHODS translations_are_pulled_once FOR TESTING.
    METHODS known_translations_are_named FOR TESTING.
    METHODS unchanged_objects_need_no_go FOR TESTING.
    METHODS held_table_not_overwritten FOR TESTING.
    METHODS local_source_goes_with_pull FOR TESTING.
    METHODS old_source_after_the_pull FOR TESTING.
    METHODS drafts_are_held FOR TESTING.
    METHODS own_files_of_the_log FOR TESTING.
    METHODS locks_of_other_requests FOR TESTING.
    METHODS inactive_after_a_pull FOR TESTING.
ENDCLASS.

CLASS ltc_repos_db IMPLEMENTATION.
  METHOD setup.
    put( VALUE tt_seoclass( ( clsname = 'ZCL_ABAPGIT_REPO_SRV' ) ) ).
  ENDMETHOD.

  METHOD logged.
    fill( i_table = 'ZAIK_RUN_ITEM' i_rows = |CATEGORY=LOG_DETAIL;OBJ_NAME={ i_name };INFO={ i_info }| ).
  ENDMETHOD.

  METHOD detail.
    LOOP AT mo->mt_issues INTO DATA(ls_row) WHERE category = 'LOG_DETAIL'.
      IF ls_row-info CP i_text.
        r += 1.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD stacks.
    r = replace( val = json( ) sub = `"packages":[]` with =
      `"packages":[{"name":"ZUT_CORE_X","parent":"ZUT_CORE","languageVersion":"abapCloud","stacks":["2025"]}]` ).
  ENDMETHOD.

  METHOD waits_for_a_project.
    new_kit( replace( val = replace( val = json( ) sub = `"packages":[]` with =
      `"packages":[],"references":[{"name":"Base","url":"https://github.com/o/base"}]` ) sub = `"dependsOn":["Core"]` with = `"dependsOn":["Core","Base"]` ) ).
    mo->mt_issues = VALUE #( ( category = 'REF_PROJECT' obj_name = 'BASE' action = 'Run the kit for it' ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_WAITING' i_name = c_demo i_text = `Demo: installed after Base*` ).
  ENDMETHOD.

  METHOD pool_missing.
    CLEAR mo->mv_pool.
    mo->mv_pool_error = `no pool`.
    mo->find_repositories( ).
    says( i_category = 'REPO_ERROR' i_name = c_root i_text = `no pool` ).
  ENDMETHOD.

  METHOD other_url_same_repository.
    " cached as own although the address differs: only a hint
    mo->mt_foreign = VALUE #( ( |{ c_core }\|| ) ).
    mo_git->mt_repos[ 1 ]-url = `https://github.com/o/core-old`.
    mo->find_repositories( ).
    says( i_category = 'REPO_URL' i_name = c_core i_text = `Core is connected to https://github.com/o/core-old*` ).
  ENDMETHOD.

  METHOD own_pin_is_removed.
    p_url = `https://github.com/o/core`.
    mo_git->mv_pinned = `0123456789`.
    mo->find_repositories( ).
    says( i_category = 'REPO_PINNED' i_name = c_core i_text = `Core is fixed to commit 0123456 in abapGit - probably left by a stopped run*` ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'REPO_PINNED' i_name = c_core )-action exp = `Follow the branch again` ).
  ENDMETHOD.

  METHOD branch_without_the_wanted_one.
    p_branch = `next`.
    mo->mt_branch = VALUE #( ( `https://github.com/o/core||test` ) ( `https://github.com/o/demo|X|` ) ).
    mo_git->mt_repos[ 1 ]-branch = `refs/heads/test`.
    mo->find_repositories( ).
    says( i_category = 'REPO_STAYS' i_name = c_core i_text = `Core stays on branch test: it has no branch next` ).
    says( i_category = 'REPO_BRANCH' i_name = c_demo i_text = `Demo is on branch main, this run wants next*` ).
  ENDMETHOD.

  METHOD branch_of_the_descriptor.
    new_kit( replace( val = json( ) sub = `o/core",` with = `o/core","branch":"stable",` ) ).
    cl_abap_unit_assert=>assert_equals( act = mo->branch_for( `https://github.com/O/core.git` ) exp = `stable` ).
    cl_abap_unit_assert=>assert_equals( act = mo->branch_for( `https://github.com/o/demo/` ) exp = `main` ).
    " GitHub is asked once per repository
    p_branch = `next`.
    cl_abap_unit_assert=>assert_equals( act = mo->branch_for( `https://github.com/o/demo` ) exp = `next` ).
    mo_git->mt_no_branch = VALUE #( ( `next` ) ).
    cl_abap_unit_assert=>assert_equals( act = mo->branch_for( `https://github.com/o/demo` ) exp = `next` ).
    cl_abap_unit_assert=>assert_equals( act = mo->branch_for( `https://github.com/o/core` ) exp = `stable` ).
  ENDMETHOD.

  METHOD folder_of_another_release.
    new_kit( stacks( ) ).
    mo_git->mt_folders = VALUE #( ( `/src/x/` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_RELEASE' i_name = c_core i_text = `Core: ZUT_CORE_X not for this release (for 2025 only*exclude /src/x/` ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'REPO_RELEASE' i_name = c_core )-action exp = `Exclude locally (abapGit)` ).
  ENDMETHOD.

  METHOD local_folder_other_release.
    new_kit( stacks( ) ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_X' parentcl = c_core ) ) ).
    mo_git->mt_missing = VALUE #( ( `/src/x/` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_RELEASE' i_name = c_core i_text = `*exclude /src/x/` ).
    says( i_category = 'REPO_WAITING' i_name = c_demo ).
  ENDMETHOD.

  METHOD error_at_the_folders.
    new_kit( stacks( ) ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_X' parentcl = c_core ) ) ).
    mo_git->mv_step_error = `broken settings`.
    mo->find_repositories( ).
    says( i_category = 'REPO_ERROR' i_name = c_core i_text = `Core: broken settings` ).
  ENDMETHOD.

  METHOD unknown_request_as_test.
    " the update that waits is announced, although the real run cannot use this request
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_1' parentcl = c_core korrflag = abap_true ) ) ).
    p_trkorr = c_req.
    mo_git->mt_files = VALUE #( ( c_prog ) ).
    mo->find_repositories( ).
    none( 'TRANSPORT_MIX' ).
    says( i_category = 'REPO_PULL' i_name = c_core ).
    " the real run stops before; reached all the same, it pulls nothing
    CLEAR mo->mt_issues.
    p_test = abap_false.
    mo->find_repositories( ).
    says( i_category = 'TRANSPORT_MIX' i_name = c_core i_text = |*request { c_req } does not exist*no pull*| ).
    none( 'REPO_PULL' ).
  ENDMETHOD.

  METHOD short_text_is_no_pull.
    " #290: the step PKG_TEXT sets the text back, nothing is left to pull or to take over
    DATA(lv_file) = `/src/package.devc.xml`.
    mo_git->mt_files = VALUE #( ( lv_file ) ).
    mo_git->mt_text = VALUE #( ( |{ c_core } { lv_file }| ) ).
    mo_git->mt_takeover = VALUE #( ( |overwrite DEVC { c_core } - differs in the system| ) ).
    " nobody sets the text: it stays a takeover
    mo->find_repositories( ).
    says( i_category = 'REPO_TAKEOVER' i_name = c_core ).
    CLEAR mo->mt_issues.
    mo->add( i_prio = 1 i_kind = lcl_kit=>c_struct i_category = 'PKG_TEXT' i_object = 'DEVC' i_name = CONV #( c_core ) i_info = `text` i_action = 'Set' ).
    mo->find_repositories( ).
    none( 'REPO_TAKEOVER' ).
    none( 'REPO_PULL' ).
    " another file differs as well: a plain pull, the package is not named
    CLEAR mo->mt_issues.
    mo->add( i_prio = 1 i_kind = lcl_kit=>c_struct i_category = 'PKG_TEXT' i_object = 'DEVC' i_name = CONV #( c_core ) i_info = `text` i_action = 'Set' ).
    mo_git->mt_files = VALUE #( ( lv_file ) ( c_prog ) ).
    mo->find_repositories( ).
    none( 'REPO_TAKEOVER' ).
    says( i_category = 'REPO_PULL' i_name = c_core i_text = |Core: 1 file(s) differ from GitHub*{ c_prog }| ).
  ENDMETHOD.

  METHOD mixed_routes_no_pull.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_1' parentcl = c_core korrflag = abap_true pdevclass = 'ZLA1' )
                         ( devclass = 'ZUT_CORE_2' parentcl = c_core korrflag = abap_true ) ) ).
    mo_git->mt_files = VALUE #( ( c_prog ) ).
    mo->find_repositories( ).
    says( i_category = 'TRANSPORT_MIX' i_name = c_core i_text = `Core: packages record into different routes*no pull*` ).
    none( 'REPO_PULL' ).
  ENDMETHOD.

  METHOD tables_not_comparable.
    mo_git->mt_files = VALUE #( ( `/src/zut_tab.tabl.xml` ) ).
    mo_git->mv_held_error = `no access`.
    mo->find_repositories( ).
    says( i_category = 'REPO_ERROR' i_name = c_core i_text = `Core: *no access*` ).
    none( 'REPO_PULL' ).
  ENDMETHOD.

  METHOD gone_table_with_data_stays.
    " only a table with rows is gone on GitHub: named, no step - its deletion was planned 16 times (#301)
    p_test = abap_false.
    mo_git->mt_files = VALUE #( ( `/src/zut_gone.tabl.xml` ) ).
    mo_git->mt_held_names = VALUE #( ( `ZUT_GONE` ) ).
    mo_git->mt_held_files = VALUE #( ( `/src/zut_gone.tabl.xml` ) ).
    mo_git->mt_held_texts = VALUE #( ( `ZUT_GONE: gone on GitHub, it stays because it holds data` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_DATALOSS' i_name = c_core i_text = `Core: 1 table(s) not pulled*ZUT_GONE: gone on GitHub, it stays*` ).
    none( 'REPO_TAKEOVER' ).
    none( 'REPO_PULL' ).
    none( 'REPO_DIFFSTAYS' ).
  ENDMETHOD.

  METHOD gone_table_and_a_difference.
    " the class goes with a go, the table stays: the row of the step does not count its file
    p_test = abap_false.
    mo_git->mt_files = VALUE #( ( `/src/zcl_gone.clas.abap` ) ( `/src/zut_gone.tabl.xml` ) ).
    mo_git->mt_takeover = VALUE #( ( `delete CLAS ZCL_GONE - gone on GitHub` ) ).
    mo_git->mt_held_names = VALUE #( ( `ZUT_GONE` ) ).
    mo_git->mt_held_files = VALUE #( ( `/src/zut_gone.tabl.xml` ) ).
    mo_git->mt_held_texts = VALUE #( ( `ZUT_GONE: gone on GitHub, it stays because it holds data` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_TAKEOVER' i_name = c_core i_text = `Core: the pull would delete 1, *; 1 file(s) from GitHub*` ).
    says( i_category = 'REPO_DATALOSS' i_name = c_core i_text = `*ZUT_GONE*` ).
    " a difference that is not the table's and stays after the pull is still named
    CLEAR mo->mt_issues.
    mo->mt_pull_seen[ package = c_core ]-pulled = abap_true.
    mo->find_repositories( ).
    says( i_category = 'REPO_DIFFSTAYS' i_name = c_core i_text = `Core: pulled in this run, the same 1 file(s) still differ*zcl_gone*` ).
  ENDMETHOD.

  METHOD gone_table_emptied_later.
    " the rows are deleted: abapGit no longer holds the table, its deletion needs a go
    p_test = abap_false.
    mo_git->mt_files = VALUE #( ( `/src/zut_gone.tabl.xml` ) ).
    mo_git->mt_takeover = VALUE #( ( `delete TABL ZUT_GONE - gone on GitHub` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_TAKEOVER' i_name = c_core i_text = `Core: the pull would delete 1, *TABL ZUT_GONE*` ).
    none( 'REPO_DATALOSS' ).
  ENDMETHOD.

  METHOD stayed_different_is_known.
    mo_git->mt_files = VALUE #( ( c_prog ) ).
    logged( |differs after the pull at abc: { c_prog }| ).
    mo->find_repositories( ).
    says( i_category = 'REPO_DIFFSTAYS' i_name = c_core i_text = `Core: the same 1 file(s) stayed different after an earlier pull*` ).
    none( 'REPO_PULL' ).
    " one more file: pulled again
    CLEAR mo->mt_issues.
    APPEND `/src/zut_new.prog.abap` TO mo_git->mt_files.
    mo->find_repositories( ).
    says( i_category = 'REPO_PULL' i_name = c_core ).
  ENDMETHOD.

  METHOD stays_different_in_this_run.
    p_test = abap_false.
    mo_git->mt_files = VALUE #( ( c_prog ) ).
    mo->mt_pull_seen = VALUE #( ( package = c_core files = c_prog pulled = abap_true ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_DIFFSTAYS' i_name = c_core i_text = `Core: pulled in this run, the same 1 file(s) still differ*` ).
    cl_abap_unit_assert=>assert_equals( act = detail( `differs after the pull at abc: *` ) exp = 1 ).
    cl_abap_unit_assert=>assert_true( mo->mt_pull_seen[ 1 ]-logged ).
    " the files are logged once
    CLEAR mo->mt_issues.
    mo->find_repositories( ).
    cl_abap_unit_assert=>assert_equals( act = detail( `*` ) exp = 0 ).
  ENDMETHOD.

  METHOD other_files_are_pulled_again.
    p_test = abap_false.
    mo_git->mt_files = VALUE #( ( c_prog ) ).
    mo->find_repositories( ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_pull_seen[ package = c_core ]-files exp = c_prog ).
    mo->mt_pull_seen[ package = c_core ]-pulled = abap_true.
    mo_git->mt_files = VALUE #( ( `/src/zut_new.prog.abap` ) ).
    CLEAR mo->mt_issues.
    mo->find_repositories( ).
    cl_abap_unit_assert=>assert_false( mo->mt_pull_seen[ package = c_core ]-pulled ).
    says( i_category = 'REPO_PULL' i_name = c_core ).
  ENDMETHOD.

  METHOD translations_are_pulled_once.
    mo_git->mt_i18n = VALUE #( ( `/src/zut_report.prog.i18n.de.po` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_PULL' i_name = c_core i_text = `Core: 1 file(s) differ from GitHub*i18n*` ).
    none( 'REPO_I18N' ).
  ENDMETHOD.

  METHOD known_translations_are_named.
    p_test = abap_false.
    mo_git->mt_i18n = VALUE #( ( `/src/zut_report.prog.i18n.de.po` ) ).
    mo->mt_pull_seen = VALUE #( ( package = c_core pulled = abap_true ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_I18N' i_name = c_core i_text = `Core: 1 translation file(s) not imported by abapGit*` ).
    cl_abap_unit_assert=>assert_equals( act = detail( `differs after the pull*i18n*` ) exp = 1 ).
    none( 'REPO_PULL' ).
  ENDMETHOD.

  METHOD unchanged_objects_need_no_go.
    mo_git->mt_files = VALUE #( ( c_prog ) ).
    mo_git->mt_kept = VALUE #( ( `overwrite PROG ZUT_REPORT` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_PULL' i_name = c_core ).
    cl_abap_unit_assert=>assert_equals( act = detail( `unchanged since the last pull, no go needed: overwrite PROG ZUT_REPORT*` ) exp = 1 ).
  ENDMETHOD.

  METHOD held_table_not_overwritten.
    mo_git->mt_files = VALUE #( ( `/src/zut_tab.tabl.xml` ) ( c_prog ) ).
    mo_git->mt_held_names = VALUE #( ( `ZUT_TAB` ) ).
    mo_git->mt_held_files = VALUE #( ( `/src/zut_tab.tabl.xml` ) ).
    mo_git->mt_held_texts = VALUE #( ( `ZUT_TAB: field gone` ) ).
    mo_git->mt_takeover = VALUE #( ( `overwrite TABL ZUT_TAB (changed)` ) ( `overwrite PROG ZUT_REPORT the inactive draft of OTHER` )
                                   ( `delete CLAS ZCL_UT_OLD` ) ( `move CLAS ZCL_UT_MOVED` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_DATALOSS' i_name = c_core i_text = `Core: 1 table(s) not pulled, the change can lose data*` ).
    says( i_category = 'REPO_TAKEOVER' i_name = c_core i_text = `Core: the pull would delete 1, move 1, overwrite 1 object(s)*1 file(s) from GitHub*` ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_held_drafts exp = VALUE string_table( ( `PROG ZUT_REPORT` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_left_out exp = VALUE string_table( ( CONV string( c_core ) ) ) ).
  ENDMETHOD.

  METHOD local_source_goes_with_pull.
    " an own change the pull overwrites is not named a second time
    mo_git->mt_files = VALUE #( ( c_prog ) ).
    mo_git->mt_local = VALUE #( ( c_prog ) ).
    mo_git->mt_takeover = VALUE #( ( `overwrite PROG ZUT_REPORT (changed)` ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_TAKEOVER' i_name = c_core ).
    none( 'REPO_LOCAL' ).
  ENDMETHOD.

  METHOD old_source_after_the_pull.
    mo_git->mt_local = VALUE #( ( c_prog ) ).
    mo->mt_pull_seen = VALUE #( ( package = c_core pulled = abap_true ) ).
    mo->find_repositories( ).
    says( i_category = 'REPO_OLDSRC' i_name = c_core i_text = `*an old source may still be active*` ).
    cl_abap_unit_assert=>assert_equals( act = detail( `source in the system: *` ) exp = 1 ).
  ENDMETHOD.

  METHOD drafts_are_held.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT_DONE' ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=ONE|OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=TWO|` &&
                                         `OBJECT=CLAS;OBJ_NAME=ZCL_UT;UNAME=ONE|OBJECT=CLAS;OBJ_NAME=ZCL_UT_DONE;UNAME=ONE` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZCL_UT========================CM001;STATE=I` ).
    " a class without inactive source is only a leftover of the worklist
    cl_abap_unit_assert=>assert_equals( act = mo->drafts( c_core ) exp = VALUE string_table( ( `CLAS ZCL_UT ONE` ) ( `PROG ZUT_REPORT ONE, TWO` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = mo->hold_drafts( c_core ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_held_drafts exp = VALUE string_table( ( `CLAS ZCL_UT` ) ( `PROG ZUT_REPORT` ) ) ).
    " inactive after a pull of this run: no draft of a developer
    mo->mt_pulled = VALUE #( ( CONV string( c_core ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->drafts( c_core ) ) exp = 1 ).
  ENDMETHOD.

  METHOD own_files_of_the_log.
    cl_abap_unit_assert=>assert_initial( mo->own_files( c_core ) ).
    mo->mt_own_files = VALUE #( ( package = c_core files = VALUE #( ( `PROG ZUT_REPORT` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( act = mo->own_files( c_core ) exp = VALUE string_table( ( `PROG ZUT_REPORT` ) ) ).
  ENDMETHOD.

  METHOD locks_of_other_requests.
    mo_git->mt_names = VALUE #( FOR i = 1 UNTIL i > 6 ( |ZCL_UT_{ i }| ) ).
    request( ).
    request( i_request = c_task i_task_of = c_req ).
    p_trkorr = 'UTSK900009'.
    cl_abap_unit_assert=>assert_initial( mo->pull_locks( i_package = c_core i_pool = 'X' ) ).
    DO 6 TIMES.
      fill( i_table = 'TLOCK' i_rows = |OBJECT=CLAS;LOKEY=ZCL_UT_{ sy-index };HIKEY=ZCL_UT_{ sy-index };TRKORR={ c_task }| ).
    ENDDO.
    cl_abap_unit_assert=>assert_char_cp( act = mo->pull_locks( i_package = c_core i_pool = 'X' )
      exp = |6 object(s) locked in open request { c_req } (CLAS ZCL_UT_1, *, ...): CTS records an object in one request only*| ).
    " the request of this run is no obstacle
    p_trkorr = c_req.
    cl_abap_unit_assert=>assert_initial( mo->pull_locks( i_package = c_core i_pool = 'X' ) ).
  ENDMETHOD.

  METHOD inactive_after_a_pull.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=ONE|OBJECT=PROG;OBJ_NAME=ZOTHER;UNAME=ONE` ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->inactive_objects( ) ) exp = 1 ).
    " the subtree of a repository that is not selected is left out
    mo->mt_repo_sel = VALUE #( ( `DEMO` ) ).
    cl_abap_unit_assert=>assert_initial( mo->inactive_objects( ) ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_packages_db DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " packages: what is missing, wrong or left over, and the checks of the root package
  PRIVATE SECTION.
    METHODS with_packages RETURNING VALUE(r) TYPE string.
    METHODS missing_packages FOR TESTING.
    METHODS wrong_parent FOR TESTING.
    METHODS folder_package_wrong_parent FOR TESTING.
    METHODS not_selected_is_not_created FOR TESTING.
    METHODS language_version FOR TESTING.
    METHODS attributes_like_the_root FOR TESTING.
    METHODS attributes_of_the_template FOR TESTING.
    METHODS component_only_for_cloud FOR TESTING.
    METHODS short_text_of_the_repository FOR TESTING.
    METHODS template_missing FOR TESTING.
    METHODS gone_package_stays_as_it_is FOR TESTING.
    METHODS gone_package_gets_recording FOR TESTING.
    METHODS folder_package_is_corrected FOR TESTING.
    METHODS unread_repository_keeps_rule FOR TESTING.
    METHODS empty_package_left FOR TESTING.
    METHODS empty_with_foreign_below FOR TESTING.
    METHODS root_empty_or_missing FOR TESTING.
    METHODS root_inside_the_project FOR TESTING.
    METHODS root_is_the_content_package FOR TESTING.
    METHODS installed_below_another_root FOR TESTING.
    METHODS recording_needs_a_request FOR TESTING.
    METHODS closed_request FOR TESTING.
    METHODS role_needs_customizing_request FOR TESTING.
    METHODS content_package_missing FOR TESTING.
    METHODS binding_without_content_pack FOR TESTING.
    METHODS app_without_content_package FOR TESTING.
    METHODS kept_when_created_by_others FOR TESTING.
    METHODS holder_not_running FOR TESTING.
    METHODS holder_unknown_is_alive FOR TESTING.
    METHODS request_to_release FOR TESTING.
ENDCLASS.

CLASS ltc_packages_db IMPLEMENTATION.
  METHOD with_packages.
    r = replace( val = json( ) sub = `"packages":[]` with =
      `"packages":[{"name":"ZUT_PAR","parent":"ROOT","languageVersion":"abapCloud","description":"Parent"},` &&
      `{"name":"ZUT_CORE_NAC","parent":"ZUT_PAR","languageVersion":"standardAbap","description":"Standard"},` &&
      `{"name":"ZUT_TOP","parent":"NONE","languageVersion":"abapCloud","description":"Beside"}]` ).
  ENDMETHOD.

  METHOD missing_packages.
    new_kit( with_packages( ) ).
    mo->find_missing_packages( ).
    says( i_category = 'PKG_MISSING' i_name = 'ZUT_PAR' i_text = `Package ZUT_PAR below ZUT: not there yet*` ).
    says( i_category = 'PKG_MISSING' i_name = 'ZUT_TOP' i_text = `Package ZUT_TOP (without parent)*` ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'PKG_MISSING' i_name = 'ZUT_CORE_NAC' )-action exp = `Create (Standard ABAP)` ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'PKG_MISSING' i_name = 'ZUT_PAR' )-action exp = `Create (ABAP Cloud)` ).
    none( i_category = 'PKG_MISSING' i_name = c_core ).
  ENDMETHOD.

  METHOD wrong_parent.
    new_kit( with_packages( ) ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_PAR' ) ( devclass = 'ZUT_CORE_NAC' parentcl = c_core ) ( devclass = 'ZUT_TOP' parentcl = c_core ) ) ).
    mo->find_missing_packages( ).
    says( i_category = 'PKG_PARENT' i_name = 'ZUT_PAR' i_text = `Package ZUT_PAR is without parent*expects it below ZUT` ).
    says( i_category = 'PKG_REPARENT' i_name = 'ZUT_CORE_NAC' i_text = `*is below ZUT_CORE, *expects it below ZUT_PAR` ).
    " a package without parent in the descriptor stays where it is
    none( i_category = 'PKG_REPARENT' i_name = 'ZUT_TOP' ).
  ENDMETHOD.

  METHOD folder_package_wrong_parent.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_A' parentcl = c_core ) ( devclass = 'ZUT_CORE_B' parentcl = c_root ) ( devclass = 'ZUT_CORE_C' ) ) ).
    mo->mt_repo_texts = VALUE #( ( devclass = 'ZUT_CORE_A' parentcl = c_core repo = c_core ) ( devclass = 'ZUT_CORE_B' parentcl = c_core repo = c_core )
                                 ( devclass = 'ZUT_CORE_C' parentcl = c_core repo = c_core ) ).
    mo->find_missing_packages( ).
    says( i_category = 'PKG_REPARENT' i_name = 'ZUT_CORE_B' i_text = `*its repository has it below ZUT_CORE*` ).
    says( i_category = 'PKG_PARENT' i_name = 'ZUT_CORE_C' ).
    none( i_category = 'PKG_REPARENT' i_name = 'ZUT_CORE_A' ).
  ENDMETHOD.

  METHOD not_selected_is_not_created.
    new_kit( replace( val = json( ) sub = `"packages":[]` with =
      `"packages":[{"name":"ZUT_DEMO_1","parent":"ZUT_DEMO","languageVersion":"abapCloud"},` &&
      `{"name":"ZUT_DEMO_2","parent":"ZUT_DEMO_1","languageVersion":"abapCloud"}]` ) ).
    mo->mt_repo_sel = VALUE #( ( `CORE` ) ).
    mo->find_missing_packages( ).
    none( 'PKG_MISSING' ).
  ENDMETHOD.

  METHOD language_version.
    new_kit( with_packages( ) ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_PAR' parentcl = c_root ) ( devclass = 'ZUT_CORE_NAC' parentcl = 'ZUT_PAR' package_kind = '5' ) ) ).
    mo->find_package_attributes( ).
    says( i_category = 'PKG_LANG' i_name = 'ZUT_PAR' i_text = `Language version '', *expects '5' (ABAP for Cloud Development)` ).
    says( i_category = 'PKG_LANG' i_name = 'ZUT_CORE_NAC' i_text = `Language version '5', *(Standard ABAP)` ).
  ENDMETHOD.

  METHOD attributes_like_the_root.
    go_db->clear_doubles( ).
    put( VALUE tt_tdevc( ( devclass = c_root dlvunit = 'HOME' pdevclass = 'ZLAY' korrflag = abap_true )
                         ( devclass = c_core parentcl = c_root dlvunit = 'LOCAL' package_kind = '5' ) ) ).
    mo->find_package_attributes( ).
    says( i_category = 'PKG_ATTR' i_name = c_core
          i_text = `*(rule, root ZUT): component LOCAL -> HOME, transport layer '' -> 'ZLAY', change recording '' -> 'X' (as root ZUT)` ).
  ENDMETHOD.

  METHOD attributes_of_the_template.
    p_tplac = 'ZTPL_AC'.
    put( VALUE tt_tdevc( ( devclass = 'ZTPL_AC' dlvunit = 'ZCOMP' pdevclass = 'ZTPL' ) ) ).
    mo->target_attributes( EXPORTING i_devclass = c_core IMPORTING e_source = DATA(lv_source) es_attr = DATA(ls_attr) ).
    cl_abap_unit_assert=>assert_equals( act = lv_source exp = `rule, template ZTPL_AC` ).
    cl_abap_unit_assert=>assert_equals( act = |{ ls_attr-dlvunit } { ls_attr-pdevclass } { ls_attr-package_kind }| exp = `ZCOMP ZTPL 5` ).
    CLEAR p_tplac.
    mo->target_attributes( EXPORTING i_devclass = 'ZUT_NEW' i_like = 'ZTPL_AC' IMPORTING e_source = lv_source es_attr = ls_attr ).
    cl_abap_unit_assert=>assert_equals( act = lv_source exp = `rule, parent ZTPL_AC` ).
    " the parent is not there: like the root
    mo->target_attributes( EXPORTING i_devclass = 'ZUT_NEW' i_like = 'ZGONE' IMPORTING e_source = lv_source ).
    cl_abap_unit_assert=>assert_equals( act = lv_source exp = `rule, root ZUT` ).
  ENDMETHOD.

  METHOD component_only_for_cloud.
    p_tplnac = 'ZTPL_NAC'.
    p_facnac = 'ZUT_FACNAC'.
    put( VALUE tt_tdevc( ( devclass = 'ZTPL_NAC' dlvunit = 'ZCLOUD' ) ) ).
    fill( i_table = 'ABAP_LANGU_SWCMP' i_rows = `DLVUNIT=ZCLOUD;ALLOWED_ABAP_LANGUAGE_VERSIONS=5` ).
    mo->target_attributes( EXPORTING i_devclass = 'ZUT_FACNAC' IMPORTING e_source = DATA(lv_source) es_attr = DATA(ls_attr) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_source exp = `*component ZCLOUD allows ABAP Cloud only -> HOME` ).
    cl_abap_unit_assert=>assert_equals( act = |{ ls_attr-dlvunit }{ ls_attr-package_kind }| exp = `HOME` ).
  ENDMETHOD.

  METHOD short_text_of_the_repository.
    object( i_object = 'DEVC' i_name = c_core ).
    fill( i_table = 'TDEVCT' i_rows = |DEVCLASS={ c_core };SPRAS=E;CTEXT=Old| ).
    mo->mt_repo_texts = VALUE #( ( devclass = c_core ctext = 'New' ) ).
    mo->find_package_attributes( ).
    says( i_category = 'PKG_TEXT' i_name = c_core i_text = `Short text 'Old' differs from package.devc.xml 'New'*` ).
  ENDMETHOD.

  METHOD template_missing.
    p_tplac = 'ZGONE_AC'.
    p_tplnac = 'ZGONE_NAC'.
    mo->find_package_attributes( ).
    says( i_category = 'PKG_ATTR' i_name = 'ZGONE_AC' i_text = `Template ZGONE_AC missing*` ).
    says( i_category = 'PKG_ATTR' i_name = 'ZGONE_NAC' i_text = `Template ZGONE_NAC missing*` ).
  ENDMETHOD.

  METHOD gone_package_stays_as_it_is.
    " Standard ABAP and HOME, neither in the descriptor nor in the repository any more, still in use (#291)
    go_db->clear_doubles( ).
    put( VALUE tt_tdevc( ( devclass = c_root dlvunit = 'ZCLOUD' ) ( devclass = c_core parentcl = c_root dlvunit = 'ZCLOUD' package_kind = '5' )
                         ( devclass = 'ZUT_CORE_NAC' parentcl = c_core dlvunit = 'HOME' )
                         ( devclass = 'ZUT_CORE_NAC2' parentcl = 'ZUT_CORE_NAC' dlvunit = 'HOME' ) ) ).
    object( i_object = 'PROG' i_name = 'ZUT_HAND' i_package = 'ZUT_CORE_NAC' ).
    mo->mt_repo_texts = VALUE #( ( devclass = c_core repo = c_core ) ).
    mo->find_package_attributes( ).
    none( 'PKG_LANG' ).
    none( 'PKG_ATTR' ).
    mo->target_attributes( EXPORTING i_devclass = 'ZUT_CORE_NAC' IMPORTING e_source = DATA(lv_source) es_attr = DATA(ls_attr) ).
    cl_abap_unit_assert=>assert_equals( act = |{ lv_source }/{ ls_attr-dlvunit }/{ ls_attr-package_kind }|
                                        exp = |no longer in the project/HOME/{ space }| ).
  ENDMETHOD.

  METHOD gone_package_gets_recording.
    " abapGit refuses a tree that mixes recording and local packages: this one still follows the root
    go_db->clear_doubles( ).
    put( VALUE tt_tdevc( ( devclass = c_root dlvunit = 'ZCLOUD' korrflag = abap_true )
                         ( devclass = c_core parentcl = c_root dlvunit = 'ZCLOUD' korrflag = abap_true package_kind = '5' )
                         ( devclass = 'ZUT_CORE_NAC' parentcl = c_core dlvunit = 'HOME' ) ) ).
    mo->mt_repo_texts = VALUE #( ( devclass = c_core repo = c_core ) ).
    mo->find_package_attributes( ).
    none( 'PKG_LANG' ).
    says( i_category = 'PKG_ATTR' i_name = 'ZUT_CORE_NAC'
          i_text = `Standard ABAP package (no longer in the project): change recording '' -> 'X' (as root ZUT)` ).
  ENDMETHOD.

  METHOD folder_package_is_corrected.
    " a folder of the repository, not in the descriptor: as its parent
    go_db->clear_doubles( ).
    put( VALUE tt_tdevc( ( devclass = c_root dlvunit = 'ZCLOUD' ) ( devclass = c_core parentcl = c_root dlvunit = 'ZCLOUD' package_kind = '5' )
                         ( devclass = 'ZUT_CORE_SUB' parentcl = c_core dlvunit = 'HOME' ) ) ).
    mo->mt_repo_texts = VALUE #( ( devclass = c_core repo = c_core ) ( devclass = 'ZUT_CORE_SUB' parentcl = c_core repo = c_core ) ).
    mo->find_package_attributes( ).
    says( i_category = 'PKG_LANG' i_name = 'ZUT_CORE_SUB' i_text = `Language version '', *expects '5'*` ).
    says( i_category = 'PKG_ATTR' i_name = 'ZUT_CORE_SUB' i_text = `*component HOME -> ZCLOUD` ).
  ENDMETHOD.

  METHOD unread_repository_keeps_rule.
    " nobody knows whether the package is gone: neither obsolete nor taken out of the rule
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_OLD' parentcl = c_core ) ) ).
    CLEAR mo->mt_repo_texts.
    cl_abap_unit_assert=>assert_false( mo->package_gone( 'ZUT_CORE_OLD' ) ).
    mo->find_obsolete_packages( ).
    none( 'PKG_OBSOLETE' ).
    mo->mt_repo_texts = VALUE #( ( devclass = c_core repo = c_core ) ).
    cl_abap_unit_assert=>assert_true( mo->package_gone( 'ZUT_CORE_OLD' ) ).
    cl_abap_unit_assert=>assert_false( mo->package_gone( c_core ) ).
    cl_abap_unit_assert=>assert_false( mo->package_gone( c_root ) ).
  ENDMETHOD.

  METHOD empty_package_left.
    " two empty packages the repository no longer has: only the upper one is named
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_OLD' parentcl = c_core ) ( devclass = 'ZUT_CORE_OLD2' parentcl = 'ZUT_CORE_OLD' )
                         ( devclass = 'ZUT_CORE_USED' parentcl = c_core ) ) ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT' i_package = 'ZUT_CORE_USED' ).
    mo->mt_repo_texts = VALUE #( ( devclass = c_core repo = c_core ) ).
    mo->find_obsolete_packages( ).
    says( i_category = 'PKG_OBSOLETE' i_name = 'ZUT_CORE_OLD' i_text = `Empty package ZUT_CORE_OLD (2 incl. subpackages)*` ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_issues ) exp = 1 ).
  ENDMETHOD.

  METHOD empty_with_foreign_below.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_OLD' parentcl = c_core ) ( devclass = 'ZUT_CORE_X' parentcl = 'ZUT_CORE_OLD' ) ) ).
    APPEND VALUE #( package = 'ZUT_CORE_X' url = `https://github.com/other/x` ) TO mo_git->mt_repos.
    mo->mt_repo_texts = VALUE #( ( devclass = c_core repo = c_core ) ).
    mo->find_obsolete_packages( ).
    none( 'PKG_OBSOLETE' ).
  ENDMETHOD.

  METHOD root_empty_or_missing.
    CLEAR p_all.
    mo->check_root( ).
    says( i_category = 'ROOT_MISSING' i_text = `No root package chosen*` ).
    CLEAR mo->mt_issues.
    p_all = 'ZGONE'.
    mo->check_root( ).
    says( i_category = 'ROOT_MISSING' i_name = 'ZGONE' ).
  ENDMETHOD.

  METHOD root_inside_the_project.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_SUB' parentcl = c_core ) ) ).
    p_all = 'ZUT_CORE_SUB'.
    mo->check_root( ).
    says( i_category = 'ROOT_IN_DESC' i_text = `*below ZUT_CORE, repository Core*` ).
    CLEAR mo->mt_issues.
    mo->detect_uninstall( ).
    says( i_category = 'ROOT_IN_DESC' i_text = `Nothing changed: give a package above*` ).
  ENDMETHOD.

  METHOD root_is_the_content_package.
    p_facnac = 'ZUT_FACNAC'.
    p_all = 'ZUT_FACNAC'.
    cl_abap_unit_assert=>assert_equals( act = mo->root_own_kind( ) exp = `P_FACNAC` ).
    CLEAR p_facnac.
    p_fac = 'ZUT_FACNAC'.
    mo->check_root( ).
    says( i_category = 'ROOT_IN_DESC' i_text = `If P_FAC is right, give a root above it*` ).
    new_kit( with_packages( ) ).
    p_all = 'ZUT_PAR'.
    cl_abap_unit_assert=>assert_equals( act = mo->root_own_kind( ) exp = `packages` ).
  ENDMETHOD.

  METHOD installed_below_another_root.
    go_db->clear_doubles( ).
    put( VALUE tt_tdevc( ( devclass = c_root ) ( devclass = 'ZOLD' ) ( devclass = c_core parentcl = 'ZOLD' ) ) ).
    mo->check_root( ).
    says( i_category = 'ROOT_PARENTS' i_text = `Installed below another root than ZUT: ZUT_CORE below ZOLD*a real run moves them*` ).
    CLEAR mo->mt_issues.
    p_uninst = abap_true.
    mo->check_root( ).
    says( i_category = 'ROOT_PARENTS' i_text = `*an uninstall sees only the tree below ZUT*` ).
  ENDMETHOD.

  METHOD recording_needs_a_request.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_1' parentcl = c_core korrflag = abap_true ) ) ).
    mo->check_root( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'NO_REQUEST' )-prio exp = 2 ).
    CLEAR mo->mt_issues.
    p_test = abap_false.
    mo->check_root( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'NO_REQUEST' )-prio exp = 0 ).
  ENDMETHOD.

  METHOD closed_request.
    p_trkorr = c_req.
    request( i_status = 'R' ).
    mo->check_root( ).
    says( i_category = 'NO_REQUEST' i_text = |Request { c_req } is released or does not exist: the real run stops*| ).
  ENDMETHOD.

  METHOD role_needs_customizing_request.
    p_lpdev = abap_false.
    p_role = 'ZUT_ROLE'.
    cl_abap_unit_assert=>assert_initial( mo->role_request_problem( ) ).
    fill( i_table = 'T000' i_rows = |MANDT={ sy-mandt };CCCORACTIV=1| ).
    cl_abap_unit_assert=>assert_char_cp( act = mo->role_request_problem( ) exp = `*records customizing changes: enter a customizing request for role ZUT_ROLE*` ).
    mo->find_role_request( ).
    says( i_category = 'NO_ROLE_REQ' i_text = `*without it the real run stops` ).
    p_rltrk = c_req.
    cl_abap_unit_assert=>assert_char_cp( act = mo->role_request_problem( ) exp = `*does not exist` ).
    request( ).
    cl_abap_unit_assert=>assert_char_cp( act = mo->role_request_problem( ) exp = `*is no customizing request (type K)*` ).
    p_rltrk = c_task.
    put( VALUE tt_e070( ( trkorr = c_task trfunction = 'W' trstatus = 'R' ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = mo->role_request_problem( ) exp = `*is not modifiable (status R)` ).
  ENDMETHOD.

  METHOD content_package_missing.
    object( i_object = 'SUSH' i_name = 'ZUT_1' ).
    object( i_object = 'SUSH' i_name = 'ZUT_2' ).
    mo->find_fac_missing( ).
    says( i_category = 'FAC_MISSING' i_text = `2 Fiori and authorization object(s) in repository packages: SUSH ZUT_1 SUSH ZUT_2*fioriAuthContent.AC*` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'FAC_MISSING' )-prio exp = 0 ).
  ENDMETHOD.

  METHOD binding_without_content_pack.
    object( i_object = 'SRVB' i_name = 'ZUT_SRV' ).
    mo->find_fac_missing( ).
    says( i_category = 'FAC_MISSING' i_name = 'ZUT_SRV' i_text = `The repositories contain service bindings (e.g. ZUT_SRV)*` ).
    " the developer version of abapGit is not in the double either
    says( i_category = 'ABAPGIT_ABSENT' ).
  ENDMETHOD.

  METHOD app_without_content_package.
    new_kit( json_app( ) ).
    mo->find_fac_missing( ).
    says( i_category = 'FAC_MISSING' i_name = 'ZUT_SRV' i_text = `The installation descriptor names service bindings*` ).
  ENDMETHOD.

  METHOD kept_when_created_by_others.
    new_kit( with_packages( ) ).
    cl_abap_unit_assert=>assert_true( mo->keep_package( c_root ) ).
    cl_abap_unit_assert=>assert_false( mo->keep_package( 'ZUT_TOP' ) ).
    " ZUT_TOP was there before the kit
    put( VALUE tt_tdevc( ( devclass = 'ZUT_TOP' created_on = '20260101' ) ) ).
    cl_abap_unit_assert=>assert_true( mo->keep_package( 'ZUT_TOP' ) ).
    mo->mt_pkg_created = VALUE #( ( CONV devclass( 'ZUT_TOP' ) ) ).
    cl_abap_unit_assert=>assert_false( mo->keep_package( 'ZUT_TOP' ) ).
    " an earlier run created it on that day
    CLEAR mo->mt_pkg_created.
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=00000000000000000000000000000001;STARTED_AT=20260101120000` ).
    fill( i_table = 'ZAIK_RUN_ITEM' i_rows = `RUN_ID=00000000000000000000000000000001;LINE_NO=1;CATEGORY=PKG_MISSING;OBJ_NAME=ZUT_TOP;STATUS=DONE` ).
    cl_abap_unit_assert=>assert_false( mo->keep_package( 'ZUT_TOP' ) ).
  ENDMETHOD.

  METHOD holder_not_running.
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=00000000000000000000000000000001;JOB_NAME=ZKIT;JOB_COUNT=1|RUN_ID=00000000000000000000000000000002;JOB_NAME=ZKIT;JOB_COUNT=2` ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=ZKIT;JOBCOUNT=2;STATUS=A` ).
    cl_abap_unit_assert=>assert_equals( act = mo->stale_holder( ) exp = `job ZKIT (1) is not running, job ZKIT (2) is not running (status A)` ).
  ENDMETHOD.

  METHOD holder_unknown_is_alive.
    " without job nothing is known: never treated as dead
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=00000000000000000000000000000001` ).
    cl_abap_unit_assert=>assert_initial( mo->stale_holder( ) ).
  ENDMETHOD.

  METHOD request_to_release.
    p_trkorr = c_req.
    mo->uninstall_request( ).
    none( 'UNINST_REQUEST' ).
    request( i_object = 'APIS' i_name = 'ZUT_API' ).
    request( i_request = c_task i_task_of = c_req i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=ONE` ).
    mo->uninstall_request( ).
    says( i_category = 'UNINST_REQUEST' i_text = |Release request { c_req }*2 entr(y/ies) can stop the release: *| ).
  ENDMETHOD.
ENDCLASS.
