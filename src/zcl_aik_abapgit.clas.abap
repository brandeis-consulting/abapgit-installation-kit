"! abapGit access of the abapGit Installation Kit: the subroutine pool through which the kit
"! calls the abapGit API (repository service, pull with checks - no own (de)serialization)
CLASS zcl_aik_abapgit DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    "! Dictionary type of a table field; KNOWN is empty when its data element cannot be read
    TYPES: BEGIN OF ty_field_type,
             known    TYPE abap_bool,
             datatype TYPE string,
             leng     TYPE i,
             decimals TYPE i,
           END OF ty_field_type.
    "! One field of a table in the system (OLD) and in the repository (NEW)
    TYPES: BEGIN OF ty_field_change,
             field       TYPE string,
             gone        TYPE abap_bool,
             old_element TYPE string,
             new_element TYPE string,
             old_type    TYPE ty_field_type,
             new_type    TYPE ty_field_type,
           END OF ty_field_change,
           tt_field_change TYPE STANDARD TABLE OF ty_field_change WITH EMPTY KEY.
    "! What a new table definition can lose: the fields removed or with a type that does not hold every
    "! old value; empty = the rows stay as they are. Another data element alone is no loss
    CLASS-METHODS table_loss IMPORTING it_fields TYPE tt_field_change RETURNING VALUE(r) TYPE string.
    "! Every value of the old type fits into the new one
    CLASS-METHODS type_keeps_data IMPORTING is_old TYPE ty_field_type is_new TYPE ty_field_type
                                  RETURNING VALUE(r) TYPE abap_bool.
    "! A file abapGit compares: LSTATE changed in the system, RSTATE changed on GitHub (A, M, D), hash in the system
    TYPES: BEGIN OF ty_file_state,
             file     TYPE string,
             sha      TYPE string,
             lstate   TYPE c LENGTH 1,
             rstate   TYPE c LENGTH 1,
             moved    TYPE abap_bool,
             inactive TYPE abap_bool,
           END OF ty_file_state,
           tt_file_state TYPE STANDARD TABLE OF ty_file_state WITH EMPTY KEY.
    "! Instead of a hash: the system does not write this file of the repository
    CONSTANTS c_no_file TYPE string VALUE `missing`.
    "! Nobody changed the object since the kit's last pull: every file that differs in the system has
    "! exactly the content that pull left. In doubt empty - the pull then needs a go
    "! @parameter it_files | all differing files of one object
    "! @parameter it_own | "hash file" as the last pull left them
    CLASS-METHODS unchanged_since_pull IMPORTING it_files TYPE tt_file_state it_own TYPE string_table
                                       RETURNING VALUE(r) TYPE abap_bool.
    "! The object came with a pull and is gone on GitHub: nothing of it is in the repository any more, and abapGit
    "! knows at least one of its files from a pull. An object someone created here looks the same without that
    "! @parameter it_files | all files of one object
    "! @parameter it_known | files abapGit keeps a checksum of
    CLASS-METHODS gone_on_github IMPORTING it_files TYPE tt_file_state it_known TYPE string_table
                                 RETURNING VALUE(r) TYPE abap_bool.
    "! No pull deletes it although GitHub has no file of it: a namespace (other projects live in it), and what the
    "! system generates for a service binding that stays - its service group or OData V2 service, with SU22 values
    "! @parameter i_object | "TYPE NAME"
    "! @parameter it_gone | objects gone on GitHub, "TYPE NAME"
    CLASS-METHODS stays_without_file IMPORTING i_object TYPE csequence it_gone TYPE string_table RETURNING VALUE(r) TYPE abap_bool.
    "! Two package.devc.xml differ in the short text of the package and in nothing else
    CLASS-METHODS only_text_differs IMPORTING i_local TYPE xstring i_remote TYPE xstring RETURNING VALUE(r) TYPE abap_bool.
    "! Users with an inactive draft of the object, empty = none
    "! @parameter it_drafts | "TYPE NAME users"
    CLASS-METHODS draft_users IMPORTING i_type TYPE csequence i_name TYPE csequence it_drafts TYPE string_table
                              RETURNING VALUE(r) TYPE string.
    TYPES tt_program TYPE STANDARD TABLE OF progname WITH EMPTY KEY.
    "! Inactive source includes of a class or interface (without the full source CS, which can stay behind alone)
    CLASS-METHODS draft_programs IMPORTING i_name TYPE csequence RETURNING VALUE(rt) TYPE tt_program.
    "! Back to the active version of a class or interface (SAP's own functions). A pull writes the active source
    "! only: a draft that stays would be activated over it. Returns the error, empty = no draft left
    CLASS-METHODS discard_draft IMPORTING i_type TYPE csequence i_name TYPE csequence i_trkorr TYPE trkorr
                                RETURNING VALUE(r) TYPE string.
    "! Generates the subroutine pool; empty with E_ERROR when the abapGit API of this system does not fit
    CLASS-METHODS generate_pool EXPORTING e_error TYPE string
                                RETURNING VALUE(r) TYPE program.
    "! Year of an SAP release -> SAP_BASIS release (0 = no requirement)
    CLASS-METHODS release_of_year IMPORTING i_year TYPE csequence RETURNING VALUE(r) TYPE i.
ENDCLASS.


