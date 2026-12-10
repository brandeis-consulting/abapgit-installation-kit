"! Run log of the abapGit Installation Kit: one row per run in ZAIK_RUN, one row per finding in
"! ZAIK_RUN_ITEM (#88). Written dynamically: a run that pulls these tables (KIT_UPDATE with a new
"! field) holds the old row type in its session - that table is then skipped, the next run writes it
CLASS zcl_aik_run_log DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_run,
             run_id      TYPE sysuuid_x16,
             parent_id   TYPE sysuuid_x16,
             system_id   TYPE sysysid,
             repo_url    TYPE c LENGTH 132,
             run_mode    TYPE c LENGTH 10,
             stage       TYPE c LENGTH 3,
             test_run    TYPE c LENGTH 1,
             started_at  TYPE timestampl,
             finished_at TYPE timestampl,
             verdict     TYPE c LENGTH 1,
             errors      TYPE i,
             warnings    TYPE i,
             open_steps  TYPE i,
             summary     TYPE c LENGTH 255,
             run_user    TYPE xubname,
             job_name    TYPE btcjob,
             job_count   TYPE btcjobcnt,
             trkorr      TYPE trkorr,
             " what "Installed projects" fills the screen with (#92 K68)
             root_package TYPE devclass,
             repos       TYPE c LENGTH 8,
             git_dest    TYPE rfcdest,
             version     TYPE c LENGTH 30,
           END OF ty_run,
           BEGIN OF ty_run_item,
             run_id   TYPE sysuuid_x16,
             line_no  TYPE i,
             prio     TYPE i,
             status   TYPE c LENGTH 10,
             kind     TYPE c LENGTH 12,
             category TYPE c LENGTH 14,
             object   TYPE trobjtype,
             obj_name TYPE sobj_name,
             devclass TYPE devclass,
             info     TYPE c LENGTH 255,
             action   TYPE c LENGTH 30,
             result_text TYPE c LENGTH 255,
             risk     TYPE c LENGTH 8,
             duration_ms TYPE i,
           END OF ty_run_item,
           tt_run_item TYPE STANDARD TABLE OF ty_run_item WITH EMPTY KEY.
    CONSTANTS: c_run_tab  TYPE tabname VALUE 'ZAIK_RUN',
               c_item_tab TYPE tabname VALUE 'ZAIK_RUN_ITEM'.

    "! Both run log tables are active
    CLASS-METHODS available RETURNING VALUE(r) TYPE abap_bool.
    "! Saves one run (head and items) - again for the same RUN_ID replaces it - and commits
    CLASS-METHODS write IMPORTING is_run   TYPE ty_run
                                  it_items TYPE tt_run_item.
    "! Marks runs without end time as stopped (a dump or a cancel ended them) and returns how many -
    "! call it only while holding the kit's run lock: then no other run is active. I_KEEP: the own
    "! run and its parent
    CLASS-METHODS close_stale IMPORTING i_keep   TYPE sysuuid_x16
                                        i_parent TYPE sysuuid_x16 OPTIONAL
                              RETURNING VALUE(r) TYPE i.
  PRIVATE SECTION.
    CLASS-METHODS log_type_ok IMPORTING i_tab TYPE tabname i_length TYPE i
                              RETURNING VALUE(r) TYPE abap_bool.
ENDCLASS.


