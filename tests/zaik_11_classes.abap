CLASS ltc_run_log DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " ZCL_AIK_RUN_LOG: runs saved and read again, and what counts as an installed project
  PRIVATE SECTION.
    CONSTANTS c_url TYPE string VALUE `https://github.com/o/core`.
    DATA mv_day TYPE i.
    METHODS setup.
    "! one finished run, each one a day later than the one before
    METHODS run IMPORTING i_mode TYPE csequence DEFAULT 'INSTALL' i_verdict TYPE csequence DEFAULT 'G' i_repos TYPE csequence DEFAULT 'XX------'
                          i_url TYPE csequence DEFAULT c_url i_test TYPE abap_bool OPTIONAL i_blocker TYPE csequence OPTIONAL
                          i_stayed TYPE abap_bool OPTIONAL i_root TYPE csequence DEFAULT c_root i_commit TYPE csequence OPTIONAL.
    METHODS projects RETURNING VALUE(rt) TYPE zcl_aik_run_log=>tt_project.
    METHODS no_tables FOR TESTING.
    METHODS saved_twice_is_one_run FOR TESTING.
    METHODS stopped_runs FOR TESTING.
    METHODS newest_installation FOR TESTING.
    METHODS uninstalled FOR TESTING.
    METHODS partly_uninstalled FOR TESTING.
    METHODS uninstall_with_a_rest FOR TESTING.
    METHODS stopped_by_a_blocker FOR TESTING.
    METHODS commit_of_an_earlier_run FOR TESTING.
    METHODS root_is_gone FOR TESTING.
ENDCLASS.

