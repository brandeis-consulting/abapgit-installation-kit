CLASS ltd_function DEFINITION FINAL FOR TESTING.
  " answers for SAP function modules: what they would change in the system they change in the table doubles
  PUBLIC SECTION.
    INTERFACES if_ftd_invocation_answer PARTIALLY IMPLEMENTED.
    CLASS-DATA gt_calls TYPE string_table.
    "! modules that end with an exception
    CLASS-DATA gt_failing TYPE string_table.
    "! modules that end without error but change nothing
    CLASS-DATA gt_idle TYPE string_table.
    CLASS-DATA gv_exception TYPE abap_excpname.
    CLASS-DATA gv_answer TYPE string.
    METHODS constructor IMPORTING i_name TYPE string.
  PRIVATE SECTION.
    DATA mv_name TYPE string.
    DATA mo_arguments TYPE REF TO if_ftd_input_arguments.
    METHODS value IMPORTING i_name TYPE string RETURNING VALUE(r) TYPE string.
    METHODS change.
ENDCLASS.

CLASS ltd_function IMPLEMENTATION.
  METHOD constructor.
    mv_name = i_name.
  ENDMETHOD.

  METHOD value.
    TRY.
        DATA(lr_value) = mo_arguments->get_importing_parameter( CONV #( i_name ) ).
        IF lr_value IS BOUND.
          ASSIGN lr_value->* TO FIELD-SYMBOL(<lv_value>).
          r = <lv_value>.
        ENDIF.
      CATCH cx_root.
        CLEAR r.
    ENDTRY.
  ENDMETHOD.

  METHOD if_ftd_invocation_answer~answer.
    mo_arguments = arguments.
    CASE mv_name.
      WHEN 'TR_TADIR_INTERFACE'.
        APPEND condense( |TADIR { COND string( WHEN value( 'WI_TEST_MODUS' ) = abap_true THEN `test` ) } { COND string(
          WHEN value( 'WI_DELETE_TADIR_ENTRY' ) = abap_true THEN `delete` ) } { value( 'WI_TADIR_OBJECT' ) } { value( 'WI_TADIR_OBJ_NAME' ) } { value( 'WI_TADIR_DEVCLASS' ) }| ) TO gt_calls.
      WHEN 'RS_CORR_INSERT'.
        APPEND |record { value( 'OBJECT_CLASS' ) } { value( 'OBJECT' ) } { value( 'KORRNUM' ) }| TO gt_calls.
      WHEN OTHERS.
        APPEND mv_name TO gt_calls.
    ENDCASE.
    IF line_exists( gt_failing[ table_line = mv_name ] ).
      IF gv_exception = 'FOREIGN_LOCK'.
        sy-msgv1 = sy-uname.
      ENDIF.
      result->raise_classic_exception( gv_exception ).
      RETURN.
    ENDIF.
    IF NOT line_exists( gt_idle[ table_line = mv_name ] ).
      change( ).
    ENDIF.
    IF mv_name = 'DB_COMMIT'.
      " no commit: the frame for a check of the screen, its caller gets an error message as return code
      lcl_kit=>screen_check( ).
      RETURN.
    ENDIF.
    IF mv_name = 'F4IF_INT_TABLE_VALUE_REQUEST'.
      DATA lt_return TYPE STANDARD TABLE OF ddshretval WITH DEFAULT KEY.
      lt_return = VALUE #( ( fieldval = gv_answer ) ).
      TRY.
          result->get_output_configuration( )->set_table_parameter( name = 'RETURN_TAB' value = lt_return ).
        CATCH cx_ftd_parameter_not_found INTO DATA(lx_table).
          cl_abap_unit_assert=>fail( lx_table->get_text( ) ).
      ENDTRY.
    ENDIF.
    IF mv_name = 'TR_F4_REQUESTS'.
      TRY.
          result->get_output_configuration( )->set_exporting_parameter( name = 'EV_SELECTED_REQUEST' value = CONV trkorr( gv_answer ) ).
        CATCH cx_ftd_parameter_not_found INTO DATA(lx_request).
          cl_abap_unit_assert=>fail( lx_request->get_text( ) ).
      ENDTRY.
    ENDIF.
    IF mv_name = 'POPUP_TO_CONFIRM'.
      TRY.
          DATA lv_answer TYPE c LENGTH 1.
          lv_answer = gv_answer.
          result->get_output_configuration( )->set_exporting_parameter( name = 'ANSWER' value = lv_answer ).
        CATCH cx_ftd_parameter_not_found INTO DATA(lx_name).
          cl_abap_unit_assert=>fail( lx_name->get_text( ) ).
      ENDTRY.
    ENDIF.
  ENDMETHOD.

  METHOD change.
    CASE mv_name.
      WHEN 'TR_TADIR_INTERFACE'.
        CHECK value( 'WI_TEST_MODUS' ) = abap_false.
        DATA(lv_object) = CONV trobjtype( value( 'WI_TADIR_OBJECT' ) ).
        DATA(lv_name) = CONV sobj_name( value( 'WI_TADIR_OBJ_NAME' ) ).
        DATA(lv_package) = CONV devclass( value( 'WI_TADIR_DEVCLASS' ) ).
        IF value( 'WI_DELETE_TADIR_ENTRY' ) = abap_true.
          DELETE FROM tadir WHERE pgmid = 'R3TR' AND object = @lv_object AND obj_name = @lv_name.
        ELSEIF lv_package IS NOT INITIAL.
          UPDATE tadir SET devclass = @lv_package WHERE pgmid = 'R3TR' AND object = @lv_object AND obj_name = @lv_name.
        ENDIF.
      WHEN 'RS_DELETE_FROM_WORKING_AREA'.
        DATA(lv_work_name) = value( 'OBJ_NAME' ).
        DELETE FROM dwinactiv WHERE obj_name = @lv_work_name.
      WHEN 'RS_WORKING_OBJECTS_ACTIVATE'.
        DELETE FROM dwinactiv WHERE uname <> 'STAYS'.
      WHEN 'BP_JOB_DELETE'.
        DATA(lv_job) = CONV tbtco-jobname( value( 'JOBNAME' ) ).
        DELETE FROM tbtco WHERE jobname = @lv_job.
      WHEN 'BAL_DB_DELETE'.
        DELETE FROM balhdr WHERE object LIKE 'ZUT%'.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.

CLASS ltc_functions DEFINITION ABSTRACT INHERITING FROM ltc_db FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " base class: also the function modules that change the system, ask the user or lock are doubles
  PROTECTED SECTION.
    METHODS called IMPORTING i_call TYPE csequence.
    "! the source of this program as GitHub would send it
    METHODS own_source RETURNING VALUE(r) TYPE string.
  PRIVATE SECTION.
    CLASS-DATA go_functions TYPE REF TO if_function_test_environment.
    CLASS-METHODS class_setup.
    METHODS setup.
ENDCLASS.

CLASS ltc_functions IMPLEMENTATION.
  METHOD own_source.
    DATA lt_source TYPE string_table.
    DATA(lv_program) = CONV progname( sy-repid ).
    READ REPORT lv_program INTO lt_source.
    r = concat_lines_of( table = lt_source sep = cl_abap_char_utilities=>cr_lf ) && cl_abap_char_utilities=>cr_lf.
  ENDMETHOD.

  METHOD class_setup.
    CHECK go_functions IS NOT BOUND.    " one double per module and session
    DATA(lt_names) = VALUE if_function_test_environment=>tt_function_dependencies(
      ( 'TR_TADIR_INTERFACE' ) ( 'RS_CORR_INSERT' ) ( 'RS_DELETE_FROM_WORKING_AREA' ) ( 'RS_INSERT_INTO_WORKING_AREA' )
      ( 'RS_WORKING_OBJECTS_ACTIVATE' ) ( 'TR_MERGE_REQUESTS' ) ( 'BP_JOB_DELETE' ) ( 'BAL_DB_DELETE' ) ( 'BTFR_DELETE_SINGLE_TEXT' )
      ( 'POPUP_TO_CONFIRM' ) ( 'ENQUEUE_E_TABLE' ) ( 'DEQUEUE_E_TABLE' ) ( 'RS_SET_SELSCREEN_STATUS' )
      ( 'F4IF_INT_TABLE_VALUE_REQUEST' ) ( 'DB_COMMIT' ) ( 'SU2X_MAINTAIN_SINGLE' ) ( 'AUTHORITY_CHECK_TCODE' ) ( 'TR_F4_REQUESTS' ) ).
    " SAP checks the calling program in the real directory
    go_db->disable_double_redirection( ).
    go_functions = cl_function_test_environment=>create( lt_names ).
    go_db->enable_double_redirection( ).
  ENDMETHOD.

  METHOD setup.
    CLEAR: ltd_function=>gt_calls, ltd_function=>gt_failing, ltd_function=>gt_idle.
    ltd_function=>gv_exception = 'OTHERS'.
    ltd_function=>gv_answer = `1`.
    go_functions->clear_doubles( ).
    LOOP AT VALUE string_table( ( `TR_TADIR_INTERFACE` ) ( `RS_CORR_INSERT` ) ( `RS_DELETE_FROM_WORKING_AREA` ) ( `RS_INSERT_INTO_WORKING_AREA` )
      ( `RS_WORKING_OBJECTS_ACTIVATE` ) ( `TR_MERGE_REQUESTS` ) ( `BP_JOB_DELETE` ) ( `BAL_DB_DELETE` ) ( `BTFR_DELETE_SINGLE_TEXT` )
      ( `POPUP_TO_CONFIRM` ) ( `ENQUEUE_E_TABLE` ) ( `DEQUEUE_E_TABLE` ) ( `RS_SET_SELSCREEN_STATUS` )
      ( `F4IF_INT_TABLE_VALUE_REQUEST` ) ( `DB_COMMIT` ) ( `SU2X_MAINTAIN_SINGLE` ) ( `AUTHORITY_CHECK_TCODE` ) ( `TR_F4_REQUESTS` ) ) INTO DATA(lv_name).
      go_functions->get_double( CONV #( lv_name ) )->configure_call( )->ignore_all_parameters( )->then_answer( NEW ltd_function( lv_name ) ).
    ENDLOOP.
  ENDMETHOD.

  METHOD called.
    LOOP AT ltd_function=>gt_calls INTO DATA(lv_call).
      IF lv_call CP i_call.
        RETURN.
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>fail( |{ i_call } not called, but { concat_lines_of( table = ltd_function=>gt_calls sep = `; ` ) }| ).
  ENDMETHOD.

ENDCLASS.

CLASS ltc_steps_db DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " the steps that change the system: tables and function modules are doubles, abapGit is LTD_GIT
  PRIVATE SECTION.
    DATA ms_step TYPE lcl_kit=>ty_issue.
    METHODS setup.
    METHODS step IMPORTING i_category TYPE csequence i_name TYPE csequence DEFAULT c_core i_object TYPE csequence DEFAULT 'DEVC'
                           i_package TYPE csequence DEFAULT c_core i_test TYPE abap_bool DEFAULT abap_false
                 RETURNING VALUE(r) TYPE string.
    METHODS fails IMPORTING i_result TYPE string i_text TYPE csequence.
    METHODS is IMPORTING i_result TYPE string i_text TYPE csequence.
    METHODS inactive IMPORTING i_object TYPE csequence DEFAULT 'PROG' i_name TYPE csequence DEFAULT 'ZUT_REPORT' i_user TYPE csequence DEFAULT 'ONE'.
    METHODS every_step_as_test FOR TESTING.
    METHODS without_go FOR TESTING.
    METHODS done_or_without_step FOR TESTING.
    METHODS unknown_category FOR TESTING.
    METHODS directory_entry FOR TESTING.
    METHODS orphan_with_worklist FOR TESTING.
    METHODS move_to_content_package FOR TESTING.
    METHODS move_to_target FOR TESTING.
    METHODS record_the_object FOR TESTING.
    METHODS deletion_flag FOR TESTING.
    METHODS worklist FOR TESTING.
    METHODS draft_without_directory FOR TESTING.
    METHODS language_dash FOR TESTING.
    METHODS activation FOR TESTING.
    METHODS activation_leaves_one FOR TESTING.
    METHODS activation_is_recorded FOR TESTING.
    METHODS jobs FOR TESTING.
    METHODS jobs_left FOR TESTING.
    METHODS application_logs FOR TESTING.
    METHODS application_logs_left FOR TESTING.
    METHODS merge_request FOR TESTING.
    METHODS merge_with_foreign_objects FOR TESTING.
    METHODS register FOR TESTING.
    METHODS register_fails FOR TESTING.
    METHODS register_mixed_recording FOR TESTING.
    METHODS register_mixed_in_use FOR TESTING.
    METHODS unregister FOR TESTING.
    METHODS pin_and_branch FOR TESTING.
    METHODS exclude_folders FOR TESTING.
    METHODS purge FOR TESTING.
    METHODS purge_leaves_objects FOR TESTING.
    METHODS purge_locked FOR TESTING.
    METHODS purge_keeps_authorizations FOR TESTING.
    METHODS purge_empty_repository FOR TESTING.
    METHODS purge_registration_stays FOR TESTING.
    METHODS delete_the_rest FOR TESTING.
    METHODS ghosts_in_the_directory FOR TESTING.
    METHODS ghosts_need_direct_change FOR TESTING.
    METHODS unused_texts FOR TESTING.
    METHODS packages_left FOR TESTING.
    METHODS packages_deleted FOR TESTING.
    METHODS package_not_loadable FOR TESTING.
    METHODS package_there_already FOR TESTING.
    METHODS worklist_of_deleted_objects FOR TESTING.
    METHODS clicked_step FOR TESTING.
    METHODS click_cancelled FOR TESTING.
    METHODS click_without_step FOR TESTING.
ENDCLASS.

CLASS ltc_steps_db IMPLEMENTATION.
  METHOD setup.
    mo->mr_go = VALUE #( ( sign = 'I' option = 'CP' low = '*' ) ).
    mo->mv_safe = abap_true.
  ENDMETHOD.

  METHOD step.
    ms_step = VALUE #( category = i_category object = i_object obj_name = i_name devclass = i_package action = 'Step' status = lcl_kit=>c_open ).
    mo->fix( EXPORTING i_test = i_test CHANGING cs_issue = ms_step ).
    r = ms_step-result.
  ENDMETHOD.

  METHOD is.
    cl_abap_unit_assert=>assert_char_cp( act = i_result exp = i_text ).
    cl_abap_unit_assert=>assert_equals( act = ms_step-status exp = lcl_kit=>c_done ).
  ENDMETHOD.

  METHOD fails.
    cl_abap_unit_assert=>assert_char_cp( act = i_result exp = i_text ).
    cl_abap_unit_assert=>assert_equals( act = ms_step-status exp = lcl_kit=>c_failed ).
  ENDMETHOD.

  METHOD inactive.
    fill( i_table = 'DWINACTIV' i_rows = |OBJECT={ i_object };OBJ_NAME={ i_name };UNAME={ i_user }| ).
  ENDMETHOD.

  METHOD every_step_as_test.
    " a test run changes nothing: no call of a changing module, no change through abapGit, all rows still there
    p_fac = 'ZUT_FAC'.
    p_target = 'ZOTHER'.
    p_trkorr = c_req.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    object( i_object = 'APLO' i_name = 'ZUT_LOG' ).
    inactive( ).
    fill( i_table = 'BALHDR' i_rows = `LOGNUMBER=1;OBJECT=ZUT_LOG` ).
    request( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    LOOP AT VALUE string_table(
      ( `PKG_MISSING DEVC ZUT_CORE Package exists` ) ( `PKG_ATTR DEVC ZUT_CORE Package API: component*` ) ( `PKG_LANG DEVC ZUT_CORE Package API: language version*` )
      ( `PKG_PARENT DEVC ZUT_DEMO Package API: parent ZUT_CORE*` ) ( `PKG_OBSOLETE DEVC ZUT_CORE Delete 1 package(s) bottom-up` )
      ( `FIORI_AUTH SUSH ZUT_1 Move to ZUT_FAC (created before*` ) ( `REPO_MISSING DEVC ZUT_CORE Register https://github.com/o/core for ZUT_CORE (branch main*` )
      ( `TADIR_DELFLAG PROG ZUT_REPORT Clear the deletion flag*record in UTSK900001` ) ( `REPO_RELEASE DEVC ZUT_CORE Nothing to exclude` )
      ( `RELEASE_OBJ DEVC ZUT_CORE Delete 2 object(s) via abapGit, request UTSK900001` ) ( `REPO_PINNED DEVC ZUT_CORE Release the commit in abapGit*` )
      ( `REPO_BRANCH DEVC ZUT_CORE *main*` ) ( `INACTIVE PROG ZUT_REPORT 1 object(s): record in UTSK900001*` ) ( `UNINST_OBJ DEVC ZUT_CORE abapGit purge of 2 object(s) and their packages*` )
      ( `UNINST_COLLECT CORR UTSK900001 Merge UTSK900001 (1 object(s) of the project)*` ) ( `UNINST_PKG DEVC ZUT_CORE Delete 1 package(s) bottom-up` )
      ( `UNINST_REPO DEVC ZUT_CORE Remove the registration in abapGit*` ) ( `TADIR_STALE PROG ZUT_REPORT TADIR: can be deleted` )
      ( `ORPHAN_TADIR PROG ZUT_REPORT Worklist: 1 entry/entries / TADIR: can be deleted` ) ( `DRAFT_NOTADIR PROG ZUT_REPORT 0 row(s) to delete / Worklist: 1*` )
      ( `NO_PACKAGE PROG ZUT_REPORT Possible: ZOTHER` ) ( `LANG_DASH TABL ZUT_TAB 0 row(s) in DD02L to change` ) ( `LANG_DASH DDLS ZUT_VIEW 0 row(s) in DDDDLSRC to change` )
      ( `WORKLIST PROG ZUT_REPORT Worklist: 1 entry/entries` ) ( `GIT_EXIT CLAS ZCL_X Create class *` ) ( `REPO_INITCLASS CLAS ZCL_UT Would run ZCL_UT*` )
      ( `UNINST_JOB DEVC ZUT_CORE Delete 0 scheduled job(s)*` ) ( `UNINST_APPLOG DEVC ZUT_CORE Delete 1 application log(s) of ZUT_LOG*` )
      ( `UNINST_LP DEVC ZUT_CORE Delete *` ) ( `TO_WORKLIST PROG ZUT_REPORT Will be added to the worklist` ) ) INTO DATA(lv_case).
      SPLIT lv_case AT ` ` INTO DATA(lv_category) DATA(lv_object) DATA(lv_name) DATA(lv_text).
      DATA(lv_result) = step( i_category = lv_category i_object = lv_object i_name = lv_name i_test = abap_true ).
      cl_abap_unit_assert=>assert_char_cp( act = lv_result exp = lv_text msg = lv_category quit = if_abap_unit_constant=>quit-no ).
      cl_abap_unit_assert=>assert_equals( act = ms_step-status exp = lcl_kit=>c_tested msg = lv_category quit = if_abap_unit_constant=>quit-no ).
    ENDLOOP.
    LOOP AT ltd_function=>gt_calls INTO DATA(lv_call) WHERE table_line NP 'TADIR test *'.
      cl_abap_unit_assert=>assert_char_cp( act = lv_call exp = `TADIR PROG ZUT_REPORT` msg = `call without test mode` ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
    cl_abap_unit_assert=>assert_true( mo->tadir_exists( i_object = 'PROG' i_name = 'ZUT_REPORT' ) ).
  ENDMETHOD.

  METHOD without_go.
    CLEAR: mo->mr_go, mo->mv_safe.
    cl_abap_unit_assert=>assert_char_cp( act = step( i_category = 'UNINST_OBJ' ) exp = `GO NEEDED: critical*S_GO UNINST_OBJ` ).
    cl_abap_unit_assert=>assert_char_cp( act = step( i_category = 'REPO_PULL' ) exp = `NOT SELECTED: *` ).
    cl_abap_unit_assert=>assert_equals( act = ms_step-status exp = lcl_kit=>c_open ).
    " objects of a branch the run itself switched to were in no test run
    mo->mr_go = VALUE #( ( sign = 'I' option = 'CP' low = '*' ) ).
    mo->mt_switched = VALUE #( ( CONV string( c_core ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = step( i_category = 'REPO_TAKEOVER' ) exp = `GO NEEDED: this run switched the branch*` ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
  ENDMETHOD.

  METHOD done_or_without_step.
    DATA(ls_done) = VALUE lcl_kit=>ty_issue( category = 'UNINST_REPO' obj_name = c_core action = 'Step' status = lcl_kit=>c_done ).
    mo->fix( EXPORTING i_test = abap_false CHANGING cs_issue = ls_done ).
    DATA(ls_hint) = VALUE lcl_kit=>ty_issue( category = 'UNINST_REPO' obj_name = c_core ).
    mo->fix( EXPORTING i_test = abap_false CHANGING cs_issue = ls_hint ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
    cl_abap_unit_assert=>assert_initial( |{ ls_done-result }{ ls_hint-result }| ).
  ENDMETHOD.

  METHOD unknown_category.
    fails( i_result = step( i_category = 'NOBODY' ) i_text = `ERROR: no repair implemented for category NOBODY` ).
    " how long each step took is kept for the list
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_durations ) exp = 1 ).
    step( i_category = 'NOBODY' ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_durations ) exp = 1 ).
  ENDMETHOD.

  METHOD directory_entry.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    is( i_result = step( i_category = 'TADIR_STALE' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `TADIR deleted` ).
    cl_abap_unit_assert=>assert_false( mo->tadir_exists( i_object = 'PROG' i_name = 'ZUT_REPORT' ) ).
    is( i_result = step( i_category = 'TADIR_STALE' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `TADIR: no entry` ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT_2' ).
    ltd_function=>gt_failing = VALUE #( ( `TR_TADIR_INTERFACE` ) ).
    fails( i_result = step( i_category = 'TADIR_STALE' i_object = 'PROG' i_name = 'ZUT_REPORT_2' ) i_text = `ERROR TADIR: *` ).
  ENDMETHOD.

  METHOD orphan_with_worklist.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    inactive( ).
    is( i_result = step( i_category = 'ORPHAN_TADIR' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `Worklist cleaned up / TADIR deleted` ).
    called( 'RS_DELETE_FROM_WORKING_AREA' ).
  ENDMETHOD.

  METHOD move_to_content_package.
    p_fac = 'ZUT_FAC'.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_FAC' parentcl = c_root ) ) ).
    object( i_object = 'SUSH' i_name = 'ZUT_1' ).
    is( i_result = step( i_category = 'FIORI_AUTH' i_object = 'SUSH' i_name = 'ZUT_1' ) i_text = `Moved: ZUT_FAC / not recorded (no request P_TRKORR)` ).
    SELECT SINGLE devclass FROM tadir WHERE pgmid = 'R3TR' AND object = 'SUSH' AND obj_name = 'ZUT_1' INTO @DATA(lv_package).
    cl_abap_unit_assert=>assert_equals( act = lv_package exp = 'ZUT_FAC' ).
    ltd_function=>gt_failing = VALUE #( ( `TR_TADIR_INTERFACE` ) ).
    fails( i_result = step( i_category = 'FIORI_AUTH' i_object = 'SUSH' i_name = 'ZUT_1' ) i_text = `ERROR: *` ).
  ENDMETHOD.

  METHOD move_to_target.
    CLEAR p_target.
    fails( i_result = step( i_category = 'NO_PACKAGE' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `ERROR: target package P_TARGET missing` ).
    p_target = c_demo.
    is( i_result = step( i_category = 'NO_PACKAGE' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `Moved: ZUT_DEMO` ).
    ltd_function=>gt_failing = VALUE #( ( `TR_TADIR_INTERFACE` ) ).
    fails( i_result = step( i_category = 'NO_PACKAGE' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `ERROR: *` ).
  ENDMETHOD.

  METHOD record_the_object.
    p_trkorr = c_req.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    cl_abap_unit_assert=>assert_equals( act = mo->record_object( i_object = 'PROG' i_name = 'ZUT_REPORT' ) exp = `not recorded (local package)` ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_REC' parentcl = c_root korrflag = abap_true ) ) ).
    object( i_object = 'PROG' i_name = 'ZUT_REC_1' i_package = 'ZUT_REC' ).
    cl_abap_unit_assert=>assert_equals( act = mo->record_object( i_object = 'PROG' i_name = 'ZUT_REC_1' ) exp = |recorded in { c_req }| ).
    called( |record PROG ZUT_REC_1 { c_req }| ).
    ltd_function=>gt_failing = VALUE #( ( `RS_CORR_INSERT` ) ).
    cl_abap_unit_assert=>assert_char_cp( act = mo->record_object( i_object = 'PROG' i_name = 'ZUT_REC_1' ) exp = `ERROR record: *` ).
  ENDMETHOD.

  METHOD deletion_flag.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_deleted = abap_true ).
    is( i_result = step( i_category = 'TADIR_DELFLAG' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `Deletion flag cleared / not recorded*` ).
    SELECT SINGLE delflag FROM tadir WHERE pgmid = 'R3TR' AND object = 'PROG' AND obj_name = 'ZUT_REPORT' INTO @DATA(lv_flag).
    cl_abap_unit_assert=>assert_initial( lv_flag ).
  ENDMETHOD.

  METHOD worklist.
    is( i_result = step( i_category = 'WORKLIST' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `Worklist: no entry` ).
    is( i_result = step( i_category = 'TO_WORKLIST' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `Added to the worklist - activate now` ).
    inactive( ).
    ltd_function=>gt_failing = VALUE #( ( `RS_DELETE_FROM_WORKING_AREA` ) ( `RS_INSERT_INTO_WORKING_AREA` ) ).
    fails( i_result = step( i_category = 'WORKLIST' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `ERROR worklist: 1` ).
    fails( i_result = step( i_category = 'SRVB_NO_G4BA' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `ERROR: *` ).
  ENDMETHOD.

  METHOD draft_without_directory.
    " only tables of the object type that this release has, only rows of this object; all of them are doubles here
    fill( i_table = 'OBJSL' i_rows = `OBJECTNAME=TABL;OBJECTTYPE=L;TOBJECT=TABU;TOBJ_NAME=DD02L|OBJECTNAME=TABL;OBJECTTYPE=L;TRWCOUNT=2;TOBJECT=TABU;TOBJ_NAME=ZGONE_TABLE` ).
    fill( i_table = 'DD02L' i_rows = `TABNAME=ZUT_TAB;AS4LOCAL=N|TABNAME=ZUT_OTHER;AS4LOCAL=N` ).
    cl_abap_unit_assert=>assert_char_cp( act = step( i_category = 'DRAFT_NOTADIR' i_object = 'TABL' i_name = 'ZUT_TAB' i_test = abap_true ) exp = `1 row(s) to delete (DD02L 1)*` ).
    is( i_result = step( i_category = 'DRAFT_NOTADIR' i_object = 'TABL' i_name = 'ZUT_TAB' ) i_text = `1 row(s) deleted (DD02L 1) / Worklist: no entry` ).
    SELECT tabname FROM dd02l INTO TABLE @DATA(lt_left).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_left ) exp = 1 ).
    is( i_result = step( i_category = 'G4BA_NOHASH' i_object = 'TABL' i_name = 'ZUT_TAB' ) i_text = `0 row(s) deleted*TADIR: no entry` ).
  ENDMETHOD.

  METHOD language_dash.
    fill( i_table = 'DD02L' i_rows = `TABNAME=ZUT_TAB;AS4LOCAL=A;ABAP_LANGUAGE_VERSION=-` ).
    fill( i_table = 'DDDDLSRC' i_rows = `DDLNAME=ZUT_VIEW;AS4LOCAL=A;ABAP_LANGUAGE_VERSION=-` ).
    is( i_result = step( i_category = 'LANG_DASH' i_object = 'TABL' i_name = 'ZUT_TAB' ) i_text = `1 row(s) in DD02L changed*` ).
    is( i_result = step( i_category = 'LANG_DASH' i_object = 'DDLS' i_name = 'ZUT_VIEW' ) i_text = `1 row(s) in DDDDLSRC changed*` ).
    is( i_result = step( i_category = 'LANG_DASH' i_object = 'TABL' i_name = 'ZUT_TAB' ) i_text = `0 row(s) in DD02L changed*` ).
    fails( i_result = step( i_category = 'LANG_DASH' i_object = 'PROG' i_name = 'ZUT_REPORT' ) i_text = `ERROR: object type PROG has no language version table` ).
  ENDMETHOD.

  METHOD activation.
    is( i_result = step( i_category = 'INACTIVE' ) i_text = `Nothing inactive any more*` ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    inactive( ).
    is( i_result = step( i_category = 'INACTIVE' ) i_text = `1 -> 0 inactive after 1 pass(es)` ).
  ENDMETHOD.

  METHOD activation_leaves_one.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    object( i_object = 'PROG' i_name = 'ZUT_STAYS' ).
    inactive( ).
    inactive( i_name = 'ZUT_STAYS' i_user = 'STAYS' ).
    fails( i_result = step( i_category = 'INACTIVE' ) i_text = `2 -> 1 inactive after 2 pass(es) - ERROR: still inactive: PROG ZUT_STAYS of STAYS - correct*` ).
  ENDMETHOD.

  METHOD activation_is_recorded.
    p_trkorr = c_req.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_REC' parentcl = c_core korrflag = abap_true ) ) ).
    object( i_object = 'PROG' i_name = 'ZUT_REC_1' i_package = 'ZUT_REC' ).
    object( i_object = 'PROG' i_name = 'ZUT_REC_2' i_package = 'ZUT_REC' ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    " the second one is in an open request already
    request( i_object = 'PROG' i_name = 'ZUT_REC_2' ).
    inactive( ).
    inactive( i_name = 'ZUT_REC_1' ).
    inactive( i_name = 'ZUT_REC_2' ).
    is( i_result = step( i_category = 'INACTIVE' ) i_text = |1 object(s) recorded in { c_req }; 3 -> 0 inactive*| ).
    called( |record PROG ZUT_REC_1 { c_req }| ).
  ENDMETHOD.

  METHOD jobs.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=J1;JOBCOUNT=1;STATUS=S|JOBNAME=J2;JOBCOUNT=2;STATUS=R` ).
    fill( i_table = 'TBTCP' i_rows = `JOBNAME=J1;JOBCOUNT=1;STEPCOUNT=1;PROGNAME=ZUT_REPORT|JOBNAME=J2;JOBCOUNT=2;STEPCOUNT=1;PROGNAME=ZUT_REPORT` ).
    is( i_result = step( i_category = 'UNINST_JOB' ) i_text = `Deleted 1 scheduled job(s)` ).
    " a running job is never deleted
    SELECT SINGLE jobname FROM tbtco INTO @DATA(lv_left).
    cl_abap_unit_assert=>assert_equals( act = lv_left exp = 'J2' ).
  ENDMETHOD.

  METHOD jobs_left.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=J1;JOBCOUNT=1;STATUS=S` ).
    fill( i_table = 'TBTCP' i_rows = `JOBNAME=J1;JOBCOUNT=1;STEPCOUNT=1;PROGNAME=ZUT_REPORT` ).
    ltd_function=>gt_failing = VALUE #( ( `BP_JOB_DELETE` ) ).
    fails( i_result = step( i_category = 'UNINST_JOB' ) i_text = `ERROR: 1 scheduled job(s) left / J1: BP_JOB_DELETE failed` ).
  ENDMETHOD.

  METHOD application_logs.
    is( i_result = step( i_category = 'UNINST_APPLOG' ) i_text = `No log objects` ).
    object( i_object = 'APLO' i_name = 'ZUT_LOG' ).
    fill( i_table = 'BALHDR' i_rows = `LOGNUMBER=1;OBJECT=ZUT_LOG|LOGNUMBER=2;OBJECT=ZUT_LOG|LOGNUMBER=3;OBJECT=ZOTHER` ).
    is( i_result = step( i_category = 'UNINST_APPLOG' ) i_text = `Deleted 2 application log(s)*` ).
    SELECT COUNT(*) FROM balhdr INTO @DATA(lv_left).
    cl_abap_unit_assert=>assert_equals( act = lv_left exp = 1 ).
  ENDMETHOD.

  METHOD application_logs_left.
    object( i_object = 'APLO' i_name = 'ZUT_LOG' ).
    fill( i_table = 'BALHDR' i_rows = `LOGNUMBER=1;OBJECT=ZUT_LOG` ).
    " no progress: the loop ends
    ltd_function=>gt_idle = VALUE #( ( `BAL_DB_DELETE` ) ).
    fails( i_result = step( i_category = 'UNINST_APPLOG' ) i_text = `ERROR: 1 of 1 application log(s) left*` ).
  ENDMETHOD.

  METHOD merge_request.
    p_trkorr = 'UTSK900009'.
    is( i_result = step( i_category = 'UNINST_COLLECT' i_object = 'CORR' i_name = c_req ) i_text = `Request * no longer exists` ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    request( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    put( VALUE tt_e071( ( trkorr = c_req as4pos = 2 pgmid = 'LIMU' object = 'REPS' obj_name = 'ZUT_REPORT' ) ) ).
    is( i_result = step( i_category = 'UNINST_COLLECT' i_object = 'CORR' i_name = c_req ) i_text = |{ c_req } merged into UTSK900009 (1 object(s))| ).
    called( `TR_MERGE_REQUESTS` ).
    ltd_function=>gt_failing = VALUE #( ( `TR_MERGE_REQUESTS` ) ).
    fails( i_result = step( i_category = 'UNINST_COLLECT' i_object = 'CORR' i_name = c_req ) i_text = `ERROR merge: *` ).
  ENDMETHOD.

  METHOD merge_with_foreign_objects.
    p_trkorr = 'UTSK900009'.
    object( i_object = 'PROG' i_name = 'ZOTHER_REPORT' i_package = 'ZOTHER' ).
    request( i_object = 'PROG' i_name = 'ZOTHER_REPORT' ).
    put( VALUE tt_e071( ( trkorr = c_req as4pos = 2 pgmid = 'CORR' object = 'MERG' obj_name = 'X' ) ) ).
    fails( i_result = step( i_category = 'UNINST_COLLECT' i_object = 'CORR' i_name = c_req ) i_text = `ERROR: * also holds 2 object(s) outside the project*` ).
    cl_abap_unit_assert=>assert_initial( ltd_function=>gt_calls ).
  ENDMETHOD.

  METHOD register.
    mo_git->mt_repos = VALUE #( ).
    is( i_result = step( i_category = 'REPO_MISSING' ) i_text = `Registered in abapGit*` ).
    cl_abap_unit_assert=>assert_equals( act = mo_git->mt_calls exp = VALUE string_table( ( `register ZUT_CORE https://github.com/o/core main` ) ) ).
    fails( i_result = step( i_category = 'REPO_MISSING' i_name = 'ZGONE' ) i_text = `ERROR: package ZGONE missing - see PKG_MISSING*` ).
    fails( i_result = step( i_category = 'REPO_MISSING' i_name = c_root ) i_text = `ERROR: not in the repository catalog` ).
  ENDMETHOD.

  METHOD register_fails.
    mo_git->mt_repos = VALUE #( ).
    mo_git->mv_step_error = `no connection`.
    fails( i_result = step( i_category = 'REPO_MISSING' ) i_text = `ERROR: *no connection*` ).
    CLEAR mo->mv_pool.
    mo->mv_pool_error = `no pool`.
    fails( i_result = step( i_category = 'REPO_MISSING' ) i_text = `ERROR: no pool` ).
  ENDMETHOD.

  METHOD register_mixed_recording.
    " abapGit refuses a tree with and without recording; the empty recording package is deleted once, then it says no again
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_1' parentcl = c_core korrflag = abap_true ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = step( i_category = 'REPO_MISSING' i_test = abap_true ) exp = `Mixed change recording - *: ZUT_CORE_1. Register *` ).
    mo_git->mv_step_error = `Mix of transportable and local packages`.
    fails( i_result = step( i_category = 'REPO_MISSING' ) i_text = `ERROR: *ixed change recording*` ).
    fails( i_result = step( i_category = 'REPO_MISSING' ) i_text = `ERROR: *Mixed change recording: deleting already tried in this run*` ).
  ENDMETHOD.

  METHOD register_mixed_in_use.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_1' parentcl = c_core korrflag = abap_true ) ) ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_package = 'ZUT_CORE_1' ).
    mo_git->mv_step_error = `Mix of transportable and local packages`.
    fails( i_result = step( i_category = 'REPO_MISSING' ) i_text = `ERROR: *ZUT_CORE_1*` ).
    LOOP AT mo_git->mt_calls INTO DATA(lv_call) WHERE table_line CP 'delete *'.
      cl_abap_unit_assert=>fail( lv_call ).
    ENDLOOP.
  ENDMETHOD.

  METHOD unregister.
    is( i_result = step( i_category = 'UNINST_REPO' ) i_text = `Unregistered in abapGit` ).
    mo_git->mv_stays = abap_true.
    fails( i_result = step( i_category = 'UNINST_REPO' i_name = c_demo ) i_text = `ERROR: still registered in abapGit` ).
    mo_git->mv_step_error = `locked`.
    fails( i_result = step( i_category = 'UNINST_REPO' i_name = c_demo ) i_text = `ERROR: locked` ).
  ENDMETHOD.

  METHOD pin_and_branch.
    is( i_result = step( i_category = 'REPO_PINNED' ) i_text = `Follows its branch again` ).
    is( i_result = step( i_category = 'REPO_BRANCH' ) i_text = `Switched to branch main` ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_switched exp = VALUE string_table( ( CONV string( c_core ) ) ) ).
    fails( i_result = step( i_category = 'REPO_BRANCH' i_name = c_root ) i_text = `ERROR: not in the repository catalog` ).
    CLEAR mo->mv_pool.
    mo->mv_pool_error = `no pool`.
    fails( i_result = step( i_category = 'REPO_PINNED' ) i_text = `ERROR: no pool` ).
    fails( i_result = step( i_category = 'REPO_BRANCH' ) i_text = `ERROR: no pool` ).
    fails( i_result = step( i_category = 'PKG_RECORD' ) i_text = `ERROR: no pool` ).
  ENDMETHOD.

  METHOD exclude_folders.
    new_kit( replace( val = json( ) sub = `"packages":[]` with =
      `"packages":[{"name":"ZUT_CORE_X","parent":"ZUT_CORE","languageVersion":"abapCloud","stacks":["2025"]}]` ) ).
    mo->mr_go = VALUE #( ( sign = 'I' option = 'CP' low = '*' ) ).
    mo->mv_safe = abap_true.
    mo_git->mt_folders = VALUE #( ( `/src/x/` ) ).
    is( i_result = step( i_category = 'REPO_RELEASE' ) i_text = `Excluded before the first pull: /src/x/` ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_X' parentcl = c_core ) ) ).
    mo_git->mt_missing = VALUE #( ( `/src/x/` ) ).
    is( i_result = step( i_category = 'REPO_RELEASE' ) i_text = `Excluded /src/x/ / *` ).
    CLEAR mo->mv_pool.
    mo->mv_pool_error = `no pool`.
    fails( i_result = step( i_category = 'REPO_RELEASE' ) i_text = `ERROR: no pool` ).
  ENDMETHOD.

  METHOD purge.
    " the double of abapGit deletes nothing: the objects are ghosts without definition and leave the directory
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    inactive( ).
    is( i_result = step( i_category = 'UNINST_OBJ' ) i_text = `1 object(s) deleted (abapGit purge)*` ).
    cl_abap_unit_assert=>assert_equals( act = mo_git->mt_calls exp = VALUE string_table( ( |purge { c_core }| ) ) ).
  ENDMETHOD.

  METHOD purge_leaves_objects.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    mo_git->mt_messages = VALUE #( ( `E no authorization` ) ).
    mo_git->mv_step_error = `dump`.
    fails( i_result = step( i_category = 'UNINST_OBJ' ) i_text = `ERROR: 1 of 1 object(s) left: PROG ZUT_REPORT, dump; ERROR: 1 object(s) left, dump (see PULL_LOG)` ).
    says( i_category = 'UNINST_LOG' i_text = `*no authorization*` ).
  ENDMETHOD.

  METHOD purge_locked.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    request( ).
    fill( i_table = 'TLOCK' i_rows = |OBJECT=PROG;LOKEY=ZUT_REPORT;HIKEY=ZUT_REPORT;TRKORR={ c_req }| ).
    fails( i_result = step( i_category = 'UNINST_OBJ' ) i_text = `ERROR: nothing deleted - 1 object(s) locked in open request*` ).
  ENDMETHOD.

  METHOD purge_keeps_authorizations.
    object( i_object = 'SUSO' i_name = 'ZUT_OBJ' ).
    fill( i_table = 'TOBJ' i_rows = `OBJCT=ZUT_OBJ` ).
    fill( i_table = 'AGR_1251' i_rows = `AGR_NAME=ZOTHER_ROLE;COUNTER=1;OBJECT=ZUT_OBJ` ).
    cl_abap_unit_assert=>assert_equals( act = step( i_category = 'UNINST_OBJ' ) exp = `0 object(s) deleted, 1 authorization object(s) kept for roles (UNINST_AUTH)` ).
  ENDMETHOD.

  METHOD purge_empty_repository.
    mo_git->mv_stays = abap_true.
    fails( i_result = step( i_category = 'UNINST_OBJ' ) i_text = `ERROR: the purge left 1 package(s) and the abapGit registration (see UNINST_LOG)` ).
    mo_git->mv_stays = abap_false.
    DELETE FROM tdevc WHERE devclass = @c_core.
    is( i_result = step( i_category = 'UNINST_OBJ' ) i_text = `No objects left; packages and abapGit registration removed (abapGit purge)` ).
  ENDMETHOD.

  METHOD purge_registration_stays.
    " the directory entry of a deleted package goes, unless an open request still holds it
    DELETE FROM tdevc WHERE devclass = @c_demo.
    mo->remove_flagged_tadir( VALUE #( ( sign = 'I' option = 'EQ' low = c_core ) ) ).
    cl_abap_unit_assert=>assert_initial( ltd_function=>gt_calls ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_deleted = abap_true ).
    ltd_function=>gt_idle = VALUE #( ( `TR_TADIR_INTERFACE` ) ).
    cl_abap_unit_assert=>assert_equals( act = mo->remove_flagged_tadir( VALUE #( ( sign = 'I' option = 'EQ' low = c_core ) ) ) exp = 0 ).
    mo->mv_critical = abap_true.
    cl_abap_unit_assert=>assert_equals( act = mo->remove_flagged_tadir( VALUE #( ( sign = 'I' option = 'EQ' low = c_core ) ) ) exp = 1 ).
  ENDMETHOD.

  METHOD delete_the_rest.
    is( i_result = step( i_category = 'RELEASE_OBJ' ) i_text = `Nothing to delete` ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    is( i_result = step( i_category = 'RELEASE_OBJ' ) i_text = `All objects deleted in 1 pass(es), deletion recorded in -, 1 left-over directory entr(y/ies) removed` ).
    called( `TADIR delete PROG ZUT_REPORT` ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT_2' ).
    CLEAR mo->mv_pool.
    mo->mv_pool_error = `no pool`.
    fails( i_result = step( i_category = 'RELEASE_OBJ' ) i_text = `ERROR: no pool` ).
  ENDMETHOD.

  METHOD ghosts_in_the_directory.
    " a released API of an object that is gone; the one of a living object stays
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    object( i_object = 'APIS' i_name = 'ZUT_REPORT                    PROG' ).
    object( i_object = 'APIS' i_name = 'ZUT_GONE                      PROG' ).
    cl_abap_unit_assert=>assert_equals( act = mo->remove_ghosts( c_core ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->release_content( c_core ) ) exp = 2 ).
  ENDMETHOD.

  METHOD ghosts_need_direct_change.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    object( i_object = 'APIS' i_name = 'ZUT_GONE                      PROG' ).
    ltd_function=>gt_idle = VALUE #( ( `TR_TADIR_INTERFACE` ) ).
    " without the go of a critical step SAP's tables stay untouched
    cl_abap_unit_assert=>assert_equals( act = mo->remove_ghosts( c_core ) exp = 0 ).
    mo->mv_critical = abap_true.
    cl_abap_unit_assert=>assert_equals( act = mo->remove_ghosts( c_core ) exp = 2 ).
    cl_abap_unit_assert=>assert_initial( mo->release_content( c_core ) ).
  ENDMETHOD.

  METHOD unused_texts.
    fill( i_table = 'SOTR_HEAD' i_rows = |CONCEPT=0000000000000000000000000000000A;PAKET={ c_core };CREA_LAN=E\|CONCEPT=0000000000000000000000000000000B;PAKET={ c_core };CREA_LAN=E| ).
    fill( i_table = 'SOTR_USE' i_rows = `CONCEPT=0000000000000000000000000000000A;PGMID=R3TR;OBJECT=WAPA;OBJ_NAME=X` ).
    fill( i_table = 'SOTR_HEADU' i_rows = |CONCEPT=0000000000000000000000000000000C;PAKET={ c_core };CREA_LAN=E| ).
    mo->delete_unused_otr( i_package = c_core i_long = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = lines( ltd_function=>gt_calls ) exp = 1 ).
    ltd_function=>gt_failing = VALUE #( ( `BTFR_DELETE_SINGLE_TEXT` ) ).
    mo->delete_unused_otr( i_package = c_core i_long = abap_true ).
    says( i_category = 'PULL_LOG' i_text = `OTR concept *C (package ZUT_CORE) not deleted*` ).
  ENDMETHOD.

  METHOD packages_left.
    mo_git->mt_messages = VALUE #( ( `E package not empty` ) ).
    mo_git->mv_step_error = `dump`.
    fails( i_result = step( i_category = 'UNINST_PKG' ) i_text = `ERROR: 1 of 1 package(s) left, dump` ).
    says( i_category = 'UNINST_LOG' i_text = `E package not empty` ).
    cl_abap_unit_assert=>assert_equals( act = mo_git->mt_calls exp = VALUE string_table( ( `delete DEVC|ZUT_CORE|ZUT_CORE` ) ) ).
  ENDMETHOD.

  METHOD packages_deleted.
    object( i_object = 'DEVC' i_name = c_core ).
    DELETE FROM tdevc WHERE devclass = @c_core.
    is( i_result = step( i_category = 'UNINST_PKG' ) i_text = `1 package(s) deleted` ).
    called( `TADIR delete DEVC ZUT_CORE` ).
  ENDMETHOD.

  METHOD package_not_loadable.
    mo_out->mv_load_error = `unknown`.
    " no such package: SAP's package interface ends at the first call
    fails( i_result = step( i_category = 'PKG_ATTR' i_name = 'ZUT_GONE' ) i_text = `ERROR load: *` ).
    fails( i_result = step( i_category = 'PKG_LANG' i_name = 'ZUT_GONE' ) i_text = `ERROR load: *` ).
    fails( i_result = step( i_category = 'PKG_PARENT' i_name = 'ZUT_GONE' ) i_text = `ERROR load: *` ).
    fails( i_result = step( i_category = 'PKG_PARENT' i_package = 'ZUT_GONE' ) i_text = `ERROR: parent ZUT_GONE does not exist` ).
    fails( i_result = step( i_category = 'PKG_TEXT' i_name = 'ZUT_GONE' ) i_text = `ERROR: no short text in package.devc.xml*` ).
    mo->mt_repo_texts = VALUE #( ( devclass = 'ZUT_GONE' ctext = 'Text' ) ).
    fails( i_result = step( i_category = 'PKG_TEXT' i_name = 'ZUT_GONE' ) i_text = `ERROR load: *` ).
    fails( i_result = step( i_category = 'PKG_RECORD' i_name = 'ZUT_GONE' ) i_text = `ERROR: parent of ZUT_GONE not found*` ).
  ENDMETHOD.

  METHOD package_there_already.
    is( i_result = step( i_category = 'PKG_MISSING' ) i_text = `Package exists` ).
    fails( i_result = step( i_category = 'PKG_MISSING' i_name = 'ZUT_GONE' ) i_text = `ERROR: not part of the standard structure` ).
    mo->mt_pkg_created = VALUE #( ( c_core ) ).
    is( i_result = step( i_category = 'PKG_MISSING' ) i_text = `Created in this run*` ).
    p_all = 'ZGONE'.
    DELETE FROM tdevc WHERE devclass = @c_core.
    fails( i_result = step( i_category = 'PKG_MISSING' ) i_text = `ERROR: root package ZGONE does not exist*` ).
  ENDMETHOD.

  METHOD worklist_of_deleted_objects.
    object( i_object = 'PROG' i_name = 'ZUT_ALIVE' ).
    inactive( i_name = 'ZUT_ALIVE' ).
    inactive( i_object = 'REPS' i_name = 'ZUT_ALIVE' ).
    inactive( i_name = 'ZUT_GONE' ).
    inactive( i_object = 'REPS' i_name = 'ZUT_GONE' ).
    cl_abap_unit_assert=>assert_equals( act = mo->clean_worklist( VALUE #( ( object = 'PROG' obj_name = 'ZUT_ALIVE' ) ( object = 'REPS' obj_name = 'ZUT_ALIVE' )
      ( object = 'REPS' obj_name = 'ZUT_GONE' ) ( object = 'PROG' obj_name = 'ZUT_NEVER' ) ) ) exp = 1 ).
  ENDMETHOD.

  METHOD clicked_step.
    p_test = abap_true.
    mo->mt_issues = VALUE #( ( category = 'UNINST_REPO' obj_name = c_core action = 'Unregister in abapGit' status = lcl_kit=>c_open ) ).
    mo->mt_rows = VALUE #( ( category = 'UNINST_REPO' obj_name = c_core click = 'Run' line_no = 1 ) ).
    CLEAR: mo->mr_go, mo->mv_safe.
    ltd_function=>gv_answer = `2`.
    mo->run_step( 1 ).
    cl_abap_unit_assert=>assert_equals( act = mo->mt_issues[ 1 ]-status exp = lcl_kit=>c_open ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
  ENDMETHOD.

  METHOD click_cancelled.
    " popup not possible: nothing happens
    mo->mt_issues = VALUE #( ( category = 'UNINST_REPO' obj_name = c_core action = 'Unregister in abapGit' status = lcl_kit=>c_open ) ).
    mo->mt_rows = VALUE #( ( category = 'UNINST_REPO' obj_name = c_core click = 'Run' line_no = 1 ) ).
    ltd_function=>gt_failing = VALUE #( ( `POPUP_TO_CONFIRM` ) ).
    mo->run_step( 1 ).
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
    called( `POPUP_TO_CONFIRM` ).
  ENDMETHOD.

  METHOD click_without_step.
    mo->mt_issues = VALUE #( ( category = 'UNINST_REPO' obj_name = c_core action = 'Unregister in abapGit' status = lcl_kit=>c_done ) ).
    mo->mt_rows = VALUE #( ( category = 'UNINST_REPO' obj_name = c_core ) ( category = 'UNINST_REPO' obj_name = c_core click = 'Run' line_no = 1 ) ).
    mo->run_step( 1 ).
    mo->run_step( 2 ).
    mo->run_step( 3 ).
    cl_abap_unit_assert=>assert_initial( ltd_function=>gt_calls ).
  ENDMETHOD.
ENDCLASS.
