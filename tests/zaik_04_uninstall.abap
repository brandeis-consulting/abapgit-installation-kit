CLASS ltc_uninstall_db DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " what the uninstall plans, step by step; nothing is deleted: only the plan is tested
  PRIVATE SECTION.
    METHODS setup.
    METHODS lock IMPORTING i_object TYPE csequence i_name TYPE csequence i_request TYPE csequence DEFAULT c_req.
    METHODS action IMPORTING i_category TYPE csequence i_name TYPE csequence RETURNING VALUE(r) TYPE string.
    METHODS demo_before_core FOR TESTING.
    METHODS then_empty_packages FOR TESTING.
    METHODS registration_alone FOR TESTING.
    METHODS all_gone_nothing_planned FOR TESTING.
    METHODS recording_stops_the_real_run FOR TESTING.
    METHODS both_requests_are_named FOR TESTING.
    METHODS nothing_selected FOR TESTING.
    METHODS abapgit_missing FOR TESTING.
    METHODS kept_repository_keeps_the_used FOR TESTING.
    METHODS abapgit_cannot_say FOR TESTING.
    METHODS foreign_package_below FOR TESTING.
    METHODS foreign_below_fac_package FOR TESTING.
    METHODS received_namespace_stays FOR TESTING.
    METHODS own_request_is_merged FOR TESTING.
    METHODS foreign_request_locks FOR TESTING.
    METHODS own_and_foreign_request FOR TESTING.
    METHODS lock_outside_the_repositories FOR TESTING.
    METHODS duplicate_entries_are_named FOR TESTING.
    METHODS different_routes_stop FOR TESTING.
    METHODS request_with_other_target FOR TESTING.
    METHODS used_by_cds_view FOR TESTING.
    METHODS used_by_value_help FOR TESTING.
    METHODS used_by_classes FOR TESTING.
    METHODS go_despite_usage FOR TESTING.
    METHODS launchpad_goes_first FOR TESTING.
    METHODS catalog_used_elsewhere FOR TESTING.
    METHODS running_job_waits FOR TESTING.
    METHODS scheduled_job_goes_first FOR TESTING.
    METHODS application_logs_go_first FOR TESTING.
    METHODS kept_authorization_object FOR TESTING.
    METHODS inactive_version_of_others FOR TESTING.
    METHODS drafts_named_before_all_steps FOR TESTING.
    METHODS own_draft_is_no_warning FOR TESTING.
    METHODS rest_below_the_root FOR TESTING.
    METHODS empty_rest_below_the_root FOR TESTING.
    METHODS what_is_left_is_named FOR TESTING.
    METHODS left_waits_for_the_go FOR TESTING.
    METHODS lock_ways_out FOR TESTING.
ENDCLASS.

