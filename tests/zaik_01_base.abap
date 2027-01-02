" Unit tests of ZAIK_INSTALL_AND_REPAIR with SAP's test doubles for database tables.
" Not part of the shipped report: tests/assemble.js appends the files of this folder to a copy of it (README.md).
CLASS ltc_db DEFINITION ABSTRACT FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " base class: every table the kit reads is an empty double; in it a small project below ZUT
  PROTECTED SECTION.
    CONSTANTS: c_root TYPE devclass VALUE 'ZUT',
               c_core TYPE devclass VALUE 'ZUT_CORE',
               c_demo TYPE devclass VALUE 'ZUT_DEMO',
               c_req  TYPE trkorr VALUE 'UTSK900001',
               c_task TYPE trkorr VALUE 'UTSK900002'.
    TYPES tt_tabname TYPE STANDARD TABLE OF tabname WITH EMPTY KEY.
    TYPES tt_seoclass TYPE STANDARD TABLE OF seoclass WITH EMPTY KEY.
    TYPES tt_tadir TYPE STANDARD TABLE OF tadir WITH EMPTY KEY.
    TYPES tt_tdevc TYPE STANDARD TABLE OF tdevc WITH EMPTY KEY.
    TYPES tt_e070 TYPE STANDARD TABLE OF e070 WITH EMPTY KEY.
    TYPES tt_e071 TYPE STANDARD TABLE OF e071 WITH EMPTY KEY.
    CLASS-DATA go_db TYPE REF TO if_osql_test_environment.
    CLASS-DATA gt_doubles TYPE tt_tabname.
    "! keeps the field lists read in CLASS_SETUP: a type nobody refers to loses them
    CLASS-DATA gt_types TYPE STANDARD TABLE OF REF TO cl_abap_structdescr WITH EMPTY KEY.
    DATA mo_git TYPE REF TO ltd_git.
    DATA mo_out TYPE REF TO ltd_outside.
    DATA mo TYPE REF TO lcl_kit.
    METHODS put IMPORTING it TYPE ANY TABLE.
    "! rows of any table: fields NAME=value separated by ;, rows by |
    METHODS fill IMPORTING i_table TYPE csequence i_rows TYPE csequence.
    METHODS json RETURNING VALUE(r) TYPE string.
    "! the project with one app, its catalog and one job catalog
    METHODS json_app RETURNING VALUE(r) TYPE string.
    "! service binding, group, hash and job catalog of JSON_APP in the system
    METHODS install_app IMPORTING i_json TYPE string OPTIONAL.
    METHODS new_kit IMPORTING i_json TYPE string OPTIONAL.
    METHODS object IMPORTING i_object TYPE csequence i_name TYPE csequence i_package TYPE csequence DEFAULT c_core
                             i_deleted TYPE abap_bool OPTIONAL.
    METHODS request IMPORTING i_request TYPE csequence DEFAULT c_req i_user TYPE csequence DEFAULT 'OTHER' i_status TYPE csequence DEFAULT 'D'
                              i_object TYPE csequence OPTIONAL i_name TYPE csequence OPTIONAL i_task_of TYPE csequence OPTIONAL.
    "! something outside the kit was asked for
    METHODS asked IMPORTING i_call TYPE csequence.
    METHODS text_like IMPORTING i_text TYPE csequence i_pattern TYPE csequence.
    METHODS row IMPORTING i_category TYPE csequence i_name TYPE csequence OPTIONAL
                RETURNING VALUE(rs) TYPE lcl_kit=>ty_issue.
    "! the row exists and its text fits the pattern
    METHODS says IMPORTING i_category TYPE csequence i_text TYPE csequence DEFAULT `*` i_name TYPE csequence OPTIONAL.
    METHODS none IMPORTING i_category TYPE csequence i_name TYPE csequence OPTIONAL.
  PRIVATE SECTION.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    "! ends all tests when a table is not replaced: a step would change the real one
    CLASS-METHODS only_doubles.
    "! the kit deletes from the tables OBJSL names: each one is a double or does not exist
    METHODS only_doubles_of_objects IMPORTING it TYPE STANDARD TABLE.
    METHODS setup.
ENDCLASS.

