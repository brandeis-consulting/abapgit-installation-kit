*&---------------------------------------------------------------------*
*& Report ZAIK_REGRESSION
*&---------------------------------------------------------------------*
*& abapGit Installation Kit: regression run of a project
*&
*& Installs, uninstalls or reinstalls (uninstall, then install) the
*& project of an entry repository with ZAIK_INSTALL_AND_REPAIR, without
*& dialog, as a background job by default - for a sandbox check of an
*& installation set, by a person or scheduled by an AI. Every kit run
*& lands in the run log (ZAIK_RUN, ZAIK_RUN_ITEM) with this run as
*& parent (PARENT_ID); the job's spool lists the verdict of each.
*&
*& Safety
*&  - Test run is the default. A real mode needs the go P_GO; it runs
*&    all steps of the kit, the CRITICAL ones included.
*&  - Before a real mode the report checks: no other run of the kit or
*&    of this report (background jobs); the kit itself stops an
*&    uninstall when objects of the project are locked in other open
*&    requests or used outside the project (UNINST_LOCKED, UNINST_USED)
*&    and an installation without a request in recording packages
*&    (NO_REQUEST).
*&  - Reinstall: the installation starts only when the uninstall ended
*&    green or yellow - never on top of a red uninstall.
*&  - Only for sandboxes and development systems you own: a real run
*&    changes and deletes objects of the project, recorded in P_TRKORR.
*&---------------------------------------------------------------------*
REPORT zaik_regression.

CONSTANTS: c_kit TYPE progname VALUE 'ZAIK_INSTALL_AND_REPAIR',
           c_me  TYPE progname VALUE 'ZAIK_REGRESSION'.

PARAMETERS p_url TYPE c LENGTH 132 LOWER CASE OBLIGATORY.
PARAMETERS p_trkorr TYPE trkorr.
" private repositories: SM59 destination with the GitHub token (the kit's P_GITDST)
PARAMETERS p_gitdst TYPE rfcdest.
" root package of the installation (the kit's P_ALL): needed to install, the descriptor names none
" empty: the kit finds where the project is installed
PARAMETERS p_all TYPE devclass.
" feature branch of the project's repositories (the kit's P_BRANCH); empty = each repository's branch from the descriptor, else main
PARAMETERS p_branch TYPE c LENGTH 100 LOWER CASE.
PARAMETERS p_test RADIOBUTTON GROUP mode DEFAULT 'X'.
PARAMETERS p_inst RADIOBUTTON GROUP mode.
PARAMETERS p_uninst RADIOBUTTON GROUP mode.
PARAMETERS p_cycle RADIOBUTTON GROUP mode.
PARAMETERS p_go AS CHECKBOX.
" deliberate go to uninstall although objects outside the project use it (the kit's S_GO =
" UNINST_USED): they break and are named in the run log (UNINST_IGNORED). Default off
PARAMETERS p_usego AS CHECKBOX.
PARAMETERS p_job AS CHECKBOX DEFAULT 'X'.

CLASS lcl_regression DEFINITION FINAL.
  PUBLIC SECTION.
    METHODS run.
  PRIVATE SECTION.
    DATA mv_parent TYPE sysuuid_x16.
    METHODS schedule.
    METHODS other_runs RETURNING VALUE(r) TYPE string.
    METHODS kit_run IMPORTING i_uninstall TYPE abap_bool
                              i_test      TYPE abap_bool
                    RETURNING VALUE(r)    TYPE zaik_run-verdict.
ENDCLASS.