CLASS zcl_aik_abapgit IMPLEMENTATION.
  METHOD generate_pool.
    " The abapGit API is called statically typed from a subroutine pool generated at runtime:
    " the kit has no static dependency on abapGit. Only the abapGit API
    " is used (repository service, pull with checks) - no own (de)serialization.
    DATA lv_message TYPE c LENGTH 240.
    DATA lv_line    TYPE i.

    DATA(lt_code) = VALUE string_table(
      ( `PROGRAM.` )
      ( `FORM get_repo USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string` )
      ( `             CHANGING ci_repo TYPE REF TO zif_abapgit_repo cv_error TYPE string.` )
      ( `  DATA lt_list   TYPE zif_abapgit_repo_srv=>ty_repo_list.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lv_url    TYPE string.` )
      ( `  DATA lx_error  TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR ci_repo.` )
      ( `  TRY.` )
      ( `      lt_list = zcl_abapgit_repo_srv=>get_instance( )->list( ).` )
      ( `      LOOP AT lt_list INTO li_repo.` )
      ( `        IF li_repo->get_package( ) = iv_package AND li_repo->is_offline( ) = abap_false.` )
      ( `          ci_repo = li_repo.` )
      ( `          EXIT.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      IF ci_repo IS BOUND AND iv_token IS NOT INITIAL.` )
      ( `        li_online ?= ci_repo.` )
      ( `        lv_url = li_online->get_url( ).` )
      ( `        zcl_abapgit_login_manager=>set_basic( iv_uri = lv_url iv_username = iv_user iv_password = iv_token ).` )
      ( `      ENDIF.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_offline USING iv_package TYPE devclass CHANGING cv_found TYPE abap_bool cv_error TYPE string.` )
      ( `  DATA lt_list  TYPE zif_abapgit_repo_srv=>ty_repo_list.` )
      ( `  DATA li_repo  TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lx_error TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR cv_found.` )
      ( `  TRY.` )
      ( `      lt_list = zcl_abapgit_repo_srv=>get_instance( )->list( ).` )
      ( `      LOOP AT lt_list INTO li_repo.` )
      ( `        IF li_repo->get_package( ) = iv_package AND li_repo->is_offline( ) = abap_true.` )
      ( `          cv_found = abap_true.` )
      ( `          EXIT.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_info USING iv_package TYPE devclass` )
      ( `              CHANGING cv_found TYPE abap_bool cv_url TYPE string cv_branch TYPE string cv_error TYPE string.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lv_empty  TYPE string.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS BOUND.` )
      ( `    li_online ?= li_repo.` )
      ( `    cv_found  = abap_true.` )
      ( `    cv_url    = li_online->get_url( ).` )
      ( `    cv_branch = li_online->get_selected_branch( ).` )
      ( `  ENDIF.` )
      ( `ENDFORM.` )
      " a repository just registered has no checksums, and without any abapGit takes the whole system for the state of
      " the last pull (ZCL_ABAPGIT_STATUS_CALC, ENSURE_STATE): an object GitHub does not have looked deleted there, a
      " change made here looked made on GitHub and was overwritten without a word. So the kit writes them: files equal
      " to GitHub, the packages (the kit creates them itself) and .abapgit.xml - with that one never empty
      ( `FORM known_from_github USING ii_repo TYPE REF TO zif_abapgit_repo RAISING zcx_abapgit_exception.` )
      ( `  DATA lt_local  TYPE zif_abapgit_definitions=>ty_files_item_tt.` )
      ( `  DATA lt_remote TYPE zif_abapgit_git_definitions=>ty_files_tt.` )
      ( `  DATA lt_sums   TYPE zif_abapgit_persistence=>ty_local_checksum_tt.` )
      ( `  DATA ls_sum    LIKE LINE OF lt_sums.` )
      ( `  DATA ls_file   TYPE zif_abapgit_git_definitions=>ty_file_signature.` )
      ( `  DATA lo_sums   TYPE REF TO zcl_abapgit_repo_checksums.` )
      ( `  DATA lx_error  TYPE REF TO zcx_abapgit_exception.` )
      ( `  FIELD-SYMBOLS <ls_local> LIKE LINE OF lt_local.` )
      ( `  FIELD-SYMBOLS <ls_sum> LIKE LINE OF lt_sums.` )
      ( `  TRY.` )
      ( `      lt_local = ii_repo->get_files_local( ).` )
      ( `      lt_remote = ii_repo->get_files_remote( ).` )
      ( `      LOOP AT lt_local ASSIGNING <ls_local>.` )
      ( `        IF <ls_local>-item-obj_type IS NOT INITIAL AND <ls_local>-item-obj_type <> 'DEVC'.` )
      ( `          READ TABLE lt_remote TRANSPORTING NO FIELDS WITH KEY path = <ls_local>-file-path filename = <ls_local>-file-filename sha1 = <ls_local>-file-sha1.` )
      ( `          IF sy-subrc <> 0.` )
      ( `            CONTINUE.` )
      ( `          ENDIF.` )
      ( `        ENDIF.` )
      ( `        CLEAR ls_sum.` )
      ( `        MOVE-CORRESPONDING <ls_local>-item TO ls_sum-item.` )
      ( `        READ TABLE lt_sums ASSIGNING <ls_sum> WITH KEY item = ls_sum-item.` )
      ( `        IF sy-subrc <> 0.` )
      ( `          APPEND ls_sum TO lt_sums ASSIGNING <ls_sum>.` )
      ( `        ENDIF.` )
      ( `        MOVE-CORRESPONDING <ls_local>-file TO ls_file.` )
      ( `        APPEND ls_file TO <ls_sum>-files.` )
      ( `      ENDLOOP.` )
      ( `      CREATE OBJECT lo_sums EXPORTING ii_repo = ii_repo.` )
      ( `      lo_sums->force_write( lt_sums ).` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      " the entry is committed already: left behind, the next run would take it with the wrong state. It goes, as
      " abapGit does it when its own registration fails, and the next run registers again
      ( `      zcl_abapgit_repo_srv=>get_instance( )->delete( ii_repo ).` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `      RAISE EXCEPTION lx_error.` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_register USING iv_package TYPE devclass iv_url TYPE string iv_user TYPE string iv_token TYPE string` )
      ( `                  CHANGING cv_error TYPE string.` )
      ( `  DATA li_repo  TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lx_error TYPE REF TO zcx_abapgit_exception.` )
      ( `  TRY.` )
      ( `      IF iv_token IS NOT INITIAL.` )
      ( `        zcl_abapgit_login_manager=>set_basic( iv_uri = iv_url iv_username = iv_user iv_password = iv_token ).` )
      ( `      ENDIF.` )
      ( `      li_repo = zcl_abapgit_repo_srv=>get_instance( )->new_online(` )
      ( `        iv_url            = iv_url` )
      ( `        iv_branch_name    = 'refs/heads/main'` )
      ( `        iv_package        = iv_package` )
      ( `        iv_folder_logic   = zif_abapgit_dot_abapgit=>c_folder_logic-full` )
      ( `        iv_abap_lang_vers = zif_abapgit_dot_abapgit=>c_abap_language_version-undefined ).` )
      ( `      PERFORM known_from_github USING li_repo.` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_exclude USING iv_package TYPE devclass it_sub TYPE string_table iv_apply TYPE abap_bool` )
      ( `                 CHANGING ct_missing TYPE string_table cv_error TYPE string.` )
      ( `  DATA li_repo     TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA ls_settings TYPE zif_abapgit_persistence=>ty_repo-local_settings.` )
      ( `  DATA lv_sub      TYPE string.` )
      ( `  DATA lv_devclass TYPE devclass.` )
      ( `  DATA lv_path     TYPE string.` )
      ( `  DATA lv_empty    TYPE string.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR ct_missing.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      ls_settings = li_repo->get_local_settings( ).` )
      ( `      LOOP AT it_sub INTO lv_sub.` )
      ( `        lv_devclass = lv_sub.` )
      ( `        lv_path = zcl_abapgit_folder_logic=>get_instance( )->package_to_path(` )
      ( `          iv_top = iv_package io_dot = li_repo->get_dot_abapgit( ) iv_package = lv_devclass ).` )
      ( `        CONCATENATE lv_path '*' INTO lv_path.` )
      ( `        READ TABLE ls_settings-exclude_remote_paths WITH KEY table_line = lv_path TRANSPORTING NO FIELDS.` )
      ( `        IF sy-subrc <> 0.` )
      ( `          APPEND lv_path TO ct_missing.` )
      ( `          APPEND lv_path TO ls_settings-exclude_remote_paths.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      IF iv_apply = abap_true AND ct_missing IS NOT INITIAL.` )
      ( `        li_repo->set_local_settings( ls_settings ).` )
      ( `        COMMIT WORK AND WAIT.` )
      ( `      ENDIF.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM objects_delete USING it_objects TYPE string_table iv_trkorr TYPE trkorr` )
      ( `                   CHANGING ct_messages TYPE string_table cv_error TYPE string.` )
      ( `  DATA lt_tadir    TYPE zif_abapgit_definitions=>ty_tadir_tt.` )
      ( `  DATA ls_tadir    TYPE zif_abapgit_definitions=>ty_tadir.` )
      ( `  DATA ls_checks   TYPE zif_abapgit_definitions=>ty_delete_checks.` )
      ( `  DATA li_log      TYPE REF TO zif_abapgit_log.` )
      ( `  DATA lt_messages TYPE zif_abapgit_log=>ty_log_outs.` )
      ( `  DATA ls_message  TYPE zif_abapgit_log=>ty_log_out.` )
      ( `  DATA lv_entry    TYPE string.` )
      ( `  DATA lv_line     TYPE string.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  LOOP AT it_objects INTO lv_entry.` )
      ( `    CLEAR ls_tadir.` )
      ( `    ls_tadir-pgmid = 'R3TR'.` )
      ( `    SPLIT lv_entry AT '|' INTO ls_tadir-object ls_tadir-obj_name ls_tadir-devclass.` )
      ( `    INSERT ls_tadir INTO TABLE lt_tadir.` )
      ( `  ENDLOOP.` )
      ( `  IF iv_trkorr IS NOT INITIAL.` )
      ( `    ls_checks-transport-required  = abap_true.` )
      ( `    ls_checks-transport-transport = iv_trkorr.` )
      ( `  ENDIF.` )
      ( `  CREATE OBJECT li_log TYPE zcl_abapgit_log.` )
      ( `  TRY.` )
      ( `      zcl_abapgit_objects=>delete( it_tadir = lt_tadir is_checks = ls_checks ii_log = li_log ).` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `  lt_messages = li_log->get_messages( ).` )
      ( `  LOOP AT lt_messages INTO ls_message WHERE type CA 'EWA'.` )
      ( `    CONCATENATE ls_message-type ls_message-obj_type ls_message-obj_name ls_message-text` )
      ( `      INTO lv_line SEPARATED BY space.` )
      ( `    APPEND lv_line TO ct_messages.` )
      ( `  ENDLOOP.` )
      ( `ENDFORM.` )
      ( `FORM repo_changes USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string iv_keep TYPE abap_bool` )
      ( `                 CHANGING cv_count TYPE i cv_i18n TYPE i cv_error TYPE string ct_files TYPE string_table` )
      ( `                          ct_local TYPE string_table ct_unread TYPE string_table ct_i18n TYPE string_table` )
      ( `                          ct_text TYPE string_table.` )
      ( `  DATA lt_local   TYPE zif_abapgit_definitions=>ty_files_item_tt.` )
      ( `  DATA lt_remote  TYPE zif_abapgit_git_definitions=>ty_files_tt.` )
      ( `  DATA li_repo    TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lt_results TYPE zif_abapgit_definitions=>ty_results_tt.` )
      ( `  DATA ls_result  TYPE zif_abapgit_definitions=>ty_result.` )
      ( `  DATA lx_error   TYPE REF TO zcx_abapgit_exception.` )
      ( `  DATA lv_file    TYPE string.` )
      ( `  DATA lv_known   TYPE devclass.` )
      ( `  DATA lt_gone    TYPE string_table.` )
      ( `  DATA lv_object  TYPE string.` )
      ( `  DATA li_log      TYPE REF TO zif_abapgit_log.` )
      ( `  DATA lt_messages TYPE zif_abapgit_log=>ty_log_outs.` )
      ( `  DATA ls_message  TYPE zif_abapgit_log=>ty_log_out.` )
      ( `  CLEAR: cv_count, cv_i18n, ct_files, ct_local, ct_unread, ct_i18n, ct_text.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_repo->refresh( iv_drop_cache = abap_true ).` )
      " read the system's objects with a log first (the status takes them from the buffer): an object
      " abapGit cannot read (authorization, lost connection) is missing there and looks deleted
      ( `      CREATE OBJECT li_log TYPE zcl_abapgit_log.` )
      ( `      lt_local = li_repo->get_files_local( ii_log = li_log ).` )
      ( `      lt_remote = li_repo->get_files_remote( ).` )
      ( `      lt_messages = li_log->get_messages( ).` )
      ( `      LOOP AT lt_messages INTO ls_message WHERE type CA 'EA' AND obj_name IS NOT INITIAL.` )
      ( `        CONCATENATE ls_message-obj_type ls_message-obj_name ls_message-text INTO lv_file SEPARATED BY space.` )
      ( `        APPEND lv_file TO ct_unread.` )
      ( `      ENDLOOP.` )
      ( `      lt_results = zcl_abapgit_repo_status=>calculate( li_repo ).` )
      " lstate D: deleted in the system while the repository stayed registered (e.g. an uninstall
      " that kept authorization objects for roles) - GitHub did not change, the pull restores it
      ( `      LOOP AT lt_results INTO ls_result WHERE rstate IS NOT INITIAL OR lstate = 'D'.` )
      " a package gone on GitHub: no pull deletes it, PKG_OBSOLETE does once it is empty
      ( `        IF ls_result-obj_type = 'DEVC' AND ls_result-rstate = 'D'.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      " IV_KEEP: the repository's own package stays as it is (repo_pull): its file is no difference
      ( `        IF iv_keep = abap_true AND ls_result-obj_type = 'DEVC' AND ls_result-obj_name = iv_package AND ls_result-rstate <> 'D'.` )
      ( `          SELECT SINGLE devclass FROM tdevc INTO lv_known WHERE devclass = ls_result-obj_name.` )
      ( `          IF sy-subrc = 0.` )
      ( `            CONTINUE.` )
      ( `          ENDIF.` )
      ( `        ENDIF.` )
      ( `        IF ls_result-filename CP '*.i18n.*'.` )
      ( `          cv_i18n = cv_i18n + 1.` )
      ( `          CONCATENATE ls_result-path ls_result-filename INTO lv_file.` )
      ( `          APPEND lv_file TO ct_i18n.` )
      ( `        ELSE.` )
      ( `          cv_count = cv_count + 1.` )
      ( `          CONCATENATE ls_result-path ls_result-filename INTO lv_file.` )
      ( `          APPEND lv_file TO ct_files.` )
      " a package whose short text alone differs: "PACKAGE file" (PKG_TEXT sets the text)
      ( `          IF ls_result-obj_type = 'DEVC' AND ls_result-lstate <> 'D' AND ls_result-rstate <> 'D'.` )
      ( `            READ TABLE lt_local ASSIGNING FIELD-SYMBOL(<ls_local>) WITH KEY file-path = ls_result-path file-filename = ls_result-filename.` )
      ( `            IF sy-subrc = 0.` )
      ( `              READ TABLE lt_remote ASSIGNING FIELD-SYMBOL(<ls_remote>) WITH KEY path = ls_result-path filename = ls_result-filename.` )
      ( `              IF sy-subrc = 0 AND zcl_aik_abapgit=>only_text_differs( i_local = <ls_local>-file-data i_remote = <ls_remote>-data ) = abap_true.` )
      ( `                CONCATENATE ls_result-obj_name lv_file INTO lv_file SEPARATED BY space.` )
      ( `                APPEND lv_file TO ct_text.` )
      ( `              ENDIF.` )
      ( `            ENDIF.` )
      ( `          ENDIF.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      " objects gone on GitHub: abapGit reports their files like those of an object created here (LSTATE A)
      ( `      PERFORM gone_objects USING li_repo CHANGING lt_gone.` )
      ( `      LOOP AT lt_results INTO ls_result WHERE rstate IS INITIAL AND lstate = 'A' AND obj_type <> 'DEVC'.` )
      ( `        CONCATENATE ls_result-obj_type ls_result-obj_name INTO lv_object SEPARATED BY space.` )
      ( `        READ TABLE lt_gone TRANSPORTING NO FIELDS WITH KEY table_line = lv_object.` )
      ( `        IF sy-subrc = 0.` )
      ( `          cv_count = cv_count + 1.` )
      ( `          CONCATENATE ls_result-path ls_result-filename INTO lv_file.` )
      ( `          APPEND lv_file TO ct_files.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      " sources only the system changed: no pull brings them back, and after a pull they are the sign
      " that an old source stayed active. Other files differ by serialization too often
      ( `      LOOP AT lt_results INTO ls_result WHERE rstate IS INITIAL AND lstate = 'M'.` )
      ( `        IF ls_result-filename CP '*.abap' OR ls_result-filename CP '*.asddls' OR ls_result-filename CP '*.asdcls'` )
      ( `            OR ls_result-filename CP '*.asbdef' OR ls_result-filename CP '*.asddlxs' OR ls_result-filename CP '*.srvdsrv'.` )
      ( `          CONCATENATE ls_result-path ls_result-filename INTO lv_file.` )
      ( `          APPEND lv_file TO ct_local.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " objects a pull brought that are gone on GitHub, lines "TYPE NAME"
      ( `FORM gone_objects USING ii_repo TYPE REF TO zif_abapgit_repo CHANGING ct_gone TYPE string_table RAISING zcx_abapgit_exception.` )
      ( `  DATA lt_results TYPE zif_abapgit_definitions=>ty_results_tt.` )
      ( `  DATA ls_result  TYPE zif_abapgit_definitions=>ty_result.` )
      ( `  DATA lt_sums    TYPE zif_abapgit_git_definitions=>ty_file_signatures_tt.` )
      ( `  DATA ls_sum     LIKE LINE OF lt_sums.` )
      ( `  DATA lt_known   TYPE string_table.` )
      ( `  DATA lt_objects TYPE string_table.` )
      ( `  DATA lv_object  TYPE string.` )
      ( `  DATA lv_file    TYPE string.` )
      ( `  DATA lt_files   TYPE zcl_aik_abapgit=>tt_file_state.` )
      ( `  DATA ls_file    TYPE zcl_aik_abapgit=>ty_file_state.` )
      ( `  CLEAR ct_gone.` )
      ( `  lt_results = zcl_abapgit_repo_status=>calculate( ii_repo ).` )
      ( `  LOOP AT lt_results INTO ls_result WHERE obj_type IS NOT INITIAL AND obj_type <> 'DEVC' AND ( ( lstate = 'A' AND rstate IS INITIAL ) OR rstate = 'D' ).` )
      ( `    CONCATENATE ls_result-obj_type ls_result-obj_name INTO lv_object SEPARATED BY space.` )
      ( `    APPEND lv_object TO lt_objects.` )
      ( `  ENDLOOP.` )
      ( `  IF lt_objects IS INITIAL.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  SORT lt_objects.` )
      ( `  DELETE ADJACENT DUPLICATES FROM lt_objects.` )
      ( `  lt_sums = ii_repo->checksums( )->get_checksums_per_file( ).` )
      ( `  LOOP AT lt_sums INTO ls_sum.` )
      ( `    CONCATENATE ls_sum-path ls_sum-filename INTO lv_file.` )
      ( `    APPEND lv_file TO lt_known.` )
      ( `  ENDLOOP.` )
      ( `  LOOP AT lt_objects INTO lv_object.` )
      ( `    CLEAR lt_files.` )
      ( `    LOOP AT lt_results INTO ls_result WHERE obj_type = lv_object(4) AND obj_name = lv_object+5.` )
      ( `      CLEAR ls_file.` )
      ( `      CONCATENATE ls_result-path ls_result-filename INTO ls_file-file.` )
      ( `      ls_file-lstate = ls_result-lstate.` )
      ( `      ls_file-rstate = ls_result-rstate.` )
      ( `      ls_file-moved  = ls_result-packmove.` )
      ( `      APPEND ls_file TO lt_files.` )
      ( `    ENDLOOP.` )
      ( `    IF zcl_aik_abapgit=>gone_on_github( it_files = lt_files it_known = lt_known ) = abap_true.` )
      ( `      APPEND lv_object TO ct_gone.` )
      ( `    ENDIF.` )
      ( `  ENDLOOP.` )
      ( `  lt_objects = ct_gone.` )
      ( `  LOOP AT lt_objects INTO lv_object.` )
      ( `    IF zcl_aik_abapgit=>stays_without_file( i_object = lv_object it_gone = lt_objects ) = abap_true.` )
      ( `      DELETE ct_gone WHERE table_line = lv_object.` )
      ( `    ENDIF.` )
      ( `  ENDLOOP.` )
      ( `ENDFORM.` )
      " parent of a subpackage from the remote folders (folder logic FULL: folder = package name,
      " the start folder /src/ = the repository package)
      ( `FORM repo_package_parent USING iv_package TYPE devclass iv_sub TYPE devclass iv_user TYPE string` )
      ( `                               iv_token TYPE string CHANGING cv_parent TYPE devclass.` )
      ( `  DATA li_repo  TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lv_error TYPE string.` )
      ( `  DATA lt_parts TYPE string_table.` )
      ( `  DATA lv_count TYPE i.` )
      ( `  DATA lv_last  TYPE string.` )
      ( `  DATA lv_prev  TYPE string.` )
      ( `  DATA lv_sub   TYPE string.` )
      ( `  CLEAR cv_parent.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo lv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  lv_sub = to_lower( iv_sub ).` )
      ( `  TRY.` )
      ( `      DATA(lt_files) = li_repo->get_files_remote( ).` )
      ( `    CATCH zcx_abapgit_exception.` )
      ( `      RETURN.` )
      ( `  ENDTRY.` )
      ( `  LOOP AT lt_files ASSIGNING FIELD-SYMBOL(<ls_file>) WHERE filename = 'package.devc.xml'.` )
      ( `    SPLIT <ls_file>-path AT '/' INTO TABLE lt_parts.` )
      ( `    DELETE lt_parts WHERE table_line IS INITIAL.` )
      ( `    lv_count = lines( lt_parts ).` )
      ( `    IF lv_count < 2.` )
      ( `      CONTINUE.` )
      ( `    ENDIF.` )
      ( `    READ TABLE lt_parts INDEX lv_count INTO lv_last.` )
      ( `    IF lv_last <> lv_sub.` )
      ( `      CONTINUE.` )
      ( `    ENDIF.` )
      ( `    READ TABLE lt_parts INDEX lv_count - 1 INTO lv_prev.` )
      ( `    IF lv_count = 2.` )
      ( `      cv_parent = iv_package.` )
      ( `    ELSE.` )
      ( `      cv_parent = to_upper( lv_prev ).` )
      ( `    ENDIF.` )
      ( `    RETURN.` )
      ( `  ENDLOOP.` )
      ( `ENDFORM.` )
      " type of a table field: its own one, or the one of its data element - for the repository's side
      " (IV_NEW) from the files of the repository first, the system may not have the element yet
      ( `FORM field_type USING iv_table TYPE csequence is_field TYPE dd03p iv_new TYPE abap_bool it_remote TYPE zif_abapgit_git_definitions=>ty_files_tt` )
      ( `              CHANGING cs_type TYPE zcl_aik_abapgit=>ty_field_type.` )
      ( `  DATA ls_file   TYPE zif_abapgit_git_definitions=>ty_file.` )
      ( `  DATA li_xml    TYPE REF TO zif_abapgit_xml_input.` )
      ( `  DATA ls_dd04v  TYPE dd04v.` )
      ( `  DATA ls_dd01v  TYPE dd01v.` )
      ( `  DATA ls_dd03l  TYPE dd03l.` )
      ( `  DATA lv_file   TYPE string.` )
      ( `  DATA lv_xml    TYPE string.` )
      ( `  CLEAR cs_type.` )
      ( `  IF is_field-rollname IS INITIAL.` )
      ( `    cs_type-known    = abap_true.` )
      ( `    cs_type-datatype = is_field-datatype.` )
      ( `    cs_type-leng     = is_field-leng.` )
      ( `    cs_type-decimals = is_field-decimals.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      " the active table knows the type of its field, also when its data element is gone
      ( `  IF iv_new = abap_false.` )
      ( `    SELECT SINGLE datatype leng decimals FROM dd03l INTO CORRESPONDING FIELDS OF ls_dd03l` )
      ( `      WHERE tabname = iv_table AND fieldname = is_field-fieldname AND as4local = 'A'.` )
      ( `    IF sy-subrc = 0 AND ls_dd03l-datatype IS NOT INITIAL.` )
      ( `      cs_type-known    = abap_true.` )
      ( `      cs_type-datatype = ls_dd03l-datatype.` )
      ( `      cs_type-leng     = ls_dd03l-leng.` )
      ( `      cs_type-decimals = ls_dd03l-decimals.` )
      ( `      RETURN.` )
      ( `    ENDIF.` )
      ( `  ENDIF.` )
      ( `  IF iv_new = abap_true.` )
      ( `    CONCATENATE is_field-rollname '.dtel.xml' INTO lv_file.` )
      ( `    lv_file = to_lower( lv_file ).` )
      ( `    REPLACE ALL OCCURRENCES OF '/' IN lv_file WITH '#'.` )
      ( `    LOOP AT it_remote INTO ls_file WHERE filename = lv_file.` )
      ( `      lv_xml = zcl_abapgit_convert=>xstring_to_string_utf8( ls_file-data ).` )
      ( `      CREATE OBJECT li_xml TYPE zcl_abapgit_xml_input EXPORTING iv_xml = lv_xml iv_filename = lv_file.` )
      ( `      li_xml->read( EXPORTING iv_name = 'DD04V' CHANGING cg_data = ls_dd04v ).` )
      ( `      EXIT.` )
      ( `    ENDLOOP.` )
      ( `    IF ls_dd04v-refkind = 'D' AND ls_dd04v-domname IS NOT INITIAL.` )
      ( `      CONCATENATE ls_dd04v-domname '.doma.xml' INTO lv_file.` )
      ( `      lv_file = to_lower( lv_file ).` )
      ( `      REPLACE ALL OCCURRENCES OF '/' IN lv_file WITH '#'.` )
      ( `      LOOP AT it_remote INTO ls_file WHERE filename = lv_file.` )
      ( `        lv_xml = zcl_abapgit_convert=>xstring_to_string_utf8( ls_file-data ).` )
      ( `        CREATE OBJECT li_xml TYPE zcl_abapgit_xml_input EXPORTING iv_xml = lv_xml iv_filename = lv_file.` )
      ( `        li_xml->read( EXPORTING iv_name = 'DD01V' CHANGING cg_data = ls_dd01v ).` )
      ( `        EXIT.` )
      ( `      ENDLOOP.` )
      ( `      IF ls_dd01v-datatype IS INITIAL.` )
      ( `        SELECT SINGLE datatype leng decimals FROM dd01l INTO CORRESPONDING FIELDS OF ls_dd01v` )
      ( `          WHERE domname = ls_dd04v-domname AND as4local = 'A'.` )
      ( `      ENDIF.` )
      ( `      IF ls_dd01v-datatype IS NOT INITIAL.` )
      ( `        cs_type-known    = abap_true.` )
      ( `        cs_type-datatype = ls_dd01v-datatype.` )
      ( `        cs_type-leng     = ls_dd01v-leng.` )
      ( `        cs_type-decimals = ls_dd01v-decimals.` )
      ( `      ENDIF.` )
      ( `      RETURN.` )
      ( `    ENDIF.` )
      ( `  ENDIF.` )
      ( `  IF ls_dd04v-rollname IS INITIAL.` )
      ( `    SELECT SINGLE rollname datatype leng decimals FROM dd04l INTO CORRESPONDING FIELDS OF ls_dd04v` )
      ( `      WHERE rollname = is_field-rollname AND as4local = 'A'.` )
      ( `  ENDIF.` )
      ( `  IF ls_dd04v-datatype IS NOT INITIAL.` )
      ( `    cs_type-known    = abap_true.` )
      ( `    cs_type-datatype = ls_dd04v-datatype.` )
      ( `    cs_type-leng     = ls_dd04v-leng.` )
      ( `    cs_type-decimals = ls_dd04v-decimals.` )
      ( `  ENDIF.` )
      ( `ENDFORM.` )
      " what the repository's version of a table would lose (TABLE_LOSS); empty = nothing. abapGit reports
      " every other data element as data loss, but no shorter field without one: both are judged here.
      " IV_LISTED: abapGit reported it; else only database tables that keep data count
      ( `FORM table_check USING ii_repo TYPE REF TO zif_abapgit_repo iv_table TYPE csequence iv_listed TYPE abap_bool` )
      ( `                 CHANGING cv_loss TYPE string cv_file TYPE string.` )
      ( `  DATA lt_local  TYPE zif_abapgit_definitions=>ty_files_item_tt.` )
      ( `  DATA ls_local  TYPE zif_abapgit_definitions=>ty_file_item.` )
      ( `  DATA lt_remote TYPE zif_abapgit_git_definitions=>ty_files_tt.` )
      ( `  DATA ls_remote TYPE zif_abapgit_git_definitions=>ty_file.` )
      ( `  DATA li_old    TYPE REF TO zif_abapgit_xml_input.` )
      ( `  DATA li_new    TYPE REF TO zif_abapgit_xml_input.` )
      ( `  DATA lt_old    TYPE STANDARD TABLE OF dd03p WITH DEFAULT KEY.` )
      ( `  DATA ls_old    TYPE dd03p.` )
      ( `  DATA lt_new    TYPE STANDARD TABLE OF dd03p WITH DEFAULT KEY.` )
      ( `  DATA ls_new    TYPE dd03p.` )
      ( `  DATA ls_dd02v  TYPE dd02v.` )
      ( `  DATA lv_xml    TYPE string.` )
      ( `  DATA lv_found  TYPE abap_bool.` )
      ( `  DATA lt_fields TYPE zcl_aik_abapgit=>tt_field_change.` )
      ( `  DATA ls_field  TYPE zcl_aik_abapgit=>ty_field_change.` )
      ( `  DATA lx_error  TYPE REF TO zcx_abapgit_exception.` )
      ( `  FIELD-SYMBOLS <lv_gtt> TYPE any.` )
      ( `  CLEAR: cv_loss, cv_file.` )
      ( `  TRY.` )
      ( `      lt_local = ii_repo->get_files_local( ).` )
      ( `      LOOP AT lt_local INTO ls_local WHERE item-obj_type = 'TABL' AND item-obj_name = iv_table AND file-filename CP '*.tabl.xml'.` )
      ( `        lv_found = abap_true.` )
      ( `        EXIT.` )
      ( `      ENDLOOP.` )
      ( `      IF lv_found = abap_false.` )
      ( `        RETURN.` )
      ( `      ENDIF.` )
      ( `      CLEAR lv_found.` )
      ( `      lt_remote = ii_repo->get_files_remote( ).` )
      ( `      LOOP AT lt_remote INTO ls_remote WHERE filename = ls_local-file-filename.` )
      ( `        lv_found = abap_true.` )
      ( `        EXIT.` )
      ( `      ENDLOOP.` )
      ( `      IF lv_found = abap_false.` )
      ( `        RETURN.` )
      ( `      ENDIF.` )
      ( `      CONCATENATE ls_remote-path ls_remote-filename INTO cv_file.` )
      ( `      lv_xml = zcl_abapgit_convert=>xstring_to_string_utf8( ls_local-file-data ).` )
      ( `      CREATE OBJECT li_old TYPE zcl_abapgit_xml_input EXPORTING iv_xml = lv_xml iv_filename = ls_local-file-filename.` )
      ( `      lv_xml = zcl_abapgit_convert=>xstring_to_string_utf8( ls_remote-data ).` )
      ( `      CREATE OBJECT li_new TYPE zcl_abapgit_xml_input EXPORTING iv_xml = lv_xml iv_filename = ls_remote-filename.` )
      ( `      IF iv_listed = abap_false.` )
      ( `        li_old->read( EXPORTING iv_name = 'DD02V' CHANGING cg_data = ls_dd02v ).` )
      ( `        IF ls_dd02v-tabclass <> 'TRANSP'.` )
      ( `          RETURN.` )
      ( `        ENDIF.` )
      ( `        ASSIGN COMPONENT 'IS_GTT' OF STRUCTURE ls_dd02v TO <lv_gtt>.` )
      ( `        IF sy-subrc = 0 AND <lv_gtt> = abap_true.` )
      ( `          RETURN.` )
      ( `        ENDIF.` )
      ( `      ENDIF.` )
      ( `      li_old->read( EXPORTING iv_name = 'DD03P_TABLE' CHANGING cg_data = lt_old ).` )
      ( `      li_new->read( EXPORTING iv_name = 'DD03P_TABLE' CHANGING cg_data = lt_new ).` )
      ( `      LOOP AT lt_old INTO ls_old.` )
      ( `        CLEAR ls_field.` )
      ( `        ls_field-field = ls_old-fieldname.` )
      ( `        IF ls_old-precfield IS NOT INITIAL.` )
      ( `          CONCATENATE ls_old-fieldname ls_old-precfield INTO ls_field-field SEPARATED BY space.` )
      ( `        ENDIF.` )
      ( `        READ TABLE lt_new INTO ls_new WITH KEY fieldname = ls_old-fieldname precfield = ls_old-precfield.` )
      ( `        IF sy-subrc <> 0.` )
      ( `          ls_field-gone = abap_true.` )
      ( `        ELSE.` )
      ( `          ls_field-old_element = ls_old-rollname.` )
      ( `          ls_field-new_element = ls_new-rollname.` )
      ( `          IF ls_old-rollname <> ls_new-rollname OR ls_old-rollname IS INITIAL.` )
      ( `            PERFORM field_type USING iv_table ls_old abap_false lt_remote CHANGING ls_field-old_type.` )
      ( `            PERFORM field_type USING iv_table ls_new abap_true lt_remote CHANGING ls_field-new_type.` )
      ( `          ENDIF.` )
      ( `        ENDIF.` )
      ( `        APPEND ls_field TO lt_fields.` )
      ( `      ENDLOOP.` )
      ( `      cv_loss = zcl_aik_abapgit=>table_loss( lt_fields ).` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_loss = lx_error->get_text( ).` )
      ( `      CONCATENATE 'definition not readable:' cv_loss INTO cv_loss SEPARATED BY space.` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " the tables a pull leaves out because their change can lose data (same rule as in REPO_PULL)
      ( `FORM repo_tables_held USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string` )
      ( `                      CHANGING ct_names TYPE string_table ct_files TYPE string_table ct_texts TYPE string_table cv_error TYPE string.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_pull   TYPE REF TO zif_abapgit_repo_pull.` )
      ( `  DATA ls_checks TYPE zif_abapgit_definitions=>ty_deserialize_checks.` )
      ( `  DATA lx_error  TYPE REF TO zcx_abapgit_exception.` )
      ( `  DATA lv_loss   TYPE string.` )
      ( `  DATA lv_file   TYPE string.` )
      ( `  DATA lv_name   TYPE string.` )
      ( `  DATA lt_results TYPE zif_abapgit_definitions=>ty_results_tt.` )
      ( `  DATA ls_result TYPE zif_abapgit_definitions=>ty_result.` )
      ( `  DATA lt_gone   TYPE string_table.` )
      ( `  DATA lv_listed TYPE abap_bool.` )
      ( `  FIELD-SYMBOLS <ls_item> TYPE zif_abapgit_definitions=>ty_overwrite.` )
      ( `  CLEAR: ct_names, ct_files, ct_texts, cv_error.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_pull = zcl_abapgit_repo_factory=>get_repo_pull( li_repo ).` )
      ( `      ls_checks = li_pull->checks( ).` )
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE obj_type = 'TABL' AND action <> zif_abapgit_objects=>c_deserialize_action-delete.` )
      ( `        READ TABLE ls_checks-data_loss TRANSPORTING NO FIELDS WITH KEY obj_type = 'TABL' obj_name = <ls_item>-obj_name.` )
      ( `        lv_listed = boolc( sy-subrc = 0 ).` )
      ( `        PERFORM table_check USING li_repo <ls_item>-obj_name lv_listed CHANGING lv_loss lv_file.` )
      ( `        IF lv_loss IS INITIAL.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        lv_name = <ls_item>-obj_name.` )
      ( `        APPEND lv_name TO ct_names.` )
      ( `        APPEND lv_file TO ct_files.` )
      ( `        CONCATENATE lv_name ': ' lv_loss INTO lv_loss RESPECTING BLANKS.` )
      ( `        APPEND lv_loss TO ct_texts.` )
      ( `      ENDLOOP.` )
      " a table a pull brought that is gone on GitHub and holds data: no pull deletes it, so its files are
      " no difference a pull can settle
      ( `      PERFORM gone_objects USING li_repo CHANGING lt_gone.` )
      ( `      lt_results = zcl_abapgit_repo_status=>calculate( li_repo ).` )
      ( `      LOOP AT ls_checks-delete_tabl_with_data ASSIGNING <ls_item>.` )
      ( `        CONCATENATE <ls_item>-obj_type <ls_item>-obj_name INTO lv_name SEPARATED BY space.` )
      ( `        READ TABLE lt_gone TRANSPORTING NO FIELDS WITH KEY table_line = lv_name.` )
      ( `        IF sy-subrc <> 0.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        lv_name = <ls_item>-obj_name.` )
      ( `        APPEND lv_name TO ct_names.` )
      ( `        LOOP AT lt_results INTO ls_result WHERE obj_type = <ls_item>-obj_type AND obj_name = <ls_item>-obj_name.` )
      ( `          CONCATENATE ls_result-path ls_result-filename INTO lv_file.` )
      ( `          APPEND lv_file TO ct_files.` )
      ( `        ENDLOOP.` )
      ( `        CONCATENATE lv_name ': gone on GitHub, it stays because it holds data' INTO lv_loss.` )
      ( `        APPEND lv_loss TO ct_texts.` )
      ( `      ENDLOOP.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " abapGit deletes before it imports. A data element, domain, structure or table type that an active table
      " still uses stays in this pull: left out or not activated, the table would be broken without it. When
      " the pull has changed the table, nothing uses the type any more and the next round deletes it
      ( `FORM used_types CHANGING cs_checks TYPE zif_abapgit_definitions=>ty_deserialize_checks ct_messages TYPE string_table.` )
      ( `  TYPES: BEGIN OF ty_use,` )
      ( `           type TYPE tadir-object,` )
      ( `           name TYPE tadir-obj_name,` )
      ( `         END OF ty_use.` )
      ( `  DATA lt_use   TYPE STANDARD TABLE OF ty_use WITH DEFAULT KEY.` )
      ( `  DATA ls_use   TYPE ty_use.` )
      ( `  DATA lt_name  TYPE STANDARD TABLE OF dd03l-tabname WITH DEFAULT KEY.` )
      ( `  DATA lv_name  TYPE dd03l-tabname.` )
      ( `  DATA lt_roll  TYPE STANDARD TABLE OF dd04l-rollname WITH DEFAULT KEY.` )
      ( `  DATA lv_roll  TYPE dd04l-rollname.` )
      ( `  DATA lv_line  TYPE string.` )
      ( `  DATA lv_again TYPE abap_bool.` )
      ( `  DATA lv_gone  TYPE abap_bool.` )
      ( `  FIELD-SYMBOLS <ls_item> TYPE zif_abapgit_definitions=>ty_overwrite.` )
      " a type that stays needs its own types (a data element its domain): again until nothing changes
      ( `  DO.` )
      ( `    CLEAR lv_again.` )
      ( `    LOOP AT cs_checks-overwrite ASSIGNING <ls_item> WHERE action = zif_abapgit_objects=>c_deserialize_action-delete AND decision <> zif_abapgit_definitions=>c_no.` )
      ( `      CLEAR lt_use.` )
      ( `      ls_use-type = 'TABL'.` )
      ( `      CASE <ls_item>-obj_type.` )
      ( `        WHEN 'DTEL' OR 'TTYP' OR 'TABL'.` )
      ( `          SELECT DISTINCT f~tabname FROM dd03l AS f INNER JOIN dd02l AS t ON t~tabname = f~tabname AND t~as4local = f~as4local INTO TABLE lt_name` )
      ( `            WHERE ( f~rollname = <ls_item>-obj_name OR f~precfield = <ls_item>-obj_name ) AND f~as4local = 'A'` )
      ( `              AND t~tabclass IN ('TRANSP','POOL','CLUSTER','INTTAB','APPEND').` )
      ( `          LOOP AT lt_name INTO lv_name.` )
      ( `            ls_use-name = lv_name.` )
      ( `            APPEND ls_use TO lt_use.` )
      ( `          ENDLOOP.` )
      ( `        WHEN 'DOMA'.` )
      ( `          SELECT rollname FROM dd04l INTO TABLE lt_roll WHERE domname = <ls_item>-obj_name AND as4local = 'A'.` )
      ( `          ls_use-type = 'DTEL'.` )
      ( `          LOOP AT lt_roll INTO lv_roll.` )
      ( `            ls_use-name = lv_roll.` )
      ( `            APPEND ls_use TO lt_use.` )
      ( `          ENDLOOP.` )
      ( `      ENDCASE.` )
      ( `      LOOP AT lt_use INTO ls_use WHERE name <> <ls_item>-obj_name.` )
      " a user that goes in the same pull does not count (a table with data stays, though)
      ( `        lv_gone = abap_false.` )
      ( `        READ TABLE cs_checks-overwrite TRANSPORTING NO FIELDS WITH KEY obj_type = ls_use-type obj_name = ls_use-name action = zif_abapgit_objects=>c_deserialize_action-delete.` )
      ( `        IF sy-subrc = 0.` )
      ( `          READ TABLE cs_checks-overwrite TRANSPORTING NO FIELDS WITH KEY obj_type = ls_use-type obj_name = ls_use-name decision = zif_abapgit_definitions=>c_no.` )
      ( `          IF sy-subrc <> 0.` )
      ( `            READ TABLE cs_checks-delete_tabl_with_data TRANSPORTING NO FIELDS WITH KEY obj_type = ls_use-type obj_name = ls_use-name.` )
      ( `            IF sy-subrc <> 0.` )
      ( `              lv_gone = abap_true.` )
      ( `            ENDIF.` )
      ( `          ENDIF.` )
      ( `        ENDIF.` )
      ( `        IF lv_gone = abap_true.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `        lv_again = abap_true.` )
      ( `        CONCATENATE 'W' <ls_item>-obj_type <ls_item>-obj_name 'stays in this pull:' ls_use-type ls_use-name 'still uses it' INTO lv_line SEPARATED BY space.` )
      ( `        APPEND lv_line TO ct_messages.` )
      ( `        EXIT.` )
      ( `      ENDLOOP.` )
      ( `    ENDLOOP.` )
      ( `    IF lv_again = abap_false.` )
      ( `      EXIT.` )
      ( `    ENDIF.` )
      ( `  ENDDO.` )
      ( `ENDFORM.` )
      ( `FORM repo_pull USING iv_package TYPE devclass iv_trkorr TYPE trkorr iv_user TYPE string iv_token TYPE string` )
      ( `                     iv_takeover TYPE abap_bool iv_keep TYPE abap_bool it_own TYPE string_table it_drafts TYPE string_table` )
      ( `              CHANGING ct_messages TYPE string_table cv_status TYPE sy-msgty cv_error TYPE string` )
      ( `                       ct_own TYPE string_table cv_own TYPE abap_bool.` )
      ( `  DATA li_repo     TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_pull     TYPE REF TO zif_abapgit_repo_pull.` )
      ( `  DATA ls_checks   TYPE zif_abapgit_definitions=>ty_deserialize_checks.` )
      ( `  DATA li_log      TYPE REF TO zif_abapgit_log.` )
      ( `  DATA lt_messages TYPE zif_abapgit_log=>ty_log_outs.` )
      ( `  DATA ls_message  TYPE zif_abapgit_log=>ty_log_out.` )
      ( `  DATA lo_settings TYPE REF TO zcl_abapgit_settings.` )
      ( `  DATA lv_popup    TYPE abap_bool.` )
      ( `  DATA lv_line     TYPE string.` )
      ( `  DATA lv_known    TYPE devclass.` )
      ( `  DATA lv_loss     TYPE string.` )
      ( `  DATA lv_file     TYPE string.` )
      ( `  DATA lv_listed   TYPE abap_bool.` )
      ( `  DATA lt_kept     TYPE string_table.` )
      ( `  DATA lt_items    TYPE string_table.` )
      ( `  DATA lt_gone     TYPE string_table.` )
      ( `  DATA lv_users    TYPE string.` )
      ( `  DATA lt_before   TYPE zif_abapgit_definitions=>ty_results_tt.` )
      ( `  DATA lt_import   TYPE zif_abapgit_definitions=>ty_results_tt.` )
      ( `  DATA ls_import   TYPE zif_abapgit_definitions=>ty_result.` )
      ( `  DATA lt_remote   TYPE zif_abapgit_git_definitions=>ty_files_tt.` )
      ( `  DATA lv_pulled   TYPE abap_bool.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  FIELD-SYMBOLS <ls_item> TYPE zif_abapgit_definitions=>ty_overwrite.` )
      ( `  CLEAR: ct_own, cv_own.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_repo->refresh( iv_drop_cache = abap_true ).` )
      ( `      li_pull = zcl_abapgit_repo_factory=>get_repo_pull( li_repo ).` )
      ( `      ls_checks = li_pull->checks( ).` )
      ( `      PERFORM kept_objects USING li_repo it_own CHANGING lt_kept.` )
      " IV_KEEP: the repository's own package is a root the kit did not create, or the package of a kit
      " tool - it keeps its text and attributes. Decision "no" takes it out of the pull; the packages
      " below follow the repository, deletions stay a matter of the go
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item>.` )
      ( `        CLEAR <ls_item>-decision.` )
      " a package the repository no longer has: abapGit deletes before it moves the objects, so it would only
      " delete it when it is empty by chance. The kit does it with its own go (PKG_OBSOLETE)
      ( `        IF <ls_item>-obj_type = 'DEVC' AND <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-delete.` )
      ( `          <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `          DELETE ls_checks-warning_package WHERE obj_type = 'DEVC' AND obj_name = <ls_item>-obj_name.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        IF iv_keep = abap_false OR <ls_item>-obj_type <> 'DEVC' OR <ls_item>-obj_name <> iv_package` )
      ( `            OR <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-delete_add.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        SELECT SINGLE devclass FROM tdevc INTO lv_known WHERE devclass = <ls_item>-obj_name.` )
      ( `        IF sy-subrc = 0.` )
      ( `          <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `          DELETE ls_checks-warning_package WHERE obj_type = 'DEVC' AND obj_name = <ls_item>-obj_name.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      " abapGit would delete every object the repository does not have, also one created here: only what a
      " pull brought goes, the rest stays without a question
      ( `      PERFORM gone_objects USING li_repo CHANGING lt_gone.` )
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE action = zif_abapgit_objects=>c_deserialize_action-delete AND decision <> zif_abapgit_definitions=>c_no.` )
      ( `        CONCATENATE <ls_item>-obj_type <ls_item>-obj_name INTO lv_line SEPARATED BY space.` )
      ( `        READ TABLE lt_gone TRANSPORTING NO FIELDS WITH KEY table_line = lv_line.` )
      ( `        IF sy-subrc <> 0.` )
      ( `          <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `          DELETE ls_checks-delete_tabl_with_data WHERE obj_type = <ls_item>-obj_type AND obj_name = <ls_item>-obj_name.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      " a table with data stays (REPO_DATALOSS) and needs no go: the rest is pulled
      ( `        READ TABLE ls_checks-delete_tabl_with_data TRANSPORTING NO FIELDS WITH KEY obj_type = <ls_item>-obj_type obj_name = <ls_item>-obj_name.` )
      ( `        IF sy-subrc = 0.` )
      ( `          <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      " a table whose change can lose data stays out, abapGit's own list or not (REPO_DATALOSS)
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE obj_type = 'TABL' AND action <> zif_abapgit_objects=>c_deserialize_action-delete.` )
      ( `        READ TABLE ls_checks-data_loss TRANSPORTING NO FIELDS WITH KEY obj_type = 'TABL' obj_name = <ls_item>-obj_name.` )
      ( `        lv_listed = boolc( sy-subrc = 0 ).` )
      ( `        PERFORM table_check USING li_repo <ls_item>-obj_name lv_listed CHANGING lv_loss lv_file.` )
      ( `        IF lv_loss IS NOT INITIAL.` )
      ( `          <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `          CONCATENATE 'W TABL' <ls_item>-obj_name 'skipped: data loss -' lv_loss INTO lv_line SEPARATED BY space.` )
      ( `          APPEND lv_line TO ct_messages.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      PERFORM used_types CHANGING ls_checks ct_messages.` )
      " a file gone on GitHub: abapGit would delete the whole object and create it again (delete_add) -
      " with everything that uses it still there. As an overwrite the import updates it in place: the
      " import of an app removes its superfluous pages, the one of a class its tests; other parts can stay
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE action = zif_abapgit_objects=>c_deserialize_action-delete_add AND decision <> zif_abapgit_definitions=>c_no.` )
      ( `        CONCATENATE <ls_item>-obj_type <ls_item>-obj_name INTO lv_line SEPARATED BY space.` )
      ( `        READ TABLE lt_kept TRANSPORTING NO FIELDS WITH KEY table_line = lv_line.` )
      ( `        IF iv_takeover = abap_true AND sy-subrc <> 0.` )
      ( `          CONCATENATE 'W' <ls_item>-obj_type <ls_item>-obj_name 'updated in place, not deleted: a file of it is missing on GitHub, that part can stay in the system'` )
      ( `            INTO lv_line SEPARATED BY space.` )
      ( `          APPEND lv_line TO ct_messages.` )
      ( `        ENDIF.` )
      ( `        <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-overwrite.` )
      ( `        DELETE ls_checks-delete_tabl_with_data WHERE obj_type = <ls_item>-obj_type AND obj_name = <ls_item>-obj_name.` )
      ( `      ENDLOOP.` )
      " objects changed in the system or found in another package: only with a go (REPO_TAKEOVER).
      " An object that is still as the last own pull left it is not changed
      ( `      CLEAR lv_listed.` )
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE action <> zif_abapgit_objects=>c_deserialize_action-add AND action <> zif_abapgit_objects=>c_deserialize_action-update` )
      ( `          AND decision <> zif_abapgit_definitions=>c_no.` )
      ( `        CONCATENATE <ls_item>-obj_type <ls_item>-obj_name INTO lv_line SEPARATED BY space.` )
      ( `        READ TABLE lt_kept TRANSPORTING NO FIELDS WITH KEY table_line = lv_line.` )
      ( `        IF sy-subrc <> 0 OR <ls_item>-action <> zif_abapgit_objects=>c_deserialize_action-overwrite.` )
      ( `          lv_listed = 'X'.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      " an inactive draft of any object it writes is lost as well
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE decision <> zif_abapgit_definitions=>c_no.` )
      ( `        lv_users = zcl_aik_abapgit=>draft_users( i_type = <ls_item>-obj_type i_name = <ls_item>-obj_name it_drafts = it_drafts ).` )
      ( `        IF lv_users IS NOT INITIAL.` )
      ( `          lv_listed = 'X'.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      IF iv_takeover = abap_false AND ( lv_listed IS NOT INITIAL OR ls_checks-warning_package IS NOT INITIAL ).` )
      ( `        cv_error = 'Not pulled: it would overwrite objects changed in the system or in another package (REPO_TAKEOVER)'.` )
      ( `        RETURN.` )
      ( `      ENDIF.` )
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE decision <> zif_abapgit_definitions=>c_no.` )
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_yes.` )
      ( `      ENDLOOP.` )
      ( `      LOOP AT ls_checks-warning_package ASSIGNING <ls_item>.` )
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_yes.` )
      ( `      ENDLOOP.` )
      ( `      LOOP AT ls_checks-data_loss ASSIGNING <ls_item>.` )
      " judged above: yes for a table that loses nothing (another data element of the same type)
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `        READ TABLE ls_checks-overwrite TRANSPORTING NO FIELDS WITH KEY obj_type = <ls_item>-obj_type obj_name = <ls_item>-obj_name decision = zif_abapgit_definitions=>c_yes.` )
      ( `        IF sy-subrc = 0.` )
      ( `          <ls_item>-decision = zif_abapgit_definitions=>c_yes.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      LOOP AT ls_checks-delete_tabl_with_data ASSIGNING <ls_item>.` )
      ( `        <ls_item>-decision = zif_abapgit_definitions=>c_no.` )
      ( `        CONCATENATE 'W' <ls_item>-obj_type <ls_item>-obj_name 'not deleted: table has data' INTO lv_line SEPARATED BY space.` )
      ( `        APPEND lv_line TO ct_messages.` )
      ( `      ENDLOOP.` )
      ( `      ls_checks-requirements-decision = zif_abapgit_definitions=>c_yes.` )
      ( `      ls_checks-dependencies-decision = zif_abapgit_definitions=>c_yes.` )
      ( `      IF ls_checks-transport-required = abap_true AND iv_trkorr IS INITIAL.` )
      ( `        cv_error = 'The packages record changes: enter a request (P_TRKORR)'.` )
      ( `        RETURN.` )
      ( `      ENDIF.` )
      " abapGit asks for a request only when the root package of the repository records changes;
      " subpackages that record (Standard ABAP in HOME) need it as well - given request always
      ( `      IF iv_trkorr IS NOT INITIAL.` )
      ( `        ls_checks-transport-required  = abap_true.` )
      ( `        ls_checks-transport-transport = iv_trkorr.` )
      ( `      ENDIF.` )
      ( `      IF ls_checks-customizing-required = abap_true.` )
      ( `        ls_checks-customizing-transport = iv_trkorr.` )
      ( `      ENDIF.` )
      ( `      lo_settings = zcl_abapgit_persist_factory=>get_settings( )->read( ).` )
      ( `      lv_popup = lo_settings->get_activate_wo_popup( ).` )
      ( `      lo_settings->set_activate_wo_popup( abap_true ).` )
      ( `      CREATE OBJECT li_log TYPE zcl_abapgit_log.` )
      " what this pull imports: only of these objects the state afterwards is its own
      ( `      lt_before = zcl_abapgit_repo_status=>calculate( li_repo ).` )
      ( `      lt_remote = li_repo->get_files_remote( iv_ignore_files = abap_true ).` )
      ( `      lt_import = zcl_abapgit_file_deserialize=>get_results( li_repo ).` )
      ( `      LOOP AT lt_import INTO ls_import.` )
      ( `        READ TABLE ls_checks-overwrite TRANSPORTING NO FIELDS WITH KEY obj_type = ls_import-obj_type obj_name = ls_import-obj_name decision = zif_abapgit_definitions=>c_no.` )
      ( `        IF sy-subrc <> 0.` )
      ( `          CONCATENATE ls_import-obj_type ls_import-obj_name INTO lv_line SEPARATED BY space.` )
      ( `          APPEND lv_line TO lt_items.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      " the pull writes the active source of a class or interface; an old draft would be activated over it
      ( `      LOOP AT lt_import INTO ls_import WHERE obj_type = 'CLAS' OR obj_type = 'INTF'.` )
      ( `        CONCATENATE ls_import-obj_type ls_import-obj_name INTO lv_line SEPARATED BY space.` )
      ( `        READ TABLE lt_items TRANSPORTING NO FIELDS WITH KEY table_line = lv_line.` )
      ( `        IF sy-subrc = 0 AND cv_error IS INITIAL.` )
      ( `          lv_users = zcl_aik_abapgit=>draft_users( i_type = ls_import-obj_type i_name = ls_import-obj_name it_drafts = it_drafts ).` )
      ( `          IF lv_users IS NOT INITIAL.` )
      ( `            cv_error = zcl_aik_abapgit=>discard_draft( i_type = ls_import-obj_type i_name = ls_import-obj_name i_trkorr = iv_trkorr ).` )
      ( `          ENDIF.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `      IF cv_error IS INITIAL.` )
      ( `        li_pull->pull( is_checks = ls_checks ii_log = li_log ).` )
      ( `        COMMIT WORK AND WAIT.` )
      ( `        lv_pulled = abap_true.` )
      ( `      ELSE.` )
      ( `        CONCATENATE 'Not pulled: the inactive draft could not be discarded -' cv_error INTO cv_error SEPARATED BY space.` )
      ( `        CLEAR li_log.` )
      ( `      ENDIF.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `  IF lo_settings IS BOUND.` )
      ( `    lo_settings->set_activate_wo_popup( lv_popup ).` )
      ( `  ENDIF.` )
      ( `  " the abapGit log also after an exception: it names the objects that failed` )
      ( `  IF li_log IS BOUND.` )
      ( `    cv_status = li_log->get_status( ).` )
      ( `    lt_messages = li_log->get_messages( ).` )
      ( `    LOOP AT lt_messages INTO ls_message WHERE type CA 'EWA'.` )
      ( `      CONCATENATE ls_message-type ls_message-obj_type ls_message-obj_name ls_message-text` )
      ( `        INTO lv_line SEPARATED BY space.` )
      ( `      APPEND lv_line TO ct_messages.` )
      " an object with an error may still have its old state: not the pull's own. An error without a name
      " can be any object. Texts abapGit cannot import are no failed object
      ( `      IF ls_message-type CA 'EA' AND ls_message-text NS 'exceeds ABAP 30-characters' AND ls_message-text NS 'Import of translations for'.` )
      ( `        IF ls_message-obj_name IS INITIAL.` )
      ( `          CLEAR lt_items.` )
      ( `        ELSE.` )
      ( `          CONCATENATE ls_message-obj_type ls_message-obj_name INTO lv_line SEPARATED BY space.` )
      ( `          DELETE lt_items WHERE table_line = lv_line.` )
      ( `        ENDIF.` )
      ( `      ENDIF.` )
      ( `    ENDLOOP.` )
      ( `  ENDIF.` )
      ( `  IF lv_pulled = abap_true.` )
      ( `    PERFORM own_files USING li_repo lt_before lt_remote lt_items lt_kept it_own CHANGING ct_own cv_own.` )
      ( `  ENDIF.` )
      ( `ENDFORM.` )
      " objects abapGit sees as changed in the system although nobody changed them: every file that differs has
      " the content the last own pull left (IT_OWN: hash and file, from the run log). Lines "TYPE NAME"
      ( `FORM kept_objects USING ii_repo TYPE REF TO zif_abapgit_repo it_own TYPE string_table CHANGING ct_kept TYPE string_table.` )
      ( `  DATA lt_results TYPE zif_abapgit_definitions=>ty_results_tt.` )
      ( `  DATA ls_result  TYPE zif_abapgit_definitions=>ty_result.` )
      ( `  DATA lt_local   TYPE zif_abapgit_definitions=>ty_files_item_tt.` )
      ( `  DATA ls_local   TYPE zif_abapgit_definitions=>ty_file_item.` )
      ( `  DATA lt_objects TYPE string_table.` )
      ( `  DATA lv_object  TYPE string.` )
      ( `  DATA lt_files   TYPE zcl_aik_abapgit=>tt_file_state.` )
      ( `  DATA ls_file    TYPE zcl_aik_abapgit=>ty_file_state.` )
      ( `  CLEAR ct_kept.` )
      ( `  TRY.` )
      ( `      lt_results = zcl_abapgit_repo_status=>calculate( ii_repo ).` )
      ( `      lt_local = ii_repo->get_files_local( ).` )
      ( `    CATCH zcx_abapgit_exception.` )
      ( `      RETURN.` )
      ( `  ENDTRY.` )
      ( `  DELETE lt_results WHERE match = abap_true.` )
      ( `  LOOP AT lt_results INTO ls_result WHERE obj_type IS NOT INITIAL.` )
      ( `    CONCATENATE ls_result-obj_type ls_result-obj_name INTO lv_object SEPARATED BY space.` )
      ( `    APPEND lv_object TO lt_objects.` )
      ( `  ENDLOOP.` )
      ( `  SORT lt_objects.` )
      ( `  DELETE ADJACENT DUPLICATES FROM lt_objects.` )
      ( `  LOOP AT lt_objects INTO lv_object.` )
      ( `    CLEAR lt_files.` )
      ( `    LOOP AT lt_results INTO ls_result WHERE obj_type = lv_object(4) AND obj_name = lv_object+5.` )
      ( `      CLEAR: ls_file, ls_local.` )
      ( `      CONCATENATE ls_result-path ls_result-filename INTO ls_file-file.` )
      ( `      ls_file-lstate   = ls_result-lstate.` )
      ( `      ls_file-rstate   = ls_result-rstate.` )
      ( `      ls_file-moved    = ls_result-packmove.` )
      ( `      ls_file-inactive = ls_result-inactive.` )
      ( `      LOOP AT lt_local INTO ls_local WHERE file-path = ls_result-path AND file-filename = ls_result-filename.` )
      ( `        ls_file-sha = ls_local-file-sha1.` )
      ( `        EXIT.` )
      ( `      ENDLOOP.` )
      ( `      APPEND ls_file TO lt_files.` )
      ( `    ENDLOOP.` )
      ( `    IF zcl_aik_abapgit=>unchanged_since_pull( it_files = lt_files it_own = it_own ) = abap_true.` )
      ( `      APPEND lv_object TO ct_kept.` )
      ( `    ENDIF.` )
      ( `  ENDLOOP.` )
      ( `ENDFORM.` )
      " after a pull: the files the system writes differently from GitHub, with their hash. Only objects this
      " pull imported (IT_ITEMS); of the others (IT_KEPT) what was known before and is still the same
      ( `FORM own_files USING ii_repo TYPE REF TO zif_abapgit_repo it_before TYPE zif_abapgit_definitions=>ty_results_tt` )
      ( `                     it_remote TYPE zif_abapgit_git_definitions=>ty_files_tt it_items TYPE string_table` )
      ( `                     it_kept TYPE string_table it_own TYPE string_table` )
      ( `              CHANGING ct_own TYPE string_table cv_done TYPE abap_bool.` )
      ( `  DATA lt_local  TYPE zif_abapgit_definitions=>ty_files_item_tt.` )
      ( `  DATA ls_local  TYPE zif_abapgit_definitions=>ty_file_item.` )
      ( `  DATA ls_before TYPE zif_abapgit_definitions=>ty_result.` )
      ( `  DATA ls_remote TYPE zif_abapgit_git_definitions=>ty_file.` )
      ( `  DATA lv_object TYPE string.` )
      ( `  DATA lv_file   TYPE string.` )
      ( `  DATA lv_line   TYPE string.` )
      ( `  DATA lv_known  TYPE abap_bool.` )
      ( `  DATA lt_there  TYPE SORTED TABLE OF string WITH NON-UNIQUE KEY table_line.` )
      ( `  CLEAR: ct_own, cv_done.` )
      ( `  TRY.` )
      ( `      ii_repo->refresh( iv_drop_cache = abap_true ).` )
      ( `      lt_local = ii_repo->get_files_local( ).` )
      ( `    CATCH zcx_abapgit_exception.` )
      ( `      RETURN.` )
      ( `  ENDTRY.` )
      ( `  LOOP AT lt_local INTO ls_local WHERE item-obj_type IS NOT INITIAL.` )
      ( `    CONCATENATE ls_local-file-path ls_local-file-filename INTO lv_file.` )
      ( `    INSERT lv_file INTO TABLE lt_there.` )
      ( `    READ TABLE it_remote INTO ls_remote WITH KEY file_path COMPONENTS path = ls_local-file-path filename = ls_local-file-filename.` )
      ( `    IF sy-subrc = 0 AND ls_remote-sha1 = ls_local-file-sha1.` )
      ( `      CONTINUE.` )
      ( `    ENDIF.` )
      ( `    CONCATENATE ls_local-item-obj_type ls_local-item-obj_name INTO lv_object SEPARATED BY space.` )
      ( `    CONCATENATE ls_local-file-sha1 lv_file INTO lv_line SEPARATED BY space.` )
      ( `    PERFORM own_line USING lv_object lv_line it_items it_kept it_own CHANGING lv_known.` )
      ( `    IF lv_known = abap_true.` )
      ( `      APPEND lv_line TO ct_own.` )
      ( `    ENDIF.` )
      ( `  ENDLOOP.` )
      " a file on GitHub the system does not write at all (e.g. a translation abapGit cannot import)
      ( `  LOOP AT it_before INTO ls_before WHERE obj_type IS NOT INITIAL AND rstate <> 'D'.` )
      ( `    READ TABLE it_remote TRANSPORTING NO FIELDS WITH KEY file_path COMPONENTS path = ls_before-path filename = ls_before-filename.` )
      ( `    IF sy-subrc <> 0.` )
      ( `      CONTINUE.` )
      ( `    ENDIF.` )
      ( `    CONCATENATE ls_before-path ls_before-filename INTO lv_file.` )
      ( `    READ TABLE lt_there TRANSPORTING NO FIELDS WITH TABLE KEY table_line = lv_file.` )
      ( `    IF sy-subrc = 0.` )
      ( `      CONTINUE.` )
      ( `    ENDIF.` )
      ( `    CONCATENATE ls_before-obj_type ls_before-obj_name INTO lv_object SEPARATED BY space.` )
      ( `    CONCATENATE zcl_aik_abapgit=>c_no_file lv_file INTO lv_line SEPARATED BY space.` )
      ( `    PERFORM own_line USING lv_object lv_line it_items it_kept it_own CHANGING lv_known.` )
      ( `    IF lv_known = abap_true.` )
      ( `      APPEND lv_line TO ct_own.` )
      ( `    ENDIF.` )
      ( `  ENDLOOP.` )
      ( `  cv_done = abap_true.` )
      ( `ENDFORM.` )
      ( `FORM own_line USING iv_object TYPE string iv_line TYPE string it_items TYPE string_table it_kept TYPE string_table` )
      ( `                    it_own TYPE string_table CHANGING cv_known TYPE abap_bool.` )
      ( `  cv_known = abap_false.` )
      ( `  READ TABLE it_items TRANSPORTING NO FIELDS WITH KEY table_line = iv_object.` )
      ( `  IF sy-subrc = 0.` )
      ( `    cv_known = abap_true.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  READ TABLE it_kept TRANSPORTING NO FIELDS WITH KEY table_line = iv_object.` )
      ( `  IF sy-subrc = 0.` )
      ( `    READ TABLE it_own TRANSPORTING NO FIELDS WITH KEY table_line = iv_line.` )
      ( `    IF sy-subrc = 0.` )
      ( `      cv_known = abap_true.` )
      ( `    ENDIF.` )
      ( `  ENDIF.` )
      ( `ENDFORM.` )
      " what a pull would overwrite: objects changed in the system, same-named objects in other packages
      ( `FORM repo_takeover USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string iv_keep TYPE abap_bool` )
      ( `                         it_own TYPE string_table it_drafts TYPE string_table` )
      ( `                   CHANGING ct_items TYPE string_table ct_kept TYPE string_table cv_error TYPE string.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_pull   TYPE REF TO zif_abapgit_repo_pull.` )
      ( `  DATA ls_checks TYPE zif_abapgit_definitions=>ty_deserialize_checks.` )
      ( `  DATA lx_error  TYPE REF TO zcx_abapgit_exception.` )
      ( `  DATA lv_line   TYPE string.` )
      ( `  DATA lv_known  TYPE devclass.` )
      ( `  DATA lt_kept   TYPE string_table.` )
      ( `  DATA lt_gone   TYPE string_table.` )
      ( `  FIELD-SYMBOLS <ls_item> TYPE zif_abapgit_definitions=>ty_overwrite.` )
      ( `  DATA lv_users  TYPE string.` )
      ( `  CLEAR: ct_items, ct_kept.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_pull = zcl_abapgit_repo_factory=>get_repo_pull( li_repo ).` )
      ( `      ls_checks = li_pull->checks( ).` )
      ( `      PERFORM kept_objects USING li_repo it_own CHANGING lt_kept.` )
      ( `      PERFORM gone_objects USING li_repo CHANGING lt_gone.` )
      " a table with data stays (repo_pull): not named as a deletion
      ( `      LOOP AT ls_checks-delete_tabl_with_data ASSIGNING <ls_item>.` )
      ( `        CONCATENATE <ls_item>-obj_type <ls_item>-obj_name INTO lv_line SEPARATED BY space.` )
      ( `        DELETE lt_gone WHERE table_line = lv_line.` )
      ( `      ENDLOOP.` )
      " new objects (add) and plain updates of unchanged objects (update) replace nothing
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE action <> zif_abapgit_objects=>c_deserialize_action-add AND action <> zif_abapgit_objects=>c_deserialize_action-update.` )
      " a package gone on GitHub is not deleted by the pull (repo_pull, PKG_OBSOLETE)
      ( `        IF <ls_item>-obj_type = 'DEVC' AND <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-delete.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      " the repository's own package stays as it is with IV_KEEP (repo_pull)
      ( `        IF iv_keep = abap_true AND <ls_item>-obj_type = 'DEVC' AND <ls_item>-obj_name = iv_package` )
      ( `            AND <ls_item>-action <> zif_abapgit_objects=>c_deserialize_action-delete AND <ls_item>-action <> zif_abapgit_objects=>c_deserialize_action-delete_add.` )
      ( `          SELECT SINGLE devclass FROM tdevc INTO lv_known WHERE devclass = <ls_item>-obj_name.` )
      ( `          IF sy-subrc = 0.` )
      ( `            CONTINUE.` )
      ( `          ENDIF.` )
      ( `        ENDIF.` )
      " created here, never pulled: it stays (repo_pull)
      ( `        CONCATENATE <ls_item>-obj_type <ls_item>-obj_name INTO lv_line SEPARATED BY space.` )
      ( `        READ TABLE lt_gone TRANSPORTING NO FIELDS WITH KEY table_line = lv_line.` )
      ( `        IF sy-subrc <> 0 AND <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-delete.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      " as the last own pull left it: no change of anybody, named but no go needed - unless there is a draft
      ( `        lv_users = zcl_aik_abapgit=>draft_users( i_type = <ls_item>-obj_type i_name = <ls_item>-obj_name it_drafts = it_drafts ).` )
      ( `        CONCATENATE <ls_item>-obj_type <ls_item>-obj_name INTO lv_line SEPARATED BY space.` )
      ( `        READ TABLE lt_kept TRANSPORTING NO FIELDS WITH KEY table_line = lv_line.` )
      ( `        IF sy-subrc = 0 AND lv_users IS INITIAL AND ( <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-overwrite OR <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-delete_add ).` )
      ( `          APPEND lv_line TO ct_kept.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        IF <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-delete.` )
          " the action first: the kit sorts by it, deletions on top
      ( `          CONCATENATE 'delete' <ls_item>-obj_type <ls_item>-obj_name '- gone on GitHub' INTO lv_line SEPARATED BY space.` )
      ( `        ELSEIF <ls_item>-action = zif_abapgit_objects=>c_deserialize_action-delete_add.` )
      ( `          CONCATENATE 'overwrite' <ls_item>-obj_type <ls_item>-obj_name '- a file of it is missing on GitHub: updated in place, not deleted' INTO lv_line SEPARATED BY space.` )
      ( `        ELSE.` )
      ( `          CONCATENATE 'overwrite' <ls_item>-obj_type <ls_item>-obj_name '- differs in the system' INTO lv_line SEPARATED BY space.` )
      ( `        ENDIF.` )
      ( `        IF <ls_item>-changed_by IS NOT INITIAL.` )
      ( `          CONCATENATE lv_line '(last changed by' <ls_item>-changed_by INTO lv_line SEPARATED BY space.` )
      ( `          CONCATENATE lv_line ')' INTO lv_line.` )
      ( `        ENDIF.` )
      ( `        IF lv_users IS NOT INITIAL.` )
      ( `          CONCATENATE lv_line ', the inactive draft of' INTO lv_line.` )
      ( `          CONCATENATE lv_line lv_users 'is lost' INTO lv_line SEPARATED BY space.` )
      ( `        ENDIF.` )
      ( `        APPEND lv_line TO ct_items.` )
      ( `      ENDLOOP.` )
      " changed on GitHub only: nothing active is lost, but a draft is
      ( `      LOOP AT ls_checks-overwrite ASSIGNING <ls_item> WHERE action = zif_abapgit_objects=>c_deserialize_action-add OR action = zif_abapgit_objects=>c_deserialize_action-update.` )
      ( `        lv_users = zcl_aik_abapgit=>draft_users( i_type = <ls_item>-obj_type i_name = <ls_item>-obj_name it_drafts = it_drafts ).` )
      ( `        IF lv_users IS NOT INITIAL.` )
      ( `          CONCATENATE 'overwrite' <ls_item>-obj_type <ls_item>-obj_name '- the inactive draft of' lv_users 'is lost' INTO lv_line SEPARATED BY space.` )
      ( `          APPEND lv_line TO ct_items.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `      LOOP AT ls_checks-warning_package ASSIGNING <ls_item>.` )
      ( `        IF iv_keep = abap_true AND <ls_item>-obj_type = 'DEVC' AND <ls_item>-obj_name = iv_package.` )
      ( `          SELECT SINGLE devclass FROM tdevc INTO lv_known WHERE devclass = <ls_item>-obj_name.` )
      ( `          IF sy-subrc = 0.` )
      ( `            CONTINUE.` )
      ( `          ENDIF.` )
      ( `        ENDIF.` )
      ( `        CONCATENATE 'move' <ls_item>-obj_type <ls_item>-obj_name '- now in package' <ls_item>-devclass INTO lv_line SEPARATED BY space.` )
      ( `        APPEND lv_line TO ct_items.` )
      ( `      ENDLOOP.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_purge USING iv_package TYPE devclass iv_trkorr TYPE trkorr` )
      ( `               CHANGING ct_messages TYPE string_table cv_error TYPE string.` )
      ( `  DATA li_repo     TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA ls_checks   TYPE zif_abapgit_definitions=>ty_delete_checks.` )
      ( `  DATA li_log      TYPE REF TO zif_abapgit_log.` )
      ( `  DATA lt_messages TYPE zif_abapgit_log=>ty_log_outs.` )
      ( `  DATA ls_message  TYPE zif_abapgit_log=>ty_log_out.` )
      ( `  DATA lv_line     TYPE string.` )
      ( `  DATA lv_empty    TYPE string.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  IF iv_trkorr IS NOT INITIAL.` )
      ( `    ls_checks-transport-required  = abap_true.` )
      ( `    ls_checks-transport-transport = iv_trkorr.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_log = zcl_abapgit_repo_srv=>get_instance( )->purge( ii_repo = li_repo is_checks = ls_checks` )
      ( `                                                             iv_keep_repo = abap_false ).` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `  IF li_log IS BOUND.` )
      ( `    lt_messages = li_log->get_messages( ).` )
      ( `    LOOP AT lt_messages INTO ls_message WHERE type CA 'EWA'.` )
      ( `      CONCATENATE ls_message-type ls_message-obj_type ls_message-obj_name ls_message-text` )
      ( `        INTO lv_line SEPARATED BY space.` )
      ( `      APPEND lv_line TO ct_messages.` )
      ( `    ENDLOOP.` )
      ( `  ENDIF.` )
      ( `ENDFORM.` )
      " names of the objects in the remote repository (file name = object name, '#' for '/')
      ( `FORM repo_object_names USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string` )
      ( `                       CHANGING ct_names TYPE string_table ct_keys TYPE string_table.` )
      ( `  DATA lv_type  TYPE string.` )
      ( `  DATA li_repo  TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lv_error TYPE string.` )
      ( `  DATA lv_name  TYPE string.` )
      ( `  DATA lv_rest  TYPE string.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo lv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      DATA(lt_files) = li_repo->get_files_remote( ).` )
      ( `    CATCH zcx_abapgit_exception.` )
      ( `      RETURN.` )
      ( `  ENDTRY.` )
      ( `  LOOP AT lt_files ASSIGNING FIELD-SYMBOL(<ls_file>) WHERE filename CP '*.*'.` )
      ( `    SPLIT <ls_file>-filename AT '.' INTO lv_name lv_rest.` )
      ( `    IF lv_name IS INITIAL OR lv_name = 'package'.` )
      ( `      CONTINUE.` )
      ( `    ENDIF.` )
      ( `    TRANSLATE lv_name USING '#/'.` )
      ( `    lv_name = to_upper( lv_name ).` )
      ( `    SPLIT lv_rest AT '.' INTO lv_type lv_rest.` )
      ( `    APPEND |{ to_upper( lv_type ) } { lv_name }| TO ct_keys.` )
      ( `    READ TABLE ct_names TRANSPORTING NO FIELDS WITH KEY table_line = lv_name.` )
      ( `    IF sy-subrc <> 0.` )
      ( `      APPEND lv_name TO ct_names.` )
      ( `    ENDIF.` )
      ( `  ENDLOOP.` )
      ( `ENDFORM.` )
      ( `FORM repo_delete USING iv_package TYPE devclass CHANGING cv_error TYPE string.` )
      ( `  DATA li_repo  TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lv_empty TYPE string.` )
      ( `  DATA lx_error TYPE REF TO zcx_abapgit_exception.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      zcl_abapgit_repo_srv=>get_instance( )->delete( li_repo ).` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " commit of branch main on GitHub (reads only): the descriptor and the pull of the entry
      " repository use the same commit
      ( `FORM remote_head USING iv_url TYPE string CHANGING cv_sha TYPE string cv_error TYPE string.` )
      ( `  DATA lx_error TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR cv_sha.` )
      ( `  TRY.` )
      ( `      cv_sha = zcl_abapgit_git_transport=>branches( iv_url )->find_by_name( 'refs/heads/main' )-sha1.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " pull a given commit instead of the branch head; empty = the branch head again. Called
      " dynamically: SELECT_COMMIT is missing in older abapGit versions (then no pin, as before)
      " commit the repository is fixed to (initial = it follows its branch)
      ( `FORM repo_pinned USING iv_package TYPE devclass CHANGING cv_sha TYPE string.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lv_empty  TYPE string.` )
      ( `  DATA lv_error  TYPE string.` )
      ( `  DATA lv_sha    TYPE c LENGTH 40.` )
      ( `  CLEAR cv_sha.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo lv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      li_online ?= li_repo.` )
      ( `      CALL METHOD li_online->('GET_SELECTED_COMMIT') RECEIVING rv_selected_commit = lv_sha.` )
      ( `      cv_sha = lv_sha.` )
      ( `    CATCH cx_root.` )
      ( `      CLEAR cv_sha.` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " every COMMIT WORK in this pool waits for the update: abapGit's lock (EZABAPGIT) is released only
      " there, and the next call - e.g. the pull right after the pin - would meet the kit's own lock
      ( `FORM repo_pin USING iv_package TYPE devclass iv_sha TYPE string CHANGING cv_error TYPE string.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lv_sha    TYPE c LENGTH 40.` )
      ( `  DATA lv_empty  TYPE string.` )
      ( `  DATA lx_root   TYPE REF TO cx_root.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  li_online ?= li_repo.` )
      ( `  lv_sha = iv_sha.` )
      ( `  TRY.` )
      ( `      CALL METHOD li_online->('SELECT_COMMIT') EXPORTING iv_selected_commit = lv_sha.` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `    CATCH cx_root INTO lx_root.` )
      ( `      cv_error = lx_root->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " P_BRANCH: new forms instead of new parameters, so an older report keeps its forms
      " commit of a branch on GitHub (reads only); a missing branch is no error: CV_SHA stays empty
      ( `FORM remote_branch_head USING iv_url TYPE string iv_branch TYPE string` )
      ( `                        CHANGING cv_sha TYPE string cv_error TYPE string.` )
      ( `  DATA lx_error TYPE REF TO zcx_abapgit_exception.` )
      ( `  DATA lv_name  TYPE string.` )
      ( `  CLEAR cv_sha.` )
      ( `  lv_name = 'refs/heads/' && iv_branch.` )
      ( `  TRY.` )
      ( `      DATA(lo_list) = zcl_abapgit_git_transport=>branches( iv_url ).` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `      RETURN.` )
      ( `  ENDTRY.` )
      ( `  TRY.` )
      ( `      cv_sha = lo_list->find_by_name( lv_name )-sha1.` )
      ( `    CATCH zcx_abapgit_exception.` )
      ( `      CLEAR cv_sha.` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " branch of the installed repository with this URL (the entry repository is asked before its
      " descriptor, and so its package, is known); IV_PACKAGE wins when the URL is registered twice
      ( `FORM repo_url_branch USING iv_url TYPE string iv_package TYPE devclass CHANGING cv_branch TYPE string.` )
      ( `  DATA lt_list   TYPE zif_abapgit_repo_srv=>ty_repo_list.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lv_url    TYPE string.` )
      ( `  CLEAR cv_branch.` )
      ( `  TRY.` )
      ( `      lt_list = zcl_abapgit_repo_srv=>get_instance( )->list( ).` )
      ( `      LOOP AT lt_list INTO li_repo.` )
      ( `        IF li_repo->is_offline( ) = abap_true.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        li_online ?= li_repo.` )
      ( `        lv_url = to_lower( li_online->get_url( ) ).` )
      ( `        REPLACE REGEX '(\.git)?/?$' IN lv_url WITH ''.` )
      ( `        IF lv_url <> iv_url.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        IF cv_branch IS INITIAL OR li_repo->get_package( ) = iv_package.` )
      ( `          cv_branch = li_online->get_selected_branch( ).` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `    CATCH zcx_abapgit_exception.` )
      ( `      CLEAR cv_branch.` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " other packages the same repository is registered for in abapGit
      ( `FORM repo_url_packages USING iv_url TYPE string iv_package TYPE devclass CHANGING ct_packages TYPE string_table.` )
      ( `  DATA lt_list    TYPE zif_abapgit_repo_srv=>ty_repo_list.` )
      ( `  DATA li_repo    TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online  TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lv_url     TYPE string.` )
      ( `  DATA lv_package TYPE string.` )
      ( `  CLEAR ct_packages.` )
      ( `  TRY.` )
      ( `      lt_list = zcl_abapgit_repo_srv=>get_instance( )->list( ).` )
      ( `      LOOP AT lt_list INTO li_repo.` )
      ( `        IF li_repo->is_offline( ) = abap_true OR li_repo->get_package( ) = iv_package.` )
      ( `          CONTINUE.` )
      ( `        ENDIF.` )
      ( `        li_online ?= li_repo.` )
      ( `        lv_url = to_lower( li_online->get_url( ) ).` )
      ( `        REPLACE REGEX '(\.git)?/?$' IN lv_url WITH ''.` )
      ( `        IF lv_url = iv_url.` )
      ( `          lv_package = li_repo->get_package( ).` )
      ( `          APPEND lv_package TO ct_packages.` )
      ( `        ENDIF.` )
      ( `      ENDLOOP.` )
      ( `    CATCH zcx_abapgit_exception.` )
      ( `      CLEAR ct_packages.` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_register_branch USING iv_package TYPE devclass iv_url TYPE string iv_user TYPE string` )
      ( `                                iv_token TYPE string iv_branch TYPE string CHANGING cv_error TYPE string.` )
      ( `  DATA li_repo  TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lx_error TYPE REF TO zcx_abapgit_exception.` )
      ( `  DATA lv_name  TYPE string.` )
      ( `  lv_name = 'refs/heads/' && iv_branch.` )
      ( `  TRY.` )
      ( `      IF iv_token IS NOT INITIAL.` )
      ( `        zcl_abapgit_login_manager=>set_basic( iv_uri = iv_url iv_username = iv_user iv_password = iv_token ).` )
      ( `      ENDIF.` )
      ( `      li_repo = zcl_abapgit_repo_srv=>get_instance( )->new_online(` )
      ( `        iv_url            = iv_url` )
      ( `        iv_branch_name    = CONV #( lv_name )` )
      ( `        iv_package        = iv_package` )
      ( `        iv_folder_logic   = zif_abapgit_dot_abapgit=>c_folder_logic-full` )
      ( `        iv_abap_lang_vers = zif_abapgit_dot_abapgit=>c_abap_language_version-undefined ).` )
      ( `      PERFORM known_from_github USING li_repo.` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      ( `FORM repo_switch_branch USING iv_package TYPE devclass iv_branch TYPE string CHANGING cv_error TYPE string.` )
      ( `  DATA li_repo   TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA li_online TYPE REF TO zif_abapgit_repo_online.` )
      ( `  DATA lx_error  TYPE REF TO zcx_abapgit_exception.` )
      ( `  DATA lv_empty  TYPE string.` )
      ( `  DATA lv_name   TYPE string.` )
      ( `  PERFORM get_repo USING iv_package lv_empty lv_empty CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  li_online ?= li_repo.` )
      ( `  lv_name = 'refs/heads/' && iv_branch.` )
      ( `  TRY.` )
      ( `      li_online->select_branch( CONV #( lv_name ) ).` )
      ( `      COMMIT WORK AND WAIT.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` )
      " folders of packages the descriptor marks for other releases (key stacks), by folder name
      " (folder logic FULL: folder = package name in lower case)
      ( `FORM repo_exclude_remote_names USING iv_package TYPE devclass iv_user TYPE string iv_token TYPE string` )
      ( `                                     it_names TYPE string_table iv_apply TYPE abap_bool` )
      ( `                               CHANGING ct_missing TYPE string_table cv_error TYPE string.` )
      ( `  DATA li_repo     TYPE REF TO zif_abapgit_repo.` )
      ( `  DATA lt_files    TYPE zif_abapgit_git_definitions=>ty_files_tt.` )
      ( `  DATA ls_file     TYPE zif_abapgit_git_definitions=>ty_file.` )
      ( `  DATA ls_settings TYPE zif_abapgit_persistence=>ty_repo-local_settings.` )
      ( `  DATA lt_parts    TYPE string_table.` )
      ( `  DATA lt_names    TYPE string_table.` )
      ( `  DATA lv_name     TYPE string.` )
      ( `  DATA lv_part     TYPE string.` )
      ( `  DATA lv_path     TYPE string.` )
      ( `  DATA lv_pattern  TYPE string.` )
      ( `  DATA lx_error    TYPE REF TO zcx_abapgit_exception.` )
      ( `  CLEAR ct_missing.` )
      ( `  LOOP AT it_names INTO lv_name.` )
      ( `    lv_name = to_lower( lv_name ).` )
      ( `    REPLACE ALL OCCURRENCES OF '/' IN lv_name WITH '#'.` )
      ( `    APPEND lv_name TO lt_names.` )
      ( `  ENDLOOP.` )
      ( `  PERFORM get_repo USING iv_package iv_user iv_token CHANGING li_repo cv_error.` )
      ( `  IF li_repo IS NOT BOUND OR lt_names IS INITIAL.` )
      ( `    RETURN.` )
      ( `  ENDIF.` )
      ( `  TRY.` )
      ( `      lt_files = li_repo->get_files_remote( ).` )
      ( `      ls_settings = li_repo->get_local_settings( ).` )
      ( `      LOOP AT lt_files INTO ls_file.` )
      ( `        SPLIT ls_file-path AT '/' INTO TABLE lt_parts.` )
      ( `        CLEAR lv_path.` )
      ( `        LOOP AT lt_parts INTO lv_part.` )
      ( `          IF lv_part IS INITIAL.` )
      ( `            CONTINUE.` )
      ( `          ENDIF.` )
      ( `          CONCATENATE lv_path '/' lv_part INTO lv_path.` )
      ( `          READ TABLE lt_names WITH KEY table_line = lv_part TRANSPORTING NO FIELDS.` )
      ( `          IF sy-subrc = 0.` )
      ( `            CONCATENATE lv_path '/*' INTO lv_pattern.` )
      ( `            READ TABLE ls_settings-exclude_remote_paths WITH KEY table_line = lv_pattern TRANSPORTING NO FIELDS.` )
      ( `            IF sy-subrc <> 0.` )
      ( `              APPEND lv_pattern TO ls_settings-exclude_remote_paths.` )
      ( `              APPEND lv_pattern TO ct_missing.` )
      ( `            ENDIF.` )
      ( `            EXIT.` )
      ( `          ENDIF.` )
      ( `        ENDLOOP.` )
      ( `      ENDLOOP.` )
      ( `      IF iv_apply = abap_true AND ct_missing IS NOT INITIAL.` )
      ( `        li_repo->set_local_settings( ls_settings ).` )
      ( `        COMMIT WORK AND WAIT.` )
      ( `      ENDIF.` )
      ( `    CATCH zcx_abapgit_exception INTO lx_error.` )
      ( `      cv_error = lx_error->get_text( ).` )
      ( `  ENDTRY.` )
      ( `ENDFORM.` ) ).

    GENERATE SUBROUTINE POOL lt_code NAME r MESSAGE lv_message LINE lv_line.
    IF sy-subrc <> 0.
      e_error = |abapGit API not usable (generated line { lv_line }): { lv_message }|.
      CLEAR r.
    ENDIF.
  ENDMETHOD.


  METHOD draft_users.
    LOOP AT it_drafts INTO DATA(lv_draft).
      SPLIT lv_draft AT ` ` INTO DATA(lv_type) DATA(lv_name) DATA(lv_users).
      IF lv_type = i_type AND lv_name = i_name.
        r = lv_users.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD draft_programs.
    " ZCL_X=====...CM001: the name filled up to 30 characters
    DATA lv_key TYPE c LENGTH 30.
    lv_key = i_name.
    TRANSLATE lv_key USING ' ='.
    DATA(lv_like) = |{ replace( val = CONV string( lv_key ) sub = `_` with = `#_` occ = 0 ) }%|.
    DATA(lv_full) = |{ lv_key }CS|.
    SELECT name FROM progdir WHERE state = 'I' AND name LIKE @lv_like ESCAPE '#' AND name <> @lv_full
      ORDER BY name
      INTO TABLE @rt.
  ENDMETHOD.


  METHOD discard_draft.
    CHECK draft_programs( i_name ) IS NOT INITIAL.
    DATA ls_key TYPE seoclskey.
    ls_key-clsname = i_name.
    TRY.
        IF i_type = 'CLAS'.
          CALL FUNCTION 'CLAS_OBJECT_RESET_INACTIVE'
            EXPORTING
              clskey                     = ls_key
              reset_with_all_methods     = abap_true
              suppress_access_permission = abap_true
              corrnr                     = i_trkorr
            EXCEPTIONS
              not_existing               = 1
              no_active                  = 2
              no_access                  = 3
              OTHERS                     = 4.
        ELSE.
          CALL FUNCTION 'INTF_OBJECT_RESET_INACTIVE'
            EXPORTING
              clskey                     = ls_key
              suppress_access_permission = abap_true
            EXCEPTIONS
              not_existing               = 1
              no_active                  = 2
              no_access                  = 3
              OTHERS                     = 4.
        ENDIF.
        IF sy-subrc = 2.
          r = |{ i_type } { i_name } was never activated: activate or delete it, then run again|.
          RETURN.
        ENDIF.
        " local types, local classes, tests; the draft of a method that is active as well: the function above
        " takes it from the worklist, but leaves its source
        LOOP AT draft_programs( i_name ) INTO DATA(lv_program).
          IF lv_program+30(2) = 'CM'.
            cl_oo_classname_service=>get_method_by_include(
              EXPORTING incname = lv_program
              RECEIVING mtdkey  = DATA(ls_method)
              EXCEPTIONS OTHERS = 1 ).
            CHECK sy-subrc = 0.
            CALL FUNCTION 'METH_OBJECT_RESET_INACTIVE'
              EXPORTING
                mtdkey = ls_method
                corrnr = i_trkorr
              EXCEPTIONS
                OTHERS = 1 ##FM_SUBRC_OK.
          ELSEIF lv_program+30(2) = 'CC'.
            CALL FUNCTION 'CINC_OBJECT_RESET_INACTIVE'
              EXPORTING
                program_name = lv_program
                corrnr       = i_trkorr
              EXCEPTIONS
                OTHERS       = 1 ##FM_SUBRC_OK.
          ENDIF.
        ENDLOOP.
        CALL FUNCTION 'SEO_BUFFER_REFRESH'
          EXPORTING
            version = '0'    " inactive
            force   = abap_true.
        CALL FUNCTION 'SEO_BUFFER_REFRESH'
          EXPORTING
            version = '1'    " active
            force   = abap_true.
      CATCH cx_sy_dyn_call_error INTO DATA(lx_call).
        r = |{ i_type } { i_name }: { lx_call->get_text( ) }|.
        RETURN.
    ENDTRY.
    DATA(lt_left) = draft_programs( i_name ).
    IF lt_left IS NOT INITIAL.
      r = |{ i_type } { i_name }: { lt_left[ 1 ] } stays inactive - go back to its active version in ADT or SE80, then run again|.
    ENDIF.
  ENDMETHOD.


  METHOD unchanged_since_pull.
    CHECK it_files IS NOT INITIAL.
    LOOP AT it_files INTO DATA(ls_file).
      " a developer's draft, another package or a file removed on GitHub is always for a person to decide
      IF ls_file-inactive = abap_true OR ls_file-moved = abap_true.
        RETURN.
      ENDIF.
      " derived by the system from the CDS source, no one edits it: a changed source is its own file
      IF ls_file-file CP '*.ddls.baseinfo'.
        CONTINUE.
      ENDIF.
      IF ls_file-rstate = 'D'.
        RETURN.
      ENDIF.
      IF ls_file-lstate IS INITIAL.
        CONTINUE.
      ENDIF.
      DATA(lv_line) = |{ COND string( WHEN ls_file-lstate = 'D' THEN c_no_file ELSE ls_file-sha ) } { ls_file-file }|.
      IF NOT line_exists( it_own[ table_line = lv_line ] ).
        RETURN.
      ENDIF.
    ENDLOOP.
    r = abap_true.
  ENDMETHOD.


  METHOD gone_on_github.
    LOOP AT it_files INTO DATA(ls_file).
      IF ls_file-rstate = 'D'.
        r = abap_true.
        CONTINUE.
      ENDIF.
      " a file GitHub has as well (or one that only moved): the object is still in the repository
      IF ls_file-lstate <> 'A' OR ls_file-rstate IS NOT INITIAL OR ls_file-moved = abap_true.
        r = abap_false.
        RETURN.
      ENDIF.
      IF line_exists( it_known[ table_line = ls_file-file ] ).
        r = abap_true.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD stays_without_file.
    DATA(lv_object) = CONV string( i_object ).
    SPLIT lv_object AT ` ` INTO DATA(lv_type) DATA(lv_name).
    IF lv_type = 'NSPC'.
      r = abap_true.
      RETURN.
    ENDIF.
    IF lv_type = 'SUSH'.
      " SU22 values: hash (30) and type (2), the service they belong to stands in USOBHASH
      CHECK strlen( lv_name ) = 32.
      DATA(lv_hash) = CONV usobhash-name( lv_name(30) ).
      DATA(lv_kind) = CONV usobhash-type( lv_name+30(2) ).
      SELECT SINGLE object, obj_name FROM usobhash
        WHERE name = @lv_hash AND type = @lv_kind AND pgmid = 'R3TR'
        INTO @DATA(ls_service).
      CHECK sy-subrc = 0.
      lv_type = ls_service-object.
      lv_name = ls_service-obj_name.
    ENDIF.
    CHECK lv_type = 'G4BA' OR lv_type = 'IWSV' OR lv_type = 'IWMO'.
    " named like the binding, an OData V2 service and its model with the version behind it
    SPLIT lv_name AT ` ` INTO DATA(lv_binding) DATA(lv_version) ##NEEDED.
    " the binding goes: what belongs to it goes as well
    CHECK NOT line_exists( it_gone[ table_line = |SRVB { lv_binding }| ] ).
    DATA(lv_key) = CONV tadir-obj_name( lv_binding ).
    SELECT SINGLE @abap_true FROM tadir
      WHERE pgmid = 'R3TR' AND object = 'SRVB' AND obj_name = @lv_key AND delflag = @space
      INTO @r.
  ENDMETHOD.


  METHOD only_text_differs.
    TRY.
        DATA(lv_local) = cl_abap_codepage=>convert_from( i_local ).
        DATA(lv_remote) = cl_abap_codepage=>convert_from( i_remote ).
      CATCH cx_root.
        " not readable as text: in doubt it is more than the short text
        RETURN.
    ENDTRY.
    CHECK lv_local <> lv_remote.
    REPLACE PCRE `<CTEXT>[^<]*</CTEXT>` IN lv_local WITH `<CTEXT/>`.
    CHECK sy-subrc = 0.
    REPLACE PCRE `<CTEXT>[^<]*</CTEXT>` IN lv_remote WITH `<CTEXT/>`.
    CHECK sy-subrc = 0.
    r = xsdbool( lv_local = lv_remote ).
  ENDMETHOD.


  METHOD table_loss.
    DATA lt_text TYPE string_table.
    LOOP AT it_fields INTO DATA(ls_field).
      IF ls_field-gone = abap_true.
        APPEND |field { ls_field-field } removed| TO lt_text.
      ELSEIF ls_field-old_element IS NOT INITIAL AND ls_field-old_element = ls_field-new_element.
        CONTINUE.
      ELSEIF ls_field-old_type-known = abap_false OR ls_field-new_type-known = abap_false.
        APPEND |field { ls_field-field }: type of data element | &&
               |{ COND string( WHEN ls_field-new_type-known = abap_false THEN ls_field-new_element ELSE ls_field-old_element ) } not known| TO lt_text.
      ELSEIF type_keeps_data( is_old = ls_field-old_type is_new = ls_field-new_type ) = abap_false.
        APPEND |field { ls_field-field }: { ls_field-old_type-datatype } { ls_field-old_type-leng },{ ls_field-old_type-decimals } | &&
               |to { ls_field-new_type-datatype } { ls_field-new_type-leng },{ ls_field-new_type-decimals }| TO lt_text.
      ENDIF.
    ENDLOOP.
    LOOP AT lt_text INTO DATA(lv_text) TO 3.
      r = COND #( WHEN r IS INITIAL THEN lv_text ELSE |{ r }, { lv_text }| ).
    ENDLOOP.
    IF lines( lt_text ) > 3.
      r = |{ r } and { lines( lt_text ) - 3 } more|.
    ENDIF.
  ENDMETHOD.


  METHOD type_keeps_data.
    IF is_old-datatype = is_new-datatype.
      " longer is fine where the values stay the same; RAW and others would be filled up
      r = xsdbool( is_old-decimals = is_new-decimals
                   AND ( is_old-leng = is_new-leng
                         OR ( is_new-leng > is_old-leng
                              AND ( is_old-datatype = 'CHAR' OR is_old-datatype = 'NUMC' OR is_old-datatype = 'DEC'
                                 OR is_old-datatype = 'CURR' OR is_old-datatype = 'QUAN' OR is_old-datatype = 'SSTR' ) ) ) ).
      RETURN.
    ENDIF.
    r = SWITCH #( is_old-datatype
          WHEN 'INT1' THEN xsdbool( is_new-datatype = 'INT2' OR is_new-datatype = 'INT4' OR is_new-datatype = 'INT8' )
          WHEN 'INT2' THEN xsdbool( is_new-datatype = 'INT4' OR is_new-datatype = 'INT8' )
          WHEN 'INT4' THEN xsdbool( is_new-datatype = 'INT8' )
          ELSE abap_false ).
  ENDMETHOD.


  METHOD release_of_year.
    " the one mapping year -> SAP_BASIS release; 0 = not known
    r = SWITCH #( i_year WHEN '2020' THEN 755 WHEN '2021' THEN 756 WHEN '2022' THEN 757
                         WHEN '2023' THEN 758 WHEN '2025' THEN 816
                         ELSE COND #( WHEN i_year > '2025' THEN 817 ) ).
  ENDMETHOD.
ENDCLASS.
