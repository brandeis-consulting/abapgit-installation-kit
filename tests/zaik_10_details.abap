CLASS ltx_details DEFINITION INHERITING FROM cx_static_check FINAL FOR TESTING.
  " an exception with more messages, like the ones of the gateway
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_message,
             plaintext TYPE string,
           END OF ty_message.
    DATA mt_additional_messages TYPE STANDARD TABLE OF ty_message WITH EMPTY KEY.
ENDCLASS.

CLASS ltx_details IMPLEMENTATION.
ENDCLASS.


CLASS ltc_details DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " single findings and texts that no run over the small project reaches
  PRIVATE SECTION.
    METHODS setup.
    METHODS teardown.
    METHODS field IMPORTING i_name TYPE csequence i_group TYPE csequence OPTIONAL i_ready TYPE abap_bool DEFAULT abap_true
                            i_cust_rec TYPE abap_bool OPTIONAL
                  RETURNING VALUE(r) TYPE string.
    METHODS init_class IMPORTING it_issues TYPE lcl_kit=>tt_issue OPTIONAL i_foreign TYPE abap_bool OPTIONAL
                                 i_complete TYPE abap_bool DEFAULT abap_true i_own TYPE abap_bool DEFAULT abap_true
                                 i_runnable TYPE abap_bool DEFAULT abap_true
                       RETURNING VALUE(r) TYPE string.
    METHODS recording_package.
    METHODS stacks RETURNING VALUE(r) TYPE string.
    METHODS columns IMPORTING i_docked TYPE abap_bool RETURNING VALUE(ro) TYPE REF TO cl_salv_columns_table.
    METHODS inactive IMPORTING i_object TYPE csequence i_name TYPE csequence.
    METHODS columns_of_the_list FOR TESTING.
    METHODS columns_of_an_old_run FOR TESTING.
    METHODS columns_of_the_projects FOR TESTING.
    METHODS fields_before_load FOR TESTING.
    METHODS fields_of_repositories FOR TESTING.
    METHODS fields_of_the_options FOR TESTING.
    METHODS fields_not_uninstallable FOR TESTING.
    METHODS fields_of_an_outdated_kit FOR TESTING.
    METHODS init_class_waits_for FOR TESTING.
    METHODS stale_worklist FOR TESTING.
    METHODS inactive_dictionary_object FOR TESTING.
    METHODS inactive_elsewhere FOR TESTING.
    METHODS inactive_bsp_page FOR TESTING.
    METHODS objects_of_another_release FOR TESTING.
    METHODS held_draft_is_not_activated FOR TESTING.
    METHODS requests_of_a_run FOR TESTING.
    METHODS requests_of_the_roles FOR TESTING.
    METHODS other_job_catalog_keeps_role FOR TESTING.
    METHODS exception_with_more_messages FOR TESTING.
    METHODS summary_of_the_messages FOR TESTING.
    METHODS part_of_an_object_is_recorded FOR TESTING.
    METHODS blocked_by_another_product FOR TESTING.
    METHODS language_by_the_run FOR TESTING.
    METHODS local_root_with_request FOR TESTING.
    METHODS root_in_the_descriptor FOR TESTING.
    METHODS done_steps_in_words FOR TESTING.
    METHODS steps_of_the_deployer_as_test FOR TESTING.
    METHODS rows_with_different_findings FOR TESTING.
ENDCLASS.

