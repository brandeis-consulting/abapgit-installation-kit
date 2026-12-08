"! Stub for abaplint only (the real interface is SAP's): signatures as on S/4HANA 2023
INTERFACE if_aunit_listener PUBLIC.
  METHODS task_start IMPORTING info TYPE REF TO if_aunit_info_step_start_task.
  METHODS task_end IMPORTING info TYPE REF TO if_aunit_info_step_end.
  METHODS class_start IMPORTING info TYPE REF TO if_aunit_info_step occurred_on TYPE timestampl OPTIONAL.
  METHODS class_end IMPORTING info TYPE REF TO if_aunit_info_step_end occurred_on TYPE timestampl OPTIONAL.
  METHODS method_start IMPORTING info TYPE REF TO if_aunit_info_step occurred_on TYPE timestampl OPTIONAL.
  METHODS method_end IMPORTING info TYPE REF TO if_aunit_info_step_end occurred_on TYPE timestampl OPTIONAL.
  METHODS assert_failure IMPORTING failure TYPE REF TO if_aunit_info_failure quit TYPE aunit_flowctrl OPTIONAL.
  METHODS warning IMPORTING warning TYPE REF TO if_aunit_info_failure.
  METHODS cx_failure IMPORTING failure TYPE REF TO if_aunit_info_failure quit TYPE aunit_flowctrl OPTIONAL.
  METHODS rt_failure IMPORTING failure TYPE REF TO if_aunit_info_failure.
  METHODS program_start IMPORTING info TYPE REF TO if_aunit_info_step.
  METHODS program_end IMPORTING info TYPE REF TO if_aunit_info_step_end.
  METHODS execution_event IMPORTING execution_event TYPE REF TO if_aunit_info_message.
ENDINTERFACE.
