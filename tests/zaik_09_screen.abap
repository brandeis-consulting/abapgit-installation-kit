CLASS ltc_screen DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " what the selection screen shows and checks, without a screen
  PRIVATE SECTION.
    CONSTANTS c_url TYPE string VALUE `https://github.com/o/core`.
    METHODS setup.
    METHODS teardown.
    METHODS ready.
    METHODS check IMPORTING i_ucomm TYPE csequence RETURNING VALUE(r) TYPE string.
    METHODS refused IMPORTING i_ucomm TYPE csequence i_text TYPE csequence.
    METHODS raw_kit IMPORTING i_source TYPE string.
    METHODS texts FOR TESTING.
    METHODS project_loaded FOR TESTING.
    METHODS uninstall_mode FOR TESTING.
    METHODS not_uninstallable FOR TESTING.
    METHODS objects_and_long_texts FOR TESTING.
    METHODS check_boxes_of_a_project FOR TESTING.
    METHODS after_a_real_run FOR TESTING.
    METHODS after_a_kit_update FOR TESTING.
    METHODS outdated_kit_locks FOR TESTING.
    METHODS broken_descriptor FOR TESTING.
    METHODS kit_line FOR TESTING.
    METHODS last_run_line FOR TESTING.
    METHODS project_list FOR TESTING.
    METHODS click_on_a_project FOR TESTING.
    METHODS start_without_load FOR TESTING.
    METHODS load_button FOR TESTING.
    METHODS other_buttons FOR TESTING.
    METHODS outdated_kit_refuses FOR TESTING.
    METHODS result_buttons FOR TESTING.
    METHODS uninstall_asks FOR TESTING.
    METHODS real_run_needs_a_request FOR TESTING.
    METHODS real_run_needs_role_request FOR TESTING.
    METHODS wrong_input_refused FOR TESTING.
    METHODS help_for_destination FOR TESTING.
    METHODS help_for_requests FOR TESTING.
    METHODS size_of_the_plan FOR TESTING.
ENDCLASS.