CLASS ltc_run_log IMPLEMENTATION.
  METHOD setup.
    CLEAR mv_day.
    fill( i_table = 'DD02L' i_rows = `TABNAME=ZAIK_RUN;AS4LOCAL=A|TABNAME=ZAIK_RUN_ITEM;AS4LOCAL=A` ).
  ENDMETHOD.

  METHOD run.
    mv_day += 1.
    DATA(lv_id) = |{ mv_day WIDTH = 32 ALIGN = RIGHT PAD = '0' }|.
    fill( i_table = 'ZAIK_RUN'
          i_rows = |RUN_ID={ lv_id };REPO_URL={ i_url };RUN_MODE={ i_mode };VERDICT={ i_verdict };REPOS={ i_repos };TEST_RUN={ i_test };| &&
                   |ROOT_PACKAGE={ i_root };COMMIT_SHA={ i_commit };STARTED_AT=2026120{ mv_day }120000;FINISHED_AT=2026120{ mv_day }120100| ).
    IF i_blocker IS NOT INITIAL.
      fill( i_table = 'ZAIK_RUN_ITEM' i_rows = |RUN_ID={ lv_id };LINE_NO=1;PRIO=0;CATEGORY={ i_blocker }| ).
    ENDIF.
    IF i_stayed = abap_true.
      fill( i_table = 'ZAIK_RUN_ITEM' i_rows = |RUN_ID={ lv_id };LINE_NO=2;PRIO=2;CATEGORY=UNINST_JOB_RUN| ).
    ENDIF.
  ENDMETHOD.

  METHOD projects.
    rt = zcl_aik_run_log=>installed_projects( ).
  ENDMETHOD.

  METHOD no_tables.
    run( ).
    cl_abap_unit_assert=>assert_true( zcl_aik_run_log=>available( ) ).
    ltd_tables=>drop( i_table = 'DD02L' i_where = |tabname = 'ZAIK_RUN_ITEM'| ).
    cl_abap_unit_assert=>assert_false( zcl_aik_run_log=>available( ) ).
    cl_abap_unit_assert=>assert_initial( projects( ) ).
  ENDMETHOD.

  METHOD saved_twice_is_one_run.
    DATA(ls_run) = VALUE zcl_aik_run_log=>ty_run( run_id = '0000000000000000000000000000000A' run_mode = 'INSTALL' verdict = 'Y' summary = 'first' ).
    zcl_aik_run_log=>write( is_run   = ls_run
                            it_items = VALUE #( ( run_id = ls_run-run_id line_no = 1 prio = 1 category = 'INACTIVE' )
                                                ( run_id = ls_run-run_id line_no = 2 category = 'REPO_PULL' prio = 0 ) ) ).
    cl_abap_unit_assert=>assert_equals( act = zcl_aik_run_log=>blocker( ls_run-run_id ) exp = `REPO_PULL` ).
    cl_abap_unit_assert=>assert_false( zcl_aik_run_log=>repo_stayed( ls_run-run_id ) ).
    " a click in the list saves the run again
    ls_run-verdict = 'G'.
    ls_run-summary = 'second'.
    zcl_aik_run_log=>write( is_run = ls_run it_items = VALUE #( ( run_id = ls_run-run_id line_no = 1 prio = 2 category = 'UNINST_JOB_RUN' ) ) ).
    SELECT verdict, summary FROM zaik_run INTO TABLE @DATA(lt_saved).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_saved ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lt_saved[ 1 ]-verdict exp = 'G' ).
    cl_abap_unit_assert=>assert_equals( act = lt_saved[ 1 ]-summary exp = 'second' ).
    SELECT COUNT(*) FROM zaik_run_item INTO @DATA(lv_items).
    cl_abap_unit_assert=>assert_equals( act = lv_items exp = 1 ).
    cl_abap_unit_assert=>assert_true( zcl_aik_run_log=>repo_stayed( ls_run-run_id ) ).
    cl_abap_unit_assert=>assert_initial( zcl_aik_run_log=>blocker( ls_run-run_id ) ).
  ENDMETHOD.

  METHOD stopped_runs.
    fill( i_table = 'ZAIK_RUN' i_rows = `RUN_ID=0000000000000000000000000000000A;STARTED_AT=20261201120000|RUN_ID=0000000000000000000000000000000B;STARTED_AT=20261201120000|` &&
                                        `RUN_ID=0000000000000000000000000000000C;STARTED_AT=20261201120000|RUN_ID=0000000000000000000000000000000D;FINISHED_AT=20261201120000;VERDICT=G` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_aik_run_log=>close_stale( i_keep   = '0000000000000000000000000000000A'
                                                                            i_parent = '0000000000000000000000000000000B' ) exp = 1 ).
    SELECT run_id, summary FROM zaik_run WHERE verdict = 'R' INTO TABLE @DATA(lt_stopped).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_stopped ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = |{ lt_stopped[ 1 ]-run_id }| exp = `0000000000000000000000000000000C` ).
    text_like( i_text = lt_stopped[ 1 ]-summary i_pattern = `Stopped without end time*` ).
  ENDMETHOD.

  METHOD newest_installation.
    run( i_repos = 'X-------' ).
    run( i_url = `https://github.com/O/Core.git` i_verdict = 'Y' ).
    run( i_repos = 'XXX-----' i_test = abap_true ).
    run( i_url = `https://github.com/o/other` ).
    DATA(lt_projects) = projects( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_projects ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 1 ]-repo_url exp = `https://github.com/o/other` ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 2 ]-repos exp = 'XX------' ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 2 ]-last_verdict exp = 'Y' ).
  ENDMETHOD.

  METHOD uninstalled.
    run( ).
    run( i_mode = 'UNINSTALL' ).
    cl_abap_unit_assert=>assert_initial( projects( ) ).
    " installed again
    run( ).
    cl_abap_unit_assert=>assert_equals( act = lines( projects( ) ) exp = 1 ).
    " an uninstall of a kit before 0.2 names no repositories
    run( i_mode = 'UNINSTALL' i_repos = '' ).
    cl_abap_unit_assert=>assert_initial( projects( ) ).
  ENDMETHOD.

  METHOD partly_uninstalled.
    run( i_repos = 'XXX-----' ).
    run( i_mode = 'UNINSTALL' i_repos = '-X------' ).
    DATA(lt_projects) = projects( ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 1 ]-repos exp = 'X-X-----' ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 1 ]-last_mode exp = 'UNINSTALL' ).
    " the second one removes the rest
    run( i_mode = 'UNINSTALL' i_repos = 'X-X-----' ).
    cl_abap_unit_assert=>assert_initial( projects( ) ).
  ENDMETHOD.

  METHOD uninstall_with_a_rest.
    " with errors, or while a job runs code of a repository: the project stays in the list
    run( ).
    run( i_mode = 'UNINSTALL' i_verdict = 'R' ).
    run( i_mode = 'UNINSTALL' i_stayed = abap_true ).
    DATA(lt_projects) = projects( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_projects ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 1 ]-repos exp = 'XX------' ).
  ENDMETHOD.

  METHOD stopped_by_a_blocker.
    run( ).
    run( i_mode = 'UNINSTALL' i_verdict = 'R' i_blocker = 'NO_REQUEST' ).
    DATA(lt_projects) = projects( ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 1 ]-last_mode exp = 'INSTALL' ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 1 ]-blocked_mode exp = 'UNINSTALL' ).
  ENDMETHOD.

  METHOD commit_of_an_earlier_run.
    " the newest run did not pull the entry repository
    run( i_commit = 'abc123' ).
    run( ).
    DATA(lt_projects) = projects( ).
    cl_abap_unit_assert=>assert_equals( act = lt_projects[ 1 ]-commit_sha exp = 'abc123' ).
  ENDMETHOD.

  METHOD root_is_gone.
    run( i_root = 'ZUT_GONE' ).
    cl_abap_unit_assert=>assert_initial( projects( ) ).
    " an old run without root: no repository in abapGit has this URL, so the root stays empty
    run( i_url = `https://github.com/zut-nobody/zut-nothing` i_root = '' ).
    DATA(lt_projects) = projects( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_projects ) exp = 1 ).
    cl_abap_unit_assert=>assert_initial( lt_projects[ 1 ]-root_package ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_descriptor_rules DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  " ZCL_AIK_DESCRIPTOR: rules the shipped tests leave out; nothing is read from GitHub here
  PRIVATE SECTION.
    CONSTANTS c_core TYPE string VALUE `{"name":"Core","url":"https://github.com/o/core","package":"ZCORE"}`.
    METHODS read IMPORTING i_more TYPE string DEFAULT `` i_repos TYPE string DEFAULT c_core i_packages TYPE string DEFAULT ``
                 EXPORTING es TYPE zcl_aik_descriptor=>ty_descriptor e_error TYPE string e_old TYPE string.
    METHODS wrong IMPORTING i_text TYPE string i_more TYPE string DEFAULT `` i_repos TYPE string DEFAULT c_core i_packages TYPE string DEFAULT ``.
    METHODS url_is_needed FOR TESTING.
    METHODS raw_urls FOR TESTING.
    METHODS repository_rules FOR TESTING.
    METHODS reference_rules FOR TESTING.
    METHODS uninstallable FOR TESTING.
    METHODS old_names FOR TESTING.
    METHODS old_and_new_name FOR TESTING.
    METHODS old_root_package FOR TESTING.
ENDCLASS.

CLASS ltc_descriptor_rules IMPLEMENTATION.
  METHOD read.
    zcl_aik_descriptor=>read( EXPORTING i_url  = ``
                                        i_json = |\{"schemaVersion":1,"packages":[{ i_packages }],"repositories":[{ i_repos }]{ i_more }\}|
                              IMPORTING es = es e_error = e_error e_old_names = e_old ).
  ENDMETHOD.

  METHOD wrong.
    read( EXPORTING i_more = i_more i_repos = i_repos i_packages = i_packages IMPORTING es = DATA(ls_desc) e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_error exp = i_text ).
    cl_abap_unit_assert=>assert_initial( ls_desc ).
  ENDMETHOD.

  METHOD url_is_needed.
    zcl_aik_descriptor=>read( EXPORTING i_url = `` i_json = `` IMPORTING e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_error exp = `Enter the URL*` ).
    zcl_aik_descriptor=>read( EXPORTING i_url = `https://example.com/o/core` i_json = `` IMPORTING e_error = lv_error ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_error exp = `*'https://example.com/o/core' is not a GitHub repository*` ).
  ENDMETHOD.

  METHOD raw_urls.
    cl_abap_unit_assert=>assert_equals( act = zcl_aik_descriptor=>raw_url( i_url = `https://github.com/o/core.git` i_branch = `dev` )
                                        exp = `https://raw.githubusercontent.com/o/core/dev/installer/installation-descriptor.json` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_aik_descriptor=>raw_url( ` https://example.com/my.json ` ) exp = `https://example.com/my.json` ).
  ENDMETHOD.

  METHOD repository_rules.
    wrong( i_repos = `{"name":"Core","url":"https://github.com/o/core"}` i_text = `*every entry needs name and package` ).
    wrong( i_repos = `{"name":"A name with more than forty characters in it","url":"https://github.com/o/core","package":"ZCORE"}`
           i_text  = `*name longer than 40 characters` ).
    wrong( i_repos = `{"name":"Core","url":"https://github.com/o/core","package":"ZCORE","initClass":"zcl init"}`
           i_text  = `*initClass 'zcl init' is no ABAP class name` ).
  ENDMETHOD.

  METHOD reference_rules.
    wrong( i_more = `,"references":[{"name":"Other"}]` i_text = `*references: every entry needs name and url` ).
    wrong( i_more = `,"references":[{"name":"A name with more than forty characters in it","url":"https://github.com/o/other"}]`
           i_text = `*reference*name longer than 40 characters` ).
    wrong( i_more = `,"references":[{"name":"Other","url":"https://example.com/o/other"}]` i_text = `*reference Other: url*` ).
    wrong( i_more = `,"references":[{"name":"Other","url":"https://github.com/o/core"}]` i_text = `*reference Other: also a repository*` ).
    " a repository may depend on a reference
    read( EXPORTING i_repos = `{"name":"Core","url":"https://github.com/o/core","package":"ZCORE","dependsOn":["Other"]}`
                    i_more  = `,"references":[{"name":"Other","url":"https://github.com/o/other"}]`
          IMPORTING es = DATA(ls_desc) e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_initial( lv_error ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-references[ 1 ]-name exp = `Other` ).
  ENDMETHOD.

  METHOD uninstallable.
    read( EXPORTING i_more = `,"uninstallable":false` IMPORTING es = DATA(ls_desc) ).
    cl_abap_unit_assert=>assert_false( ls_desc-uninstallable ).
    wrong( i_more = `,"uninstallable":"false"` i_text = `*expected true or false (without quotes)` ).
  ENDMETHOD.

  METHOD old_names.
    read( EXPORTING i_more     = `,"rootLanguageVersion":"standardAbap","manualContent":{"abapCloud":"zut_ac","standardAbap":"zut_nac"}`
                    i_packages = `{"name":"ZA","parent":"ROOT","languageVersion":"abapCloud"}`
          IMPORTING es = DATA(ls_desc) e_error = DATA(lv_error) e_old = DATA(lv_old) ).
    cl_abap_unit_assert=>assert_initial( lv_error ).
    cl_abap_unit_assert=>assert_equals( act = lv_old exp = `manualContent.abapCloud/standardAbap, rootLanguageVersion, packages[].languageVersion` ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-root_language_version exp = `NAC` ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-packages[ 1 ]-language_version exp = `AC` ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-fiori_auth_content-abap_cloud exp = `ZUT_AC` ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-fiori_auth_content-standard_abap exp = `ZUT_NAC` ).
    cl_abap_unit_assert=>assert_initial( ls_desc-manual_content ).
  ENDMETHOD.

  METHOD old_and_new_name.
    wrong( i_more = `,"templates":{"AC":"ZA","abapCloud":"ZB"}` i_text = `*templates names the same setting twice*` ).
    read( EXPORTING i_more = `,"templates":{"AC":"za","NAC":"zb"}` IMPORTING es = DATA(ls_desc) e_old = DATA(lv_old) ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-templates-abap_cloud exp = `ZA` ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-templates-standard_abap exp = `ZB` ).
    cl_abap_unit_assert=>assert_initial( lv_old ).
  ENDMETHOD.

  METHOD old_root_package.
    wrong( i_more = `,"rootPackage":"zroot"` i_packages = `{"name":"ZA","parent":"ZROOT"}` i_text = `*parent 'ZROOT' is the old rootPackage*` ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_gone_on_github DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  " #289: an object a pull brought and GitHub no longer has, told apart from one created in the system
  PRIVATE SECTION.
    METHODS gone IMPORTING it_files TYPE zcl_aik_abapgit=>tt_file_state RETURNING VALUE(r) TYPE abap_bool.
    METHODS pulled_and_gone FOR TESTING.
    METHODS created_here FOR TESTING.
    METHODS one_file_gone FOR TESTING.
    METHODS moved FOR TESTING.
    METHODS deleted_on_github FOR TESTING.
    METHODS nothing_to_judge FOR TESTING.
ENDCLASS.

CLASS ltc_gone_on_github IMPLEMENTATION.
  METHOD gone.
    r = zcl_aik_abapgit=>gone_on_github( it_files = it_files
                                         it_known = VALUE #( ( `/src/zold.prog.abap` ) ( `/src/zold.prog.xml` ) ) ).
  ENDMETHOD.

  METHOD pulled_and_gone.
    cl_abap_unit_assert=>assert_true( gone( VALUE #( lstate = 'A' ( file = `/src/zold.prog.abap` ) ( file = `/src/zold.prog.xml` ) ) ) ).
    " a file added here later (a translation) does not make it an object of its own
    cl_abap_unit_assert=>assert_true( gone( VALUE #( lstate = 'A' ( file = `/src/zold.prog.xml` ) ( file = `/src/zold.prog.i18n.de.po` ) ) ) ).
  ENDMETHOD.

  METHOD created_here.
    cl_abap_unit_assert=>assert_false( gone( VALUE #( lstate = 'A' ( file = `/src/zown.prog.abap` ) ( file = `/src/zown.prog.xml` ) ) ) ).
  ENDMETHOD.

  METHOD one_file_gone.
    cl_abap_unit_assert=>assert_false( gone( VALUE #( ( file = `/src/zold.prog.abap` lstate = 'A' ) ( file = `/src/zold.prog.xml` ) ) ) ).
    cl_abap_unit_assert=>assert_false( gone( VALUE #( ( file = `/src/zold.prog.xml` lstate = 'A' ) ( file = `/src/zold.prog.abap` rstate = 'M' ) ) ) ).
  ENDMETHOD.

  METHOD moved.
    cl_abap_unit_assert=>assert_false( gone( VALUE #( ( file = `/src/zold.prog.xml` lstate = 'A' moved = abap_true ) ) ) ).
  ENDMETHOD.

  METHOD deleted_on_github.
    cl_abap_unit_assert=>assert_true( gone( VALUE #( ( file = `/src/zown.prog.xml` rstate = 'D' ) ) ) ).
  ENDMETHOD.

  METHOD nothing_to_judge.
    cl_abap_unit_assert=>assert_false( gone( VALUE #( ) ) ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_stays_without_file DEFINITION FINAL INHERITING FROM ltc_db FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  " #315: GitHub has no file of it, still no pull deletes it
  PRIVATE SECTION.
    CONSTANTS c_v2 TYPE string VALUE `/ZUT/UI_V2                         0001`.
    METHODS stays IMPORTING i_object TYPE string it_gone TYPE string_table OPTIONAL RETURNING VALUE(r) TYPE abap_bool.
    METHODS bindings.
    METHODS namespace FOR TESTING.
    METHODS service_of_a_binding FOR TESTING.
    METHODS su22_of_a_binding FOR TESTING.
    METHODS binding_goes_as_well FOR TESTING.
    METHODS no_binding FOR TESTING.
    METHODS other_objects FOR TESTING.
ENDCLASS.

CLASS ltc_stays_without_file IMPLEMENTATION.
  METHOD stays.
    r = zcl_aik_abapgit=>stays_without_file( i_object = i_object it_gone = it_gone ).
  ENDMETHOD.

  METHOD bindings.
    object( i_object = 'SRVB' i_name = '/ZUT/UI_V4' ).
    object( i_object = 'SRVB' i_name = '/ZUT/UI_V2' ).
    fill( i_table = 'USOBHASH' i_rows = |NAME={ repeat( val = `A` occ = 30 ) };TYPE=HT;PGMID=R3TR;OBJECT=G4BA;OBJ_NAME=/ZUT/UI_V4\|| &&
                                        |NAME={ repeat( val = `B` occ = 30 ) };TYPE=HT;PGMID=R3TR;OBJECT=IWSV;OBJ_NAME={ c_v2 }\|| &&
                                        |NAME={ repeat( val = `C` occ = 30 ) };TYPE=HT;PGMID=R3TR;OBJECT=G4BA;OBJ_NAME=/ZUT/OTHER| ).
  ENDMETHOD.

  METHOD namespace.
    cl_abap_unit_assert=>assert_true( stays( `NSPC /ZUT/` ) ).
  ENDMETHOD.

  METHOD service_of_a_binding.
    bindings( ).
    cl_abap_unit_assert=>assert_true( stays( `G4BA /ZUT/UI_V4` ) ).
    cl_abap_unit_assert=>assert_true( stays( |IWSV { c_v2 }| ) ).
    cl_abap_unit_assert=>assert_true( stays( `IWMO /ZUT/UI_V2                      0001` ) ).
  ENDMETHOD.

  METHOD su22_of_a_binding.
    bindings( ).
    cl_abap_unit_assert=>assert_true( stays( |SUSH { repeat( val = `A` occ = 30 ) }HT| ) ).
    cl_abap_unit_assert=>assert_true( stays( |SUSH { repeat( val = `B` occ = 30 ) }HT| ) ).
    " values of a service without binding, and values nothing is known of
    cl_abap_unit_assert=>assert_false( stays( |SUSH { repeat( val = `C` occ = 30 ) }HT| ) ).
    cl_abap_unit_assert=>assert_false( stays( |SUSH { repeat( val = `D` occ = 30 ) }HT| ) ).
    cl_abap_unit_assert=>assert_false( stays( `SUSH SHORT` ) ).
  ENDMETHOD.

  METHOD binding_goes_as_well.
    bindings( ).
    cl_abap_unit_assert=>assert_false( stays( i_object = `G4BA /ZUT/UI_V4` it_gone = VALUE #( ( `SRVB /ZUT/UI_V4` ) ) ) ).
    cl_abap_unit_assert=>assert_true( stays( i_object = `G4BA /ZUT/UI_V4` it_gone = VALUE #( ( `SRVB /ZUT/UI_V2` ) ) ) ).
  ENDMETHOD.

  METHOD no_binding.
    cl_abap_unit_assert=>assert_false( stays( `G4BA /ZUT/UI_V4` ) ).
  ENDMETHOD.

  METHOD other_objects.
    bindings( ).
    cl_abap_unit_assert=>assert_false( stays( `CLAS /ZUT/UI_V4` ) ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_classrun_out DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  " what an initialization class writes becomes one line of text
  PRIVATE SECTION.
    METHODS lines_of_text FOR TESTING.
ENDCLASS.

CLASS ltc_classrun_out IMPLEMENTATION.
  METHOD lines_of_text.
    DATA(lo_out) = NEW lcl_classrun_out( ).
    DATA(lo_same) = lo_out->if_oo_adt_classrun_out~write( `3 texts` ).
    cl_abap_unit_assert=>assert_equals( act = lo_same exp = lo_out ).
    lo_out->if_oo_adt_classrun_out~write( data = 5 name = `Errors` ).
    cl_abap_unit_assert=>assert_char_cp( act = lo_out->text( ) exp = `3 texts | Errors: 5*` ).
    " a table goes in as JSON
    lo_out->if_oo_adt_classrun_out~write( data = VALUE string_table( ( `ZUT_A` ) ) name = `Objects` ).
    cl_abap_unit_assert=>assert_char_cp( act = lo_out->text( ) exp = `*Objects: {*ZUT_A*}*` ).
    cl_abap_unit_assert=>assert_char_cp( act = lo_out->if_oo_adt_classrun_out~get( data = `last` ) exp = `3 texts*| last` ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_only_text_differs DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  " #290: a package.devc.xml changed in its short text and nowhere else
  PRIVATE SECTION.
    METHODS differs IMPORTING i_local TYPE string i_remote TYPE string RETURNING VALUE(r) TYPE abap_bool.
    METHODS short_text FOR TESTING.
    METHODS more_than_the_text FOR TESTING.
    METHODS no_text FOR TESTING.
    METHODS not_readable FOR TESTING.
ENDCLASS.

CLASS ltc_only_text_differs IMPLEMENTATION.
  METHOD differs.
    r = zcl_aik_abapgit=>only_text_differs( i_local  = cl_abap_codepage=>convert_to( i_local )
                                            i_remote = cl_abap_codepage=>convert_to( i_remote ) ).
  ENDMETHOD.

  METHOD short_text.
    cl_abap_unit_assert=>assert_true( differs( i_local = `<DEVC><CTEXT>By hand</CTEXT></DEVC>` i_remote = `<DEVC><CTEXT>Core</CTEXT></DEVC>` ) ).
    cl_abap_unit_assert=>assert_false( differs( i_local = `<DEVC><CTEXT>Core</CTEXT></DEVC>` i_remote = `<DEVC><CTEXT>Core</CTEXT></DEVC>` ) ).
  ENDMETHOD.

  METHOD more_than_the_text.
    cl_abap_unit_assert=>assert_false( differs( i_local  = `<DEVC><CTEXT>By hand</CTEXT><MAINPACK>X</MAINPACK></DEVC>`
                                                i_remote = `<DEVC><CTEXT>Core</CTEXT></DEVC>` ) ).
  ENDMETHOD.

  METHOD no_text.
    cl_abap_unit_assert=>assert_false( differs( i_local = `<DEVC/>` i_remote = `<DEVC><CTEXT>Core</CTEXT></DEVC>` ) ).
    cl_abap_unit_assert=>assert_false( differs( i_local = `<DEVC><CTEXT>Core</CTEXT></DEVC>` i_remote = `<DEVC/>` ) ).
  ENDMETHOD.

  METHOD not_readable.
    " no UTF-8: in doubt more than the short text
    cl_abap_unit_assert=>assert_false( zcl_aik_abapgit=>only_text_differs( i_local = CONV #( 'FFFE' ) i_remote = CONV #( 'FF' ) ) ).
  ENDMETHOD.
ENDCLASS.

CLASS ltc_other_release DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  " #150: key stacks on repositories and apps - one descriptor, other repositories per release
  PRIVATE SECTION.
    DATA mv_here TYPE string.
    METHODS setup.
    "! an entry of repositories[]; I_MORE starts with a comma
    METHODS repo IMPORTING i_name TYPE string i_stacks TYPE string DEFAULT `` i_package TYPE string OPTIONAL i_more TYPE string DEFAULT ``
                 RETURNING VALUE(r) TYPE string.
    METHODS app IMPORTING i_stacks TYPE string DEFAULT `` i_title TYPE string DEFAULT `A` RETURNING VALUE(r) TYPE string.
    METHODS read IMPORTING i_repos TYPE string i_more TYPE string DEFAULT `` i_version TYPE i DEFAULT 2
                 EXPORTING es TYPE zcl_aik_descriptor=>ty_descriptor es_other TYPE zcl_aik_descriptor=>ty_descriptor e_error TYPE string.
    METHODS wrong IMPORTING i_repos TYPE string i_text TYPE string i_more TYPE string DEFAULT `` i_version TYPE i DEFAULT 2.
    METHODS right IMPORTING i_repos TYPE string i_more TYPE string DEFAULT `` i_version TYPE i DEFAULT 2
                  EXPORTING es TYPE zcl_aik_descriptor=>ty_descriptor es_other TYPE zcl_aik_descriptor=>ty_descriptor.
    METHODS version_one_as_before FOR TESTING.
    METHODS version_two_is_needed FOR TESTING.
    METHODS values_are_checked FOR TESTING.
    METHODS year_as_a_number FOR TESTING.
    METHODS other_repository_left_out FOR TESTING.
    METHODS one_name_per_release FOR TESTING.
    METHODS twice_on_one_release FOR TESTING.
    METHODS needs_another_release FOR TESTING.
    METHODS may_need_the_variant FOR TESTING.
    METHODS nothing_for_this_release FOR TESTING.
    METHODS release_not_known FOR TESTING.
    METHODS apps_per_release FOR TESTING.
    METHODS packages_go_along FOR TESTING.
    METHODS package_below_left_out FOR TESTING.
    METHODS cycle_on_this_release FOR TESTING.
    METHODS lists_without_common_year FOR TESTING.
ENDCLASS.

CLASS ltc_other_release IMPLEMENTATION.
  METHOD setup.
    mv_here = zcl_aik_descriptor=>system_year( ).
    cl_abap_unit_assert=>assert_not_initial( mv_here ).
  ENDMETHOD.

  METHOD repo.
    r = |\{"name":"{ i_name }","url":"https://github.com/o/{ to_lower( i_name ) }","package":"{ COND string( WHEN i_package IS INITIAL
      THEN |Z{ to_upper( i_name ) }| ELSE i_package ) }"{ COND string( WHEN i_stacks IS NOT INITIAL THEN |,"stacks":[{ i_stacks }]| ) }{ i_more }\}|.
  ENDMETHOD.

  METHOD app.
    r = |\{"serviceBinding":"ZUT_SRV","launchpadApp":\{"catalog":"ZC","semanticObject":"ZObj","action":"show","ui5AppId":"{ i_title }"\}| &&
        |{ COND string( WHEN i_stacks IS NOT INITIAL THEN |,"stacks":[{ i_stacks }]| ) }\}|.
  ENDMETHOD.

  METHOD read.
    zcl_aik_descriptor=>read( EXPORTING i_url = `` i_json = |\{"schemaVersion":{ i_version },"repositories":[{ i_repos }]{ i_more }\}|
                              IMPORTING es = es es_other = es_other e_error = e_error ).
  ENDMETHOD.

  METHOD wrong.
    read( EXPORTING i_repos = i_repos i_more = i_more i_version = i_version IMPORTING es = DATA(ls) es_other = DATA(ls_other) e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_error exp = i_text ).
    cl_abap_unit_assert=>assert_initial( ls ).
    cl_abap_unit_assert=>assert_initial( ls_other ).
  ENDMETHOD.

  METHOD right.
    read( EXPORTING i_repos = i_repos i_more = i_more i_version = i_version IMPORTING es = es es_other = es_other e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_initial( lv_error ).
  ENDMETHOD.

  METHOD version_one_as_before.
    " also what version 2 refuses: the same package twice
    right( EXPORTING i_version = 1 i_repos = |{ repo( `Core` ) },{ repo( i_name = `Demo` i_package = `ZCORE` ) }|
           IMPORTING es = DATA(ls_one) es_other = DATA(ls_other) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_one-repositories ) exp = 2 ).
    cl_abap_unit_assert=>assert_initial( ls_other ).
    " without the key both versions say the same
    right( EXPORTING i_version = 1 i_repos = |{ repo( `Core` ) },{ repo( `Demo` ) }| i_more = |,"apps":[{ app( ) }]| IMPORTING es = ls_one ).
    right( EXPORTING i_version = 2 i_repos = |{ repo( `Core` ) },{ repo( `Demo` ) }| i_more = |,"apps":[{ app( ) }]| IMPORTING es = DATA(ls_two) ).
    ls_two-schema_version = 1.
    cl_abap_unit_assert=>assert_equals( act = ls_two exp = ls_one ).
  ENDMETHOD.

  METHOD version_two_is_needed.
    wrong( i_version = 1 i_repos = repo( i_name = `Core` i_stacks = |"{ mv_here }"| ) i_text = `*repository Core: stacks here needs "schemaVersion": 2*` ).
    wrong( i_version = 1 i_repos = repo( `Core` ) i_more = |,"apps":[{ app( i_stacks = |"{ mv_here }"| ) }]|
           i_text = `*app ZUT_SRV ZObj-show: stacks here needs "schemaVersion": 2*` ).
  ENDMETHOD.

  METHOD values_are_checked.
    wrong( i_repos = repo( i_name = `Core` i_stacks = `"1899"` ) i_text = `*repository Core: stacks '1899' - valid values*` ).
    wrong( i_repos = repo( `Core` ) i_more = |,"apps":[{ app( i_stacks = `"2023","soon"` ) }]| i_text = `*app ZUT_SRV ZObj-show: stacks 'soon' - valid values*` ).
  ENDMETHOD.

  METHOD year_as_a_number.
    right( EXPORTING i_repos = |{ repo( i_name = `Core` i_stacks = mv_here ) },{ repo( i_name = `Old` i_stacks = `2020` ) }| IMPORTING es = DATA(ls_desc) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_desc-repositories ) exp = 1 ).
  ENDMETHOD.

  METHOD other_repository_left_out.
    right( EXPORTING i_repos = |{ repo( `Core` ) },{ repo( i_name = `Old` i_stacks = `"2020","cloud"` ) },| &&
                               |{ repo( i_name = `Here` i_stacks = |"2020","{ mv_here }"| ) }|
           IMPORTING es = DATA(ls_desc) es_other = DATA(ls_other) ).
    cl_abap_unit_assert=>assert_equals( act = concat_lines_of( table = VALUE string_table( FOR ls IN ls_desc-repositories ( ls-name ) ) sep = ` ` )
                                        exp = `Core Here` ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_other-repositories ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = ls_other-repositories[ 1 ]-package exp = `ZOLD` ).
  ENDMETHOD.

  METHOD one_name_per_release.
    right( EXPORTING i_repos = |{ repo( i_name = `Core` i_stacks = `"2020"` i_more = `,"branch":"old"` ) },| &&
                               |{ repo( i_name = `Core` i_stacks = |"{ mv_here }"| i_more = `,"branch":"here"` ) }|
           IMPORTING es = DATA(ls_desc) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_desc-repositories ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-repositories[ 1 ]-branch exp = `here` ).
  ENDMETHOD.

  METHOD twice_on_one_release.
    CONSTANTS c_text TYPE string VALUE `*same name or package - allowed only when both have stacks and no release is in both`.
    wrong( i_repos = |{ repo( i_name = `Core` i_stacks = `"2020","2021"` ) },{ repo( i_name = `CORE` i_stacks = `"2021"` i_package = `ZB` ) }| i_text = c_text ).
    wrong( i_repos = |{ repo( i_name = `Core` i_stacks = `"2020"` ) },{ repo( `Core` ) }| i_text = c_text ).
    wrong( i_repos = |{ repo( i_name = `Core` i_stacks = `"2020"` ) },{ repo( i_name = `Demo` i_package = `ZCORE` ) }| i_text = c_text ).
  ENDMETHOD.

  METHOD needs_another_release.
    wrong( i_repos = |{ repo( i_name = `Core` i_stacks = `"2020","2021"` ) },{ repo( i_name = `Demo` i_more = `,"dependsOn":["Core"]` ) }|
           i_text  = |*repository Demo: dependsOn 'Core' is for 2020, 2021 only (stacks), this system is { mv_here }| ).
    " both are for the other release: nothing to say
    right( i_repos = |{ repo( i_name = `Core` i_stacks = `"2020"` ) },{ repo( i_name = `Demo` i_stacks = `"2020"` i_more = `,"dependsOn":["Core"]` ) },| &&
                     repo( `Here` ) ).
  ENDMETHOD.

  METHOD may_need_the_variant.
    right( EXPORTING i_repos = |{ repo( i_name = `Core` i_stacks = `"2020"` ) },{ repo( i_name = `Core` i_stacks = |"{ mv_here }"| ) },| &&
                               repo( i_name = `Demo` i_more = `,"dependsOn":["Core"]` )
           IMPORTING es = DATA(ls_desc) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_desc-repositories ) exp = 2 ).
  ENDMETHOD.

  METHOD nothing_for_this_release.
    wrong( i_repos = repo( i_name = `Core` i_stacks = `"2020"` ) i_text = |*no repository is for the release of this system ({ mv_here })*| ).
  ENDMETHOD.

  METHOD release_not_known.
    " as for packages: nothing is left out - unless a repository stands there per release
    DATA(ls_desc) = VALUE zcl_aik_descriptor=>ty_descriptor( repositories = VALUE #( ( name = `Core` package = `ZCORE` )
      ( name = `Old` package = `ZOLD` stacks = VALUE #( ( `2020` ) ) ) ) ).
    cl_abap_unit_assert=>assert_initial( zcl_aik_descriptor=>for_release( EXPORTING i_year = `` CHANGING cs = ls_desc ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_desc-repositories ) exp = 2 ).
    APPEND VALUE #( name = `old` package = `ZOLD` stacks = VALUE #( ( `2021` ) ) ) TO ls_desc-repositories.
    cl_abap_unit_assert=>assert_char_cp( act = zcl_aik_descriptor=>for_release( EXPORTING i_year = `` CHANGING cs = ls_desc )
                                         exp = `repository Old stands there once per release*does not know the release of this system` ).
    " the same for an app
    ls_desc = VALUE #( repositories = VALUE #( ( name = `Core` package = `ZCORE` ) )
                       apps = VALUE #( ( service_binding = `ZAPP` stacks = VALUE #( ( `2020` ) ) ) ( service_binding = `ZOTHER` ) ) ).
    cl_abap_unit_assert=>assert_initial( zcl_aik_descriptor=>for_release( EXPORTING i_year = `` CHANGING cs = ls_desc ) ).
    APPEND VALUE #( service_binding = `ZAPP` stacks = VALUE #( ( `2021` ) ) ) TO ls_desc-apps.
    cl_abap_unit_assert=>assert_char_cp( act = zcl_aik_descriptor=>for_release( EXPORTING i_year = `` CHANGING cs = ls_desc )
                                         exp = `app ZAPP stands there once per release*does not know the release of this system` ).
  ENDMETHOD.

  METHOD apps_per_release.
    right( EXPORTING i_repos = repo( `Core` ) i_more = |,"apps":[{ app( i_stacks = `"2020"` i_title = `old` ) },{ app( i_stacks = |"{ mv_here }"| i_title = `here` ) }]|
           IMPORTING es = DATA(ls_desc) es_other = DATA(ls_other) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_desc-apps ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-apps[ 1 ]-launchpad_app-ui5_app_id exp = `here` ).
    cl_abap_unit_assert=>assert_equals( act = ls_other-apps[ 1 ]-launchpad_app-ui5_app_id exp = `old` ).
    wrong( i_repos = repo( `Core` ) i_more = |,"apps":[{ app( i_stacks = `"2020"` ) },{ app( ) }]|
           i_text  = `*app ZUT_SRV ZObj-show stands there twice*` ).
  ENDMETHOD.

  METHOD packages_go_along.
    right( EXPORTING i_repos = |{ repo( `Core` ) },{ repo( i_name = `Old` i_stacks = `"2020"` ) }|
                     i_more  = `,"packages":[{"name":"ZOLD_B","parent":"ZOLD_A"},{"name":"ZOLD_A","parent":"ZOLD"},{"name":"ZOLD","parent":"ROOT"},{"name":"ZCORE","parent":"ROOT"}]`
           IMPORTING es = DATA(ls_desc) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_desc-packages ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = ls_desc-packages[ 1 ]-name exp = `ZCORE` ).
    " the package of a variant that counts here stays
    right( EXPORTING i_repos = |{ repo( i_name = `Core` i_stacks = `"2020"` ) },{ repo( i_name = `Core` i_stacks = |"{ mv_here }"| ) }|
                     i_more  = `,"packages":[{"name":"ZCORE","parent":"ROOT"}]` IMPORTING es = ls_desc ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_desc-packages ) exp = 1 ).
  ENDMETHOD.

  METHOD package_below_left_out.
    wrong( i_repos = |{ repo( `Core` ) },{ repo( i_name = `Old` i_stacks = `"2020"` ) }| i_more = `,"packages":[{"name":"ZCORE","parent":"ZOLD"}]`
           i_text  = `*package ZCORE: parent 'ZOLD' belongs to a repository that is not for the release*give it another parent` ).
    wrong( i_repos = |{ repo( `Core` ) },{ repo( i_name = `Old` i_stacks = `"2020"` ) }|
           i_more  = `,"fioriAuthContent":{"AC":"ZFAC"},"packages":[{"name":"ZFAC","parent":"ZOLD"}]`
           i_text  = `*package ZFAC: parent 'ZOLD' belongs to*` ).
  ENDMETHOD.

  METHOD cycle_on_this_release.
    DATA(lv_b) = repo( i_name = `B` i_more = `,"dependsOn":["A"]` ).
    wrong( i_repos = |{ repo( i_name = `A` i_stacks = `"2020"` ) },{ repo( i_name = `A` i_stacks = |"{ mv_here }"| i_more = `,"dependsOn":["B"]` ) },{ lv_b }|
           i_text  = `*dependsOn cycle between*` ).
    right( i_repos = |{ repo( i_name = `A` i_stacks = `"2020"` i_more = `,"dependsOn":["B"]` ) },{ repo( i_name = `A` i_stacks = |"{ mv_here }"| ) },{ lv_b }| ).
  ENDMETHOD.

  METHOD lists_without_common_year.
    cl_abap_unit_assert=>assert_true( zcl_aik_descriptor=>exclude_each_other( it_one = VALUE #( ( `2023` ) ) it_two = VALUE #( ( `2025` ) ( `CLOUD` ) ) ) ).
    cl_abap_unit_assert=>assert_false( zcl_aik_descriptor=>exclude_each_other( it_one = VALUE #( ( `cloud` ) ) it_two = VALUE #( ( `2025` ) ( `CLOUD` ) ) ) ).
    cl_abap_unit_assert=>assert_false( zcl_aik_descriptor=>exclude_each_other( it_one = VALUE #( ) it_two = VALUE #( ( `2025` ) ) ) ).
    cl_abap_unit_assert=>assert_true( zcl_aik_descriptor=>is_for( it_stacks = VALUE #( ) i_year = `2025` ) ).
    cl_abap_unit_assert=>assert_true( zcl_aik_descriptor=>is_for( it_stacks = VALUE #( ( ` 2025 ` ) ) i_year = `2025` ) ).
    cl_abap_unit_assert=>assert_false( zcl_aik_descriptor=>is_for( it_stacks = VALUE #( ( `CLOUD` ) ) i_year = `2025` ) ).
  ENDMETHOD.
ENDCLASS.
