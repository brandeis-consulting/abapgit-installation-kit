CLASS ltd_package DEFINITION FINAL FOR TESTING.
  " a package of the package API: notes what the kit asks for, fails where the test wants it
  PUBLIC SECTION.
    INTERFACES if_package PARTIALLY IMPLEMENTED.
    "! SAVE, ATTRIBUTES or LOCK end with an error
    DATA mt_failing TYPE string_table.
    DATA mt_calls TYPE string_table.
ENDCLASS.

CLASS ltd_package IMPLEMENTATION.
  METHOD if_package~set_changeable.
    APPEND |changeable { i_changeable }| TO mt_calls.
    IF i_changeable = abap_true AND line_exists( mt_failing[ table_line = `LOCK` ] ).
      MESSAGE e398(00) WITH 'locked by ONE' INTO DATA(lv_text).
      RAISE object_locked_by_other_user.
    ENDIF.
  ENDMETHOD.

  METHOD if_package~set_all_attributes.
    APPEND |attributes { i_package_data-devclass } { i_package_data-ctext }| TO mt_calls.
    IF line_exists( mt_failing[ table_line = `ATTRIBUTES` ] ).
      MESSAGE e398(00) WITH 'component wrong' INTO DATA(lv_text).
      RAISE software_component_invalid.
    ENDIF.
  ENDMETHOD.

  METHOD if_package~save.
    APPEND |save { i_transport_request }| TO mt_calls.
    IF line_exists( mt_failing[ table_line = `SAVE` ] ).
      MESSAGE e398(00) WITH 'request closed' INTO DATA(lv_text).
      RAISE cancelled_in_corr.
    ENDIF.
  ENDMETHOD.
ENDCLASS.


CLASS ltd_outside DEFINITION FINAL FOR TESTING.
  " GitHub, package API, other programs, ABAP Unit and ATC: nothing leaves the test
  PUBLIC SECTION.
    INTERFACES lif_outside.
    TYPES tt_new_tdevc TYPE STANDARD TABLE OF tdevc WITH EMPTY KEY.
    TYPES: BEGIN OF ty_answer,
             url   TYPE string,    " pattern
             json  TYPE string,
             error TYPE string,
           END OF ty_answer,
           BEGIN OF ty_file,
             repo TYPE string,
             path TYPE string,
             name TYPE string,
             text TYPE string,
           END OF ty_file,
           BEGIN OF ty_test,
             name TYPE string,
             skip TYPE abap_bool,
             text TYPE string,     " empty: the test passed
           END OF ty_test.
    DATA mt_calls TYPE string_table.
    DATA mv_task_error TYPE string.
    DATA mt_answers TYPE STANDARD TABLE OF ty_answer WITH EMPTY KEY.
    DATA mt_git_answers TYPE STANDARD TABLE OF ty_answer WITH EMPTY KEY.
    DATA mt_files TYPE STANDARD TABLE OF ty_file WITH EMPTY KEY.
    DATA mv_code TYPE i VALUE 200.
    DATA mv_destination TYPE string.
    DATA mo_package TYPE REF TO ltd_package.
    DATA mv_new_error TYPE string.
    DATA mv_load_error TYPE string.
    "! result lists of the started programs; without one they end without a result
    DATA mt_kit TYPE lcl_kit=>tt_issue.
    DATA mt_rows TYPE lcl_kit=>tt_d_row.
    DATA mv_no_result TYPE abap_bool.
    "! the next call that may raise an exception does
    DATA mv_raise TYPE abap_bool.
    DATA mv_output TYPE string.
    DATA mt_tests TYPE STANDARD TABLE OF ty_test WITH EMPTY KEY.
    DATA mv_variant TYPE string VALUE `ABAP_CLOUD_DEVELOPMENT_DEFAULT`.
    DATA mt_findings TYPE if_satc_api_result=>ty_findings.
    METHODS constructor.
  PRIVATE SECTION.
    DATA mo_listener TYPE REF TO lcl_aunit_listener.
    METHODS check_raise RAISING cx_static_check.
ENDCLASS.