CLASS zcl_aik_run_log IMPLEMENTATION.
  METHOD available.
    SELECT COUNT(*) FROM dd02l
      WHERE ( tabname = @c_run_tab OR tabname = @c_item_tab ) AND as4local = 'A'
      INTO @DATA(lv_tables).
    r = xsdbool( lv_tables = 2 ).
  ENDMETHOD.


  METHOD write.
    DATA lr_head  TYPE REF TO data.
    DATA lr_items TYPE REF TO data.
    FIELD-SYMBOLS <ls_head>  TYPE any.
    FIELD-SYMBOLS <lt_items> TYPE STANDARD TABLE.

    TRY.
        CREATE DATA lr_head TYPE (c_run_tab).
        CREATE DATA lr_items TYPE STANDARD TABLE OF (c_item_tab).
      CATCH cx_sy_create_data_error.
        RETURN.
    ENDTRY.
    ASSIGN lr_head->* TO <ls_head>.
    ASSIGN lr_items->* TO <lt_items>.
    MOVE-CORRESPONDING is_run TO <ls_head>.
    LOOP AT it_items INTO DATA(ls_item).
      APPEND INITIAL LINE TO <lt_items> ASSIGNING FIELD-SYMBOL(<ls_item>).
      MOVE-CORRESPONDING ls_item TO <ls_item>.
    ENDLOOP.
    " a run that pulls the run log tables themselves (KIT_UPDATE with a new field) holds a type in this
    " session whose length differs from the runtime dictionary: INSERT would dump
    " (DDIC_TYPELENG_INCONSISTENT, not catchable). Then that table is not written in this run - the
    " next run writes it again
    DATA(lv_head_ok) = log_type_ok( i_tab = c_run_tab
                                    i_length = cl_abap_typedescr=>describe_by_data( <ls_head> )->length ).
    DATA(lo_items) = CAST cl_abap_tabledescr( cl_abap_typedescr=>describe_by_data( <lt_items> ) ).
    DATA(lv_items_ok) = log_type_ok( i_tab = c_item_tab i_length = lo_items->get_table_line_type( )->length ).
    CHECK lv_head_ok = abap_true.
    IF lv_items_ok = abap_false.
      ASSIGN COMPONENT 'SUMMARY' OF STRUCTURE <ls_head> TO FIELD-SYMBOL(<lv_summary>).
      IF sy-subrc = 0.
        <lv_summary> = |{ c_item_tab } changed during this run (kit update): its rows are not saved, the next | &&
                       |run saves them. { is_run-summary }|.
      ENDIF.
    ENDIF.
    TRY.
        " a click on a row saves the run again: same run, new state
        IF lv_items_ok = abap_true.
          DELETE FROM (c_item_tab) WHERE run_id = @is_run-run_id.
        ENDIF.
        DELETE FROM (c_run_tab) WHERE run_id = @is_run-run_id.
        INSERT (c_run_tab) FROM @<ls_head>.
        IF lv_items_ok = abap_true.
          INSERT (c_item_tab) FROM TABLE @<lt_items>.
        ENDIF.
        COMMIT WORK.
      CATCH cx_sy_dynamic_osql_error.
        ROLLBACK WORK.
    ENDTRY.
  ENDMETHOD.


  METHOD close_stale.
    CHECK available( ) = abap_true.
    DATA lv_zero TYPE timestampl.
    DATA lv_now  TYPE timestampl.
    GET TIME STAMP FIELD lv_now.
    DATA(lv_text) = CONV ty_run-summary( |Stopped without end time (a dump or a cancel ended it) - marked by | &&
                                         |a later run at { lv_now TIMESTAMP = ISO }| ).
    TRY.
        UPDATE (c_run_tab) SET verdict = 'R', finished_at = @lv_now, summary = @lv_text
          WHERE finished_at = @lv_zero AND run_id <> @i_keep AND run_id <> @i_parent.
        r = sy-dbcnt.
        COMMIT WORK.
      CATCH cx_sy_dynamic_osql_error.
        ROLLBACK WORK.
    ENDTRY.
  ENDMETHOD.


  METHOD log_type_ok.
    " length of the row type in this session = length in the runtime dictionary (nametab)
    DATA ls_x030l TYPE x030l.
    CALL FUNCTION 'DDIF_NAMETAB_GET'
      EXPORTING
        tabname   = i_tab
      IMPORTING
        x030l_wa  = ls_x030l
      EXCEPTIONS
        not_found = 1
        OTHERS    = 2.
    r = xsdbool( sy-subrc = 0 AND CONV i( ls_x030l-tablen ) = i_length ).
  ENDMETHOD.
ENDCLASS.
