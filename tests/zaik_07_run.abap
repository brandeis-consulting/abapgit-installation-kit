CLASS ltd_git_purging DEFINITION INHERITING FROM ltd_git FINAL FOR TESTING.
  " abapGit whose purge leaves nothing: objects and package go from the table doubles
  PUBLIC SECTION.
    METHODS lif_git~repo_purge REDEFINITION.
ENDCLASS.

CLASS ltd_git_purging IMPLEMENTATION.
  METHOD lif_git~repo_purge.
    super->lif_git~repo_purge( EXPORTING i_package = i_package i_trkorr = i_trkorr CHANGING ct_messages = ct_messages c_error = c_error ).
    ltd_tables=>drop( i_table = 'TADIR' i_where = |devclass = '{ i_package }'| ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ i_package }'| ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_run_db DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION LONG.
  " whole runs over the table doubles: the descriptor comes as text, nothing reads GitHub
  PRIVATE SECTION.
    METHODS setup.
    METHODS teardown.
    METHODS run_it IMPORTING i_json TYPE string OPTIONAL i_test TYPE abap_bool DEFAULT abap_true i_uninst TYPE abap_bool OPTIONAL.
    METHODS last_run RETURNING VALUE(rs) TYPE zcl_aik_run_log=>ty_run.
    METHODS stopped_with IMPORTING i_category TYPE csequence i_text TYPE csequence.
    METHODS nothing_open FOR TESTING.
    "! JSON with a repository and an app that are for 2020 only
    METHODS other_release RETURNING VALUE(r) TYPE string.
    METHODS other_release_not_pulled FOR TESTING.
    METHODS other_release_not_uninstalled FOR TESTING.
    METHODS other_release_is_needed FOR TESTING.
    METHODS other_release_keeps_content FOR TESTING.
    METHODS upgrade_keeps_content FOR TESTING.
    METHODS left_one_below_a_repository FOR TESTING.
    METHODS left_ones_share_a_package FOR TESTING.
    METHODS catalog_of_other_release FOR TESTING.
    METHODS catalog_shared_with_left_one FOR TESTING.
    METHODS test_run_shows_the_steps FOR TESTING.
    METHODS test_run_of_an_app FOR TESTING.
    METHODS check_only FOR TESTING.
    METHODS real_run_repairs FOR TESTING.
    METHODS real_run_without_progress FOR TESTING.
    METHODS uninstall_as_test FOR TESTING.
    METHODS uninstall_of_an_app_as_test FOR TESTING.
    METHODS uninstall_part_as_test FOR TESTING.
    METHODS uninstall_breaks_others FOR TESTING.
    METHODS unknown_request FOR TESTING.
    METHODS another_run_active FOR TESTING.
    METHODS run_that_died FOR TESTING.
    METHODS started_by_another_run FOR TESTING.
    METHODS stopped_run_is_marked FOR TESTING.
    METHODS no_descriptor FOR TESTING.
    METHODS no_uninstall FOR TESTING.
    METHODS uninstall_without_names FOR TESTING.
    METHODS no_root FOR TESTING.
    METHODS destination_missing FOR TESTING.
    METHODS exit_missing FOR TESTING.
    METHODS exit_of_someone_else FOR TESTING.
    METHODS exit_of_the_first_kit FOR TESTING.
    METHODS choice_of_repositories FOR TESTING.
    METHODS choice_by_check_boxes FOR TESTING.
    METHODS packages_of_several_roots FOR TESTING.
    METHODS authorizations_to_delete FOR TESTING.
    METHODS state_of_a_tool_package FOR TESTING.
    METHODS init_class_off FOR TESTING.
    METHODS init_class_as_test FOR TESTING.
    METHODS init_class_not_needed FOR TESTING.
    METHODS init_class_blocked FOR TESTING.
    METHODS init_class_step_refused FOR TESTING.
    METHODS holder_of_the_lock FOR TESTING.
    METHODS no_run_to_show FOR TESTING.
ENDCLASS.

