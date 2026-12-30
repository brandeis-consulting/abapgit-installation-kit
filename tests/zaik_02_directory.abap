CLASS ltc_directory DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " object directory and requests
  PRIVATE SECTION.
    METHODS doubles_are_in_place FOR TESTING.
    METHODS only_named_rows_change FOR TESTING.
    METHODS tree_of_the_project FOR TESTING.
    METHODS deleted_flag_of_an_object FOR TESTING.
    METHODS stale_entry_is_deleted FOR TESTING.
    METHODS stale_entry_in_open_request FOR TESTING.
    METHODS entry_without_object FOR TESTING.
    METHODS entry_locked_by_a_request FOR TESTING.
    METHODS object_without_package FOR TESTING.
    METHODS foreign_request_is_named FOR TESTING.
    METHODS own_request_is_named FOR TESTING.
    METHODS own_p_trkorr_is_no_lock FOR TESTING.
    METHODS lock_without_entry FOR TESTING.
ENDCLASS.

CLASS ltc_directory IMPLEMENTATION.
  METHOD doubles_are_in_place.
    SELECT COUNT(*) FROM tdevc INTO @DATA(lv_packages).
    cl_abap_unit_assert=>assert_equals( act = lv_packages exp = 3 ).
    SELECT COUNT(*) FROM tadir INTO @DATA(lv_objects).
    cl_abap_unit_assert=>assert_equals( act = lv_objects exp = 0 ).
  ENDMETHOD.

  METHOD only_named_rows_change.
    " the helper of these tests changes the rows of the condition and leaves the others
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    object( i_object = 'PROG' i_name = 'ZUT_OTHER' ).
    ltd_tables=>set( i_table = 'TADIR' i_where = `obj_name = 'ZUT_REPORT'` i_field = 'DELFLAG' i_value = 'X' ).
    SELECT obj_name FROM tadir WHERE delflag = 'X' INTO TABLE @DATA(lt_flagged).
    cl_abap_unit_assert=>assert_equals( act = concat_lines_of( lt_flagged ) exp = `ZUT_REPORT` ).
    ltd_tables=>drop( i_table = 'TADIR' i_where = `obj_name = 'ZUT_REPORT'` ).
    SELECT obj_name FROM tadir INTO TABLE @DATA(lt_objects).
    cl_abap_unit_assert=>assert_equals( act = concat_lines_of( lt_objects ) exp = `ZUT_OTHER` ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }' OR devclass = '{ c_core }'| ).
    SELECT devclass FROM tdevc INTO TABLE @DATA(lt_left).
    cl_abap_unit_assert=>assert_equals( act = concat_lines_of( lt_left ) exp = c_root ).
    cl_abap_unit_assert=>assert_false( mo->package_exists( c_demo ) ).
  ENDMETHOD.

  METHOD tree_of_the_project.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_SUB' parentcl = c_core ) ( devclass = 'ZUT_OTHER' parentcl = c_root ) ) ).
    " a package below the root the descriptor does not name belongs to someone else
    cl_abap_unit_assert=>assert_equals( act = mo->root_tree( )
      exp = VALUE lcl_kit=>tt_devclass( ( c_root ) ( c_core ) ( 'ZUT_CORE_SUB' ) ( c_demo ) ) ).
  ENDMETHOD.

  METHOD deleted_flag_of_an_object.
    object( i_object = 'CLAS' i_name = 'ZCL_UT' i_deleted = abap_true ).
    put( VALUE tt_seoclass( ( clsname = 'ZCL_UT' ) ) ).
    mo->find_deletion_flag( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'TADIR_DELFLAG' )-action exp = 'Clear deletion flag' ).
    none( 'TADIR_STALE' ).
  ENDMETHOD.

  METHOD stale_entry_is_deleted.
    object( i_object = 'CLAS' i_name = 'ZCL_UT' i_deleted = abap_true ).
    mo->find_deletion_flag( ).
    none( 'TADIR_DELFLAG' ).
    cl_abap_unit_assert=>assert_equals( act = row( 'TADIR_STALE' )-obj_name exp = 'ZCL_UT' ).
  ENDMETHOD.

  METHOD stale_entry_in_open_request.
    object( i_object = 'CLAS' i_name = 'ZCL_UT' i_deleted = abap_true ).
    request( i_object = 'CLAS' i_name = 'ZCL_UT' ).
    mo->find_deletion_flag( ).
    none( 'TADIR_STALE' ).
  ENDMETHOD.

  METHOD entry_without_object.
    object( i_object = 'TABL' i_name = 'ZUT_TABLE' ).
    mo->find_orphan_tadir( ).
    says( i_category = 'ORPHAN_TADIR' i_text = `No object in DD02L*` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'ORPHAN_TADIR' )-action exp = 'Delete TADIR entry' ).
  ENDMETHOD.

  METHOD entry_locked_by_a_request.
    object( i_object = 'TABL' i_name = 'ZUT_TABLE' ).
    request( i_request = c_task i_task_of = c_req i_object = 'TABL' i_name = 'ZUT_TABLE' ).
    mo->find_orphan_tadir( ).
    " the request is named, not its task, and nothing is offered before its release
    says( i_category = 'ORPHAN_TADIR' i_text = `*locked in open request ` && c_req && `*` ).
    cl_abap_unit_assert=>assert_initial( row( 'ORPHAN_TADIR' )-action ).
  ENDMETHOD.

  METHOD object_without_package.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_package = 'ZUT_GONE' ).
    mo->find_no_package( ).
    says( i_category = 'NO_PACKAGE' i_text = `Package ZUT_GONE does not exist*` ).
    cl_abap_unit_assert=>assert_initial( row( 'NO_PACKAGE' )-action ).
    CLEAR mo->mt_issues.
    p_target = c_core.
    mo->find_no_package( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'NO_PACKAGE' )-action exp = |Move to { c_core }| ).
  ENDMETHOD.

  METHOD foreign_request_is_named.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    request( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    mo->find_foreign_locks( ).
    says( i_category = 'LOCKED_IN_REQ' i_name = c_req i_text = `Request ` && c_req && ` (OTHER): 1 object(s)*PROG ZUT_REPORT*` ).
  ENDMETHOD.

  METHOD own_request_is_named.
    request( i_object = 'PROG' i_name = 'ZUT_REPORT' i_user = sy-uname ).
    mo->find_foreign_locks( ).
    says( i_category = 'LOCKED_IN_REQ' i_text = `Your request ` && c_req && `*` ).
  ENDMETHOD.

  METHOD own_p_trkorr_is_no_lock.
    p_trkorr = c_req.
    request( i_request = c_task i_task_of = c_req i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    " and an object of the same name range in a package outside the project
    object( i_object = 'PROG' i_name = 'ZUT_FOREIGN' i_package = 'ZOTHER' ).
    request( i_request = 'UTSK900009' i_object = 'PROG' i_name = 'ZUT_FOREIGN' ).
    mo->find_foreign_locks( ).
    none( 'LOCKED_IN_REQ' ).
  ENDMETHOD.

  METHOD lock_without_entry.
    TYPES tt_tlock TYPE STANDARD TABLE OF tlock WITH EMPTY KEY.
    put( VALUE tt_tlock( ( object = 'PROG' lokey = 'ZUT_REPORT' trkorr = c_req ) ( object = 'REPS' lokey = 'ZUT_KNOWN' trkorr = c_req ) ) ).
    request( i_object = 'PROG' i_name = 'ZUT_KNOWN' ).
    mo->find_orphan_locks( ).
    says( i_category = 'LOCK_ORPHAN' i_name = 'ZUT_REPORT' i_text = `Locked in ` && c_req && ` without entry*` ).
    none( i_category = 'LOCK_ORPHAN' i_name = 'ZUT_KNOWN' ).
  ENDMETHOD.
ENDCLASS.
