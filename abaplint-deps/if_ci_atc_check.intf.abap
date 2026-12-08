"! Stub for abaplint only (the real interface is SAP's): the part the kit uses
INTERFACE if_ci_atc_check PUBLIC.
  TYPES:
    BEGIN OF ENUM ty_finding_severity STRUCTURE finding_severities,
      error,
      warning,
      note,
    END OF ENUM ty_finding_severity STRUCTURE finding_severities.
ENDINTERFACE.
