CLASS ltc_content DEFINITION INHERITING FROM ltc_functions FINAL FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.
  " launchpad, SU24 values, jobs
  PRIVATE SECTION.
    CONSTANTS c_page TYPE string VALUE `X-SAP-UI2-CATALOGPAGE:`.
    METHODS content RETURNING VALUE(rs) TYPE lcl_kit=>ty_content.
    METHODS app_of_the_descriptor FOR TESTING.
    METHODS app_with_foreign_binding FOR TESTING.
    METHODS unknown_catalog_is_an_error FOR TESTING.
    METHODS shared_catalog_stays FOR TESTING.
    METHODS uninstall_takes_all_catalogs FOR TESTING.
    METHODS user_lacks_an_authorization FOR TESTING.
    METHODS user_has_what_the_app_needs FOR TESTING.
    METHODS no_proposals_nothing_to_check FOR TESTING.
    METHODS empty_su24_is_named FOR TESTING.
    METHODS app_missing_in_the_catalog FOR TESTING.
    METHODS app_in_the_catalog_is_fine FOR TESTING.
    METHODS cross_client_catalog_way_out FOR TESTING.
    METHODS role_without_the_catalog FOR TESTING.
    METHODS role_with_the_catalog FOR TESTING.
    METHODS role_step_comes_next FOR TESTING.
    METHODS jobs_of_the_project FOR TESTING.
    METHODS references_of_a_catalog FOR TESTING.
    METHODS broken_references_only FOR TESTING.
    METHODS service_not_published FOR TESTING.
    METHODS service_published FOR TESTING.
    METHODS binding_not_activated FOR TESTING.
    METHODS binding_lost_its_group FOR TESTING.
    METHODS lost_group_and_changed FOR TESTING.
    METHODS v2_binding_has_no_group FOR TESTING.
    METHODS group_without_hash FOR TESTING.
    METHODS worklist_without_entry FOR TESTING.
    METHODS content_leaves_the_repository FOR TESTING.
    METHODS recorded_su22_gets_an_entry FOR TESTING.
    METHODS su22_never_recorded FOR TESTING.
    METHODS package_of_su22_values FOR TESTING.
    METHODS leftovers_in_the_launchpad FOR TESTING.
    METHODS authorization_object_in_use FOR TESTING.
    METHODS unused_authorization_object FOR TESTING.
    METHODS long_content_is_cut FOR TESTING.
ENDCLASS.