CLASS ltc_screen IMPLEMENTATION.
  METHOD setup.
    CLEAR: gv_desc_url, gv_desc_dest, gv_repo_key, gt_repo_state, gv_fill_repos, gv_load, gv_mode_click, gv_lock_said, gv_kit_reason,
           p_gitdst, p_r1, p_r2, p_r3, p_safe, p_full, p_unref, p_shwrun, p_nodisp, sscrfields-ucomm, gv_proj_row.
    CLEAR: lcl_kit=>gt_projects, lcl_kit=>gt_proj_rows, lcl_kit=>gt_github.
    gv_started = abap_true.
    gv_kit_state = 'C'.
    p_url = c_url.
    p_desc = json( ).
    fill( i_table = 'DD02L' i_rows = `TABNAME=ZAIK_RUN;AS4LOCAL=A|TABNAME=ZAIK_RUN_ITEM;AS4LOCAL=A` ).
  ENDMETHOD.

  METHOD teardown.
    CLEAR: gv_desc_url, gv_desc_dest, gv_repo_key, gt_repo_state, gv_fill_repos, gv_load, gv_mode_click, gv_lock_said, gv_kit_reason, gv_started,
           gv_kit_state, p_gitdst, p_r1, p_r2, p_r3, p_safe, p_full, p_unref, p_desc, sscrfields-ucomm, gv_proj_row.
    CLEAR: lcl_kit=>gt_projects, lcl_kit=>gt_proj_rows, lcl_kit=>gt_github.
    p_kitchk = abap_true.
    p_lpdev = abap_true.
    CLEAR: p_lpbas, p_lpusr.
    FREE MEMORY ID 'ZAIK_REAL_RUN'.
    FREE MEMORY ID 'ZAIK_KIT_RESTART'.
    FREE MEMORY ID 'ZAIK_GIT_LOGIN'.
  ENDMETHOD.

  METHOD ready.
    gv_load = abap_true.
    lcl_kit=>screen_output( ).
  ENDMETHOD.

  METHOD check.
    sscrfields-ucomm = i_ucomm.
    CALL FUNCTION 'DB_COMMIT' EXCEPTIONS error_message = 1 OTHERS = 2.
    IF sy-subrc <> 0.
      MESSAGE ID sy-msgid TYPE 'S' NUMBER sy-msgno WITH sy-msgv1 sy-msgv2 sy-msgv3 sy-msgv4 INTO r.
    ENDIF.
  ENDMETHOD.

  METHOD refused.
    text_like( i_text = check( i_ucomm ) i_pattern = i_text ).
  ENDMETHOD.

  METHOD raw_kit.
    mo_out->mt_answers = VALUE #( ( url = `https://raw.*` json = i_source ) ).
  ENDMETHOD.

  METHOD texts.
    lcl_kit=>set_texts( ).
    text_like( i_text = t_kitins i_pattern = `Installed: *` ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( t_uninst ) exp = `Uninstall (deletes objects and data)` ).
  ENDMETHOD.

  METHOD project_loaded.
    " the first screen of a program start with an URL loads the project
    gv_started = abap_false.
    p_desc = replace( val = json( ) sub = `"dependsOn":["Core"]` with = `"dependsOn":["Core"],"optional":true` ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }'| ).
    lcl_kit=>screen_output( ).
    text_like( i_text = t_r1 i_pattern = `Core (required): only empty packages -*` ).
    text_like( i_text = t_r2 i_pattern = `Demo (optional): not installed -*` ).
    cl_abap_unit_assert=>assert_true( p_r1 ).
    " not installed and optional: the user decides
    cl_abap_unit_assert=>assert_false( p_r2 ).
    cl_abap_unit_assert=>assert_initial( t_r3 ).
    cl_abap_unit_assert=>assert_true( lcl_kit=>screen_ready( ) ).
    called( `RS_SET_SELSCREEN_STATUS` ).
  ENDMETHOD.

  METHOD uninstall_mode.
    p_uninst = abap_true.
    p_inst = abap_false.
    p_full = abap_true.
    gv_mode_click = abap_true.
    ready( ).
    text_like( i_text = t_r1 i_pattern = `Core: only empty packages (uninstalled last) -*` ).
    text_like( i_text = t_b03 i_pattern = `Fiori apps: remove*` ).
    " everything is preselected, but as a test run
    cl_abap_unit_assert=>assert_true( p_r2 ).
    cl_abap_unit_assert=>assert_true( p_lpusr ).
    cl_abap_unit_assert=>assert_true( p_test ).
    cl_abap_unit_assert=>assert_false( p_full ).
  ENDMETHOD.

  METHOD not_uninstallable.
    p_desc = replace( val = json( ) sub = `"schemaVersion":1` with = `"schemaVersion":1,"uninstallable":false` ).
    p_uninst = abap_true.
    p_inst = abap_false.
    ready( ).
    cl_abap_unit_assert=>assert_false( p_uninst ).
    cl_abap_unit_assert=>assert_true( p_inst ).
  ENDMETHOD.

  METHOD objects_and_long_texts.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_SUB' parentcl = c_core ) ) ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT' i_package = 'ZUT_CORE_SUB' ).
    p_desc = replace( val = json( ) sub = `"name":"Core"` with = |"name":"Core","description":"{ repeat( val = `long ` occ = 20 ) }"| ).
    ready( ).
    text_like( i_text = t_r1 i_pattern = `Core (required): 2 object(s) - long *...` ).
    cl_abap_unit_assert=>assert_equals( act = strlen( t_r1 ) exp = 75 ).
  ENDMETHOD.

  METHOD check_boxes_of_a_project.
    p_desc = replace( val = json( ) sub = `"dependsOn":["Core"]` with = `"dependsOn":["Core"],"optional":true` ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }'| ).
    gv_fill_repos = 'XX'.
    ready( ).
    cl_abap_unit_assert=>assert_true( p_r2 ).
    cl_abap_unit_assert=>assert_initial( gv_fill_repos ).
    " the next output keeps the choice of the user
    CLEAR p_r2.
    lcl_kit=>screen_output( ).
    cl_abap_unit_assert=>assert_false( p_r2 ).
  ENDMETHOD.

  METHOD after_a_real_run.
    p_test = abap_false.
    p_full = abap_true.
    EXPORT real_run = abap_true TO MEMORY ID 'ZAIK_REAL_RUN'.
    lcl_kit=>screen_output( ).
    cl_abap_unit_assert=>assert_true( p_test ).
    cl_abap_unit_assert=>assert_false( p_full ).
  ENDMETHOD.

  METHOD after_a_kit_update.
    gv_started = abap_false.
    DATA(lv_version) = `0.1`.
    EXPORT old_version = lv_version TO MEMORY ID 'ZAIK_KIT_RESTART'.
    " the run log tables have the structure this program knows: it stays
    lcl_kit=>restart_check( ).
    lcl_kit=>screen_output( ).
    text_like( i_text = t_kitins i_pattern = `Installed: * - updated just now from 0.1` ).
    IMPORT old_version = lv_version FROM MEMORY ID 'ZAIK_KIT_RESTART'.
    cl_abap_unit_assert=>assert_subrc( exp = 4 ).
  ENDMETHOD.

  METHOD outdated_kit_locks.
    gv_kit_state = 'O'.
    CLEAR t_kitnew.
    lcl_kit=>screen_output( ).
    text_like( i_text = t_kitnew i_pattern = `*changed - update first` ).
    cl_abap_unit_assert=>assert_true( gv_lock_said ).
  ENDMETHOD.

  METHOD broken_descriptor.
    p_desc = `{"schemaVersion":`.
    ready( ).
    cl_abap_unit_assert=>assert_false( lcl_kit=>screen_ready( ) ).
    cl_abap_unit_assert=>assert_equals( act = sy-msgty exp = 'S' ).
    cl_abap_unit_assert=>assert_initial( t_r1 ).
  ENDMETHOD.

  METHOD kit_line.
    p_kitchk = abap_true.
    CLEAR gv_kit_state.
    raw_kit( own_source( ) ).
    lcl_kit=>kit_screen( ).
    cl_abap_unit_assert=>assert_equals( act = gv_kit_state exp = 'C' ).
    text_like( i_text = t_kitnew i_pattern = `*GitHub: up to date` ).
    CLEAR gv_kit_state.
    raw_kit( |REPORT x.\nCONSTANTS c_version TYPE string VALUE `9.9`.| ).
    lcl_kit=>kit_screen( ).
    cl_abap_unit_assert=>assert_equals( act = gv_kit_state exp = 'O' ).
    text_like( i_text = t_kitnew i_pattern = `*GitHub: 9.9 - update first` ).
    CLEAR gv_kit_state.
    mo_out->mt_answers = VALUE #( ).
    lcl_kit=>kit_screen( ).
    cl_abap_unit_assert=>assert_equals( act = gv_kit_state exp = 'E' ).
    text_like( i_text = gv_kit_reason i_pattern = `Kit version not checked: *` ).
    lcl_kit=>set_texts( ).
  ENDMETHOD.

  METHOD last_run_line.
    lcl_kit=>screen_last_run( ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( t_kitrun ) exp = `Last run: none yet` ).
    fill( i_table = 'ZAIK_RUN' i_rows = |RUN_ID=0000000000000000000000000000000A;RUN_MODE=INSTALL;TEST_RUN=X;STARTED_AT=20261201120000;RUN_USER={ sy-uname }| ).
    lcl_kit=>screen_last_run( ).
    text_like( i_text = t_kitrun i_pattern = `@5D@Last run *: running (Enter)` ).
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000B;RUN_MODE=UNINSTALL;STARTED_AT=20261202120000;FINISHED_AT=20261202120100;VERDICT=G;RUN_USER=ONE` ).
    lcl_kit=>screen_last_run( ).
    text_like( i_text = t_kitrun i_pattern = `@5B@Last run * Uninstall, real, ONE: fine` ).
    fill( i_table = 'ZAIK_RUN' i_rows = |RUN_ID=0000000000000000000000000000000C;RUN_MODE=KIT_UPDATE;STARTED_AT=20261203120000;FINISHED_AT=20261203120100;VERDICT=R;RUN_USER={ sy-uname };JOB_NAME=NIGHT| ).
    lcl_kit=>screen_last_run( ).
    text_like( i_text = t_kitrun i_pattern = `@5C@Last run * Kit update: errors, job NIGHT` ).
    fill( i_table = 'ZAIK_RUN' i_rows = |RUN_ID=0000000000000000000000000000000D;RUN_MODE=INSTALL;STARTED_AT=20261204120000;FINISHED_AT=20261204120100;VERDICT=R;RUN_USER={ sy-uname }| ).
    fill( i_table = 'ZAIK_RUN_ITEM' i_rows = `RUN_ID=0000000000000000000000000000000D;LINE_NO=1;PRIO=0;STATUS=ERROR;CATEGORY=NO_REQUEST` ).
    lcl_kit=>screen_last_run( ).
    text_like( i_text = t_kitrun i_pattern = `*Install, real: blocked (NO_REQUEST)` ).
  ENDMETHOD.

  METHOD project_list.
    lcl_kit=>gt_projects = VALUE #( last_run_at = '20261201120000'
      ( repo_url = `https://github.com/o/same.git` version = '1.0' commit_sha = '0123456789abcdef' branch = 'main' last_verdict = 'G' last_mode = 'INSTALL' )
      ( repo_url = `https://github.com/o/newer` version = '1.0' last_verdict = 'Y' blocked_mode = 'UNINSTALL' )
      ( repo_url = `https://github.com/o/wrong` version = '1.0' last_verdict = 'R' last_mode = 'UNINSTALL' )
      ( repo_url = `https://github.com/o/private` git_dest = 'ZUT_DEST' last_verdict = 'G' last_warnings = 2 )
      ( repo_url = `https://github.com/o/ssl` last_verdict = 'G' )
      ( repo_url = `https://github.com/o/gone` last_verdict = 'G' )
      ( repo_url = `https://github.com/o/nothing` last_verdict = 'G' ) ).
    mo_out->mt_answers = VALUE #( ( url = `*/o/same/*` json = `{"version":"1.0"}` ) ( url = `*/o/newer/*` json = `{"version":"1.1"}` )
                                  ( url = `*/o/wrong/*` json = `{"version":"1.0"}` ) ( url = `*/o/ssl/*` error = `SSL handshake` )
                                  ( url = `*/o/nothing/*` json = `{}` ) ).
    lcl_kit=>project_rows( ).
    DATA(lt_rows) = lcl_kit=>gt_proj_rows.
    cl_abap_unit_assert=>assert_equals( act = lines( lt_rows ) exp = 7 ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( lt_rows[ 1 ]-name ) exp = `same` ).
    text_like( i_text = lt_rows[ 1 ]-installed i_pattern = `1.0 (main 0123456)` ).
    text_like( i_text = lt_rows[ 1 ]-state i_pattern = `@5B@ up to date` ).
    text_like( i_text = lt_rows[ 1 ]-last_run i_pattern = `*Install: fine` ).
    text_like( i_text = lt_rows[ 2 ]-state i_pattern = `@5D@ update available, last uninstall blocked` ).
    text_like( i_text = lt_rows[ 2 ]-last_run i_pattern = `*steps open` ).
    text_like( i_text = lt_rows[ 3 ]-state i_pattern = `@5C@ last run had errors` ).
    text_like( i_text = lt_rows[ 4 ]-state i_pattern = `@0S@ GitHub not checked (private repository)` ).
    text_like( i_text = lt_rows[ 4 ]-last_run i_pattern = `*warnings` ).
    text_like( i_text = lt_rows[ 5 ]-state i_pattern = `*(SSL: import ISRG Root X1*` ).
    text_like( i_text = lt_rows[ 6 ]-state i_pattern = `*(descriptor not readable)` ).
    text_like( i_text = lt_rows[ 7 ]-state i_pattern = `@5B@ installed (no version)` ).
  ENDMETHOD.

  METHOD click_on_a_project.
    request( i_request = c_req ).
    lcl_kit=>gt_projects = VALUE #( ( repo_url = `https://github.com/o/other` root_package = 'ZOTHER' trkorr = c_req repos = 'X-X' stage = 'BAS' ) ).
    gv_proj_row = 1.
    check( 'KITPRJ' ).
    cl_abap_unit_assert=>assert_equals( act = CONV string( p_url ) exp = `https://github.com/o/other` ).
    cl_abap_unit_assert=>assert_equals( act = p_all exp = 'ZOTHER' ).
    cl_abap_unit_assert=>assert_equals( act = p_trkorr exp = c_req ).
    cl_abap_unit_assert=>assert_equals( act = gv_fill_repos exp = 'X X' ).
    cl_abap_unit_assert=>assert_true( p_lpbas ).
    cl_abap_unit_assert=>assert_true( gv_load ).
    " no such row: nothing changes
    gv_proj_row = 5.
    check( 'KITPRJ' ).
    cl_abap_unit_assert=>assert_equals( act = p_all exp = 'ZOTHER' ).
  ENDMETHOD.

  METHOD start_without_load.
    p_kitchk = abap_false.
    refused( i_ucomm = 'ONLI' i_text = `Press Load first*` ).
  ENDMETHOD.

  METHOD load_button.
    ready( ).
    p_url = `https://github.com/o/other`.
    p_gitdst = 'ZUT_DEST'.
    gv_desc_dest = p_gitdst.
    cl_abap_unit_assert=>assert_initial( check( 'LOAD' ) ).
    " what belonged to the project before is gone, its destination as well
    cl_abap_unit_assert=>assert_initial( p_gitdst ).
    cl_abap_unit_assert=>assert_initial( p_all ).
    cl_abap_unit_assert=>assert_true( gv_load ).
    cl_abap_unit_assert=>assert_initial( zcl_aik_descriptor=>gs-repositories ).
  ENDMETHOD.

  METHOD other_buttons.
    ready( ).
    cl_abap_unit_assert=>assert_initial( check( 'MODE' ) ).
    cl_abap_unit_assert=>assert_true( gv_mode_click ).
    cl_abap_unit_assert=>assert_initial( check( 'LP' ) ).
    CLEAR gv_load.
    cl_abap_unit_assert=>assert_initial( check( '' ) ).
    cl_abap_unit_assert=>assert_true( gv_load ).
    mo_out->mt_kit = VALUE #( ( category = 'SUMMARY' status = lcl_kit=>c_red info = 'not pulled' ) ).
    check( 'KITUPD' ).
    asked( `kit update` ).
  ENDMETHOD.

  METHOD outdated_kit_refuses.
    gv_kit_state = 'O'.
    refused( i_ucomm = 'ONLI' i_text = `This kit is outdated*` ).
    refused( i_ucomm = 'KITPRJ' i_text = `This kit is outdated*` ).
    mo_out->mt_kit = VALUE #( ( category = 'SUMMARY' status = lcl_kit=>c_red info = 'not pulled' ) ).
    check( 'KITUPD' ).
    asked( `kit update` ).
    " the start checks again: a newer kit came since the screen was opened
    gv_kit_state = 'C'.
    ready( ).
    p_kitchk = abap_true.
    raw_kit( `REPORT x.` ).
    refused( i_ucomm = 'ONLI' i_text = `A newer kit is on GitHub*` ).
  ENDMETHOD.

  METHOD result_buttons.
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000A;RUN_MODE=INSTALL;STARTED_AT=20261201120000;FINISHED_AT=20261201120100;VERDICT=Y;SUMMARY=REAL RUN: 1 open. More|` &&
      `RUN_ID=0000000000000000000000000000000B;RUN_MODE=UNINSTALL;STARTED_AT=20261101120000;FINISHED_AT=20261101120100;VERDICT=G;SUMMARY=fine` ).
    fill( i_table = 'ZAIK_RUN_ITEM' i_rows = `RUN_ID=0000000000000000000000000000000A;LINE_NO=1;SEQ=1;STATUS=SUMMARY;CATEGORY=SUMMARY;SHORT_TEXT=1 open|` &&
      `RUN_ID=0000000000000000000000000000000A;LINE_NO=2;SEQ=2;STATUS=ERROR;CATEGORY=REPO_PULL;OBJ_NAME=ZUT_CORE|` &&
      `RUN_ID=0000000000000000000000000000000B;LINE_NO=1;STATUS=SUMMARY;CATEGORY=SUMMARY;INFO=fine` ).
    check( 'KITRES' ).
    asked( `list` ).
    " a run of a kit before 0.3 has no order of its rows
    lcl_kit=>show_last_run( '0000000000000000000000000000000B' ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo_out->mt_calls ) exp = 2 ).
    lcl_kit=>gt_projects = VALUE #( ( last_run_id = '0000000000000000000000000000000A' ) ).
    gv_proj_row = 1.
    check( 'KITPRS' ).
    asked( `show run 0000000000000000000000000000000A` ).
  ENDMETHOD.

  METHOD uninstall_asks.
    p_kitchk = abap_false.
    p_uninst = abap_true.
    p_inst = abap_false.
    ready( ).
    CLEAR: p_r1, p_r2.
    refused( i_ucomm = 'ONLI' i_text = `Uninstall: check the repositories to remove` ).
    p_r1 = abap_true.
    " a test run does not ask
    cl_abap_unit_assert=>assert_initial( check( 'ONLI' ) ).
    p_test = abap_false.
    p_trkorr = c_req.
    request( ).
    ltd_function=>gv_answer = '2'.
    refused( i_ucomm = 'ONLI' i_text = `Uninstall cancelled*` ).
    called( `POPUP_TO_CONFIRM` ).
    ltd_function=>gv_answer = '1'.
    cl_abap_unit_assert=>assert_initial( check( 'ONLI' ) ).
  ENDMETHOD.

  METHOD real_run_needs_a_request.
    ltd_tables=>set( i_table = 'TDEVC' i_where = |devclass = '{ c_core }'| i_field = 'KORRFLAG' i_value = 'X' ).
    p_kitchk = abap_false.
    p_all = c_root.
    ready( ).
    p_test = abap_false.
    refused( i_ucomm = 'ONLI' i_text = `Package ZUT_CORE records changes*` ).
    p_trkorr = c_req.
    request( ).
    cl_abap_unit_assert=>assert_initial( check( 'ONLI' ) ).
  ENDMETHOD.

  METHOD real_run_needs_role_request.
    fill( i_table = 'T000' i_rows = `CCCORACTIV=1` ).
    p_kitchk = abap_false.
    ready( ).
    p_test = abap_false.
    p_lpdev = abap_false.
    p_role = 'ZUT_ROLE'.
    refused( i_ucomm = 'ONLI' i_text = `Client * records customizing changes*` ).
    " the request itself is checked as well
    p_rltrk = 'UTSK900009'.
    text_like( i_text = lcl_kit=>role_request_problem( ) i_pattern = `*does not exist` ).
    p_rltrk = c_req.
    request( i_request = c_req ).
    text_like( i_text = lcl_kit=>role_request_problem( ) i_pattern = `*is no customizing request*` ).
    ltd_tables=>set( i_table = 'E070' i_where = |trkorr = '{ c_req }'| i_field = 'TRFUNCTION' i_value = 'W' ).
    ltd_tables=>set( i_table = 'E070' i_where = |trkorr = '{ c_req }'| i_field = 'TRSTATUS' i_value = 'R' ).
    text_like( i_text = lcl_kit=>role_request_problem( ) i_pattern = `*is not modifiable*` ).
    ltd_tables=>set( i_table = 'E070' i_where = |trkorr = '{ c_req }'| i_field = 'TRSTATUS' i_value = 'D' ).
    cl_abap_unit_assert=>assert_initial( lcl_kit=>role_request_problem( ) ).
  ENDMETHOD.

  METHOD wrong_input_refused.
    " refused in a test run as well, with the cursor in the field; empty requests are fine there
    DATA lv_field TYPE c LENGTH 20.
    p_kitchk = abap_false.
    p_all = c_root.
    ready( ).
    p_test = abap_true.
    CLEAR: p_trkorr, p_rltrk.
    cl_abap_unit_assert=>assert_initial( check( 'ONLI' ) ).
    p_all = 'ZUT_NOT_THERE'.
    refused( i_ucomm = 'ONLI' i_text = `Root package ZUT_NOT_THERE does not exist*` ).
    p_all = c_root.
    p_trkorr = 'UTSK900009'.
    refused( i_ucomm = 'ONLI' i_text = `Request UTSK900009 does not exist` ).
    refused( i_ucomm = 'SJOB' i_text = `Request UTSK900009 does not exist` ).
    lcl_kit=>wrong_input( IMPORTING e_field = lv_field ).
    cl_abap_unit_assert=>assert_equals( act = lv_field exp = 'P_TRKORR' ).
    " a SUBMIT without screen gets it as a row of the run
    p_nodisp = abap_true.
    cl_abap_unit_assert=>assert_initial( check( 'ONLI' ) ).
    p_nodisp = abap_false.
    request( i_status = 'R' ).
    p_trkorr = c_req.
    refused( i_ucomm = 'ONLI' i_text = `Request * is released*` ).
    ltd_tables=>set( i_table = 'E070' i_where = |trkorr = '{ c_req }'| i_field = 'TRSTATUS' i_value = 'D' ).
    cl_abap_unit_assert=>assert_initial( check( 'ONLI' ) ).
    ltd_tables=>set( i_table = 'E070' i_where = |trkorr = '{ c_req }'| i_field = 'TRFUNCTION' i_value = 'W' ).
    refused( i_ucomm = 'ONLI' i_text = `Request * is no workbench request (type W)` ).
    CLEAR p_trkorr.
    " the customizing request, when it is filled
    p_lpdev = abap_false.
    p_role = 'ZUT_ROLE'.
    p_rltrk = 'UTSK900009'.
    refused( i_ucomm = 'ONLI' i_text = `Customizing request for roles UTSK900009 does not exist` ).
    CLEAR: p_rltrk, p_role.
    p_test = abap_false.
  ENDMETHOD.

  METHOD help_for_destination.
    fill( i_table = 'RFCDES' i_rows = `RFCDEST=ZUT_A;RFCTYPE=G;RFCOPTIONS=H=example.com,I=443|RFCDEST=ZUT_GIT;RFCTYPE=G;RFCOPTIONS=H=github.com,I=443` ).
    ltd_function=>gv_answer = 'ZUT_GIT'.
    lcl_kit=>f4_git_destination( ).
    cl_abap_unit_assert=>assert_equals( act = p_gitdst exp = 'ZUT_GIT' ).
    called( `F4IF_INT_TABLE_VALUE_REQUEST` ).
  ENDMETHOD.

  METHOD help_for_requests.
    ltd_function=>gv_answer = c_req.
    lcl_kit=>f4_request( EXPORTING i_functions = 'KS' CHANGING c_request = p_trkorr ).
    cl_abap_unit_assert=>assert_equals( act = p_trkorr exp = c_req ).
    " cancelled: the field keeps its value
    CLEAR ltd_function=>gv_answer.
    lcl_kit=>f4_request( EXPORTING i_functions = 'KS' CHANGING c_request = p_trkorr ).
    cl_abap_unit_assert=>assert_equals( act = p_trkorr exp = c_req ).
  ENDMETHOD.

  METHOD size_of_the_plan.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    ready( ).
    lcl_kit=>screen_plan_size( IMPORTING e_objects = DATA(lv_objects) e_new = DATA(lv_new) et_names = DATA(lt_names) ).
    cl_abap_unit_assert=>assert_equals( act = lv_objects exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lv_new exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lt_names exp = VALUE string_table( ( `Demo` ) ) ).
  ENDMETHOD.
ENDCLASS.


CLASS ltc_clicks DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " a click on a step of the result list
  PRIVATE SECTION.
    METHODS setup.
    METHODS list IMPORTING i_category TYPE csequence DEFAULT 'INACTIVE' i_status TYPE csequence OPTIONAL PREFERRED PARAMETER i_category.
    METHODS executed FOR TESTING.
    METHODS cancelled FOR TESTING.
    METHODS not_clickable FOR TESTING.
    METHODS init_class_only_in_a_real_run FOR TESTING.
    METHODS recording_needs_a_request FOR TESTING.
    METHODS another_run_is_active FOR TESTING.
    METHODS result_of_an_earlier_run FOR TESTING.
    METHODS su24 FOR TESTING.
ENDCLASS.

CLASS ltc_clicks IMPLEMENTATION.
  METHOD setup.
    ltd_function=>gv_answer = '1'.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=ONE` ).
  ENDMETHOD.

  METHOD list.
    mo->mt_issues = VALUE #( ( prio = 3 kind = lcl_kit=>c_install category = i_category object = 'PROG' obj_name = 'ZUT_REPORT'
                               status = COND #( WHEN i_status IS INITIAL THEN lcl_kit=>c_open ELSE i_status )
                               info = 'Inactive' action = 'Activate' risk = 'SAFE' ) ).
    mo->mt_rows = VALUE #( ( CORRESPONDING #( mo->mt_issues[ 1 ] ) ) ).
    mo->mt_rows[ 1 ]-line_no = 1.
    mo->mt_rows[ 1 ]-click = 'Run step'.
  ENDMETHOD.

  METHOD executed.
    list( ).
    mo->run_step( 1 ).
    cl_abap_unit_assert=>assert_equals( act = row( 'INACTIVE' )-status exp = lcl_kit=>c_done ).
    called( `POPUP_TO_CONFIRM` ).
    called( `RS_WORKING_OBJECTS_ACTIVATE` ).
    called( `DEQUEUE_E_TABLE` ).
    cl_abap_unit_assert=>assert_true( mo->mv_clicked ).
  ENDMETHOD.

  METHOD cancelled.
    ltd_function=>gv_answer = '2'.
    list( ).
    mo->on_link_click( row = 1 column = 'CLICK' ).
    cl_abap_unit_assert=>assert_equals( act = row( 'INACTIVE' )-status exp = lcl_kit=>c_open ).
    " a click elsewhere shows the details only
    mo->on_link_click( row = 1 column = 'SHORT' ).
    cl_abap_unit_assert=>assert_false( mo->mv_clicked ).
  ENDMETHOD.

  METHOD not_clickable.
    list( ).
    CLEAR mo->mt_rows[ 1 ]-click.
    mo->run_step( 1 ).
    list( i_status = lcl_kit=>c_done ).
    mo->run_step( 1 ).
    mo->run_step( 7 ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( ltd_function=>gt_calls[ table_line = `POPUP_TO_CONFIRM` ] ) ) ).
  ENDMETHOD.

  METHOD init_class_only_in_a_real_run.
    list( 'REPO_INITCLASS' ).
    mo->run_step( 1 ).
    cl_abap_unit_assert=>assert_equals( act = row( 'REPO_INITCLASS' )-status exp = lcl_kit=>c_open ).
    cl_abap_unit_assert=>assert_initial( mo_out->mt_calls ).
  ENDMETHOD.

  METHOD recording_needs_a_request.
    ltd_tables=>set( i_table = 'TDEVC' i_where = |devclass = '{ c_core }'| i_field = 'KORRFLAG' i_value = 'X' ).
    list( ).
    mo->run_step( 1 ).
    cl_abap_unit_assert=>assert_equals( act = row( 'INACTIVE' )-status exp = lcl_kit=>c_open ).
  ENDMETHOD.

  METHOD another_run_is_active.
    ltd_function=>gt_failing = VALUE #( ( `ENQUEUE_E_TABLE` ) ).
    ltd_function=>gv_exception = 'FOREIGN_LOCK'.
    list( ).
    mo->run_step( 1 ).
    cl_abap_unit_assert=>assert_equals( act = row( 'INACTIVE' )-status exp = lcl_kit=>c_open ).
    cl_abap_unit_assert=>assert_false( mo->mv_clicked ).
  ENDMETHOD.

  METHOD result_of_an_earlier_run.
    list( ).
    mo->mv_read_only = abap_true.
    mo->run_step( 1 ).
    cl_abap_unit_assert=>assert_equals( act = row( 'INACTIVE' )-status exp = lcl_kit=>c_open ).
  ENDMETHOD.

  METHOD su24.
    list( 'APP_AUTH' ).
    mo->mt_rows[ 1 ]-click = lcl_kit=>c_su24.
    mo->run_step( 1 ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( ltd_function=>gt_calls[ table_line = `SU2X_MAINTAIN_SINGLE` ] ) ) ).
    fill( i_table = 'USOBHASH' i_rows = `NAME=HASH;TYPE=HT;PGMID=R3TR;OBJECT=PROG;OBJ_NAME=ZUT_REPORT` ).
    mo->run_step( 1 ).
    called( `SU2X_MAINTAIN_SINGLE` ).
  ENDMETHOD.