CLASS ltc_uninstall_db IMPLEMENTATION.
  METHOD setup.
    p_uninst = abap_true.
    put( VALUE tt_seoclass( ( clsname = 'ZCL_ABAPGIT_REPO_SRV' ) ) ).
    fill( i_table = 'TRDIR' i_rows = `NAME=ZFAD_APP_DEPLOYER` ).
  ENDMETHOD.

  METHOD lock.
    fill( i_table = 'TLOCK' i_rows = |OBJECT={ i_object };LOKEY={ i_name };HIKEY={ i_name };TRKORR={ i_request }| ).
  ENDMETHOD.

  METHOD action.
    r = row( i_category = i_category i_name = i_name )-action.
  ENDMETHOD.

  METHOD demo_before_core.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT_DEMO' i_package = c_demo ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_OBJ' i_name = c_demo i_text = `Demo: 1 object(s) in 1 package(s) - deleted with their data` ).
    says( i_category = 'UNINST_WAITING' i_name = c_core i_text = `Core waits*` ).
  ENDMETHOD.

  METHOD then_empty_packages.
    mo_git->mt_repos = VALUE #( ).
    mo->detect_uninstall( ).
    cl_abap_unit_assert=>assert_equals( act = action( i_category = 'UNINST_PKG' i_name = c_demo ) exp = `Delete packages` ).
  ENDMETHOD.

  METHOD registration_alone.
    go_db->clear_doubles( ).
    put( VALUE tt_seoclass( ( clsname = 'ZCL_ABAPGIT_REPO_SRV' ) ) ).
    mo->detect_uninstall( ).
    cl_abap_unit_assert=>assert_equals( act = action( i_category = 'UNINST_REPO' i_name = c_demo ) exp = `Unregister in abapGit` ).
  ENDMETHOD.

  METHOD all_gone_nothing_planned.
    go_db->clear_doubles( ).
    put( VALUE tt_seoclass( ( clsname = 'ZCL_ABAPGIT_REPO_SRV' ) ) ).
    put( VALUE tt_tdevc( ( devclass = c_root ) ) ).
    mo_git->mt_repos = VALUE #( ).
    mo->detect_uninstall( ).
    cl_abap_unit_assert=>assert_initial( mo->mt_issues ).
  ENDMETHOD.

  METHOD recording_stops_the_real_run.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_SUB' parentcl = c_core korrflag = abap_true ) ) ).
    mo->detect_uninstall( ).
    says( i_category = 'NO_REQUEST' i_text = `Package ZUT_CORE_SUB records changes: the real uninstall needs*` ).
    CLEAR mo->mt_issues.
    p_test = abap_false.
    mo->detect_uninstall( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'NO_REQUEST' )-status exp = lcl_kit=>c_failed ).
    none( 'UNINST_OBJ' ).
  ENDMETHOD.

  METHOD both_requests_are_named.
    " the client records customizing and the packages record changes: both rows at once, nothing planned
    fill( i_table = 'T000' i_rows = |MANDT={ sy-mandt };CCCORACTIV=1| ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_SUB' parentcl = c_core korrflag = abap_true ) ) ).
    p_lpdev = abap_false.
    p_role = 'ZUT_ROLE'.
    p_test = abap_false.
    mo->detect_uninstall( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'NO_ROLE_REQ' )-prio exp = 0 ).
    cl_abap_unit_assert=>assert_equals( act = row( 'NO_REQUEST' )-prio exp = 0 ).
    none( 'UNINST_OBJ' ).
    none( 'UNINST_PKG' ).
  ENDMETHOD.

  METHOD nothing_selected.
    CLEAR mo->mt_repo_sel.
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_NONE' ).
  ENDMETHOD.

  METHOD abapgit_missing.
    go_db->clear_doubles( ).
    put( VALUE tt_tdevc( ( devclass = c_root ) ( devclass = c_core parentcl = c_root ) ) ).
    mo->detect_uninstall( ).
    says( i_category = 'REPO_ERROR' i_text = `abapGit developer version missing*` ).
  ENDMETHOD.

  METHOD kept_repository_keeps_the_used.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    mo->mt_repo_sel = VALUE #( ( `CORE` ) ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_KEPT' i_name = c_demo i_text = `Demo stay installed, so Core stays*` ).
    says( i_category = 'UNINST_WAITING' i_name = c_core ).
  ENDMETHOD.

  METHOD abapgit_cannot_say.
    " cached answer of abapGit
    mo->mt_foreign = VALUE #( ( |{ c_core }\|not known to be the project's - abapGit could not say who holds it (dump)| ) ).
    mo->detect_uninstall( ).
    says( i_category = 'REPO_FOREIGN' i_name = c_core i_text = `Core: *nothing is uninstalled; run again when abapGit answers` ).
    none( 'UNINST_OBJ' ).
    none( 'UNINST_PKG' ).
  ENDMETHOD.

  METHOD foreign_package_below.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_X' parentcl = c_core ) ) ).
    APPEND VALUE #( package = 'ZUT_CORE_X' url = `https://github.com/other/x` ) TO mo_git->mt_repos.
    mo->detect_uninstall( ).
    says( i_category = 'REPO_NAMESPACE' i_name = c_core i_text = `Core: below ZUT_CORE lies ZUT_CORE_X (registered in abapGit for https://github.com/other/x)*nothing is uninstalled*` ).
    none( 'UNINST_OBJ' ).
  ENDMETHOD.

  METHOD foreign_below_fac_package.
    p_fac = 'ZUT_FAC'.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_FAC' parentcl = c_root ) ( devclass = 'ZUT_FAC_X' parentcl = 'ZUT_FAC' ) ) ).
    APPEND VALUE #( package = 'ZUT_FAC_X' url = `https://github.com/other/x` ) TO mo_git->mt_repos.
    mo->detect_uninstall( ).
    says( i_category = 'REPO_NAMESPACE' i_name = 'ZUT_FAC' i_text = `Below ZUT_FAC lies ZUT_FAC_X*nothing is uninstalled*` ).
  ENDMETHOD.

  METHOD received_namespace_stays.
    p_url = `https://github.com/o/entry`.
    new_kit( replace( val = json( ) sub = c_demo with = `/ZUT/DEMO` occ = 0 ) ).
    fill( i_table = 'TRNSPACE' i_rows = `NAMESPACE=/ZUT/;ROLE=C` ).
    put( VALUE tt_tdevc( ( devclass = '/ZUT/DEMO' parentcl = c_root ) ) ).
    mo_git->mt_repos[ 2 ]-package = '/ZUT/DEMO'.
    mo->detect_uninstall( ).
    says( i_category = 'REPO_NAMESPACE' i_name = '/ZUT/DEMO' i_text = `*namespace /ZUT/, which this system only receives - not uninstalled*` ).
  ENDMETHOD.

  METHOD own_request_is_merged.
    p_trkorr = 'UTSK900009'.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    request( i_request = 'UTSK900009' ).
    request( i_user = sy-uname ).
    request( i_request = c_task i_task_of = c_req i_user = sy-uname i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    lock( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' i_request = c_task ).
    mo->detect_uninstall( ).
    cl_abap_unit_assert=>assert_equals( act = action( i_category = 'UNINST_COLLECT' i_name = c_req ) exp = `Merge into UTSK900009 (SE09)` ).
    none( 'UNINST_OBJ' ).
  ENDMETHOD.

  METHOD foreign_request_locks.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    request( ).
    lock( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_LOCKED' i_name = c_core i_text = `Core: 1 object(s) locked in open request ` && c_req && ` (OTHER): CLAS ZCL_UT_CORE - release ` && c_req && `*` ).
    none( 'UNINST_OBJ' ).
  ENDMETHOD.

  METHOD own_and_foreign_request.
    " a merge of the own request does not help while someone else holds an object
    p_trkorr = 'UTSK900009'.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT_MORE' ).
    request( i_request = 'UTSK900009' ).
    request( ).
    lock( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    request( i_request = 'UTSK900008' i_user = sy-uname i_object = 'CLAS' i_name = 'ZCL_UT_MORE' ).
    lock( i_object = 'CLAS' i_name = 'ZCL_UT_MORE' i_request = 'UTSK900008' ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_LOCKED' i_name = c_core i_text = `Core: *(OTHER)*` ).
    none( 'UNINST_COLLECT' ).
    none( 'UNINST_OBJ' ).
  ENDMETHOD.

  METHOD lock_outside_the_repositories.
    p_fac = 'ZUT_FAC'.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_FAC' parentcl = c_root ) ) ).
    object( i_object = 'UIAC' i_name = 'ZUT_CAT' i_package = 'ZUT_FAC' ).
    request( ).
    lock( i_object = 'UIAC' i_name = 'ZUT_CAT' ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_LOCKED' i_name = c_root i_text = `Root tree (Fiori and authorization content): 1 object(s) locked*` ).
  ENDMETHOD.

  METHOD duplicate_entries_are_named.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    request( i_user = sy-uname i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    put( VALUE tt_e071( ( trkorr = c_req as4pos = 2 pgmid = 'R3TR' object = 'CLAS' obj_name = 'ZCL_UT_CORE' ) ) ).
    lock( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    DATA(lv_locks) = mo->tree_locks( i_package = c_core ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_locks exp = `*your own request: enter it in P_TRKORR - it holds 1 duplicate entry (e.g. CLAS ZCL_UT_CORE*` ).
  ENDMETHOD.

  METHOD different_routes_stop.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_1' parentcl = c_core korrflag = abap_true pdevclass = 'ZLA1' )
                         ( devclass = 'ZUT_CORE_2' parentcl = c_core korrflag = abap_true ) ) ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_ROUTE' i_name = c_core i_text = `Core: packages record into different routes (*ZLA1*)` ).
  ENDMETHOD.

  METHOD request_with_other_target.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_1' parentcl = c_core korrflag = abap_true ) ) ).
    p_trkorr = c_req.
    p_uninst = abap_true.
    cl_abap_unit_assert=>assert_equals( act = mo->transport_mix( c_core ) exp = |request { c_req } does not exist| ).
    put( VALUE tt_e070( ( trkorr = c_req trstatus = 'D' tarsystem = 'PRD' ) ( trkorr = c_task strkorr = c_req trstatus = 'D' ) ) ).
    cl_abap_unit_assert=>assert_char_cp( act = mo->transport_mix( c_core ) exp = `packages are local, request * has target PRD: use a local request` ).
    " a task: the target of its request counts
    p_trkorr = c_task.
    cl_abap_unit_assert=>assert_char_cp( act = mo->transport_mix( c_core ) exp = `*has target PRD*` ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_DEMO_1' parentcl = c_demo korrflag = abap_true pdevclass = 'ZLA1' ) ) ).
    cl_abap_unit_assert=>assert_initial( mo->transport_mix( c_demo ) ).
    put( VALUE tt_e070( ( trkorr = 'UTSK900009' trstatus = 'D' ) ) ).
    p_trkorr = 'UTSK900009'.
    cl_abap_unit_assert=>assert_char_cp( act = mo->transport_mix( c_demo ) exp = `packages have transport layer ZLA1, request UTSK900009 is local*` ).
  ENDMETHOD.

  METHOD used_by_cds_view.
    object( i_object = 'DDLS' i_name = 'ZUT_I_VIEW' ).
    object( i_object = 'DDLS' i_name = 'ZOTHER_VIEW' i_package = 'ZOTHER' ).
    fill( i_table = 'DDLDEPENDENCY' i_rows = `DDLNAME=ZUT_I_VIEW;OBJECTNAME=ZUT_I_VIEWNAME;STATE=A;OBJECTTYPE=STOB|` &&
                                             `DDLNAME=ZOTHER_VIEW;OBJECTNAME=ZOTHER_VIEW;STATE=A;OBJECTTYPE=STOB` ).
    fill( i_table = 'DDCDS_FROMCLAUSE' i_rows = `ENTITY_NAME=ZOTHER_VIEW;AS4LOCAL=A;BASE_OBJ_NAME=ZUT_I_VIEWNAME` ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_USED' i_name = c_core i_text = `Core: 1 object(s) outside the project use it*DDLS ZOTHER_VIEW (ZOTHER)` ).
    none( 'UNINST_OBJ' ).
  ENDMETHOD.

  METHOD used_by_value_help.
    object( i_object = 'DDLS' i_name = 'ZUT_I_VIEW' ).
    object( i_object = 'DDLS' i_name = 'ZOTHER_VIEW' i_package = 'ZOTHER' ).
    fill( i_table = 'DDLDEPENDENCY' i_rows = `DDLNAME=ZOTHER_VIEW;OBJECTNAME=ZOTHER_VIEW;STATE=A;OBJECTTYPE=STOB` ).
    fill( i_table = 'DDFIELDANNO' i_rows = `STRUCOBJN=ZOTHER_VIEW;LFIELDNAME=F1;NAME=CONSUMPTION.VALUEHELPDEFINITION$1$.ENTITY.NAME;VALUE='zut_i_view'` ).
    cl_abap_unit_assert=>assert_char_cp( act = mo->used_outside( i_package = c_core ) exp = `1 object(s)*DDLS ZOTHER_VIEW (ZOTHER)` ).
  ENDMETHOD.

  METHOD used_by_classes.
    object( i_object = 'CLAS' i_name = 'ZCL_UT' ).
    object( i_object = 'CLAS' i_name = 'ZCL_USER' i_package = 'ZOTHER' ).
    object( i_object = 'CLAS' i_name = 'ZCL_NEXT' i_package = 'ZOTHER' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT_DEMO' i_package = c_demo ).
    fill( i_table = 'WBCROSSGT' i_rows = `OTYPE=TY;NAME=ZCL_UT;INCLUDE=ZCL_USER======================CM001|OTYPE=TY;NAME=ZCL_USER;INCLUDE=ZCL_NEXT======================CU|` &&
                                         `OTYPE=TY;NAME=ZCL_UT;INCLUDE=ZCL_UT_DEMO===================CU` ).
    " the demo is part of the project; who uses the user breaks as well
    cl_abap_unit_assert=>assert_equals( act = mo->used_outside( i_package = c_core )
      exp = `2 object(s) outside the project use it (directly or through each other): CLAS ZCL_USER (ZOTHER), CLAS ZCL_NEXT (ZOTHER, indirect)` ).
  ENDMETHOD.

  METHOD go_despite_usage.
    s_go[] = VALUE #( ( sign = 'I' option = 'EQ' low = 'UNINST_USED' ) ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT' i_package = c_demo ).
    object( i_object = 'CLAS' i_name = 'ZCL_USER' i_package = 'ZOTHER' ).
    fill( i_table = 'WBCROSSGT' i_rows = `OTYPE=TY;NAME=ZCL_UT;INCLUDE=ZCL_USER======================CM001` ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_IGNORED' i_name = c_demo i_text = `*these break: *CLAS ZCL_USER*` ).
    says( i_category = 'UNINST_OBJ' i_name = c_demo ).
  ENDMETHOD.

  METHOD launchpad_goes_first.
    install_app( ).
    p_uninst = abap_true.
    p_role = 'ZUT_ROLE'.
    p_lpdev = abap_false.
    mo_git->mt_repos = VALUE #( branch = `refs/heads/main` ( package = c_core url = `https://github.com/o/core` ) ).
    go_db->clear_doubles( ).
    put( VALUE tt_tdevc( ( devclass = c_root ) ( devclass = c_core parentcl = c_root ) ) ).
    put( VALUE tt_seoclass( ( clsname = 'ZCL_ABAPGIT_REPO_SRV' ) ) ).
    install_app( ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_CAT` ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_LP' i_name = c_core i_text = `Core: catalog ZUT_CAT, role ZUT_ROLE*deleted before the repository` ).
    says( i_category = 'DEPLOYER' i_text = `App deployer ZFAD_APP_DEPLOYER missing*` ).
    none( 'UNINST_OBJ' ).
  ENDMETHOD.

  METHOD catalog_used_elsewhere.
    install_app( ).
    p_uninst = abap_true.
    mo_git->mt_repos = VALUE #( branch = `refs/heads/main` ( package = c_core url = `https://github.com/o/core` ) ).
    mo->mt_repo_sel = VALUE #( ( `CORE` ) ( `DEMO` ) ).
    object( i_object = 'WAPA' i_name = 'ZUT_BSP' ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_CAT` ).
    fill( i_table = '/UI2/PB_C_CHIP' i_rows = `ID=C1;PARENTID=X-SAP-UI2-CATALOGPAGE:ZBC_A;REFERENCECHIPID=X-SAP-UI2-PAGE:X-SAP-UI2-CATALOGPAGE:ZUT_CAT:A1` ).
    " the demo package is gone already
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }'| ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_LP_REF' i_name = 'ZUT_CAT' i_text = `Used by business catalog(s) ZBC_A (1)*` ).
  ENDMETHOD.

  METHOD running_job_waits.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_package = c_demo ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=J;JOBCOUNT=2;STATUS=R` ).
    fill( i_table = 'TBTCP' i_rows = `JOBNAME=J;JOBCOUNT=2;STEPCOUNT=1;PROGNAME=ZUT_REPORT` ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_JOB_RUN' i_name = c_demo i_text = `Demo: 1 job(s) running its code*` ).
    none( 'UNINST_OBJ' ).
    says( i_category = 'UNINST_WAITING' i_name = c_core ).
  ENDMETHOD.

  METHOD scheduled_job_goes_first.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_package = c_demo ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=J;JOBCOUNT=2;STATUS=S` ).
    fill( i_table = 'TBTCP' i_rows = `JOBNAME=J;JOBCOUNT=2;STEPCOUNT=1;PROGNAME=ZUT_REPORT` ).
    mo->detect_uninstall( ).
    cl_abap_unit_assert=>assert_equals( act = action( i_category = 'UNINST_JOB' i_name = c_demo ) exp = `Delete scheduled jobs` ).
    none( 'UNINST_OBJ' ).
  ENDMETHOD.

  METHOD application_logs_go_first.
    object( i_object = 'APLO' i_name = 'ZUT_LOG' i_package = c_demo ).
    fill( i_table = 'BALHDR' i_rows = `LOGNUMBER=1;OBJECT=ZUT_LOG|LOGNUMBER=2;OBJECT=ZUT_LOG|LOGNUMBER=3;OBJECT=ZOTHER` ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_APPLOG' i_name = c_demo i_text = `Demo: 2 application log(s)*` ).
  ENDMETHOD.

  METHOD kept_authorization_object.
    object( i_object = 'SUSO' i_name = 'ZUT_OBJ' i_package = c_demo ).
    fill( i_table = 'AGR_1251' i_rows = `AGR_NAME=ZOTHER_ROLE;COUNTER=1;OBJECT=ZUT_OBJ` ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_AUTH' i_name = c_demo i_text = `Demo: ZUT_OBJ stay, used by role ZOTHER_ROLE*` ).
    cl_abap_unit_assert=>assert_equals( act = action( i_category = 'UNINST_REPO' i_name = c_demo ) exp = `Unregister in abapGit` ).
    none( i_category = 'UNINST_OBJ' i_name = c_demo ).
  ENDMETHOD.

  METHOD inactive_version_of_others.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_DEMO' i_package = c_demo ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=CLAS;OBJ_NAME=ZCL_UT_DEMO;UNAME=OTHER` ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_INACT' i_name = c_demo i_text = `*CLAS ZCL_UT_DEMO (OTHER)*` ).
    says( i_category = 'UNINST_OBJ' i_name = c_demo ).
  ENDMETHOD.

  METHOD drafts_named_before_all_steps.
    " #195: a job goes first and Core waits for Demo - both drafts are named before anything is deleted
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_package = c_demo ).
    object( i_object = 'PROG' i_name = 'ZUT_DRAFT' i_package = c_core ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=J;JOBCOUNT=2;STATUS=S` ).
    fill( i_table = 'TBTCP' i_rows = `JOBNAME=J;JOBCOUNT=2;STEPCOUNT=1;PROGNAME=ZUT_REPORT` ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME=OTHER|OBJECT=PROG;OBJ_NAME=ZUT_DRAFT;UNAME=OTHER` ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_JOB' i_name = c_demo ).
    says( i_category = 'UNINST_INACT' i_name = c_demo i_text = `*PROG ZUT_REPORT (OTHER)*` ).
    says( i_category = 'UNINST_WAITING' i_name = c_core ).
    says( i_category = 'UNINST_INACT' i_name = c_core i_text = `*PROG ZUT_DRAFT (OTHER)*` ).
  ENDMETHOD.

  METHOD own_draft_is_no_warning.
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' i_package = c_demo ).
    fill( i_table = 'DWINACTIV' i_rows = |OBJECT=PROG;OBJ_NAME=ZUT_REPORT;UNAME={ sy-uname }| ).
    mo->detect_uninstall( ).
    none( 'UNINST_INACT' ).
  ENDMETHOD.

  METHOD rest_below_the_root.
    p_fac = 'ZUT_FAC'.
    mo_git->mt_repos = VALUE #( ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_FAC' parentcl = c_root ) ) ).
    object( i_object = 'UIAC' i_name = 'ZUT_CAT' i_package = 'ZUT_FAC' ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }' OR devclass = '{ c_core }'| ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_OBJ' i_name = c_root i_text = `Root tree: 1 object(s) in packages of the descriptor outside the repositories*` ).
  ENDMETHOD.

  METHOD empty_rest_below_the_root.
    p_fac = 'ZUT_FAC'.
    mo_git->mt_repos = VALUE #( ).
    put( VALUE tt_tdevc( ( devclass = 'ZUT_FAC' parentcl = c_root ) ) ).
    ltd_tables=>drop( i_table = 'TDEVC' i_where = |devclass = '{ c_demo }' OR devclass = '{ c_core }'| ).
    mo->detect_uninstall( ).
    says( i_category = 'UNINST_PKG' i_name = c_root i_text = `Root tree: 1 empty package(s) left (the root package stays)` ).
  ENDMETHOD.

  METHOD what_is_left_is_named.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_CORE' ).
    DELETE mo_git->mt_repos INDEX 2.
    mo->uninstall_left( ).
    says( i_category = 'NOT_FINISHED' i_text = `Uninstall not complete: Core (1 object(s): CLAS ZCL_UT_CORE) still installed - the rows*` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'NOT_FINISHED' )-status exp = lcl_kit=>c_failed ).
  ENDMETHOD.

  METHOD left_waits_for_the_go.
    mo->mt_issues = VALUE #( ( category = 'UNINST_OBJ' obj_name = c_demo result = 'GO NEEDED' status = lcl_kit=>c_open ) ).
    mo->uninstall_left( ).
    says( i_category = 'NOT_FINISHED' i_text = `*1 critical step(s) wait for your go*` ).
    cl_abap_unit_assert=>assert_equals( act = row( 'NOT_FINISHED' )-status exp = lcl_kit=>c_warn ).
  ENDMETHOD.

  METHOD lock_ways_out.
    p_trkorr = c_req.
    object( i_object = 'CLAS' i_name = 'ZCL_UT_1' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT_2' ).
    object( i_object = 'CLAS' i_name = 'ZCL_UT_3' ).
    request( ).
    request( i_request = 'UTSK900005' ).
    request( i_request = 'UTSK900006' ).
    lock( i_object = 'CLAS' i_name = 'ZCL_UT_1' ).
    lock( i_object = 'CLAS' i_name = 'ZCL_UT_2' i_request = 'UTSK900005' ).
    mo->tree_locks( EXPORTING i_package = c_core IMPORTING e_way_out = DATA(lv_way_out) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_way_out exp = |release UTSK900005 in SE09 and keep { c_req } (it holds 1 object(s)*| ).
    lock( i_object = 'CLAS' i_name = 'ZCL_UT_3' i_request = 'UTSK900006' ).
    mo->tree_locks( EXPORTING i_package = c_core IMPORTING e_way_out = lv_way_out e_foreign = DATA(lv_foreign) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_way_out exp = `*in 2 other requests*release all but one*` ).
    cl_abap_unit_assert=>assert_true( lv_foreign ).
  ENDMETHOD.
ENDCLASS.