CLASS ltc_details IMPLEMENTATION.
  METHOD setup.
    CLEAR: p_gitdst, p_parent, p_safe, p_full, s_repo, s_repo[], p_r1, p_r2, gv_kit_state, gv_desc_url.
    p_nodisp = abap_true.
    gv_load = abap_true.
  ENDMETHOD.

  METHOD teardown.
    CLEAR: p_nodisp, p_uninst, p_gitdst, gv_kit_state, gv_load, gv_desc_url.
    p_inst = abap_true.
    p_lpdev = abap_true.
    p_test = abap_true.
  ENDMETHOD.

  METHOD field.
    DATA(ls_field) = VALUE screen( name = i_name group1 = i_group input = 1 active = 1 ).
    lcl_kit=>field_state( EXPORTING i_ready = i_ready i_cust_rec = i_cust_rec CHANGING cs = ls_field ).
    lcl_kit=>field_state_kit( CHANGING cs = ls_field ).
    r = COND #( WHEN ls_field-active = 0 THEN `hidden` WHEN ls_field-input = 0 THEN `locked` ELSE `open` ).
  ENDMETHOD.

  METHOD init_class.
    lcl_kit=>init_class_verdict( EXPORTING it_issues = it_issues i_package = c_core i_class = 'ZCL_UT_INIT' i_foreign = i_foreign
                                           i_complete = i_complete i_own = i_own i_runnable = i_runnable
                                 IMPORTING e_reason = DATA(lv_reason) e_level = DATA(lv_level) ).
    r = |{ lv_level }: { lv_reason }|.
  ENDMETHOD.

  METHOD recording_package.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_REC' parentcl = c_core korrflag = abap_true ) ) ).
  ENDMETHOD.

  METHOD stacks.
    r = replace( val = json( ) sub = `"packages":[]` with =
      `"packages":[{"name":"ZUT_CORE_X","parent":"ZUT_CORE","languageVersion":"abapCloud","stacks":["2025"]}]` ).
  ENDMETHOD.

  METHOD inactive.
    fill( i_table = 'DWINACTIV' i_rows = |OBJECT={ i_object };OBJ_NAME={ i_name };UNAME=ONE| ).
  ENDMETHOD.

  METHOD columns.
    cl_salv_table=>factory( IMPORTING r_salv_table = DATA(lo_table) CHANGING t_table = mo->mt_rows ).
    ro = lo_table->get_columns( ).
    mo->list_columns( io_columns = ro i_docked = i_docked ).
  ENDMETHOD.

  METHOD columns_of_the_list.
    mo->mt_rows = VALUE #( ( category = 'INACTIVE' click = 'Run step' ) ).
    DATA(lo_columns) = columns( abap_false ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'INFO' )->get_long_text( ) exp = 'Full finding' ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'CLICK' )->get_long_text( ) exp = 'Action (click)' ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'SHORT' )->is_visible( ) exp = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'INFO' )->is_visible( ) exp = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'STATUS' )->is_technical( ) exp = abap_true ).
    " with the details next to it: short texts, a click column only when a step is open
    lo_columns = columns( abap_true ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'INFO' )->is_visible( ) exp = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'SHORT' )->is_visible( ) exp = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'CLICK' )->is_visible( ) exp = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'SHOWN' )->is_visible( ) exp = abap_false ).
  ENDMETHOD.

  METHOD columns_of_an_old_run.
    mo->mv_read_only = abap_true.
    mo->mt_rows = VALUE #( ( category = 'INACTIVE' shown = 'done' ) ).
    DATA(lo_columns) = columns( abap_true ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'CLICK' )->get_long_text( ) exp = 'Open step' ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'CLICK' )->is_visible( ) exp = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'SHOWN' )->is_visible( ) exp = abap_true ).
  ENDMETHOD.

  METHOD columns_of_the_projects.
    cl_salv_table=>factory( IMPORTING r_salv_table = DATA(lo_table) CHANGING t_table = lcl_kit=>gt_proj_rows ).
    DATA(lo_columns) = lo_table->get_columns( ).
    lcl_kit=>project_columns( lo_columns ).
    cl_abap_unit_assert=>assert_equals( act = lo_columns->get_column( 'ROOT' )->get_long_text( ) exp = 'Root package' ).
    DATA(lo_name) = CAST cl_salv_column_table( lo_columns->get_column( 'NAME' ) ).
    cl_abap_unit_assert=>assert_equals( act = lo_name->is_key( ) exp = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = lo_name->get_cell_type( ) exp = if_salv_c_cell_type=>hotspot ).
  ENDMETHOD.

  METHOD fields_before_load.
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_TEST' i_ready = abap_false ) exp = `locked` ).
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_URL' i_ready = abap_false ) exp = `open` ).
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'B_LOAD' i_ready = abap_false ) exp = `open` ).
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_TEST' ) exp = `open` ).
  ENDMETHOD.

  METHOD fields_of_repositories.
    " two repositories, none optional: read-only when installing, a choice when uninstalling, the other lines hidden
    cl_abap_unit_assert=>assert_equals( act = field( 'P_R1' ) exp = `locked` ).
    cl_abap_unit_assert=>assert_equals( act = field( 'T_R2' ) exp = `open` ).
    cl_abap_unit_assert=>assert_equals( act = field( 'P_R3' ) exp = `hidden` ).
    p_inst = abap_false.
    cl_abap_unit_assert=>assert_equals( act = field( 'P_R1' ) exp = `open` ).
    CLEAR gv_load.
    cl_abap_unit_assert=>assert_equals( act = field( 'P_R1' ) exp = `hidden` ).
  ENDMETHOD.

  METHOD fields_of_the_options.
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_GITDST' i_group = 'GIT' ) exp = `hidden` ).
    p_gitdst = 'ZGIT'.
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_GITDST' i_group = 'GIT' ) exp = `open` ).
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_UNREF' i_group = 'UNR' ) exp = `hidden` ).
    p_uninst = abap_true.
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_UNREF' i_group = 'UNR' ) exp = `open` ).
    " customizing request: only for the roles and only where the client records customizing
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_RLTRK' i_group = 'RLT' i_cust_rec = abap_true ) exp = `hidden` ).
    p_lpdev = abap_false.
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_RLTRK' i_group = 'RLT' i_cust_rec = abap_true ) exp = `open` ).
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'P_RLTRK' i_group = 'RLT' ) exp = `hidden` ).
  ENDMETHOD.

  METHOD fields_not_uninstallable.
    cl_abap_unit_assert=>assert_equals( act = field( 'P_UNINST' ) exp = `open` ).
    new_kit( replace( val = json( ) sub = `"schemaVersion":1` with = `"schemaVersion":1,"uninstallable":false` ) ).
    cl_abap_unit_assert=>assert_equals( act = field( 'P_UNINST' ) exp = `hidden` ).
  ENDMETHOD.

  METHOD fields_of_an_outdated_kit.
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'B_KITUPD' i_group = 'KUP' ) exp = `locked` ).
    gv_kit_state = 'O'.
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'B_KITUPD' i_group = 'KUP' ) exp = `open` ).
    cl_abap_unit_assert=>assert_equals( act = field( 'P_TEST' ) exp = `locked` ).
    cl_abap_unit_assert=>assert_equals( act = field( i_name = 'B_KITRES' i_group = 'KIT' ) exp = `open` ).
  ENDMETHOD.

  METHOD init_class_waits_for.
    cl_abap_unit_assert=>assert_equals( act = init_class( ) exp = `: ` ).
    text_like( i_text = init_class( i_foreign = abap_true ) i_pattern = `I: package ZUT_CORE belongs to another repository*` ).
    text_like( i_text = init_class( it_issues = VALUE #( ( prio = 0 category = 'ROOT_MISSING' status = lcl_kit=>c_failed ) ) )
               i_pattern = `W: the run stopped before` ).
    text_like( i_text = init_class( it_issues = VALUE #( ( prio = 2 category = 'REPO_ERROR' obj_name = c_core status = lcl_kit=>c_failed ) ) )
               i_pattern = `*: the repository is not complete yet` ).
    text_like( i_text = init_class( i_complete = abap_false ) i_pattern = `W: the repository is not complete yet` ).
    text_like( i_text = init_class( i_own = abap_false ) i_pattern = `E: it is not a class of package ZUT_CORE or below` ).
    text_like( i_text = init_class( i_runnable = abap_false ) i_pattern = `E: ZCL_UT_INIT does not implement*` ).
  ENDMETHOD.

  METHOD stale_worklist.
    " the program has no inactive source any more, only the entry in the worklist
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZUT_REPORT` ).
    inactive( i_object = 'REPS' i_name = 'ZUT_REPORT' ).
    mo->find_inactive( ).
    says( i_category = 'WORKLIST' i_name = 'ZUT_REPORT' i_text = `In the inactive worklist, but there is no inactive version*` ).
    none( 'INACTIVE' ).
  ENDMETHOD.

  METHOD inactive_dictionary_object.
    object( i_object = 'TABL' i_name = 'ZUT_TAB' ).
    object( i_object = 'DTEL' i_name = 'ZUT_LISTED' ).
    fill( i_table = 'DD02L' i_rows = `TABNAME=ZUT_TAB;AS4LOCAL=N;AS4USER=ONE` ).
    fill( i_table = 'DD04L' i_rows = `ROLLNAME=ZUT_LISTED;AS4LOCAL=N;AS4USER=ONE` ).
    inactive( i_object = 'DTEL' i_name = 'ZUT_LISTED' ).
    mo->find_inactive( ).
    says( i_category = 'INACTIVE' i_name = 'ZUT_TAB' i_text = `TABL ZUT_TAB has an inactive version of ONE that is not in the worklist*` ).
    says( i_category = 'INACTIVE' i_name = c_root i_text = `1 inactive object(s) below the root: DTEL ZUT_LISTED` ).
  ENDMETHOD.

  METHOD inactive_elsewhere.
    mo = lcl_kit=>run_with( io_git = mo_git i_json = json( ) it_repos = VALUE #( ( `CORE` ) ) ).
    object( i_object = 'PROG' i_name = 'ZUT_DEMO_REPORT' i_package = c_demo ).
    inactive( i_object = 'PROG' i_name = 'ZUT_DEMO_REPORT' ).
    mo->find_inactive( ).
    says( i_category = 'INACTIVE_OTHER' i_text = `1 inactive object(s) in repositories not selected*PROG ZUT_DEMO_REPORT of ONE)` ).
    none( 'INACTIVE' ).
  ENDMETHOD.

  METHOD inactive_bsp_page.
    " the worklist names a page with its application (30 characters) and the page: mostly longer than a TADIR key,
    " a short page name just fits (40 characters)
    DATA(lv_own) = |{ 'ZUT_APP' WIDTH = 30 }ANNOTATIONS/ANNOTATION.XML|.
    DATA(lv_short) = |{ 'ZUT_APP' WIDTH = 30 }INDEX.HTML|.
    object( i_object = 'WAPA' i_name = 'ZUT_APP' ).
    put( VALUE tt_tdevc( ( devclass = 'ZELSE' ) ) ).
    object( i_object = 'WAPA' i_name = 'ZELSE_APP' i_package = 'ZELSE' ).
    fill( i_table = 'DWINACTIV'
          i_rows  = |OBJECT=WAPP;OBJ_NAME={ lv_own };UNAME=ONE\|| &&
                    |OBJECT=WAPP;OBJ_NAME={ lv_short };UNAME=ONE\|| &&
                    |OBJECT=WAPP;OBJ_NAME={ 'ZELSE_APP' WIDTH = 30 }INDEX.HTML;UNAME=ONE\|| &&
                    |OBJECT=WAPP;OBJ_NAME={ 'ZELSE_APP' WIDTH = 30 }ANNOTATIONS/ANNOTATION.XML;UNAME=ONE\|| &&
                    |OBJECT=WAPP;OBJ_NAME={ 'ZUT_GONE' WIDTH = 30 }ANNOTATIONS/ANNOTATION.XML;UNAME=ONE| ).
    DATA(lt_rows) = mo->to_activate( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_rows ) exp = 2 ).
    LOOP AT VALUE string_table( ( lv_own ) ( lv_short ) ) INTO DATA(lv_page).
      cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lt_rows[ obj_name = lv_page ] ) ) ).
      cl_abap_unit_assert=>assert_equals( act = mo->main_object( VALUE #( object = 'WAPP' obj_name = lv_page ) )-obj_name
                                          exp = 'ZUT_APP' ).
    ENDLOOP.
  ENDMETHOD.

  METHOD objects_of_another_release.
    new_kit( stacks( ) ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_X' parentcl = c_core ) ) ).
    object( i_object = 'PROG' i_name = 'ZUT_OLD' i_package = 'ZUT_CORE_X' ).
    mo->find_inactive( ).
    says( i_category = 'RELEASE_OBJ' i_name = 'ZUT_CORE_X' i_text = `1 object(s) for 2025 only*PROG ZUT_OLD - not deleted*` ).
    cl_abap_unit_assert=>assert_initial( row( 'RELEASE_OBJ' )-action ).
    CLEAR mo->mt_issues.
    s_go[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'RELEASE_OBJ' ) ).
    mo->find_inactive( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'RELEASE_OBJ' )-action exp = 'Delete content (abapGit)' ).
  ENDMETHOD.

  METHOD held_draft_is_not_activated.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    object( i_object = 'PROG' i_name = 'ZUT_SECOND' ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZUT_REPORT|NAME=ZUT_SECOND` ).
    fill( i_table = 'PROGDIR' i_rows = `NAME=ZUT_REPORT|NAME=ZUT_SECOND` ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=ONE|OBJECT=PROG;OBJ_NAME=ZUT_SECOND;UNAME=ONE` ).
    mo->mt_held_drafts = VALUE #( ( `PROG ZUT_REPORT` ) ).
    DATA(lt_objects) = mo->to_activate( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_objects ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lt_objects[ 1 ]-obj_name exp = 'ZUT_SECOND' ).
  ENDMETHOD.

  METHOD requests_of_a_run.
    text_like( i_text = mo->requests_used( ) i_pattern = `Workbench request: none (test run)` ).
    p_test = abap_false.
    text_like( i_text = mo->requests_used( ) i_pattern = `Workbench request: none needed*` ).
    recording_package( ).
    p_all = 'ZUT_REC'.
    text_like( i_text = mo->requests_used( ) i_pattern = `Workbench request: none - but the packages record changes` ).
  ENDMETHOD.

  METHOD requests_of_the_roles.
    p_lpdev = abap_false.
    p_role = 'ZUT_ROLE'.
    p_bcat = 'ZUT_BC'.
    text_like( i_text = mo->requests_used( ) i_pattern = `*; role ZUT_ROLE: no customizing request (test run); business catalog ZUT_BC local*` ).
    p_rltrk = 'UTSK900009'.
    text_like( i_text = mo->requests_used( ) i_pattern = `*; role ZUT_ROLE in customizing request UTSK900009 (not required*` ).
    mo->mv_basis_skipped = abap_true.
    text_like( i_text = mo->requests_used( ) i_pattern = `*; step Basis skipped (NO_AUTH): role ZUT_ROLE not created or changed` ).
  ENDMETHOD.

  METHOD other_job_catalog_keeps_role.
    " only one repository is uninstalled: the role goes, unless the job catalog of another one still needs it
    p_lpdev = abap_false.
    mo = lcl_kit=>run_with( io_git = mo_git i_json = json( ) it_repos = VALUE #( ( `CORE` ) ) ).
    DATA(ls_content) = VALUE lcl_kit=>ty_content( su24 = VALUE #( ( object = `SAJC` name = `ZUT_OWN` ) ) ).
    CLEAR mo->mt_descriptors.
    cl_abap_unit_assert=>assert_equals( act = mo->role_steps( is_content = ls_content i_uninst = abap_true ) exp = abap_true ).
    mo->mt_descriptors = VALUE #( ( object = 'SAJC' obj_name = 'ZUT_JOB' devclass = c_demo ) ).
    cl_abap_unit_assert=>assert_equals( act = mo->role_steps( is_content = ls_content i_uninst = abap_true ) exp = abap_false ).
  ENDMETHOD.

  METHOD exception_with_more_messages.
    DATA(lx) = NEW ltx_details( ).
    lx->mt_additional_messages = VALUE #( ( plaintext = `first` ) ( ) ( plaintext = `second` ) ).
    text_like( i_text = mo->exception_text( lx ) i_pattern = `* / first / second` ).
  ENDMETHOD.

  METHOD summary_of_the_messages.
    text_like( i_text = mo->log_summary( VALUE #( ( `S fine` ) ) ) i_pattern = `abapGit: no errors (*1 abapGit message(s))` ).
    put( VALUE tt_e070( ( trkorr = c_req as4user = 'OTHER' trstatus = 'D' ) ( trkorr = c_task as4user = 'OTHER' trstatus = 'D' strkorr = c_req ) ) ).
    text_like( i_text = mo->log_summary( VALUE #( ( `E PROG ZUT_REPORT Object locked in request UTSK900002 of OTHER` ) ) )
               i_pattern = `1 object(s) failed (e.g. PROG ZUT_REPORT): locked in open request UTSK900001 (OTHER) - release it in SE09*` ).
    text_like( i_text = mo->log_summary( VALUE #( ( `E Request UTSK900001 is not a local request` ) ) )
               i_pattern = `1 error(s): the packages record into local requests*` ).
    text_like( i_text = mo->log_summary( VALUE #( ( `E something else` ) ) ) i_pattern = `1 error(s): something else (*` ).
  ENDMETHOD.

  METHOD part_of_an_object_is_recorded.
    recording_package( ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_package = 'ZUT_REC' ).
    p_trkorr = c_req.
    text_like( i_text = mo->record_objects( VALUE #( ( object = 'REPS' obj_name = 'ZUT_REPORT' ) ) )
               i_pattern = `1 object(s) recorded in UTSK900001; ` ).
    called( `record PROG ZUT_REPORT UTSK900001` ).
  ENDMETHOD.

  METHOD blocked_by_another_product.
    put( VALUE tt_tdevc( ( devclass = 'ZELSE' ) ) ).
    object( i_object = 'DDLS' i_name = 'ZELSE_VIEW' i_package = 'ZELSE' ).
    object( i_object = 'DDLS' i_name = 'ZUT_VIEW' ).
    DATA(lt_messages) = VALUE string_table( ( `E Entity 'zut_gone' was not found` ) ( `E DDLS ZELSE_VIEW could not be activated` )
                                            ( `E DDLS ZUT_VIEW could not be activated` ) ).
    mo->foreign_blockers( it_messages = lt_messages i_repo = `Core` i_name = CONV #( c_core ) ).
    mo->foreign_blockers( it_messages = lt_messages i_repo = `Core` i_name = CONV #( c_core ) ).
    says( i_category = 'ACT_FOREIGN' i_name = 'ZELSE_VIEW'
          i_text = `DDLS ZELSE_VIEW (package ZELSE, outside ZUT) cannot be activated: it uses ZUT_GONE - not installed (yet)*` ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_issues ) exp = 1 ).
  ENDMETHOD.

  METHOD language_by_the_run.
    p_tplac = c_core.
    cl_abap_unit_assert=>assert_equals( act = mo->language_of( c_core ) exp = '5' ).
    p_tplnac = c_core.
    cl_abap_unit_assert=>assert_equals( act = mo->language_of( c_core ) exp = ' ' ).
  ENDMETHOD.

  METHOD local_root_with_request.
    p_all = '$ZUT'.
    p_trkorr = c_req.
    put( VALUE tt_tdevc( ( devclass = '$ZUT' ) ) ).
    request( ).
    mo->check_root( ).
    says( i_category = 'ROOT_LOCAL' i_text = `Root package $ZUT is local, but request UTSK900001 is set*` ).
  ENDMETHOD.

  METHOD root_in_the_descriptor.
    new_kit( replace( val = json( ) sub = `"schemaVersion":1` with = `"schemaVersion":1,"rootPackage":"ZOLD"` ) ).
    mo->check_root( ).
    says( i_category = 'DESC_ROOT' i_text = `The installation descriptor still names rootPackage ZOLD - ignored*` ).
  ENDMETHOD.

  METHOD done_steps_in_words.
    DATA(ls_step) = VALUE lcl_kit=>ty_issue( category = 'SU24_MISSING' status = lcl_kit=>c_done action = 'Add' result = `Added: 3 values, recorded in UTSK900001` ).
    cl_abap_unit_assert=>assert_equals( act = mo->done_finding( ls_step ) exp = `SU24 values added, recorded in UTSK900001` ).
    ls_step-result = `Added: 3 values`.
    cl_abap_unit_assert=>assert_equals( act = mo->done_finding( ls_step ) exp = `SU24 values added, not recorded` ).
    text_like( i_text = mo->done_finding( VALUE #( category = 'REPO_INITCLASS' obj_name = 'ZCL_UT_INIT' info = `Core: init class` status = lcl_kit=>c_done
                                                   action = 'Run' result = `42 rows` ) )
               i_pattern = `*init class ZCL_UT_INIT ran*` ).
  ENDMETHOD.

  METHOD steps_of_the_deployer_as_test.
    " in a test run every one of these steps only tells what it would do
    LOOP AT VALUE string_table( ( `REF_PROJECT` ) ( `UNINST_REF` ) ( `LP_CATALOG` ) ( `SU24_MISSING` ) ) INTO DATA(lv_category).
      DATA(ls_step) = VALUE lcl_kit=>ty_issue( category = lv_category object = 'UIAC' obj_name = 'ZUT_CAT' action = 'Step' status = lcl_kit=>c_open ).
      mo->fix( EXPORTING i_test = abap_true CHANGING cs_issue = ls_step ).
      cl_abap_unit_assert=>assert_not_initial( act = ls_step-result msg = lv_category ).
      cl_abap_unit_assert=>assert_differs( act = ls_step-status exp = lcl_kit=>c_done msg = lv_category ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( mo_git->mt_calls ).
  ENDMETHOD.

  METHOD rows_with_different_findings.
    " two SU24 steps with different results stay two rows
    mo->mt_log = VALUE #( part = lcl_kit=>c_part_done status = lcl_kit=>c_done action = 'Set' category = 'SU24_VALUES'
      ( line_no = 1 obj_name = 'ONE' short = 'SU24 values set' ) ( line_no = 2 obj_name = 'TWO' short = 'SU24 values unchanged' ) ).
    mo->combine_rows( ).
    cl_abap_unit_assert=>assert_equals( act = lines( mo->mt_log ) exp = 2 ).
    cl_abap_unit_assert=>assert_initial( mo->mt_log[ 1 ]-parent_no ).
  ENDMETHOD.
ENDCLASS.