CLASS ltc_run_db IMPLEMENTATION.
  METHOD setup.
    p_nodisp = abap_true.
    p_verify = abap_false.
    CLEAR: p_desc, p_gitdst, p_parent, p_safe, p_full, s_repo, s_repo[], p_unref, p_r1, p_r2.
    p_init = abap_true.
    fill( i_table = 'SEOCLASS' i_rows = `CLSNAME=ZCL_ABAPGIT_REPO_SRV` ).
    " the tables of the run log exist
    fill( i_table = 'DD02L' i_rows = `TABNAME=ZAIK_RUN;AS4LOCAL=A|TABNAME=ZAIK_RUN_ITEM;AS4LOCAL=A` ).
  ENDMETHOD.

  METHOD teardown.
    CLEAR: p_nodisp, p_desc, p_gitdst, p_parent, p_safe, p_full, s_repo, s_repo[], p_uninst, p_r1, p_r2.
    p_verify = abap_true.
    p_init = abap_true.
    p_test = abap_true.
    p_inst = abap_true.
    p_kitchk = abap_true.
    p_kitupd = abap_true.
    FREE MEMORY ID 'ZAIK_GIT_LOGIN'.
  ENDMETHOD.

  METHOD run_it.
    " the root package of the double is Standard ABAP
    p_desc = replace( val = COND string( WHEN i_json IS INITIAL THEN json( ) ELSE i_json ) sub = `"schemaVersion":1` with = `"schemaVersion":1,"rootLanguageVersion":"NAC"` ).
    p_test = i_test.
    p_uninst = i_uninst.
    p_inst = xsdbool( i_uninst = abap_false ).
    mo->run( ).
  ENDMETHOD.

  METHOD last_run.
    SELECT * FROM (zcl_aik_run_log=>c_run_tab) ORDER BY started_at DESCENDING INTO CORRESPONDING FIELDS OF @rs UP TO 1 ROWS.
    ENDSELECT.
  ENDMETHOD.

  METHOD stopped_with.
    says( i_category = i_category i_text = i_text ).
    says( i_category = 'SUMMARY' ).
    " the log has the run with its end, and abapGit was asked to change nothing
    cl_abap_unit_assert=>assert_not_initial( last_run( )-finished_at ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
  ENDMETHOD.

  METHOD other_release.
    r = replace( val = replace( val = json( ) sub = `"schemaVersion":1` with = `"schemaVersion":2,"rootLanguageVersion":"NAC"` )
                 sub = `"repositories":[` with = `"apps":[{"serviceBinding":"ZUT_SRV","stacks":["2020"],"launchpadApp":{"semanticObject":"ZObj","action":"show"}}],` &&
                 `"repositories":[{"name":"Old","url":"https://github.com/o/old","package":"ZUT_OLD","branch":"r2020","stacks":["2020"]},` ).
  ENDMETHOD.

  METHOD other_release_not_pulled.
    run_it( i_json = other_release( ) ).
    says( i_category = 'REPO_OTHERREL' i_name = 'ZUT_OLD' i_text = `Old (https://github.com/o/old, branch r2020) is for 2020 only (stacks), this system is*left out` ).
    says( i_category = 'REPO_OTHERREL' i_name = c_root i_text = `Launchpad apps for other releases left out*ZObj-show (for 2020)` ).
    says( i_category = 'PLAN_REPO' i_name = c_core ).
    none( i_category = 'PLAN_REPO' i_name = 'ZUT_OLD' ).
    none( i_category = 'REPO_MISSING' i_name = 'ZUT_OLD' ).
    none( i_category = 'PKG_MISSING' i_name = 'ZUT_OLD' ).
    " named in S_REPO it is not taken either
    s_repo[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'OLD' ) ).
    run_it( i_json = other_release( ) ).
    none( i_category = 'REPO_MISSING' i_name = 'ZUT_OLD' ).
  ENDMETHOD.

  METHOD other_release_not_uninstalled.
    " its package came before an upgrade of the system: all repositories go, this one stays
    put( VALUE tt_tdevc( ( devclass = 'ZUT_OLD' parentcl = c_root ) ) ).
    object( i_object = 'PROG' i_name = 'ZUT_OLD_REPORT' i_package = 'ZUT_OLD' ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    p_nodisp = abap_true.
    run_it( i_uninst = abap_true i_json = other_release( ) ).
    says( i_category = 'REPO_OTHERREL' i_name = 'ZUT_OLD' i_text = `*its package ZUT_OLD is in the system and stays as it is` ).
    says( i_category = 'UNINST_OBJ' i_name = c_demo ).
    LOOP AT mo->mt_issues INTO DATA(ls_row) WHERE category CP 'UNINST*'.
      cl_abap_unit_assert=>assert_false( xsdbool( ls_row-obj_name CS 'ZUT_OLD' OR ls_row-info CS 'ZUT_OLD' ) ).
    ENDLOOP.
    DATA(lt_tree) = mo->subtree( c_root ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_tree[ table_line = 'ZUT_OLD' ] ) ) ).
  ENDMETHOD.

  METHOD other_release_is_needed.
    run_it( i_json = replace( val = other_release( ) sub = `"dependsOn":["Core"]` with = `"dependsOn":["Core","Old"]` ) ).
    stopped_with( i_category = 'NO_DESCRIPTOR' i_text = `*repository Demo: dependsOn 'Old' is for 2020 only (stacks)*` ).
  ENDMETHOD.

  METHOD other_release_keeps_content.
    " the rest of the root tree (Fiori and authorization content) goes with the last repository, but not
    " while one for other releases is still here: part of the content is its own
    DATA(lv_json) = replace( val = other_release( ) sub = `"packages":[]` with = `"packages":[{"name":"ZUT_FAC","parent":"ROOT"}],"fioriAuthContent":{"AC":"ZUT_FAC"}` ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }'| ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_core }'| ).
    mo_git->mt_repos = VALUE #( ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_FAC' parentcl = c_root ) ) ).
    object( i_object = 'UIAD' i_name = 'ZUT_APP' i_package = 'ZUT_FAC' ).
    run_it( i_uninst = abap_true i_json = lv_json ).
    says( i_category = 'UNINST_OBJ' i_name = c_root ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_OLD' parentcl = c_root ) ) ).
    new_kit( lv_json ).
    run_it( i_uninst = abap_true i_json = lv_json ).
    none( i_category = 'UNINST_OBJ' i_name = c_root ).
  ENDMETHOD.

  METHOD upgrade_keeps_content.
    " two entries with the same package, one per release. After an upgrade abapGit still holds the package for
    " the old one: it stays, and the rest of the root tree with it
    DATA(lv_json) = replace( val = replace( val = other_release( ) sub = `"packages":[]` with = `"packages":[{"name":"ZUT_FAC","parent":"ROOT"}],"fioriAuthContent":{"AC":"ZUT_FAC"}` )
                             sub = `"repositories":[` with = `"repositories":[{"name":"Old","url":"https://github.com/o/new","package":"ZUT_OLD"` &&
                                                            |,"stacks":["{ mo->system_year( ) }"]\},| ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }'| ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_core }'| ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_FAC' parentcl = c_root ) ( devclass = 'ZUT_OLD' parentcl = c_root ) ) ).
    object( i_object = 'UIAD' i_name = 'ZUT_APP' i_package = 'ZUT_FAC' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT_OLD' i_package = 'ZUT_OLD' ).
    mo_git->mt_repos = VALUE #( ( package = 'ZUT_OLD' url = `https://github.com/o/old.git` branch = `refs/heads/main` ) ).
    run_it( i_uninst = abap_true i_json = lv_json ).
    none( i_category = 'UNINST_OBJ' i_name = c_root ).
    none( i_category = 'UNINST_OBJ' i_name = 'ZUT_OLD' ).
    says( i_category = 'REPO_OTHERREL' i_name = 'ZUT_OLD' i_text = `*abapGit still holds ZUT_OLD for it*Remove (not Uninstall)*` ).
    cl_abap_unit_assert=>assert_false( xsdbool( row( 'PLAN_WHAT' )-explain CS `package ZUT` ) ).
    " held for a repository that is not of the descriptor: as before, it keeps nothing of the root content
    mo_git->mt_repos = VALUE #( ( package = 'ZUT_OLD' url = `https://github.com/x/foreign` branch = `refs/heads/main` ) ).
    new_kit( lv_json ).
    run_it( i_uninst = abap_true i_json = lv_json ).
    says( i_category = 'UNINST_OBJ' i_name = c_root ).
  ENDMETHOD.

  METHOD left_one_below_a_repository.
    " the purge of Core would delete the package of the repository that stays: nothing is uninstalled
    put( VALUE tt_tdevc( ( devclass = 'ZUT_OLD' parentcl = c_core ) ) ).
    run_it( i_uninst = abap_true i_json = other_release( ) ).
    says( i_category = 'REPO_NAMESPACE' i_name = c_core i_text = `Core: below * lies ZUT_OLD (a repository for other releases, REPO_OTHERREL)*nothing is uninstalled*` ).
    none( 'UNINST_OBJ' ).
    " the overview does not name it as deleted
    cl_abap_unit_assert=>assert_false( xsdbool( row( 'PLAN_WHAT' )-explain CS 'ZUT_OLD' ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( row( 'PLAN_WHAT' )-explain CS c_core ) ).
  ENDMETHOD.

  METHOD left_ones_share_a_package.
    DATA(lv_json) = replace( val = other_release( ) sub = `"repositories":[`
                             with = `"repositories":[{"name":"Old","url":"https://github.com/o/older","package":"ZUT_OLD","stacks":["2021"]},` ).
    run_it( i_json = lv_json ).
    says( i_category = 'REPO_OTHERREL' i_name = 'ZUT_OLD' i_text = `Old (https://github.com/o/older) is for 2021 only*; Old (https://github.com/o/old) is for 2020 only` ).
  ENDMETHOD.

  METHOD catalog_of_other_release.
    " a catalog only the repository for other releases uses
    DATA(lv_json) = replace( val = other_release( ) sub = `"packages":[]` with = `"packages":[],"launchpad":{"catalogs":[{"id":"ZUT_OLDCAT","titles":[{"langu":"E","title":"Old"}]}]}` ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_OLDCAT` ).
    fill( i_table = 'SUI_TM_MM_APP' i_rows = `APP_ID=1;CAT_ID=ZUT_OLDCAT;SEM_OBJ=ZOld;SEM_ACT=show` ).
    run_it( i_uninst = abap_true i_json = lv_json ).
    says( i_category = 'PLAN_CATALOG' i_name = 'ZUT_OLDCAT' i_text = `*to be removed` ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_OLD' parentcl = c_root ) ) ).
    new_kit( lv_json ).
    run_it( i_uninst = abap_true i_json = lv_json ).
    says( i_category = 'PLAN_CATALOG' i_name = 'ZUT_OLDCAT' i_text = `*: exists` ).
  ENDMETHOD.

  METHOD catalog_shared_with_left_one.
    " a catalog with an app of the project and one of the repository that stays
    DATA(lv_json) = replace( val = replace( val = json_app( ) sub = `"schemaVersion":1` with = `"schemaVersion":2,"rootLanguageVersion":"NAC"` )
                             sub = `"repositories":[` with = `"repositories":[{"name":"Old","url":"https://github.com/o/old","package":"ZUT_OLD","stacks":["2020"]},` ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_CAT` ).
    fill( i_table = 'SUI_TM_MM_APP' i_rows = `APP_ID=1;CAT_ID=ZUT_CAT;SEM_OBJ=ZUTObject;SEM_ACT=display|APP_ID=2;CAT_ID=ZUT_CAT;SEM_OBJ=ZOld;SEM_ACT=show` ).
    install_app( lv_json ).
    run_it( i_uninst = abap_true i_json = lv_json ).
    says( i_category = 'PLAN_CATALOG' i_name = 'ZUT_CAT' i_text = `*to be removed` ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_OLD' parentcl = c_root ) ) ).
    new_kit( lv_json ).
    run_it( i_uninst = abap_true i_json = lv_json ).
    says( i_category = 'PLAN_CATALOG' i_name = 'ZUT_CAT' i_text = `*: exists` ).
    says( i_category = 'PLAN_APP' i_text = `*launchpad app to be removed*` ).
    mo->content_of( EXPORTING i_root = c_core IMPORTING es_content = DATA(ls_content) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_content-apps ) exp = 1 ).
    cl_abap_unit_assert=>assert_initial( ls_content-catalogs ).
  ENDMETHOD.

  METHOD nothing_open.
    run_it( ).
    none( 'REPO_MISSING' ).
    none( 'PKG_MISSING' ).
    says( i_category = 'PLAN_REPO' i_name = c_core i_text = `Core (required): *` ).
    says( i_category = 'PRE_ABAPGIT' ).
    says( i_category = 'SUMMARY_MORE' i_text = `*Workbench request: none (test run)*repositories CORE, DEMO*` ).
    DATA(ls_run) = last_run( ).
    cl_abap_unit_assert=>assert_equals( act = ls_run-run_mode exp = 'INSTALL' ).
    cl_abap_unit_assert=>assert_equals( act = ls_run-test_run exp = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = ls_run-errors exp = 0 ).
    called( `ENQUEUE_E_TABLE` ).
  ENDMETHOD.

  METHOD test_run_shows_the_steps.
    mo_git->mt_repos = VALUE #( ( package = c_core url = `https://github.com/o/core` branch = `refs/heads/main` ) ).
    object( i_object = 'PROG' i_name = 'ZUT_GONE' ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=ONE` ).
    run_it( ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'REPO_MISSING' i_name = c_demo )-status exp = lcl_kit=>c_tested ).
    cl_abap_unit_assert=>assert_char_cp( act = CONV string( row( i_category = 'REPO_MISSING' i_name = c_demo )-result ) exp = `Register https://github.com/o/demo*` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'INACTIVE' )-status exp = lcl_kit=>c_tested ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
    says( i_category = 'GW_CACHE' i_text = `*the gateway cache*` ).
    " every row of the list is in the run log
    SELECT COUNT(*) FROM (zcl_aik_run_log=>c_item_tab) INTO @DATA(lv_items).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_items >= lines( mo->mt_issues ) ) ).
  ENDMETHOD.

  METHOD test_run_of_an_app.
    install_app( ).
    p_role = 'ZUT_ROLE'.
    p_bcat = 'ZUT_BC'.
    run_it( i_json = json_app( ) ).
    says( i_category = 'PLAN_CATALOG' i_name = 'ZUT_CAT' i_text = `Catalog "UT": *` ).
    says( i_category = 'PLAN_APP' ).
    says( i_category = 'SUMMARY' ).
  ENDMETHOD.

  METHOD check_only.
    " neither safe steps nor a go: the run looks and executes nothing
    mo_git->mt_repos = VALUE #( ).
    run_it( i_test = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'REPO_MISSING' i_name = c_core )-status exp = lcl_kit=>c_open ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
    none( 'NOT_FINISHED' ).
  ENDMETHOD.

  METHOD real_run_repairs.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=ONE` ).
    " only this step has the go
    s_go[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'INACTIVE' ) ).
    run_it( i_test = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = row( 'INACTIVE' )-status exp = lcl_kit=>c_done ).
    called( `RS_WORKING_OBJECTS_ACTIVATE` ).
    none( 'NOT_FINISHED' ).
    cl_abap_unit_assert=>assert_equals( act = last_run( )-test_run exp = abap_false ).
  ENDMETHOD.

  METHOD real_run_without_progress.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=STAYS` ).
    " only this step has the go
    s_go[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'INACTIVE' ) ).
    run_it( i_test = abap_false ).
    says( i_category = 'NOT_FINISHED' i_text = `Not complete*INACTIVE*` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'INACTIVE' )-status exp = lcl_kit=>c_failed ).
    cl_abap_unit_assert=>assert_equals( act = last_run( )-verdict exp = 'R' ).
  ENDMETHOD.

  METHOD uninstall_as_test.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZUT_REPORT` ).
    run_it( i_uninst = abap_true ).
    " Demo depends on Core and goes first
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'UNINST_OBJ' i_name = c_demo )-status exp = lcl_kit=>c_tested ).
    says( i_category = 'UNINST_WAITING' i_name = c_core ).
    says( i_category = 'PLAN_REPO' i_name = c_core ).
    cl_abap_unit_assert=>assert_equals( act = last_run( )-run_mode exp = 'UNINSTALL' ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
  ENDMETHOD.

  METHOD uninstall_of_an_app_as_test.
    install_app( ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_CAT` ).
    fill( i_table = 'SUI_TM_MM_APP' i_rows = `APP_ID=1;CAT_ID=ZUT_CAT;SEM_OBJ=ZUTObject;SEM_ACT=display` ).
    run_it( i_json = json_app( ) i_uninst = abap_true ).
    says( i_category = 'PLAN_CATALOG' i_name = 'ZUT_CAT' ).
    says( i_category = 'PLAN_APP' ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
  ENDMETHOD.

  METHOD uninstall_part_as_test.
    " Core is named, Demo depends on it and goes too
    install_app( ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_CAT` ).
    s_repo[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'Demo' ) ).
    run_it( i_json = json_app( ) i_uninst = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_repo_sel exp = VALUE string_table( ( `DEMO` ) ) ).
    says( i_category = 'PLAN_REPO' i_name = c_core i_text = `Core (required): not selected, installed - stays installed` ).
    says( i_category = 'PLAN_CATALOG' i_name = 'ZUT_CAT' ).
  ENDMETHOD.

  METHOD uninstall_breaks_others.
    " the go UNINST_USED: what breaks is in the list and the log at the end, not only before the deletion
    mo_git = NEW ltd_git_purging( ).
    mo_git->mt_repos = VALUE #( ( package = c_demo url = `https://github.com/o/demo` branch = `refs/heads/main` ) ).
    new_kit( ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT' i_package = c_demo ).
    object( i_object = 'CLAS' i_name = 'ZCL_USER' i_package = 'ZOTHER' ).
    fill( i_table = 'WBCROSSGT' i_rows = `OTYPE=TY;NAME=ZCL_UT;INCLUDE=ZCL_USER======================CM001` ).
    s_repo[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'Demo' ) ).
    s_go[] = VALUE #( sign = 'I' option = 'EQ' ( low = 'UNINST_USED' ) ( low = 'UNINST_OBJ' ) ).
    run_it( i_test = abap_false i_uninst = abap_true ).
    SELECT COUNT(*) FROM tadir WHERE obj_name = 'ZCL_UT' INTO @DATA(lv_left).
    cl_abap_unit_assert=>assert_equals( act = lv_left exp = 0 ).
    says( i_category = 'UNINST_IGNORED' i_name = c_demo i_text = `*these break: *CLAS ZCL_USER*` ).
    text_like( i_text = mo->mv_verdict i_pattern = `*objects outside the project break - see UNINST_IGNORED` ).
    " the traffic light on its own: the gateway cache in the run above depends on the authorizations of the user
    DATA(ls_verdict) = lcl_kit=>verdict_of( is_run = VALUE #( uninst = abap_true ) it_issues = VALUE #(
      ( prio = 1 category = 'UNINST_IGNORED' obj_name = c_demo status = lcl_kit=>c_warn ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_verdict-light exp = 'Y' ).
  ENDMETHOD.

  METHOD unknown_request.
    " nothing to do, but the request entered cannot be used: a warning, not "all fine"
    p_trkorr = 'UTSK900099'.
    run_it( ).
    says( i_category = 'NO_REQUEST' i_text = `Request UTSK900099 is released or does not exist*` ).
    text_like( i_text = mo->mv_verdict i_pattern = `TEST RUN*1 warning*` ).
  ENDMETHOD.

  METHOD another_run_active.
    ltd_function=>gt_failing = VALUE #( ( `ENQUEUE_E_TABLE` ) ).
    ltd_function=>gv_exception = 'FOREIGN_LOCK'.
    run_it( ).
    stopped_with( i_category = 'KIT_RUNNING' i_text = `Another run of ZAIK_INSTALL_AND_REPAIR is active (user *` ).
  ENDMETHOD.

  METHOD run_that_died.
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000A;JOB_NAME=ZAIK;JOB_COUNT=1` ).
    ltd_function=>gt_failing = VALUE #( ( `ENQUEUE_E_TABLE` ) ).
    ltd_function=>gv_exception = 'FOREIGN_LOCK'.
    run_it( ).
    stopped_with( i_category = 'KIT_RUNNING' i_text = `The lock of * is held (*), but job ZAIK (1) is not running - probably ended by a system restart*` ).
  ENDMETHOD.

  METHOD started_by_another_run.
    " a run for a referenced project: the run that started it holds the lock
    fill( i_table = 'ZAIK_RUN' i_rows = |RUN_ID=0000000000000000000000000000000A;RUN_USER={ sy-uname }| ).
    p_parent = '0000000000000000000000000000000A'.
    ltd_function=>gt_failing = VALUE #( ( `ENQUEUE_E_TABLE` ) ).
    ltd_function=>gv_exception = 'FOREIGN_LOCK'.
    run_it( ).
    none( 'KIT_RUNNING' ).
    says( i_category = 'PLAN_REPO' ).
  ENDMETHOD.

  METHOD stopped_run_is_marked.
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000B` ).
    run_it( ).
    says( i_category = 'RUN_STALE' i_text = `1 earlier run(s) stopped before the end*` ).
    SELECT COUNT(*) FROM (zcl_aik_run_log=>c_run_tab) WHERE finished_at IS INITIAL INTO @DATA(lv_open).
    cl_abap_unit_assert=>assert_equals( act = lv_open exp = 0 ).
  ENDMETHOD.

  METHOD no_descriptor.
    run_it( i_json = `{"schemaVersion":1,"repositories":[]}` ).
    stopped_with( i_category = 'NO_DESCRIPTOR' i_text = `*repositories missing*` ).
  ENDMETHOD.

  METHOD no_uninstall.
    run_it( i_json = replace( val = json( ) sub = `"packages":[]` with = `"packages":[],"uninstallable":false` ) i_uninst = abap_true ).
    stopped_with( i_category = 'NO_UNINSTALL' i_text = `*uninstallable false - the project is not uninstalled with the kit*` ).
  ENDMETHOD.

  METHOD uninstall_without_names.
    s_repo[] = VALUE #( ( sign = 'I' option = 'EQ' low = '' ) ).
    run_it( i_uninst = abap_true ).
    stopped_with( i_category = 'REPO_UNNAMED' i_text = `No repository named (S_REPO): the uninstall would remove all of them*` ).
  ENDMETHOD.

  METHOD no_root.
    CLEAR p_all.
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass IS NOT INITIAL| ).
    run_it( i_test = abap_false ).
    stopped_with( i_category = 'ROOT_MISSING' i_text = `No root package chosen and none installed*` ).
  ENDMETHOD.

  METHOD destination_missing.
    p_gitdst = 'ZUT_DEST'.
    run_it( ).
    stopped_with( i_category = 'GIT_DEST' i_text = `SM59 destination ZUT_DEST missing: *` ).
    fill( i_table = 'RFCDES' i_rows = `RFCDEST=ZUT_DEST;RFCTYPE=H` ).
    mo->find_git_login( VALUE #( ) ).
    cl_abap_unit_assert=>assert_char_cp( act = CONV string( mo->mt_issues[ lines( mo->mt_issues ) ]-info ) exp = `SM59 destination ZUT_DEST has type H, not G*` ).
  ENDMETHOD.

  METHOD exit_missing.
    " an entry outside github.com: the destination itself is not tried
    p_gitdst = 'ZUT_DEST'.
    p_url = 'https://git.example/o/core'.
    fill( i_table = 'RFCDES' i_rows = `RFCDEST=ZUT_DEST;RFCTYPE=G` ).
    run_it( ).
    stopped_with( i_category = 'GIT_EXIT' i_text = `No abapGit user exit: *` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'GIT_EXIT' )-status exp = lcl_kit=>c_tested ).
  ENDMETHOD.

  METHOD exit_of_someone_else.
    p_gitdst = 'ZUT_DEST'.
    p_url = 'https://git.example/o/core'.
    fill( i_table = 'RFCDES' i_rows = `RFCDEST=ZUT_DEST;RFCTYPE=G` ).
    fill( i_table = 'SEOCLASS' i_rows = |CLSNAME={ lcl_kit=>c_git_exit }| ).
    fill( i_table = 'SEOCLASSTX' i_rows = |CLSNAME={ lcl_kit=>c_git_exit };LANGU=E;DESCRIPT=Our own exit| ).
    run_it( ).
    says( i_category = 'GIT_EXIT' i_text = `Own abapGit user exit (Our own exit): the kit does not change it*` ).
    " the run goes on
    says( i_category = 'PLAN_REPO' ).
  ENDMETHOD.

  METHOD exit_of_the_first_kit.
    p_gitdst = 'ZUT_DEST'.
    p_url = 'https://git.example/o/core'.
    fill( i_table = 'RFCDES' i_rows = `RFCDEST=ZUT_DEST;RFCTYPE=G` ).
    fill( i_table = 'SEOCLASS' i_rows = |CLSNAME={ lcl_kit=>c_git_exit }| ).
    fill( i_table = 'SEOCLASSTX' i_rows = |CLSNAME={ lcl_kit=>c_git_exit };LANGU=E;DESCRIPT=ZAIK: exit| ).
    fill( i_table = 'SEOCOMPODF' i_rows = |CLSNAME={ lcl_kit=>c_git_exit };CMPNAME=C_DESTINATION;VERSION=1;ATTVALUE='OLD'| ).
    run_it( ).
    stopped_with( i_category = 'GIT_EXIT' i_text = `abapGit user exit of kit 0.1: destination 'OLD' fixed in the class*` ).
  ENDMETHOD.

  METHOD choice_of_repositories.
    DATA(lv_json) = replace( val = json( ) sub = `"dependsOn":["Core"]` with = `"optional":true,"dependsOn":["Core"]` ).
    new_kit( lv_json ).
    p_uninst = abap_false.
    mo->select_repositories( abap_false ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_repo_sel exp = VALUE string_table( ( `CORE` ) ) ).
    s_repo[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'demo' ) ).
    mo->select_repositories( abap_false ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_repo_sel ) exp = 2 ).
    " an uninstall of Core takes Demo along and says so
    p_uninst = abap_true.
    s_repo[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'Core' ) ).
    mo->select_repositories( abap_false ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_repo_sel ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_repo_added exp = VALUE string_table( ( `Demo (depends on Core)` ) ) ).
  ENDMETHOD.

  METHOD choice_by_check_boxes.
    p_uninst = abap_true.
    p_r2 = abap_true.
    cl_abap_unit_assert=>assert_true( mo->start_dialog( ) ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_repo_sel exp = VALUE string_table( ( `DEMO` ) ) ).
    " no box: nothing is uninstalled, never everything
    CLEAR: p_r2, s_repo[].
    mo->start_dialog( ).
    cl_abap_unit_assert=>assert_initial( mo->mt_repo_sel ).
  ENDMETHOD.

  METHOD packages_of_several_roots.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_1' parentcl = c_core ) ( devclass = 'ZOTHER' ) ) ).
    s_root[] = VALUE #( ( sign = 'I' option = 'EQ' low = c_core ) ).
    mo->resolve_packages( ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mr_packages ) exp = 2 ).
    CLEAR s_root[].
    mo->resolve_packages( ).
    cl_abap_unit_assert=>assert_equals( act = mo->mr_packages[ lines( mo->mr_packages ) ]-sign exp = 'E' ).
  ENDMETHOD.

  METHOD authorizations_to_delete.
    " the test user may do all of it: only that every check runs without an answer is proved here
    cl_abap_unit_assert=>assert_initial( mo->uninst_auth_missing( ) ).
    object( i_object = 'SICF' i_name = 'ZUT_NODE' ).
    object( i_object = 'SRVB' i_name = 'ZUT_SRV' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT' ).
    object( i_object = 'INTF' i_name = 'ZIF_UT' ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = |NAME=ZUT_REPORT;UCCHECK=X\|NAME={ 'ZCL_UT' WIDTH = 30 PAD = '=' }CP;UCCHECK=5| ).
    fill( i_table = 'PROGDIR' i_rows = |NAME=ZUT_REPORT;UCCHECK=X\|NAME={ 'ZCL_UT' WIDTH = 30 PAD = '=' }CP;UCCHECK=5| ).
    cl_abap_unit_assert=>assert_initial( mo->uninst_auth_missing( ) ).
  ENDMETHOD.

  METHOD state_of_a_tool_package.
    cl_abap_unit_assert=>assert_equals( act = mo->tool_package_state( 'ZUT_GONE' ) exp = `package ZUT_GONE missing` ).
    cl_abap_unit_assert=>assert_equals( act = mo->tool_package_state( c_root ) exp = `ZUT not registered in abapGit` ).
    p_kitpkg = c_core.
    cl_abap_unit_assert=>assert_initial( mo->tool_package_state( c_core ) ).
    mo_git->mt_files = VALUE #( ( `/src/a.prog.abap` ) ).
    cl_abap_unit_assert=>assert_char_cp( act = mo->tool_package_state( c_core ) exp = `1 file(s) differ from GitHub: */src/a.prog.abap*` ).
    mo_git->mv_error = `no connection`.
    cl_abap_unit_assert=>assert_char_cp( act = mo->tool_package_state( c_core ) exp = `ERROR: *no connection*` ).
    CLEAR: mo_git->mv_error, mo_git->mt_files.
    p_kitpkg = '$ZAIK'.
    mo_git->mt_repos[ package = c_core ]-branch = `refs/heads/feature`.
    cl_abap_unit_assert=>assert_char_cp( act = mo->tool_package_state( c_core ) exp = `on branch feature, the kit's tools use main` ).
    CLEAR mo->mv_pool.
    mo->mv_pool_error = `no pool`.
    cl_abap_unit_assert=>assert_equals( act = mo->tool_package_state( c_core ) exp = `ERROR: no pool` ).
  ENDMETHOD.

  METHOD init_class_off.
    p_init = abap_false.
    run_it( i_json = replace( val = json( ) sub = `"package":"ZUT_CORE"` with = `"package":"ZUT_CORE","initClass":"ZCL_UT_INIT"` ) ).
    says( i_category = 'REPO_INITCLASS' i_name = 'ZCL_UT_INIT' i_text = `Core: init class ZCL_UT_INIT not run (switched off for this run)` ).
  ENDMETHOD.

  METHOD init_class_as_test.
    mo_git->mt_repos = VALUE #( ).
    run_it( i_json = replace( val = json( ) sub = `"package":"ZUT_CORE"` with = `"package":"ZUT_CORE","initClass":"ZCL_UT_INIT"` ) ).
    says( i_category = 'REPO_INITCLASS' i_text = `Core: would run its init class ZCL_UT_INIT after the pull*` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'REPO_INITCLASS' )-status exp = lcl_kit=>c_tested ).
  ENDMETHOD.

  METHOD init_class_not_needed.
    run_it( i_json = replace( val = json( ) sub = `"package":"ZUT_CORE"` with = `"package":"ZUT_CORE","initClass":"ZCL_UT_INIT"` ) ).
    says( i_category = 'REPO_INITCLASS' i_text = `Core: init class ZCL_UT_INIT not needed*` ).
  ENDMETHOD.

  METHOD init_class_blocked.
    " the class is not in the system: a real run says why it does not start it
    s_go[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'REPO_INITCLASS' ) ).
    run_it( i_json = replace( val = json( ) sub = `"package":"ZUT_CORE"` with = `"package":"ZUT_CORE","initClass":"ZCL_UT_INIT"` ) i_test = abap_false ).
    says( i_category = 'REPO_INITCLASS' i_text = `Core: init class ZCL_UT_INIT not run - *` ).
  ENDMETHOD.

  METHOD init_class_step_refused.
    DATA(ls_step) = VALUE lcl_kit=>ty_issue( category = 'REPO_INITCLASS' object = 'CLAS' obj_name = 'ZCL_UT_INIT' devclass = c_core action = 'Run' ).
    mo->mr_go = VALUE #( ( sign = 'I' option = 'CP' low = '*' ) ).
    mo->fix( EXPORTING i_test = abap_false CHANGING cs_issue = ls_step ).
    cl_abap_unit_assert=>assert_char_cp( act = CONV string( ls_step-result ) exp = `Not run - *` ).
    cl_abap_unit_assert=>assert_equals( act = ls_step-status exp = lcl_kit=>c_failed ).
  ENDMETHOD.

  METHOD holder_of_the_lock.
    cl_abap_unit_assert=>assert_initial( mo->stale_holder( ) ).
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000A;JOB_NAME=ZAIK;JOB_COUNT=1` ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=ZAIK;JOBCOUNT=1;STATUS=A` ).
    cl_abap_unit_assert=>assert_equals( act = mo->stale_holder( ) exp = `job ZAIK (1) is not running (status A)` ).
    " a run in dialog leaves no trace to prove its end
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000B` ).
    cl_abap_unit_assert=>assert_initial( mo->stale_holder( ) ).
  ENDMETHOD.

  METHOD no_run_to_show.
    lcl_kit=>show_last_run( ).
    lcl_kit=>show_last_run( '0000000000000000000000000000000A' ).
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000A;STARTED_AT=20261201120000` ).
    lcl_kit=>show_last_run( '0000000000000000000000000000000A' ).
    cl_abap_unit_assert=>assert_equals( act = sy-msgty exp = 'S' ).
  ENDMETHOD.
ENDCLASS.