CLASS ltc_content IMPLEMENTATION.
  METHOD content.
    mo->content_of( EXPORTING i_root = c_root IMPORTING es_content = rs ).
  ENDMETHOD.

  METHOD app_of_the_descriptor.
    install_app( ).
    mo->content_of( EXPORTING i_root = c_root IMPORTING es_content = DATA(ls) e_sources = DATA(lv_sources) e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_equals( act = lv_sources exp = `SRVB ZUT_SRV, SAJC ZUT_JOB` ).
    cl_abap_unit_assert=>assert_equals( act = ls-apps[ 1 ]-ui5_app_id exp = `zut.app` ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls-su24 ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = ls-catalogs[ 1 ]-id exp = `ZUT_CAT` ).
    cl_abap_unit_assert=>assert_initial( lv_error ).
  ENDMETHOD.

  METHOD app_with_foreign_binding.
    " the app of this project on a service of another one: the launchpad app is ours, the SU24 values are not
    object( i_object = 'WAPA' i_name = 'ZUT_BSP' i_package = c_demo ).
    object( i_object = 'SRVB' i_name = 'ZUT_SRV' i_package = 'ZOTHER' ).
    new_kit( json_app( ) ).
    DATA(ls) = content( ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls-apps ) exp = 1 ).
    cl_abap_unit_assert=>assert_initial( ls-su24 ).
  ENDMETHOD.

  METHOD unknown_catalog_is_an_error.
    install_app( replace( val = json_app( ) sub = `{"id":"ZUT_CAT","titles":[{"langu":"E","title":"UT"}]}` with = `` ) ).
    mo->content_of( EXPORTING i_root = c_root IMPORTING e_error = DATA(lv_error) ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_error exp = `Catalog ZUT_CAT of app zut.app is missing*not created*` ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_CAT` ).
    mo->content_of( EXPORTING i_root = c_root IMPORTING e_error = lv_error ).
    cl_abap_unit_assert=>assert_initial( lv_error ).
  ENDMETHOD.

  METHOD shared_catalog_stays.
    install_app( replace( val = json_app( ) sub = `"apps":[` with = `"apps":[{"serviceBinding":"ZUT_SRV2","launchpadApp":{"catalog":"ZUT_CAT",` &&
      `"semanticObject":"ZUTOther","action":"display","ui5AppId":"zut.two","bsp":"ZUT_BSP2","texts":[{"langu":"E","title":"Two"}]}},` ) ).
    object( i_object = 'SRVB' i_name = 'ZUT_SRV2' i_package = c_demo ).
    " only the core: the demo still uses the catalog
    mo->content_of( EXPORTING i_root = c_core IMPORTING es_content = DATA(ls) ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls-apps ) exp = 1 ).
    cl_abap_unit_assert=>assert_initial( ls-catalogs ).
  ENDMETHOD.

  METHOD uninstall_takes_all_catalogs.
    new_kit( json_app( ) ).
    p_uninst = abap_true.
    cl_abap_unit_assert=>assert_equals( act = lines( content( )-catalogs ) exp = 1 ).
  ENDMETHOD.

  METHOD user_lacks_an_authorization.
    install_app( ).
    fill( i_table = 'USOBX_C' i_rows = `NAME=HASHSRV;TYPE=HT;OBJECT=ZUT_NONE;OKFLAG=Y` ).
    fill( i_table = 'USOBT_C' i_rows = `NAME=HASHSRV;TYPE=HT;OBJECT=ZUT_NONE;FIELD=ACTVT;LOW=03|NAME=HASHSRV;TYPE=HT;OBJECT=ZUT_NONE;FIELD=ZUTFIELD;LOW=A` ).
    mo->find_app_auth( ).
    says( i_category = 'APP_AUTH' i_name = 'ZUT_SRV' i_text = `*MISSING *ZUT_NONE* - needs: S_START AUTHOBJTYP=G4BA*` ).
    says( i_category = 'AUTH_REQUEST' i_text = `Request to the role administration: user *ZUT_NONE*for 1 application(s)*` ).
  ENDMETHOD.

  METHOD user_has_what_the_app_needs.
    install_app( ).
    fill( i_table = 'USOBX_C' i_rows = `NAME=HASHSRV;TYPE=HT;OBJECT=S_TCODE;OKFLAG=Y` ).
    fill( i_table = 'USOBT_C' i_rows = `NAME=HASHSRV;TYPE=HT;OBJECT=S_TCODE;FIELD=TCD;LOW=SE80` ).
    mo->find_app_auth( ).
    says( i_category = 'APP_AUTH' i_name = 'ZUT_SRV' i_text = `*OK, has all authorizations*S_TCODE TCD=SE80*` ).
    none( 'AUTH_REQUEST' ).
  ENDMETHOD.

  METHOD no_proposals_nothing_to_check.
    install_app( ).
    mo->find_app_auth( ).
    says( i_category = 'APP_AUTH' i_name = 'ZUT_JOB' i_text = `*nothing to check*` ).
  ENDMETHOD.

  METHOD empty_su24_is_named.
    install_app( replace( val = json_app( ) pcre = `,"jobCatalogs":\[.*?\]\}\}\]` with = `` ) ).
    mo->find_su24_empty( ).
    says( i_category = 'SU24_EMPTY' i_name = 'ZUT_JOB' ).
    " values the descriptor names are maintained by the deployer: no finding
    none( i_category = 'SU24_EMPTY' i_name = 'ZUT_SRV' ).
  ENDMETHOD.

  METHOD app_missing_in_the_catalog.
    install_app( ).
    p_bcat = 'ZUT_BC'.
    fill( i_table = '/UI2/PB_C_PAGEM' i_rows = |ID={ c_page }ZUT_BC| ).
    mo->find_hidden_apps( ).
    says( i_category = 'LP_APP_HIDDEN' i_name = 'ZUT_BC' i_text = `1 app(s) not in business catalog ZUT_BC*"My app"*Launchpad level Basis*` ).
  ENDMETHOD.

  METHOD app_in_the_catalog_is_fine.
    install_app( ).
    p_bcat = 'ZUT_BC'.
    fill( i_table = '/UI2/PB_C_PAGEM' i_rows = |ID={ c_page }ZUT_BC| ).
    fill( i_table = 'SUI_TM_MM_APP' i_rows = `APP_ID=APP1;CAT_ID=ZUT_CAT;SEM_OBJ=ZUTObject;SEM_ACT=display` ).
    fill( i_table = '/UI2/PB_C_CHIPM' i_rows = |ID=C1;PARENTID={ c_page }ZUT_BC;REFERENCECHIPID=X-SAP-UI2-PAGE:{ c_page }ZUT_CAT:APP1_TM| ).
    mo->find_hidden_apps( ).
    none( 'LP_APP_HIDDEN' ).
  ENDMETHOD.

  METHOD cross_client_catalog_way_out.
    install_app( ).
    p_bcat = 'ZUT_BC'.
    fill( i_table = '/UI2/PB_C_PAGE' i_rows = |ID={ c_page }ZUT_BC| ).
    mo->find_hidden_apps( ).
    says( i_category = 'LP_APP_HIDDEN' i_text = `*cross-client: add them in /UI2/FLPCM_CONF*` ).
  ENDMETHOD.

  METHOD role_without_the_catalog.
    install_app( ).
    p_role = 'ZUT_ROLE'.
    fill( i_table = 'AGR_DEFINE' i_rows = `AGR_NAME=ZUT_ROLE` ).
    mo->find_hidden_apps( ).
    says( i_category = 'LP_APP_HIDDEN' i_name = 'ZUT_ROLE' i_text = `Role ZUT_ROLE does not hold catalog(s) ZUT_CAT*` ).
  ENDMETHOD.

  METHOD role_with_the_catalog.
    install_app( ).
    p_role = 'ZUT_ROLE'.
    fill( i_table = 'AGR_DEFINE' i_rows = `AGR_NAME=ZUT_ROLE` ).
    fill( i_table = 'AGR_BUFFI' i_rows = |AGR_NAME=ZUT_ROLE;OBJECT_ID=1;URL={ c_page }ZUT_CAT| ).
    mo->find_hidden_apps( ).
    none( 'LP_APP_HIDDEN' ).
  ENDMETHOD.

  METHOD role_step_comes_next.
    p_role = 'ZUT_ROLE'.
    mo->find_role_next( ).
    says( i_category = 'ROLE_NEXT' i_name = 'ZUT_ROLE' ).
    " a stopped run has other things to say
    mo->mt_issues = VALUE #( ( prio = 0 category = 'ROOT_MISSING' ) ).
    mo->find_role_next( ).
    none( 'ROLE_NEXT' ).
  ENDMETHOD.

  METHOD jobs_of_the_project.
    object( i_object = 'SAJC' i_name = 'ZUT_JOB' ).
    object( i_object = 'PROG' i_name = 'ZUT_REPORT' ).
    fill( i_table = 'APJ_D_JOB_EXE' i_rows = `JOB_NAME=APJ1;JOB_CATALOG_ENTRY=ZUT_JOB` ).
    fill( i_table = 'TBTCO' i_rows = `JOBNAME=APJ1;JOBCOUNT=1;STATUS=S|JOBNAME=CLASSIC;JOBCOUNT=2;STATUS=R|JOBNAME=OLD;JOBCOUNT=3;STATUS=F` ).
    fill( i_table = 'TBTCP' i_rows = `JOBNAME=CLASSIC;JOBCOUNT=2;STEPCOUNT=1;PROGNAME=ZUT_REPORT|JOBNAME=OLD;JOBCOUNT=3;STEPCOUNT=1;PROGNAME=ZUT_REPORT` ).
    DATA(lt_jobs) = mo->tree_jobs( c_core ).
    " a finished job is not in the way
    cl_abap_unit_assert=>assert_equals( act = lines( lt_jobs ) exp = 2 ).
    cl_abap_unit_assert=>assert_true( lt_jobs[ jobname = 'APJ1' ]-apj ).
    cl_abap_unit_assert=>assert_equals( act = lt_jobs[ jobname = 'CLASSIC' ]-status exp = 'R' ).
  ENDMETHOD.

  METHOD references_of_a_catalog.
    DATA(lv_chip) = |X-SAP-UI2-PAGE:{ c_page }ZUT_CAT:|.
    fill( i_table = '/UI2/PB_C_CHIP' i_rows = |ID=C1;PARENTID={ c_page }ZBC_A;REFERENCECHIPID={ lv_chip }A1\|| &&
          |ID=C2;PARENTID={ c_page }ZBC_A;REFERENCECHIPID={ lv_chip }A2| ).
    fill( i_table = '/UI2/PB_C_CHIPM' i_rows = |ID=C3;PARENTID={ c_page }ZBC_B;REFERENCECHIPID={ lv_chip }A1| ).
    cl_abap_unit_assert=>assert_equals( act = mo->catalog_references( i_catalog = `ZUT_CAT` i_broken = abap_false ) exp = `ZBC_A (2), ZBC_B (1)` ).
    cl_abap_unit_assert=>assert_equals( act = mo->catalog_references( i_catalog = `ZUT_CAT` i_broken = abap_false i_without = `ZBC_A` ) exp = `ZBC_B (1)` ).
  ENDMETHOD.

  METHOD broken_references_only.
    DATA(lv_chip) = |X-SAP-UI2-PAGE:{ c_page }ZUT_CAT:|.
    fill( i_table = '/UI2/PB_C_CHIP' i_rows = |ID=C1;PARENTID={ c_page }ZBC_A;REFERENCECHIPID={ lv_chip }GONE\|| &&
          |ID=C2;PARENTID={ c_page }ZBC_B;REFERENCECHIPID={ lv_chip }HERE\|ID={ lv_chip }HERE;PARENTID={ c_page }ZUT_CAT| ).
    cl_abap_unit_assert=>assert_equals( act = mo->catalog_references( i_catalog = `ZUT_CAT` i_broken = abap_true ) exp = `ZBC_A (1)` ).
  ENDMETHOD.

  METHOD service_not_published.
    install_app( ).
    fill( i_table = '/IWBEP/I_V4_MSGR' i_rows = `GROUP_ID=ZUT_SRV` ).
    mo->find_g4ba_not_published( ).
    says( i_category = 'G4BA_NOPUBL' i_name = 'ZUT_SRV' i_text = `Service group not published*` ).
    " an app of the descriptor needs it: a warning
    cl_abap_unit_assert=>assert_equals( act = row( 'G4BA_NOPUBL' )-status exp = lcl_kit=>c_warn ).
  ENDMETHOD.

  METHOD service_published.
    install_app( ).
    fill( i_table = '/IWBEP/I_V4_MSGR' i_rows = `GROUP_ID=ZUT_SRV` ).
    fill( i_table = '/IWFND/C_V4_MSGR' i_rows = `GROUP_ID=ZUT_SRV` ).
    mo->find_g4ba_not_published( ).
    none( 'G4BA_NOPUBL' ).
  ENDMETHOD.

  METHOD binding_not_activated.
    install_app( ).
    fill( i_table = 'SRVB_HEAD' i_rows = `SRVB_NAME=ZUT_SRV;VERSION=I` ).
    fill( i_table = 'SRVB_BIND_TYPE' i_rows = `SRVB_NAME=ZUT_SRV;BIND_TYPE=ODATA;BIND_TYPE_VERSION=V4` ).
    mo->find_srvb_without_g4ba( ).
    cl_abap_unit_assert=>assert_equals( act = row( 'SRVB_NO_G4BA' )-action exp = 'To worklist (then activate)' ).
  ENDMETHOD.

  METHOD binding_lost_its_group.
    " active version only: an activation in ADT creates the group, no step of the kit
    install_app( ).
    fill( i_table = 'SRVB_HEAD' i_rows = `SRVB_NAME=ZUT_SRV;VERSION=A` ).
    fill( i_table = 'SRVB_BIND_TYPE' i_rows = `SRVB_NAME=ZUT_SRV;BIND_TYPE=ODATA;BIND_TYPE_VERSION=V4` ).
    mo->find_srvb_without_g4ba( ).
    cl_abap_unit_assert=>assert_initial( row( 'SRVB_NO_G4BA' )-action ).
    cl_abap_unit_assert=>assert_equals( act = row( 'SRVB_NO_G4BA' )-status exp = lcl_kit=>c_warn ).
    says( i_category = 'SRVB_NO_G4BA' i_name = 'ZUT_SRV' i_text = `*By hand: activate the binding in ADT` ).
  ENDMETHOD.

  METHOD lost_group_and_changed.
    " a changed version waits: the activation fails in SAP's code, the binding has to be created again
    install_app( ).
    fill( i_table = 'SRVB_HEAD' i_rows = `SRVB_NAME=ZUT_SRV;VERSION=A|SRVB_NAME=ZUT_SRV;VERSION=I` ).
    fill( i_table = 'SRVB_BIND_TYPE' i_rows = `SRVB_NAME=ZUT_SRV;BIND_TYPE=ODATA;BIND_TYPE_VERSION=V4` ).
    mo->find_srvb_without_g4ba( ).
    cl_abap_unit_assert=>assert_initial( row( 'SRVB_NO_G4BA' )-action ).
    says( i_category = 'SRVB_NO_G4BA' i_name = 'ZUT_SRV' i_text = `*delete the binding, create, activate and publish it again*` ).
  ENDMETHOD.

  METHOD v2_binding_has_no_group.
    " a service group belongs to OData V4 only
    install_app( ).
    fill( i_table = 'SRVB_HEAD' i_rows = `SRVB_NAME=ZUT_SRV;VERSION=A` ).
    fill( i_table = 'SRVB_BIND_TYPE' i_rows = `SRVB_NAME=ZUT_SRV;BIND_TYPE=ODATA;BIND_TYPE_VERSION=V2` ).
    mo->find_srvb_without_g4ba( ).
    none( 'SRVB_NO_G4BA' ).
  ENDMETHOD.

  METHOD group_without_hash.
    object( i_object = 'G4BA' i_name = 'ZUT_COPY' ).
    fill( i_table = '/IWBEP/I_V4_MSGR' i_rows = `GROUP_ID=ZUT_COPY` ).
    mo->find_g4ba_without_hash( ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'G4BA_NOHASH' i_name = 'ZUT_COPY' )-action exp = 'Delete G4BA' ).
  ENDMETHOD.

  METHOD worklist_without_entry.
    object( i_object = 'CLAS' i_name = 'ZUT_KNOWN' ).
    fill( i_table = 'DWINACTIV' i_rows = `OBJECT=CLAS;OBJ_NAME=ZUT_GONE;UNAME=A|OBJECT=CLAS;OBJ_NAME=ZUT_KNOWN;UNAME=A` ).
    mo->find_worklist( ).
    says( i_category = 'WORKLIST' i_name = 'ZUT_GONE' ).
    none( i_category = 'WORKLIST' i_name = 'ZUT_KNOWN' ).
  ENDMETHOD.

  METHOD content_leaves_the_repository.
    install_app( ).
    p_fac = 'ZUT_FAC'.
    p_facnac = 'ZUT_FACN'.
    put( VALUE tt_tdevc( ( devclass = 'ZUT_CORE_AC' parentcl = c_core package_kind = 'C' ) ( devclass = 'ZUT_CORE_NAC' parentcl = c_core ) ) ).
    object( i_object = 'SUSH' i_name = 'ZUT_HASH1' i_package = 'ZUT_CORE_AC' ).
    object( i_object = 'UIAC' i_name = 'ZUT_CAT1' i_package = 'ZUT_CORE_NAC' ).
    mo->find_fiori_auth( ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'FIORI_AUTH' i_name = 'ZUT_HASH1' )-action exp = 'Move to ZUT_FAC' ).
    cl_abap_unit_assert=>assert_equals( act = row( i_category = 'FIORI_AUTH' i_name = 'ZUT_CAT1' )-action exp = 'Move to ZUT_FACN' ).
  ENDMETHOD.

  METHOD recorded_su22_gets_an_entry.
    install_app( ).
    p_fac = 'ZUT_FAC'.
    p_facnac = 'ZUT_FACN'.
    DATA(lv_name) = |{ 'HASHSRV' WIDTH = 30 }HT|.
    request( i_object = 'SUSH' i_name = lv_name ).
    mo->find_su22_without_entry( ).
    cl_abap_unit_assert=>assert_char_cp( act = CONV string( row( i_category = 'FIORI_AUTH' i_name = lv_name )-action ) exp = `Add to ZUT_FAC*` ).
  ENDMETHOD.

  METHOD su22_never_recorded.
    install_app( ).
    p_fac = 'ZUT_FAC'.
    p_facnac = 'ZUT_FACN'.
    mo->find_su22_without_entry( ).
    none( 'FIORI_AUTH' ).
  ENDMETHOD.

  METHOD package_of_su22_values.
    install_app( ).
    " no own directory entry: the package of the service
    cl_abap_unit_assert=>assert_equals( act = mo->entry_package( i_object = 'SUSH' i_name = CONV #( |{ 'HASHSRV' WIDTH = 30 }HT| ) ) exp = c_core ).
    cl_abap_unit_assert=>assert_initial( mo->entry_package( i_object = 'PROG' i_name = 'ZUT_GONE' ) ).
  ENDMETHOD.

  METHOD leftovers_in_the_launchpad.
    install_app( ).
    cl_abap_unit_assert=>assert_initial( mo->lp_leftovers( c_root ) ).
    fill( i_table = 'SUI_TM_MM_APP' i_rows = `APP_ID=APP1;CAT_ID=ZUT_CAT;SEM_OBJ=ZUTObject;SEM_ACT=display` ).
    fill( i_table = 'SUI_TM_MM_CAT' i_rows = `ID=ZUT_CAT` ).
    fill( i_table = 'USOBX_C' i_rows = `NAME=HASHSRV;TYPE=HT;OBJECT=S_TCODE;OKFLAG=Y` ).
    cl_abap_unit_assert=>assert_equals( act = mo->lp_leftovers( c_root ) exp = `1 launchpad app(s), catalog ZUT_CAT, SU24 values of 1 application(s)` ).
  ENDMETHOD.

  METHOD authorization_object_in_use.
    object( i_object = 'SUSO' i_name = 'ZUT_OBJ' ).
    object( i_object = 'AUTH' i_name = 'ZUT_FLD' ).
    object( i_object = 'AUTH' i_name = 'ZUT_FREE' ).
    object( i_object = 'APIS' i_name = 'ZUT_OBJ SUSO' ).
    fill( i_table = 'TOBJ' i_rows = `OBJCT=ZUT_OBJ;FIEL1=ZUT_FLD` ).
    fill( i_table = 'AGR_1251' i_rows = `AGR_NAME=ZOTHER_ROLE;COUNTER=1;OBJECT=ZUT_OBJ` ).
    fill( i_table = 'USOBX_C' i_rows = `NAME=FOREIGN;TYPE=TR;OBJECT=ZUT_OBJ` ).
    mo->auth_in_use( EXPORTING i_package = c_root IMPORTING et_objects = DATA(lt_objects) e_users = DATA(lv_users) ).
    " the object, its field and its release state stay together
    cl_abap_unit_assert=>assert_equals( act = concat_lines_of( table = lt_objects sep = `, ` ) exp = `ZUT_OBJ, ZUT_FLD, ZUT_OBJ (release state)` ).
    cl_abap_unit_assert=>assert_equals( act = lv_users exp = `role ZOTHER_ROLE, SU24 values of 1 application(s) outside the repositories` ).
  ENDMETHOD.

  METHOD unused_authorization_object.
    object( i_object = 'SUSO' i_name = 'ZUT_OBJ' ).
    mo->auth_in_use( EXPORTING i_package = c_core IMPORTING et_objects = DATA(lt_objects) e_users = DATA(lv_users) ).
    cl_abap_unit_assert=>assert_initial( lt_objects ).
    cl_abap_unit_assert=>assert_initial( lv_users ).
  ENDMETHOD.

  METHOD long_content_is_cut.
    DATA(lt_names) = VALUE string_table( FOR i = 1 UNTIL i > 11 ( |PROG\|ZUT_{ i }\|{ c_core }| ) ).
    cl_abap_unit_assert=>assert_char_cp( act = mo->content_names( lt_names ) exp = `PROG ZUT_1, *PROG ZUT_10, ...` ).
  ENDMETHOD.
ENDCLASS.
