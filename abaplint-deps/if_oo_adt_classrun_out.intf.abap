"! Stub for abaplint only (the real interface is SAP's, same on 2023 and 2025): output of an
"! IF_OO_ADT_CLASSRUN class
INTERFACE if_oo_adt_classrun_out PUBLIC.
  METHODS write IMPORTING data TYPE any name TYPE string OPTIONAL
                RETURNING VALUE(output) TYPE REF TO if_oo_adt_classrun_out.
  METHODS get IMPORTING data TYPE any OPTIONAL name TYPE string OPTIONAL PREFERRED PARAMETER data
              RETURNING VALUE(output) TYPE string.
ENDINTERFACE.