ENDCLASS.





CLASS ltc_result DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " verdict, plan and combined rows of a run
  PRIVATE SECTION.
    METHODS setup.
    METHODS teardown.
    METHODS verdict_of_skipped_steps FOR TESTING.
    METHODS plan_of_an_uninstall FOR TESTING.
    METHODS plan_after_a_real_run FOR TESTING.
    METHODS plan_names_the_packages FOR TESTING.
    METHODS plan_of_a_part_packages FOR TESTING.
    METHODS plan_packages_done_and_open FOR TESTING.
    METHODS plan_many_packages FOR TESTING.
    METHODS plan_install_no_packages FOR TESTING.
    METHODS plan_names_the_role FOR TESTING.
    METHODS rows_are_combined FOR TESTING.
    METHODS content_rows FOR TESTING.
    METHODS waiting_app RETURNING VALUE(r) TYPE abap_bool.
    METHODS app_without_its_bsp FOR TESTING.
    METHODS app_comes_with_the_pull FOR TESTING.
    METHODS launchpad_content_left FOR TESTING.
    METHODS sources_are_checked FOR TESTING.
    METHODS root_of_the_installation FOR TESTING.
    METHODS objects_with_long_keys FOR TESTING.
    METHODS holder_without_process FOR TESTING.
    METHODS shown_in_a_dialog_run FOR TESTING.
    METHODS kit_only_run FOR TESTING.
    METHODS exit_created_in_the_run FOR TESTING.
    METHODS pull_repeated FOR TESTING.