CLASS ltc_db IMPLEMENTATION.
  METHOD class_setup.
    DATA(lt_names) = VALUE tt_tabname(
      ( 'TADIR' ) ( 'TDEVC' ) ( 'TDEVCT' ) ( 'E070' ) ( 'E071' ) ( 'E07T' ) ( 'TLOCK' ) ( 'DWINACTIV' ) ( 'SEOCLASS' ) ( 'SEOCLASSTX' )
      ( 'SEOCOMPO' ) ( 'SEOCOMPODF' ) ( 'SEOMETAREL' ) ( 'DD01L' ) ( 'DD02L' ) ( 'DD04L' ) ( 'USOBHASH' ) ( 'USOBX_C' ) ( 'USOBT_C' )
      ( 'TRDIR' ) ( 'SUI_TM_MM_APP' ) ( 'SUI_TM_MM_CAT' ) ( 'BALHDR' ) ( 'WBCROSSGT' ) ( 'TBTCO' ) ( 'TBTCP' ) ( 'T000' ) ( 'RFCDES' ) ( 'RFCDOC' )
      ( 'AGR_DEFINE' ) ( 'AGR_USERS' ) ( 'AGR_BUFFI' ) ( '/UI2/PB_C_PAGE' ) ( '/UI2/PB_C_PAGEM' ) ( '/UI2/PB_C_CHIP' ) ( '/UI2/PB_C_CHIPM' )
      ( 'SOTR_HEAD' ) ( 'SOTR_HEADU' ) ( 'SOTR_USE' ) ( 'SOTR_USEU' ) ( 'DDLDEPENDENCY' ) ( 'DDFIELDANNO' ) ( 'TRNSPACE' ) ( 'TOBJ' ) ( 'TDDAT' )
      ( 'REPOSRC' ) ( 'DDDDLSRC' ) ( 'ACMDCLSRC' ) ( 'DDLXSRC' ) ( 'SRVDSRC' ) ( 'SRVB_HEAD' ) ( 'SRVB_BIND_TYPE' ) ( '/IWBEP/I_V4_MSGR' ) ( 'O2APPL' )
      ( 'ICFSERVICE' ) ( 'BALOBJ' ) ( 'OBJH' ) ( 'TOBC' )
      ( 'AGR_1251' ) ( 'APJ_D_JOB_EXE' ) ( '/IWFND/C_V4_MSGR' )
      ( 'ZAIK_RUN' ) ( 'ZAIK_RUN_ITEM' ) ( 'ABAP_LANGU_SWCMP' ) ( 'DDCDS_FROMCLAUSE' ) ( 'DDCDS_ASSOC_DEF' ) ( 'PROGDIR' ) ( 'OBJSL' ) ( '/UI5/APPIDX' ) ).
    SELECT tabname FROM dd02l FOR ALL ENTRIES IN @lt_names
      WHERE tabname = @lt_names-table_line AND as4local = 'A'
      INTO TABLE @DATA(lt_there).
    gt_doubles = VALUE #( FOR lv_there IN lt_there ( lv_there-tabname ) ).
    " SAP reads the fields of a table at the first insert, from DD02L too: read them before DD02L is a double
    LOOP AT gt_doubles INTO DATA(lv_name).
      DATA(lo_table) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_name( lv_name ) ).
      lo_table->get_ddic_field_list( EXCEPTIONS not_found = 1 no_ddic_type = 2 OTHERS = 3 ).
      IF sy-subrc <> 0.
        cl_abap_unit_assert=>abort( |{ lv_name } has no field list| ).
      ENDIF.
      APPEND lo_table TO gt_types.
    ENDLOOP.
    go_db = cl_osql_test_environment=>create( VALUE #( FOR lv_double IN gt_doubles ( CONV #( lv_double ) ) ) ).
    ltd_tables=>go_db = go_db.
    ltd_tables=>gt_names = gt_doubles.
    only_doubles( ).
  ENDMETHOD.

  METHOD only_doubles.
    " a new double is empty; a real table with rows shows them here, before the first test
    LOOP AT gt_doubles INTO DATA(lv_table).
      SELECT SINGLE @abap_true FROM (lv_table) INTO @DATA(lv_real).
      IF sy-subrc = 0.
        cl_abap_unit_assert=>abort( |{ lv_table } is not replaced by a test double| ).
      ENDIF.
    ENDLOOP.
    " what the kit changes itself has to be in the list
    LOOP AT VALUE tt_tabname( ( 'TADIR' ) ( 'TDEVC' ) ( 'DD02L' ) ( 'DDDDLSRC' ) ( 'ZAIK_RUN' ) ( 'ZAIK_RUN_ITEM' ) ( 'OBJSL' ) ) INTO lv_table.
      IF NOT line_exists( gt_doubles[ table_line = lv_table ] ).
        cl_abap_unit_assert=>abort( |{ lv_table } has no test double| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD only_doubles_of_objects.
    LOOP AT it ASSIGNING FIELD-SYMBOL(<ls_part>).
      ASSIGN COMPONENT 'TOBJ_NAME' OF STRUCTURE <ls_part> TO FIELD-SYMBOL(<lv_name>).
      DATA(lv_table) = CONV tabname( <lv_name> ).
      CHECK NOT line_exists( gt_doubles[ table_line = lv_table ] ).
      cl_abap_typedescr=>describe_by_name( EXPORTING p_name = lv_table EXCEPTIONS type_not_found = 1 OTHERS = 2 ).
      IF sy-subrc = 0.
        cl_abap_unit_assert=>abort( |{ lv_table } has no test double| ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD class_teardown.
    ROLLBACK WORK.
    go_db->destroy( ).
  ENDMETHOD.

  METHOD setup.
    go_db->clear_doubles( ).
    SELECT SINGLE @abap_true FROM t000 INTO @DATA(lv_real).    " never empty in a system
    IF sy-subrc = 0.
      cl_abap_unit_assert=>abort( `The tables are not replaced by test doubles` ).
    ENDIF.
    CLEAR: p_uninst, p_branch, p_role, p_rolds, p_bcat, p_fac, p_facnac, p_tplac, p_tplnac, p_trkorr, p_rltrk, p_url, p_desc,
           p_kitchk, p_kitupd, p_kitonl, p_wl, p_target, s_pref, s_pref[], s_go, s_go[], s_root, s_root[].
    p_test = abap_true.
    p_inst = abap_true.
    p_lpdev = abap_true.
    p_all = c_root.
    s_pref[] = VALUE #( ( sign = 'I' option = 'CP' low = 'ZUT*' ) ).
    put( VALUE tt_tdevc( ( devclass = c_root ) ( devclass = c_core parentcl = c_root ) ( devclass = c_demo parentcl = c_root ) ) ).
    mo_git = NEW #( ).
    mo_out = NEW #( ).
    lcl_kit=>go_outside = mo_out.
    mo_git->mt_repos = VALUE #( branch = `refs/heads/main` ( package = c_core url = `https://github.com/o/core` )
                                                            ( package = c_demo url = `https://github.com/o/demo` ) ).
    new_kit( ).
  ENDMETHOD.

  METHOD put.
    ltd_tables=>insert( it ).
  ENDMETHOD.

  METHOD fill.
    DATA lr_table TYPE REF TO data.
    FIELD-SYMBOLS <lt_table> TYPE STANDARD TABLE.
    CREATE DATA lr_table TYPE STANDARD TABLE OF (i_table) WITH EMPTY KEY.
    ASSIGN lr_table->* TO <lt_table>.
    SPLIT i_rows AT '|' INTO TABLE DATA(lt_rows).
    LOOP AT lt_rows INTO DATA(lv_row).
      APPEND INITIAL LINE TO <lt_table> ASSIGNING FIELD-SYMBOL(<ls_row>).
      DATA(lt_fields) = VALUE string_table( ).
      SPLIT lv_row AT ';' INTO TABLE lt_fields.
      LOOP AT VALUE string_table( ( `MANDT` ) ( `CLIENT` ) ) INTO DATA(lv_client).
        ASSIGN COMPONENT lv_client OF STRUCTURE <ls_row> TO FIELD-SYMBOL(<lv_value>).
        IF sy-subrc = 0.
          <lv_value> = sy-mandt.
        ENDIF.
      ENDLOOP.
      LOOP AT lt_fields INTO DATA(lv_field).
        SPLIT lv_field AT '=' INTO DATA(lv_name) DATA(lv_value).
        ASSIGN COMPONENT lv_name OF STRUCTURE <ls_row> TO <lv_value>.
        IF sy-subrc <> 0.
          cl_abap_unit_assert=>fail( |{ i_table } has no field { lv_name }| ).
        ENDIF.
        <lv_value> = lv_value.
      ENDLOOP.
    ENDLOOP.
    IF i_table = 'OBJSL'.
      only_doubles_of_objects( <lt_table> ).
    ENDIF.
    put( <lt_table> ).
  ENDMETHOD.

  METHOD json_app.
    r = replace( val = json( ) sub = `"packages":[]` with = `"packages":[],"launchpad":{"catalogs":[{"id":"ZUT_CAT","titles":[{"langu":"E","title":"UT"}]}],` &&
      `"role":"ZUT_ROLE","businessCatalog":"ZUT_BC"},"apps":[{"serviceBinding":"ZUT_SRV","launchpadApp":{"catalog":"ZUT_CAT",` &&
      `"semanticObject":"ZUTObject","action":"display","ui5AppId":"zut.app","bsp":"ZUT_BSP","texts":[{"langu":"E","title":"My app"}]},` &&
      `"su24":{"object":"G4BA","name":"ZUT_SRV","authorizations":[{"object":"Z_UT","okflag":"Y","fields":[{"field":"ACTVT","values":["03"]}]}]}}],` &&
      `"jobCatalogs":[{"jobCatalog":"ZUT_JOB","su24":{"object":"SAJC","name":"ZUT_JOB","authorizations":[]}}]` ).
  ENDMETHOD.

  METHOD install_app.
    object( i_object = 'SRVB' i_name = 'ZUT_SRV' ).
    object( i_object = 'G4BA' i_name = 'ZUT_SRV' ).
    object( i_object = 'SAJC' i_name = 'ZUT_JOB' ).
    fill( i_table = 'USOBHASH' i_rows = `NAME=HASHSRV;TYPE=HT;PGMID=R3TR;OBJECT=G4BA;OBJ_NAME=ZUT_SRV|NAME=HASHJOB;TYPE=HT;PGMID=R3TR;OBJECT=SAJC;OBJ_NAME=ZUT_JOB` ).
    new_kit( COND #( WHEN i_json IS INITIAL THEN json_app( ) ELSE i_json ) ).
  ENDMETHOD.

  METHOD json.
    r = `{"schemaVersion":1,"packages":[],"repositories":[` &&
        `{"name":"Core","url":"https://github.com/o/core","package":"` && c_core && `"},` &&
        `{"name":"Demo","url":"https://github.com/o/demo","package":"` && c_demo && `","dependsOn":["Core"]}]}`.
  ENDMETHOD.

  METHOD asked.
    LOOP AT mo_out->mt_calls TRANSPORTING NO FIELDS WHERE table_line CP i_call.
      RETURN.
    ENDLOOP.
    cl_abap_unit_assert=>fail( |{ i_call } not asked, but { concat_lines_of( table = mo_out->mt_calls sep = `; ` ) }| ).
  ENDMETHOD.

  METHOD text_like.
    cl_abap_unit_assert=>assert_char_cp( act = CONV string( i_text ) exp = CONV string( i_pattern ) ).
  ENDMETHOD.

  METHOD new_kit.
    mo = lcl_kit=>run_with( io_git = mo_git i_json = COND #( WHEN i_json IS INITIAL THEN json( ) ELSE i_json )
                            it_repos = VALUE #( ( `CORE` ) ( `DEMO` ) ) ).
  ENDMETHOD.

  METHOD object.
    put( VALUE tt_tadir( ( pgmid = 'R3TR' object = i_object obj_name = i_name devclass = i_package delflag = i_deleted ) ) ).
  ENDMETHOD.

  METHOD request.
    put( VALUE tt_e070( ( trkorr = i_request as4user = i_user trstatus = i_status strkorr = i_task_of trfunction = 'K' ) ) ).
    IF i_object IS NOT INITIAL.
      put( VALUE tt_e071( ( trkorr = i_request as4pos = 1 pgmid = 'R3TR' object = i_object obj_name = i_name ) ) ).
    ENDIF.
  ENDMETHOD.

  METHOD row.
    LOOP AT mo->mt_issues INTO rs WHERE category = i_category.
      IF i_name IS INITIAL OR rs-obj_name = i_name.
        RETURN.
      ENDIF.
    ENDLOOP.
    CLEAR rs.
    cl_abap_unit_assert=>fail( |no row { i_category } { i_name }, but: | &&
      REDUCE string( INIT t = `` FOR ls IN mo->mt_issues NEXT t = |{ t }{ ls-category } { ls-obj_name }; | ) ).
  ENDMETHOD.

  METHOD says.
    cl_abap_unit_assert=>assert_char_cp( act = CONV string( row( i_category = i_category i_name = i_name )-info ) exp = i_text ).
  ENDMETHOD.

  METHOD none.
    LOOP AT mo->mt_issues INTO DATA(ls_row) WHERE category = i_category.
      CHECK i_name IS INITIAL OR ls_row-obj_name = i_name.
      cl_abap_unit_assert=>fail( |{ ls_row-category } { ls_row-obj_name }: { ls_row-info }| ).
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
