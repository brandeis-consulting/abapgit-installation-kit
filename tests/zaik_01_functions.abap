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
          ltd_tables=>drop( i_table = 'TADIR' i_where = |pgmid = 'R3TR' AND object = '{ lv_object }' AND obj_name = '{ lv_name }'| ).
        ELSEIF lv_package IS NOT INITIAL.
          ltd_tables=>set( i_table = 'TADIR' i_where = |pgmid = 'R3TR' AND object = '{ lv_object }' AND obj_name = '{ lv_name }'| i_field = 'DEVCLASS' i_value = lv_package ).
        ENDIF.
      WHEN 'RS_DELETE_FROM_WORKING_AREA'.
        DATA(lv_work_name) = value( 'OBJ_NAME' ).
        ltd_tables=>drop( i_table = 'DWINACTIV' i_where = |obj_name = '{ lv_work_name }'| ).
      WHEN 'RS_WORKING_OBJECTS_ACTIVATE'.
        ltd_tables=>drop( i_table = 'DWINACTIV' i_where = |uname <> 'STAYS'| ).
      WHEN 'BP_JOB_DELETE'.
        DATA(lv_job) = CONV tbtco-jobname( value( 'JOBNAME' ) ).
        ltd_tables=>drop( i_table = 'TBTCO' i_where = |jobname = '{ lv_job }'| ).
      WHEN 'BAL_DB_DELETE'.
        ltd_tables=>drop( i_table = 'BALHDR' i_where = |object LIKE 'ZUT%'| ).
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
