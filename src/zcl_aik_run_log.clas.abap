"! Run log of the abapGit Installation Kit: one row per run in ZAIK_RUN, one row per finding in
"! ZAIK_RUN_ITEM. Written dynamically: a run that pulls these tables (KIT_UPDATE with a new
"! field) holds the old row type in its session - the result of the run is then written field by field
"! into its row of ZAIK_RUN; the rows of ZAIK_RUN_ITEM are skipped when that table changed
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
             " what "Installed projects" fills the screen with
             root_package TYPE devclass,
             repos       TYPE c LENGTH 8,
             git_dest    TYPE rfcdest,
             version     TYPE c LENGTH 30,
             branch      TYPE c LENGTH 60,    " branch the entry repository was installed from
             commit_sha  TYPE c LENGTH 40,    " its commit the descriptor was read from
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
             " how the list shows the row: a run opened later looks as it did after the run
             list_part TYPE c LENGTH 1,    " P prerequisites, R run, O result and open points, D done
             seq      TYPE i,              " place in the list, 0: not a row of its own (see PARENT_NO)
             round    TYPE i,              " round that executed the step, 99: a click in the list
             parent_no TYPE i,             " LINE_NO of the row that shows this one
             short_text TYPE c LENGTH 255, " the finding as shown
             full_text TYPE string,        " explanation and details as shown
           END OF ty_run_item,
           tt_run_item TYPE STANDARD TABLE OF ty_run_item WITH EMPTY KEY,
           "! a project installed with the kit: its last real installation and its last real run
           BEGIN OF ty_project,
             repo_url     TYPE c LENGTH 132,   " entry repository as entered
             root_package TYPE devclass,       " empty for runs before kit 0.2
             version      TYPE c LENGTH 30,    " descriptor key "version" at the last installation
             branch       TYPE c LENGTH 60,    " branch of the entry repository at the last installation
             commit_sha   TYPE c LENGTH 40,    " its commit at the last installation
             git_dest     TYPE rfcdest,
             repos        TYPE c LENGTH 8,     " repository check boxes: X checked, - not
             stage        TYPE c LENGTH 3,     " Fiori level DEV / BAS / USR
             trkorr       TYPE trkorr,         " request of the last installation
             installed_at TYPE timestampl,     " start of the last real installation
             last_mode    TYPE c LENGTH 10,    " INSTALL / UNINSTALL: the last real run
             last_verdict TYPE c LENGTH 1,     " G fine, Y steps open, R errors
             last_warnings TYPE i,             " warnings of the last real run
             last_run_at  TYPE timestampl,
             last_run_id  TYPE sysuuid_x16,    " the last real run: its result list ("Show result" per project)
             blocked_mode TYPE c LENGTH 10,    " a newer real run a blocker stopped before any change
             blocked_at   TYPE timestampl,
           END OF ty_project,
           tt_project TYPE STANDARD TABLE OF ty_project WITH EMPTY KEY.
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
    "! The projects installed with the kit in this client, newest first: per entry repository
    "! the last real installation, without projects whose repositories the real uninstalls since then
    "! removed altogether (only uninstalls with verdict G and no row UNINST_JOB_RUN count; the installation is the newest
    "! INSTALL a blocker did not stop) or whose root package is gone. The same as SQL on ZAIK_RUN: TEST_RUN = space, RUN_MODE INSTALL /
    "! UNINSTALL, FINISHED_AT set, newest STARTED_AT per REPO_URL
    CLASS-METHODS installed_projects RETURNING VALUE(rt) TYPE tt_project.
    "! Category of the blocker (row with prio 0) that stopped a run before any change; empty = none
    CLASS-METHODS blocker IMPORTING i_run_id TYPE sysuuid_x16 RETURNING VALUE(r) TYPE string.
    "! An uninstall row says a checked repository of the project stayed (UNINST_JOB_RUN)
    CLASS-METHODS repo_stayed IMPORTING i_run_id TYPE sysuuid_x16 RETURNING VALUE(r) TYPE abap_bool.
    "! Parent package of the package abapGit registered for the repository (URL lower case, without .git)
    CLASS-METHODS abapgit_root IMPORTING i_url_key TYPE string RETURNING VALUE(r) TYPE devclass.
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
    " (DDIC_TYPELENG_INCONSISTENT, not catchable). Then the rows of ZAIK_RUN_ITEM are not written, and the
    " row of ZAIK_RUN, which exists since the start of the run, gets its result field by field: without
    " an end time the next run would mark a good update as stopped
    DATA(lv_head_ok) = log_type_ok( i_tab = c_run_tab
                                    i_length = cl_abap_typedescr=>describe_by_data( <ls_head> )->length ).
    DATA(lo_items) = CAST cl_abap_tabledescr( cl_abap_typedescr=>describe_by_data( <lt_items> ) ).
    DATA(lv_items_ok) = log_type_ok( i_tab = c_item_tab i_length = lo_items->get_table_line_type( )->length ).
    DATA(lv_summary) = is_run-summary.
    IF lv_items_ok = abap_false.
      ASSIGN COMPONENT 'SUMMARY' OF STRUCTURE <ls_head> TO FIELD-SYMBOL(<lv_summary>).
      IF sy-subrc = 0.
        lv_summary = |{ c_item_tab } changed during this run (kit update): its rows are not saved, the next | &&
                       |run saves them. { is_run-summary }|.
        <lv_summary> = lv_summary.
      ENDIF.
    ENDIF.
    TRY.
        " a click on a row saves the run again: same run, new state
        IF lv_items_ok = abap_true.
          DELETE FROM (c_item_tab) WHERE run_id = @is_run-run_id.
        ENDIF.
        IF lv_head_ok = abap_true.
          DELETE FROM (c_run_tab) WHERE run_id = @is_run-run_id.
          INSERT (c_run_tab) FROM @<ls_head>.
        ELSE.
          UPDATE (c_run_tab) SET finished_at = @is_run-finished_at, verdict = @is_run-verdict, errors = @is_run-errors,
                                 warnings = @is_run-warnings, open_steps = @is_run-open_steps, summary = @lv_summary,
                                 root_package = @is_run-root_package, repos = @is_run-repos, version = @is_run-version,
                                 branch = @is_run-branch, commit_sha = @is_run-commit_sha
            WHERE run_id = @is_run-run_id.
        ENDIF.
        IF lv_items_ok = abap_true.
          INSERT (c_item_tab) FROM TABLE @<lt_items>.
        ENDIF.
        COMMIT WORK.
      CATCH cx_sy_dynamic_osql_error.
        ROLLBACK WORK.
    ENDTRY.
  ENDMETHOD.


  METHOD installed_projects.
    CHECK available( ) = abap_true.
    DATA lt_runs TYPE STANDARD TABLE OF ty_run WITH EMPTY KEY.
    DATA lv_zero TYPE timestampl.
    TRY.
        SELECT * FROM (c_run_tab)
          WHERE test_run = @space AND ( run_mode = 'INSTALL' OR run_mode = 'UNINSTALL' )
            AND finished_at <> @lv_zero
          ORDER BY started_at DESCENDING
          INTO CORRESPONDING FIELDS OF TABLE @lt_runs.
      CATCH cx_sy_dynamic_osql_error.
        RETURN.
    ENDTRY.
    DATA lt_seen TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    LOOP AT lt_runs INTO DATA(ls_first).
      DATA(lv_key) = replace( val = to_lower( condense( CONV string( ls_first-repo_url ) ) )
                              pcre = `(\.git)?/?$` with = `` ).
      CHECK lv_key IS NOT INITIAL AND NOT line_exists( lt_seen[ table_line = lv_key ] ).
      INSERT lv_key INTO TABLE lt_seen.
      " the newest real run that changed something decides; a run a blocker stopped before any change
      " (a row with prio 0, e.g. NO_REQUEST) does not - it is shown as an attempt (a project showed
      " "errors" after a blocked uninstall)
      DATA ls_last    TYPE ty_run.
      DATA ls_blocked TYPE ty_run.
      DATA ls_inst    TYPE ty_run.
      DATA lv_gone    TYPE c LENGTH 8.
      DATA lv_noflags TYPE abap_bool.
      CLEAR: ls_last, ls_blocked, ls_inst, lv_gone, lv_noflags.
      LOOP AT lt_runs INTO DATA(ls_run).
        CHECK replace( val = to_lower( condense( CONV string( ls_run-repo_url ) ) ) pcre = `(\.git)?/?$` with = `` ) = lv_key.
        IF ls_last IS INITIAL.
          IF ls_run-verdict <> 'G' AND blocker( ls_run-run_id ) IS NOT INITIAL.
            IF ls_blocked IS INITIAL.
              ls_blocked = ls_run.
            ENDIF.
            CONTINUE.
          ENDIF.
          ls_last = ls_run.
        ENDIF.
        " the installation: the newest one a blocker did not stop before any change
        IF ls_run-run_mode = 'INSTALL' AND ( ls_run-verdict = 'G' OR blocker( ls_run-run_id ) IS INITIAL ).
          ls_inst = ls_run.
          EXIT.
        ENDIF.
        " every green uninstall since that installation removed its checked repositories - not only the
        " newest (two partial uninstalls may remove all). One that did not end green may have removed
        " only some or none (safe steps only, repositories waiting): the run log keeps no per-repository
        " result, so it removes nothing from the list - listed too long is safe, too short is not. A
        " green one with a warning that a repository of the project stayed (a job runs its code) does
        " not count either; other warnings (a reference kept, a repository held by another abapGit
        " repository or in a received namespace: not the project's) do not mean that
        CHECK ls_run-run_mode = 'UNINSTALL' AND ls_run-verdict = 'G' AND repo_stayed( ls_run-run_id ) = abap_false.
        IF ls_run-repos IS INITIAL.
          lv_noflags = abap_true.
        ENDIF.
        DO 8 TIMES.
          DATA(lv_upos) = sy-index - 1.
          IF ls_run-repos+lv_upos(1) = 'X'.
            lv_gone+lv_upos(1) = 'X'.
          ENDIF.
        ENDDO.
      ENDLOOP.
      " branch and commit: of the newest installation that brought the entry repository to a known
      " state - a run that did not pull it records none
      IF ls_inst IS NOT INITIAL AND ls_inst-commit_sha IS INITIAL.
        LOOP AT lt_runs INTO DATA(ls_sha) WHERE run_mode = 'INSTALL' AND commit_sha IS NOT INITIAL.
          CHECK replace( val = to_lower( condense( CONV string( ls_sha-repo_url ) ) ) pcre = `(\.git)?/?$` with = `` ) = lv_key.
          ls_inst-branch     = ls_sha-branch.
          ls_inst-commit_sha = ls_sha-commit_sha.
          EXIT.
        ENDLOOP.
      ENDIF.
      " the uninstalls since the installation removed the project - unless together they removed only
      " some of its repositories: then the project stays with the rest
      CHECK ls_inst IS NOT INITIAL.
      IF lv_gone CA 'X' OR lv_noflags = abap_true.
        DATA(lv_rest) = ls_inst-repos.
        DO 8 TIMES.
          DATA(lv_pos) = sy-index - 1.
          IF lv_rest+lv_pos(1) = 'X' AND lv_gone+lv_pos(1) = 'X'.
            lv_rest+lv_pos(1) = '-'.
          ENDIF.
        ENDDO.
        " no repository flags (runs before kit 0.2) or nothing left: removed
        CHECK lv_noflags = abap_false AND ls_inst-repos IS NOT INITIAL AND lv_rest CA 'X'.
        ls_inst-repos = lv_rest.
      ENDIF.
      " the root: of the run, else (runs before kit 0.2) the parent of the entry repository's package
      DATA(lv_root) = ls_inst-root_package.
      IF lv_root IS INITIAL.
        lv_root = abapgit_root( lv_key ).
      ENDIF.
      IF lv_root IS NOT INITIAL.
        SELECT SINGLE devclass FROM tdevc WHERE devclass = @lv_root INTO @DATA(lv_root_found) ##NEEDED.
        CHECK sy-subrc = 0.
      ENDIF.
      APPEND VALUE #( repo_url     = ls_inst-repo_url
                      root_package = lv_root
                      version      = ls_inst-version
                      branch       = ls_inst-branch
                      commit_sha   = ls_inst-commit_sha
                      git_dest     = ls_inst-git_dest
                      repos        = ls_inst-repos
                      stage        = ls_inst-stage
                      trkorr       = ls_inst-trkorr
                      installed_at = ls_inst-started_at
                      last_mode    = ls_last-run_mode
                      last_verdict = ls_last-verdict
                      last_warnings = ls_last-warnings
                      last_run_at  = ls_last-started_at
                      last_run_id  = ls_last-run_id
                      blocked_mode = ls_blocked-run_mode
                      blocked_at   = ls_blocked-started_at ) TO rt.
    ENDLOOP.
  ENDMETHOD.


  METHOD repo_stayed.
    CHECK available( ) = abap_true.
    TRY.
        SELECT SINGLE @abap_true FROM (c_item_tab)
          WHERE run_id = @i_run_id AND category = 'UNINST_JOB_RUN'
          INTO @r.
      CATCH cx_sy_dynamic_osql_error.
        CLEAR r.
    ENDTRY.
  ENDMETHOD.


  METHOD blocker.
    " a blocker row (prio 0) stops a run before it changes anything
    CHECK available( ) = abap_true.
    TRY.
        SELECT category FROM (c_item_tab) WHERE run_id = @i_run_id AND prio = 0
          ORDER BY line_no INTO @r UP TO 1 ROWS.
        ENDSELECT.
      CATCH cx_sy_dynamic_osql_error.
        CLEAR r.
    ENDTRY.
  ENDMETHOD.


  METHOD abapgit_root.
    " parent package of the package abapGit registered for the URL (abapGit table ZABAPGIT, read
    " dynamically - the kit has no static dependency on abapGit)
    TYPES: BEGIN OF ty_git,
             data_str TYPE string,
           END OF ty_git.
    DATA lt_git TYPE STANDARD TABLE OF ty_git WITH EMPTY KEY.
    TRY.
        SELECT data_str FROM ('ZABAPGIT') WHERE type = 'REPO' INTO TABLE @lt_git.
      CATCH cx_sy_dynamic_osql_error.
        RETURN.
    ENDTRY.
    LOOP AT lt_git INTO DATA(ls_git).
      FIND PCRE `<URL>([^<]*)</URL>` IN ls_git-data_str SUBMATCHES DATA(lv_url).
      CHECK sy-subrc = 0.
      CHECK replace( val = to_lower( condense( lv_url ) ) pcre = `(\.git)?/?$` with = `` ) = i_url_key.
      FIND PCRE `<PACKAGE>([^<]*)</PACKAGE>` IN ls_git-data_str SUBMATCHES DATA(lv_package).
      CHECK sy-subrc = 0.
      SELECT SINGLE parentcl FROM tdevc WHERE devclass = @lv_package INTO @r.
      RETURN.
    ENDLOOP.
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