CLASS lcl_regression IMPLEMENTATION.
  METHOD run.
    IF p_job = abap_true AND sy-batch = abap_false.
      schedule( ).
      RETURN.
    ENDIF.
    DATA(lv_real) = xsdbool( p_test = abap_false ).
    IF lv_real = abap_true AND p_go = abap_false.
      WRITE: / 'Stopped: a real mode changes and deletes objects of the project - set the go (P_GO).'.
      RETURN.
    ENDIF.
    IF lv_real = abap_true.
      DATA(lv_others) = other_runs( ).
      IF lv_others IS NOT INITIAL.
        WRITE: / |Stopped: { lv_others } - start again when it has finished.|.
        RETURN.
      ENDIF.
    ENDIF.
    IF p_all IS INITIAL AND ( p_inst = abap_true OR p_cycle = abap_true ).
      WRITE: / 'Stopped: installing needs the root package (P_ALL) - the descriptor names none.'.
      RETURN.
    ENDIF.
    TRY.
        mv_parent = cl_system_uuid=>create_uuid_x16_static( ).
      CATCH cx_uuid_error.
        WRITE: / 'Stopped: no run id (cl_system_uuid).'.
        RETURN.
    ENDTRY.
    WRITE: / |Regression run { mv_parent } of { p_url }{ COND string( WHEN p_trkorr IS NOT INITIAL
                                                                   THEN |, request { p_trkorr }| ) }|.
    IF p_test = abap_true.
      kit_run( i_uninstall = abap_false i_test = abap_true ).
    ELSEIF p_inst = abap_true.
      kit_run( i_uninstall = abap_false i_test = abap_false ).
    ELSEIF p_uninst = abap_true.
      kit_run( i_uninstall = abap_true i_test = abap_false ).
    ELSE.
      " reinstall: the installation only on a green or yellow uninstall
      DATA(lv_verdict) = kit_run( i_uninstall = abap_true i_test = abap_false ).
      IF lv_verdict = 'R' OR lv_verdict IS INITIAL.
        WRITE: / 'Installation not started: the uninstall did not end green or yellow.'.
        RETURN.
      ENDIF.
      kit_run( i_uninstall = abap_false i_test = abap_false ).
    ENDIF.
    WRITE: / |Run log: SELECT * FROM zaik_run WHERE parent_id = '{ mv_parent }'|.
  ENDMETHOD.


  METHOD schedule.
    " the same selection as a background job (own job name, starts at once); the spool holds the result
    DATA lv_count TYPE tbtcjob-jobcount.
    DATA(lv_name) = CONV tbtcjob-jobname( |ZAIK_REGRESSION| ).
    CALL FUNCTION 'JOB_OPEN'
      EXPORTING
        jobname          = lv_name
      IMPORTING
        jobcount         = lv_count
      EXCEPTIONS
        OTHERS           = 1.
    IF sy-subrc <> 0.
      WRITE: / 'Job not created (JOB_OPEN).'.
      RETURN.
    ENDIF.
    SUBMIT (c_me) WITH p_url    = p_url
                  WITH p_trkorr = p_trkorr
                  WITH p_gitdst = p_gitdst
                  WITH p_all    = p_all
                  WITH p_branch = p_branch
                  WITH p_test   = p_test
                  WITH p_inst   = p_inst
                  WITH p_uninst = p_uninst
                  WITH p_cycle  = p_cycle
                  WITH p_go     = p_go
                  WITH p_usego  = p_usego
                  WITH p_job    = abap_false
                  VIA JOB lv_name NUMBER lv_count
                  AND RETURN.
    CALL FUNCTION 'JOB_CLOSE'
      EXPORTING
        jobname   = lv_name
        jobcount  = lv_count
        strtimmed = abap_true
      EXCEPTIONS
        OTHERS    = 1.
    IF sy-subrc <> 0.
      WRITE: / |Job { lv_name } { lv_count } not released (JOB_CLOSE).|.
      RETURN.
    ENDIF.
    WRITE: / |Job { lv_name } { lv_count } started - result in its spool (SM37) and in the run log (ZAIK_RUN).|.
  ENDMETHOD.


  METHOD other_runs.
    " another running job of the kit or of this report (not this job): the runs would change the same
    " objects. The kit itself refuses a second dialog run in parallel (KIT_RUNNING)
    DATA lv_own_name  TYPE tbtcm-jobname.
    DATA lv_own_count TYPE tbtcm-jobcount.
    IF sy-batch = abap_true.
      CALL FUNCTION 'GET_JOB_RUNTIME_INFO'
        IMPORTING
          jobname         = lv_own_name
          jobcount        = lv_own_count
        EXCEPTIONS
          OTHERS          = 1.
      IF sy-subrc <> 0.
        CLEAR: lv_own_name, lv_own_count.
      ENDIF.
    ENDIF.
    SELECT o~jobname, o~jobcount, p~progname FROM tbtco AS o
      INNER JOIN tbtcp AS p ON p~jobname = o~jobname AND p~jobcount = o~jobcount
      WHERE o~status = 'R' AND ( p~progname = @c_kit OR p~progname = @c_me )
      INTO TABLE @DATA(lt_jobs).
    DELETE lt_jobs WHERE jobname = lv_own_name AND jobcount = lv_own_count.
    IF lt_jobs IS NOT INITIAL.
      r = |job { lt_jobs[ 1 ]-jobname } { lt_jobs[ 1 ]-jobcount } runs { lt_jobs[ 1 ]-progname }|.
    ENDIF.
  ENDMETHOD.


  METHOD kit_run.
    " one run of the kit without dialog: all repositories of the descriptor, all steps (the CRITICAL
    " ones too) in a real run; the verdict from the run log
    " SUBMIT ... IN needs flat LOW/HIGH: the type of the kit's S_REPO (character 40)
    DATA lv_repo TYPE c LENGTH 40.
    DATA lr_repo LIKE RANGE OF lv_repo.
    lr_repo = VALUE #( ( sign = 'I' option = 'CP' low = '*' ) ).
    " the kit's S_GO (character 14): only the go for UNINST_USED, when P_USEGO is set
    DATA lv_go TYPE c LENGTH 14.
    DATA lr_go LIKE RANGE OF lv_go.
    IF p_usego = abap_true.
      lr_go = VALUE #( ( sign = 'I' option = 'EQ' low = 'UNINST_USED' ) ).
    ENDIF.
    DATA(lv_install) = xsdbool( i_uninstall = abap_false ).
    DATA(lv_full)    = xsdbool( i_test = abap_false ).
    SUBMIT (c_kit) WITH p_url    = p_url
                   WITH p_trkorr = p_trkorr
                   WITH p_gitdst = p_gitdst
                   WITH p_all    = p_all
                   WITH p_branch = p_branch
                   WITH p_inst   = lv_install
                   WITH p_uninst = i_uninstall
                   WITH p_test   = i_test
                   WITH p_safe   = abap_false
                   WITH p_full   = lv_full
                   WITH s_repo   IN lr_repo
                   WITH s_go     IN lr_go
                   WITH p_nodisp = abap_true
                   WITH p_parent = mv_parent
                   " the kit stays as it is during the regression run: no KIT_UPDATE between
                   " uninstall and install (update the kit before, e.g. with a normal run)
                   WITH p_kitupd = abap_false
                   AND RETURN.
    SELECT run_id, verdict, errors, warnings, open_steps, summary, started_at FROM zaik_run
      WHERE parent_id = @mv_parent
      ORDER BY started_at DESCENDING
      INTO TABLE @DATA(lt_runs) UP TO 1 ROWS.
    DATA(lv_what) = |{ COND string( WHEN i_test = abap_true THEN `Test run` ELSE `Run` ) } | &&
                    |{ COND string( WHEN i_uninstall = abap_true THEN `uninstall` ELSE `install` ) }|.
    IF lt_runs IS INITIAL.
      WRITE: / |{ lv_what }: no row in ZAIK_RUN - the kit did not start (syntax, authorization) or did not log|.
      RETURN.
    ENDIF.
    r = lt_runs[ 1 ]-verdict.
    WRITE: / |{ lv_what }: verdict { r }, { lt_runs[ 1 ]-errors } error(s), { lt_runs[ 1 ]-warnings } warning(s), | &&
             |{ lt_runs[ 1 ]-open_steps } open - run { lt_runs[ 1 ]-run_id }|,
           / |  { lt_runs[ 1 ]-summary }|.
  ENDMETHOD.
ENDCLASS.


START-OF-SELECTION.
  NEW lcl_regression( )->run( ).