CLASS ltd_outside IMPLEMENTATION.
  METHOD constructor.
    mo_package = NEW #( ).
  ENDMETHOD.

  METHOD check_raise.
    IF mv_raise = abap_true.
      RAISE EXCEPTION NEW cx_satc_api( ).
    ENDIF.
  ENDMETHOD.

  METHOD lif_outside~read.
    CLEAR: es, e_error.
    APPEND |read { i_url } { i_branch }| TO mt_calls.
    LOOP AT mt_answers INTO DATA(ls_answer).
      IF i_url CP ls_answer-url.
        e_error = ls_answer-error.
        IF e_error IS INITIAL.
          zcl_aik_descriptor=>read( EXPORTING i_url = `` i_json = ls_answer-json IMPORTING es = es e_error = e_error ).
        ENDIF.
        RETURN.
      ENDIF.
    ENDLOOP.
    e_error = |HTTP 404 for { i_url }|.
  ENDMETHOD.

  METHOD lif_outside~fetch.
    CLEAR: e_json, e_error.
    APPEND |fetch { i_url }| TO mt_calls.
    LOOP AT mt_answers INTO DATA(ls_answer).
      IF i_url CP ls_answer-url.
        e_error = ls_answer-error.
        e_json = ls_answer-json.
        RETURN.
      ENDIF.
    ENDLOOP.
    e_error = |HTTP 404 for { i_url }|.
  ENDMETHOD.

  METHOD lif_outside~fetch_abapgit.
    CLEAR: e_json, e_error.
    APPEND |abapGit { i_repo } { i_branch } { i_path }{ i_file }| TO mt_calls.
    LOOP AT mt_git_answers INTO DATA(ls_answer).
      IF i_repo CP ls_answer-url.
        e_error = ls_answer-error.
        e_json = ls_answer-json.
        RETURN.
      ENDIF.
    ENDLOOP.
    e_error = |HTTP 404 for { i_repo }|.
  ENDMETHOD.

  METHOD lif_outside~fetch_abapgit_files.
    CLEAR: et_files, e_error.
    LOOP AT mt_files INTO DATA(ls_file) WHERE repo = i_repo.
      APPEND VALUE #( path = ls_file-path filename = ls_file-name data = cl_abap_codepage=>convert_to( ls_file-text ) ) TO et_files.
    ENDLOOP.
    IF sy-subrc <> 0.
      e_error = |HTTP 404 for { i_repo }|.
    ENDIF.
  ENDMETHOD.

  METHOD lif_outside~ask_destination.
    CLEAR: e_code, e_reason, e_message.
    APPEND |ask { i_destination } { i_uri }| TO mt_calls.
    CASE mv_destination.
      WHEN `NOT_USABLE`.
        RAISE not_usable.
      WHEN `NO_ANSWER`.
        e_message = `CERT_UNTRUSTED`.
        RAISE no_answer.
    ENDCASE.
    e_code = mv_code.
    e_reason = `Reason`.
  ENDMETHOD.

  METHOD lif_outside~package_new.
    APPEND |package { cs_data-devclass } below { cs_data-parentcl } '{ cs_data-ctext }' { cs_data-dlvunit }| TO mt_calls.
    CLEAR e_package.
    IF mv_new_error IS NOT INITIAL.
      MESSAGE e398(00) WITH mv_new_error INTO DATA(lv_text).
      RAISE failed.
    ENDIF.
    ltd_tables=>insert( VALUE tt_new_tdevc( ( devclass = cs_data-devclass parentcl = cs_data-parentcl dlvunit = cs_data-dlvunit
                                  package_kind = cs_data-packkind korrflag = cs_data-korrflag ) ) ).
    e_package = mo_package.
  ENDMETHOD.

  METHOD lif_outside~package_load.
    CLEAR e_package.
    APPEND |load { i_package } { i_reload }| TO mt_calls.
    IF mv_load_error IS NOT INITIAL.
      MESSAGE e398(00) WITH mv_load_error INTO DATA(lv_text).
      RAISE failed.
    ENDIF.
    e_package = mo_package.
  ENDMETHOD.

  METHOD lif_outside~show_list.
    APPEND `list` TO mt_calls.
  ENDMETHOD.

  METHOD lif_outside~show_run.
    APPEND |show run { i_run_id }| TO mt_calls.
  ENDMETHOD.

  METHOD lif_outside~run_kit.
    APPEND condense( |kit { is_run-url } { is_run-root } { COND string( WHEN is_run-test = abap_true THEN `test` ELSE `real` ) } { COND string(
      WHEN is_run-uninst = abap_true THEN `uninstall` ELSE `install` ) } { is_run-branch }| ) TO mt_calls.
    IF mv_no_result = abap_false.
      EXPORT issues = mt_kit TO MEMORY ID 'ZAIK_INSTALL_AND_REPAIR'.
    ENDIF.
  ENDMETHOD.

  METHOD lif_outside~run_kit_update.
    APPEND `kit update` TO mt_calls.
    IF mv_no_result = abap_false.
      EXPORT issues = mt_kit TO MEMORY ID 'ZAIK_INSTALL_AND_REPAIR'.
    ENDIF.
  ENDMETHOD.

  METHOD lif_outside~run_deployer.
    check_raise( ).
    APPEND condense( |deployer { COND string( WHEN is_run-test = abap_true THEN `test` ELSE `real` ) } { COND string(
      WHEN is_run-uninst = abap_true THEN `uninstall` ) } { is_run-item }| ) TO mt_calls.
    IF mv_no_result = abap_false.
      EXPORT rows = mt_rows TO MEMORY ID 'ZFAD_APP_DEPLOYER'.
    ENDIF.
  ENDMETHOD.

  METHOD lif_outside~run_deployer_cache.
    check_raise( ).
    APPEND |deployer cache { i_test }| TO mt_calls.
    EXPORT rows = mt_rows TO MEMORY ID 'ZFAD_APP_DEPLOYER'.
  ENDMETHOD.

  METHOD lif_outside~clear_gateway_cache.
    check_raise( ).
    APPEND `gateway cache` TO mt_calls.
  ENDMETHOD.

  METHOD lif_outside~add_task.
    APPEND |task { i_type } in { i_request }| TO mt_calls.
    r = mv_task_error.
  ENDMETHOD.

  METHOD lif_outside~calculate_app_index.
    check_raise( ).
    APPEND |app index { i_bsp }| TO mt_calls.
  ENDMETHOD.

  METHOD lif_outside~run_class.
    check_raise( ).
    APPEND |class { i_class }| TO mt_calls.
    IF mv_output IS NOT INITIAL.
      io_out->if_oo_adt_classrun_out~write( mv_output ).
    ENDIF.
  ENDMETHOD.

  METHOD lif_outside~create_local_class.
    check_raise( ).
    APPEND |create { is_key-clsname }| TO mt_calls.
  ENDMETHOD.

  METHOD lif_outside~unit_tests.
    check_raise( ).
    mo_listener = io_listener.
    APPEND |{ lines( it_keys ) } object(s) with unit tests| TO mt_calls.
    r = lines( mt_tests ).
  ENDMETHOD.

  METHOD lif_outside~run_unit_tests.
    LOOP AT mt_tests INTO DATA(ls_test).
      mo_listener->begin_method( ls_test-name ).
      IF ls_test-text IS NOT INITIAL.
        mo_listener->report( i_skip = ls_test-skip i_text = ls_test-text ).
      ENDIF.
      mo_listener->end_method( ).
    ENDLOOP.
  ENDMETHOD.

  METHOD lif_outside~open_atc.
    check_raise( ).
  ENDMETHOD.

  METHOD lif_outside~atc_default_variant.
    r = mv_variant.
  ENDMETHOD.

  METHOD lif_outside~take_atc_variant.
    IF i_name = `BROKEN`.
      RAISE EXCEPTION NEW cx_satc_api( ).
    ENDIF.
  ENDMETHOD.

  METHOD lif_outside~atc_objects.
    r = lines( it_keys ).
  ENDMETHOD.

  METHOD lif_outside~run_atc.
    APPEND |ATC { i_description }| TO mt_calls.
    rt = mt_findings.
  ENDMETHOD.
ENDCLASS.