ENDCLASS.

CLASS ltc_result IMPLEMENTATION.
  METHOD setup.
    CLEAR: p_gitdst, p_parent, p_safe, p_full, s_repo, s_repo[], p_unref, p_r1, p_r2, p_nodisp.
    p_verify = abap_false.
    fill( i_table = 'SEOCLASS' i_rows = `CLSNAME=ZCL_ABAPGIT_REPO_SRV` ).
    object( i_object = 'CLAS' i_name = 'ZCL_ABAPGIT_REPO_SRV' i_package = 'ZABAPGIT' ).
    fill( i_table = 'DD02L' i_rows = `TABNAME=ZAIK_RUN;AS4LOCAL=A|TABNAME=ZAIK_RUN_ITEM;AS4LOCAL=A` ).
  ENDMETHOD.

  METHOD teardown.
    CLEAR: p_gitdst, p_parent, p_safe, p_full, s_repo, s_repo[], p_r1, p_r2, p_nodisp, p_desc, p_kitonl, p_url.
    p_verify = abap_true.
    p_test = abap_true.
    p_lpdev = abap_true.
    p_kitchk = abap_true.
    p_kitupd = abap_true.
    FREE MEMORY ID 'ZAIK_GIT_LOGIN'.
  ENDMETHOD.

  METHOD verdict_of_skipped_steps.
    mo->mt_issues = VALUE #( ( prio = 2 category = 'NO_AUTH' info = 'Basis: S_USER_AGR' status = lcl_kit=>c_warn )
                             ( prio = 2 category = 'REPO_OLDSRC' obj_name = c_core status = lcl_kit=>c_warn )
                             ( prio = 2 category = 'REPO_DATALOSS' obj_name = c_demo status = lcl_kit=>c_warn )
                             ( prio = 9 category = 'PULL_LOG' ) ).
    DATA(ls_sum) = mo->judge( VALUE #( test = abap_false ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_sum-open exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = ls_sum-log exp = 1 ).
    text_like( i_text = mo->mv_verdict i_pattern = `REAL RUN: not everything done: Basis: S_USER_AGR - hand this step over*sources in ZUT_CORE still differ*tables in ZUT_DEMO not pulled*` ).
    cl_abap_unit_assert=>assert_equals( act = mo->mv_light exp = 'Y' ).
  ENDMETHOD.

  METHOD plan_of_an_uninstall.
    install_app( ).
    fill( i_table = '/UI2/PB_C_PAGEM' i_rows = `ID=X-SAP-UI2-CATALOGPAGE:ZUT_BC` ).
    fill( i_table = 'AGR_DEFINE' i_rows = `AGR_NAME=ZUT_ROLE` ).
    fill( i_table = 'AGR_USERS' i_rows = `AGR_NAME=ZUT_ROLE;UNAME=ONE;FROM_DAT=20260101;TO_DAT=99991231` ).
    p_uninst = abap_true.
    p_inst = abap_false.
    p_lpdev = abap_false.
    p_role = 'ZUT_ROLE'.
    mo->mt_issues = VALUE #( ( category = 'UNINST_REF' obj_name = 'LIB' ) ).
    mo->add_plan( ).
    text_like( i_text = row( 'PLAN_WHAT' )-explain i_pattern = `Would delete: *role ZUT_ROLE (+1 user assignment(s)), referenced project LIB*` ).
  ENDMETHOD.

  METHOD plan_after_a_real_run.
    p_uninst = abap_true.
    p_inst = abap_false.
    p_test = abap_false.
    mo->mt_what_start = VALUE #( ( `repository Old` ) ).
    mo->mt_issues = VALUE #( ( category = 'UNINST_APPLOG' status = lcl_kit=>c_done result = 'Deleted 3 application log(s) of ZUT' ) ).
    mo->add_plan( ).
    text_like( i_text = row( 'PLAN_WHAT' )-info i_pattern = `Deleted: repository Old, 3 application logs*` ).
  ENDMETHOD.

  METHOD plan_names_the_packages.
    " the subpackage of a repository goes as well, the root package stays
    fill( i_table = 'TDEVC' i_rows = |DEVCLASS=ZUT_CORE_SUB;PARENTCL={ c_core }| ).
    p_uninst = abap_true.
    p_inst = abap_false.
    mo->add_plan( ).
    text_like( i_text = row( 'PLAN_WHAT' )-info i_pattern = |Would delete: *, 3 packages ({ c_core }, ZUT_CORE_SUB, { c_demo })| ).
  ENDMETHOD.

  METHOD plan_of_a_part_packages.
    mo->mt_repo_sel = VALUE #( ( `DEMO` ) ).
    p_uninst = abap_true.
    p_inst = abap_false.
    mo->add_plan( ).
    text_like( i_text = row( 'PLAN_WHAT' )-info i_pattern = |Would delete: *, package { c_demo }| ).
  ENDMETHOD.

  METHOD plan_packages_done_and_open.
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }'| ).
    p_uninst = abap_true.
    p_inst = abap_false.
    p_test = abap_false.
    mo->mt_what_start = VALUE #( ( |package { c_core }| ) ( |package { c_demo }| ) ).
    mo->add_plan( ).
    text_like( i_text = row( 'PLAN_WHAT' )-info i_pattern = |Deleted: package { c_demo }; still to delete: *package { c_core }| ).
  ENDMETHOD.

  METHOD plan_many_packages.
    DO 20 TIMES.
      fill( i_table = 'TDEVC' i_rows = |DEVCLASS=ZUT_CORE_SUBPACKAGE_{ sy-index };PARENTCL={ c_core }| ).
    ENDDO.
    p_uninst = abap_true.
    p_inst = abap_false.
    mo->add_plan( ).
    text_like( i_text = row( 'PLAN_WHAT' )-info i_pattern = `Would delete: *, 22 packages (names in the details)` ).
    text_like( i_text = row( 'PLAN_WHAT' )-explain i_pattern = `Would delete: *, 22 packages (*ZUT_CORE_SUBPACKAGE_20*)*` ).
  ENDMETHOD.

  METHOD plan_install_no_packages.
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }'| ).
    mo->add_plan( ).
    text_like( i_text = row( 'PLAN_WHAT' )-info i_pattern = `Would install: *repository Demo*` ).
    cl_abap_unit_assert=>assert_false( xsdbool( row( 'PLAN_WHAT' )-info CS `package` ) ).
  ENDMETHOD.

  METHOD plan_names_the_role.
    install_app( ).
    p_lpdev = abap_false.
    p_role = 'ZUT_ROLE'.
    mo->add_plan( ).
    text_like( i_text = row( 'PLAN_WHAT' )-explain i_pattern = `Would install: *business catalog ZUT_BC, role ZUT_ROLE*` ).
  ENDMETHOD.

  METHOD rows_are_combined.
    mo->mt_log = VALUE #( part = lcl_kit=>c_part_done status = lcl_kit=>c_ok
      ( line_no = 1 category = 'APP_AUTH' obj_name = 'ONE' info = 'fine' ) ( line_no = 2 category = 'APP_AUTH' obj_name = 'TWO' info = 'fine' )
      ( line_no = 3 category = 'APP_AUTH' obj_name = 'THREE' info = 'fine' )
      ( line_no = 4 category = 'REPO_I18N' obj_name = c_core info = 'Core: 2 translation files' ) ( line_no = 5 category = 'REPO_I18N' obj_name = c_demo info = 'something else' ) ).
    mo->mt_log = VALUE #( BASE mo->mt_log part = lcl_kit=>c_part_done status = lcl_kit=>c_done action = 'Set'
      ( line_no = 6 category = 'SU24_VALUES' obj_name = 'ONE' short = 'SU24 values set' result = 'set' ) ( line_no = 7 category = 'SU24_VALUES' obj_name = 'TWO' short = 'SU24 values set' result = 'set' ) ).
    mo->combine_rows( ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_log ) exp = 10 ).
    text_like( i_text = mo->mt_log[ 8 ]-short i_pattern = `3 apps and job catalogs: the user has all authorizations` ).
    text_like( i_text = mo->mt_log[ 9 ]-short i_pattern = `SU24 values set (2 apps and job catalogs)` ).
    text_like( i_text = mo->mt_log[ 10 ]-short i_pattern = `Translation files not imported by abapGit: Core 2, ZUT_DEMO` ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_log[ 1 ]-parent_no exp = 8 ).
  ENDMETHOD.

  METHOD content_rows.
    install_app( ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZFAD_APP_DEPLOYER` ).
    mo_out->mt_rows = VALUE #( ( category = 'LP_CATALOG' object = 'UIAC' obj_name = 'ZUT_CAT' info = 'missing' action = 'Create' )
                               ( category = 'BCAT_UPDATE' object = 'UIPC' obj_name = 'ZUT_BC' info = 'changes' action = 'Update' follow = abap_true )
                               ( category = 'NO_AUTH' step = 'BAS' info = 'Basis: S_USER_AGR' )
                               ( category = 'CONTENT_ERROR' obj_name = 'ZUT' info = 'wrong' ) ).
    mo->find_content( ).
    says( i_category = 'CONTENT' i_text = `1 catalog(s), 1 app(s), * SU24 definition(s)*` ).
    says( i_category = 'LP_CATALOG' i_text = `missing (defined in *)` ).
    says( i_category = 'BCAT_UPDATE' i_text = `changes (local in client *, no request)` ).
    says( i_category = 'CONTENT_ERROR' i_text = `wrong` ).
    cl_abap_unit_assert=>assert_true( mo->mv_basis_skipped ).
  ENDMETHOD.

  METHOD waiting_app.
    " the deployer misses the BSP application of the app: is the hint in the result?
    mo_out->mt_rows = VALUE #( ( category = 'LP_APP_WAITING' object = 'UIAD' obj_name = 'ZUTObject-display' info = 'BSP application ZUT_BSP not found' follow = abap_true ) ).
    mo->find_content( ).
    r = xsdbool( line_exists( mo->mt_issues[ category = 'LP_APP_WAITING' ] ) ).
    DELETE mo->mt_issues WHERE category <> 'REPO_PULL'.
  ENDMETHOD.

  METHOD app_without_its_bsp.
    install_app( ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZFAD_APP_DEPLOYER` ).
    p_test = abap_true.
    " nothing to pull: a wrong name, or the UI5 application comes from elsewhere
    cl_abap_unit_assert=>assert_true( waiting_app( ) ).
    " a pull that does not bring it
    mo->mv_repo_keys_read = abap_true.
    mo->mt_repo_keys = VALUE #( ( `WAPA ZUT_OTHER` ) ).
    mo->mt_issues = VALUE #( ( category = 'REPO_PULL' obj_name = c_core action = 'Pull' ) ).
    cl_abap_unit_assert=>assert_true( waiting_app( ) ).
    " a real run looks after its pulls: still missing then
    mo->mt_repo_keys = VALUE #( ( `WAPA ZUT_BSP` ) ).
    p_test = abap_false.
    cl_abap_unit_assert=>assert_true( waiting_app( ) ).
    text_like( i_text = mo->explain( 'LP_APP_WAITING' ) i_pattern = `Hint only: the BSP application*` ).
  ENDMETHOD.

  METHOD app_comes_with_the_pull.
    install_app( ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZFAD_APP_DEPLOYER` ).
    p_test = abap_true.
    mo->mv_repo_keys_read = abap_true.
    mo->mt_repo_keys = VALUE #( ( `WAPA ZUT_BSP` ) ).
    mo->mt_issues = VALUE #( ( category = 'REPO_PULL' obj_name = c_core action = 'Pull' ) ).
    cl_abap_unit_assert=>assert_false( waiting_app( ) ).
    " a repository that is not registered yet: nobody knows what it brings
    CLEAR mo->mt_repo_keys.
    mo->mt_issues = VALUE #( ( category = 'REPO_MISSING' obj_name = c_demo action = 'Register' ) ).
    cl_abap_unit_assert=>assert_false( waiting_app( ) ).
  ENDMETHOD.

  METHOD launchpad_content_left.
    install_app( ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZFAD_APP_DEPLOYER` ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_CAT` ).
    mo_out->mt_rows = VALUE #( ( category = 'UNINST_ROLE' object = 'ACGR' obj_name = 'ZUT_ROLE' result = `locked` failed = abap_true ) ).
    text_like( i_text = mo->delete_lp( i_name = CONV #( c_root ) i_test = abap_false ) i_pattern = `ERROR: left *catalog ZUT_CAT* / ACGR ZUT_ROLE: locked` ).
    mo_out->mv_raise = abap_true.
    text_like( i_text = mo->delete_lp( i_name = CONV #( c_root ) i_test = abap_false ) i_pattern = `ERROR: left * / ZFAD_APP_DEPLOYER: *` ).
  ENDMETHOD.

  METHOD sources_are_checked.
    " standard programs without a syntax error, an include is not checked on its own
    object( i_object = 'PROG' i_name = 'RSPARAM' ).
    object( i_object = 'PROG' i_name = 'ZUT_INCLUDE' ).
    object( i_object = 'CLAS' i_name = 'CL_ABAP_CHAR_UTILITIES' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=RSPARAM;SUBC=1|NAME=ZUT_INCLUDE;SUBC=I` ).
    mo->repo_syntax( c_core ).
    none( 'REPO_SYNTAX' ).
  ENDMETHOD.

  METHOD root_of_the_installation.
    cl_abap_unit_assert=>assert_equals( act = lcl_kit=>installed_root( ) exp = c_root ).
    CLEAR: p_all, p_role, p_bcat.
    new_kit( json_app( ) ).
    lcl_kit=>apply_defaults( abap_true ).
    cl_abap_unit_assert=>assert_equals( act = p_all exp = c_root ).
    cl_abap_unit_assert=>assert_equals( act = p_role exp = 'ZUT_ROLE' ).
    cl_abap_unit_assert=>assert_equals( act = p_bcat exp = 'ZUT_BC' ).
  ENDMETHOD.

  METHOD objects_with_long_keys.
    fill( i_table = 'ICFSERVICE' i_rows = `ICF_NAME=ZUT_NODE;ICFPARGUID=PARENT` ).
    cl_abap_unit_assert=>assert_true( mo->object_exists( i_object = 'SICF' i_name = |{ 'ZUT_NODE' WIDTH = 15 }PARENT| i_table = 'ICFSERVICE' i_field = 'ICF_NAME' ) ).
    cl_abap_unit_assert=>assert_false( mo->object_exists( i_object = 'SICF' i_name = |{ 'ZUT_NODE' WIDTH = 15 }OTHER| i_table = 'ICFSERVICE' i_field = 'ICF_NAME' ) ).
    fill( i_table = 'USOBHASH' i_rows = `NAME=HASH;TYPE=HT` ).
    cl_abap_unit_assert=>assert_true( mo->object_exists( i_object = 'SUSH' i_name = |{ 'HASH' WIDTH = 30 }HT| i_table = 'USOBHASH' i_field = 'NAME' ) ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_BEHAVIOR==================BD` ).
    cl_abap_unit_assert=>assert_true( mo->object_exists( i_object = 'BDEF' i_name = 'ZUT_BEHAVIOR' i_table = 'TRDIR' i_field = 'NAME' ) ).
    " a table this release does not have proves nothing: the object counts as there
    cl_abap_unit_assert=>assert_true( mo->object_exists( i_object = 'PROG' i_name = 'ZUT' i_table = 'ZGONE_TABLE' i_field = 'NAME' ) ).
  ENDMETHOD.

  METHOD holder_without_process.
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000A;JOB_NAME=ZAIK;JOB_COUNT=1` ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=ZAIK;JOBCOUNT=1;STATUS=R;WPPROCID=1` ).
    cl_abap_unit_assert=>assert_equals( act = mo->stale_holder( ) exp = `job ZAIK (1) shows "active" without a work process` ).
  ENDMETHOD.

  METHOD shown_in_a_dialog_run.
    p_desc = replace( val = json( ) sub = `"schemaVersion":1` with = `"schemaVersion":1,"rootLanguageVersion":"NAC"` ).
    p_r1 = abap_true.
    mo->run( ).
    asked( `list` ).
    cl_abap_unit_assert=>assert_equals( act = lines( s_repo[] ) exp = 1 ).
    " it stops before it checks anything: the list says why
    p_desc = `{"schemaVersion":`.
    new_kit( ).
    CLEAR mo_out->mt_calls.
    mo->run( ).
    says( i_category = 'NO_DESCRIPTOR' ).
    asked( `list` ).
  ENDMETHOD.

  METHOD kit_only_run.
    p_kitonl = abap_true.
    p_kitchk = abap_false.
    p_test = abap_false.
    p_kitpkg = '$ZAIK'.
    put( VALUE tt_tdevc( ( devclass = '$ZAIK' ) ( devclass = '$ZUTD' ) ) ).
    mo_git->mt_repos = VALUE #( ( package = '$ZAIK' url = lcl_kit=>c_kit_repo branch = `refs/heads/main` ) ).
    mo_out->mt_answers = VALUE #( ( url = lcl_kit=>c_kit_repo json = `{"schemaVersion":1,"repositories":[{"name":"Kit","url":"` && lcl_kit=>c_kit_repo && `","package":"$ZAIK"},` &&
      `{"name":"Deployer","url":"https://github.com/o/deployer","package":"$ZUTD"}]}` ) ).
    mo->run( ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'KIT_UPDATE' i_name = '$ZUTD' )-status exp = lcl_kit=>c_done ).
    asked( `list` ).
  ENDMETHOD.

  METHOD exit_created_in_the_run.
    p_gitdst = 'ZUT_DEST'.
    p_url = `https://github.com/o/core`.
    p_test = abap_false.
    p_safe = abap_true.
    fill( i_table = 'RFCDES' i_rows = `RFCDEST=ZUT_DEST;RFCTYPE=G` ).
    mo->run( ).
    says( i_category = 'GIT_RESTART' i_text = `abapGit exit created, nothing else changed*` ).
    asked( `create ZCL_ABAPGIT_USER_EXIT` ).
    asked( `list` ).
  ENDMETHOD.

  METHOD pull_repeated.
    " the pull reports errors and the files still differ: two rounds, then the run gives up
    p_desc = replace( val = json( ) sub = `"schemaVersion":1` with = `"schemaVersion":1,"rootLanguageVersion":"NAC"` ).
    p_nodisp = abap_true.
    p_test = abap_false.
    mo_git->mt_files = VALUE #( ( `/src/zut_report.prog.abap` ) ).
    mo_git->mt_messages = VALUE #( ( `E PROG ZUT_REPORT: syntax error` ) ).
    mo_git->mv_status = 'E'.
    s_go[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'REPO_PULL' ) ).
    mo->run( ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'REPO_PULL' i_name = c_core )-status exp = lcl_kit=>c_failed ).
    says( i_category = 'NOT_FINISHED' ).
    says( i_category = 'GW_CACHE' ).
    " each message once
    cl_abap_unit_assert=>assert_equals( act = REDUCE i( INIT n = 0 FOR ls IN mo->mt_issues WHERE ( category = 'PULL_LOG' AND info CS 'syntax error' ) NEXT n = n + 1 ) exp = 1 ).
  ENDMETHOD.
ENDCLASS.
