CLASS ltd_tables DEFINITION FINAL FOR TESTING.
  " the only way the tests change data: through SAP's test environment, never with a writing SQL statement of their own
  PUBLIC SECTION.
    TYPES tt_name TYPE STANDARD TABLE OF tabname WITH EMPTY KEY.
    CLASS-DATA go_db TYPE REF TO if_osql_test_environment.
    CLASS-DATA gt_names TYPE tt_name.
    CLASS-METHODS insert IMPORTING it TYPE ANY TABLE.
    "! rows of one double go; the condition as in a WHERE clause
    CLASS-METHODS drop IMPORTING i_table TYPE csequence i_where TYPE csequence.
    "! one field of the rows gets a value
    CLASS-METHODS set IMPORTING i_table TYPE csequence i_where TYPE csequence i_field TYPE csequence i_value TYPE csequence.
  PRIVATE SECTION.
    CLASS-METHODS replace IMPORTING i_table TYPE csequence i_where TYPE csequence i_field TYPE csequence OPTIONAL i_value TYPE csequence OPTIONAL.
ENDCLASS.

CLASS ltd_tables IMPLEMENTATION.
  METHOD insert.
    go_db->insert_test_data( it ).
  ENDMETHOD.

  METHOD drop.
    replace( i_table = i_table i_where = i_where ).
  ENDMETHOD.

  METHOD set.
    replace( i_table = i_table i_where = i_where i_field = i_field i_value = i_value ).
  ENDMETHOD.

  METHOD replace.
    " read the double, empty it, fill it again without these rows or with the new value
    DATA lr_rows TYPE REF TO data.
    DATA lr_stay TYPE REF TO data.
    FIELD-SYMBOLS <lt_rows> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <lt_stay> TYPE STANDARD TABLE.
    IF NOT line_exists( gt_names[ table_line = i_table ] ).
      cl_abap_unit_assert=>abort( |{ i_table } has no test double| ).
    ENDIF.
    CREATE DATA lr_rows TYPE STANDARD TABLE OF (i_table) WITH EMPTY KEY.
    CREATE DATA lr_stay TYPE STANDARD TABLE OF (i_table) WITH EMPTY KEY.
    ASSIGN lr_rows->* TO <lt_rows>.
    ASSIGN lr_stay->* TO <lt_stay>.
    DATA(lv_stay) = |NOT ( { i_where } )|.
    SELECT * FROM (i_table) WHERE (lv_stay) INTO TABLE @<lt_stay>.
    IF i_field IS NOT INITIAL.
      SELECT * FROM (i_table) WHERE (i_where) INTO TABLE @<lt_rows>.
      LOOP AT <lt_rows> ASSIGNING FIELD-SYMBOL(<ls_row>).
        ASSIGN COMPONENT i_field OF STRUCTURE <ls_row> TO FIELD-SYMBOL(<lv_field>).
        <lv_field> = i_value.
        APPEND <ls_row> TO <lt_stay>.
      ENDLOOP.
    ENDIF.
    go_db->get_double( i_table )->clear( ).
    IF <lt_stay> IS NOT INITIAL.
      insert( <lt_stay> ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.

