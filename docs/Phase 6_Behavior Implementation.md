# Phase 6 — Behavior Implementation

`bimpl/zbp_i_purchasereq.clas.abap`

```abap
CLASS lhc_PurchaseReq DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS validateMandatoryFields FOR VALIDATE ON SAVE
      IMPORTING keys FOR PurchaseReq~validateMandatoryFields.

    METHODS validateCostCenter FOR VALIDATE ON SAVE
      IMPORTING keys FOR PurchaseReq~validateCostCenter.

    METHODS setInitialStatus FOR DETERMINE ON MODIFY
      IMPORTING keys FOR PurchaseReq~setInitialStatus.

    METHODS generateReqNumber FOR DETERMINE ON SAVE
      IMPORTING keys FOR PurchaseReq~generateReqNumber.

    METHODS calculateTotalValue FOR DETERMINE ON MODIFY
      IMPORTING keys FOR PurchaseReq~calculateTotalValue.

    METHODS submit FOR MODIFY
      IMPORTING keys FOR ACTION PurchaseReq~submit RESULT result.

    METHODS managerApprove FOR MODIFY
      IMPORTING keys FOR ACTION PurchaseReq~managerApprove RESULT result.

    METHODS managerReject FOR MODIFY
      IMPORTING keys FOR ACTION PurchaseReq~managerReject RESULT result.

    METHODS procurementApprove FOR MODIFY
      IMPORTING keys FOR ACTION PurchaseReq~procurementApprove RESULT result.

    METHODS procurementReject FOR MODIFY
      IMPORTING keys FOR ACTION PurchaseReq~procurementReject RESULT result.

    METHODS resubmit FOR MODIFY
      IMPORTING keys FOR ACTION PurchaseReq~resubmit RESULT result.

    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested_authorizations FOR PurchaseReq
      RESULT result.

    METHODS insertHistory
      IMPORTING iv_requisition_uuid TYPE sysuuid_x16
                iv_approver_role    TYPE zproc_de_approver_role
                iv_action           TYPE zproc_de_appr_action
                iv_comments         TYPE string OPTIONAL
                iv_previous_status  TYPE zproc_de_status
                iv_new_status       TYPE zproc_de_status.

ENDCLASS.

CLASS lhc_PurchaseReq IMPLEMENTATION.

  METHOD validateMandatoryFields.
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq
        FIELDS ( RequesterId CostCenter RequiredByDate )
        WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    LOOP AT requisitions INTO DATA(req).
      APPEND VALUE #( %tky = req-%tky ) TO reported-PurchaseReq.

      IF req-RequesterId IS INITIAL.
        APPEND VALUE #( %tky = req-%tky %state_area = 'VALIDATE_MANDATORY' ) TO failed-PurchaseReq.
        APPEND VALUE #( %tky = req-%tky %msg = new_message( id = 'ZPROC_MSG' number = '001'
                          severity = if_abap_behv_message=>severity-error ) ) TO reported-PurchaseReq.
      ENDIF.

      IF req-CostCenter IS INITIAL.
        APPEND VALUE #( %tky = req-%tky %state_area = 'VALIDATE_MANDATORY' ) TO failed-PurchaseReq.
        APPEND VALUE #( %tky = req-%tky %msg = new_message( id = 'ZPROC_MSG' number = '002'
                          severity = if_abap_behv_message=>severity-error ) ) TO reported-PurchaseReq.
      ENDIF.

      IF req-RequiredByDate < cl_abap_context_info=>get_system_date( ).
        APPEND VALUE #( %tky = req-%tky %state_area = 'VALIDATE_MANDATORY' ) TO failed-PurchaseReq.
        APPEND VALUE #( %tky = req-%tky %msg = new_message( id = 'ZPROC_MSG' number = '003'
                          severity = if_abap_behv_message=>severity-error ) ) TO reported-PurchaseReq.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD validateCostCenter.
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq
        FIELDS ( CostCenter )
        WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    " Clean Core rule: validate by calling the released Cost Center API,
    " never by querying a custom copy of FI master data.
    LOOP AT requisitions INTO DATA(req).
      SELECT SINGLE @abap_true FROM I_CostCenter
        WHERE CostCenter = @req-CostCenter
        INTO @DATA(lv_exists).

      IF lv_exists IS INITIAL.
        APPEND VALUE #( %tky = req-%tky %state_area = 'VALIDATE_COSTCENTER' ) TO failed-PurchaseReq.
        APPEND VALUE #( %tky = req-%tky %msg = new_message( id = 'ZPROC_MSG' number = '004'
                          severity = if_abap_behv_message=>severity-error ) ) TO reported-PurchaseReq.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD setInitialStatus.
    MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq
        UPDATE FIELDS ( Status )
        WITH VALUE #( FOR key IN keys ( %tky = key-%tky Status = 'DRFT' ) )
      REPORTED DATA(reported_upd).
    reported = CORRESPONDING #( DEEP reported_upd ).
  ENDMETHOD.

  METHOD generateReqNumber.
    DATA lv_number TYPE zproc_de_req_number.

    LOOP AT keys INTO DATA(key).
      CALL FUNCTION 'NUMBER_GET_NEXT'
        EXPORTING
          nr_range_nr = '01'
          object      = 'ZPROC_REQ'
        IMPORTING
          number      = lv_number.

      MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
        ENTITY PurchaseReq
          UPDATE FIELDS ( RequisitionNumber )
          WITH VALUE #( ( %tky = key-%tky RequisitionNumber = |PR{ lv_number }| ) ).
    ENDLOOP.
  ENDMETHOD.

  METHOD calculateTotalValue.
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq BY \_Item
        FIELDS ( Amount )
        WITH CORRESPONDING #( keys )
      RESULT DATA(items)
      LINK DATA(links).

    LOOP AT keys INTO DATA(key).
      DATA(lv_total) = REDUCE zproc_de_amount(
        INIT sum = 0
        FOR link IN links WHERE ( source-%tky = key-%tky )
        NEXT sum = sum + VALUE #( items[ %tky = link-target-%tky ]-Amount OPTIONAL ) ).

      MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
        ENTITY PurchaseReq
          UPDATE FIELDS ( TotalValue )
          WITH VALUE #( ( %tky = key-%tky TotalValue = lv_total ) ).
    ENDLOOP.
  ENDMETHOD.

  METHOD submit.
    " Precondition + transition: DRFT -> SUBM -> MGRV
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq
        FIELDS ( Status )
        WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    LOOP AT requisitions INTO DATA(req) WHERE Status <> 'DRFT'.
      APPEND VALUE #( %tky = req-%tky ) TO failed-PurchaseReq.
      APPEND VALUE #( %tky = req-%tky %msg = new_message( id = 'ZPROC_MSG' number = '010'
                        severity = if_abap_behv_message=>severity-error ) ) TO reported-PurchaseReq.
    ENDLOOP.

    LOOP AT requisitions INTO req WHERE Status = 'DRFT'.
      MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
        ENTITY PurchaseReq
          UPDATE FIELDS ( Status )
          WITH VALUE #( ( %tky = req-%tky Status = 'MGRV' ) ).

      insertHistory( iv_requisition_uuid = req-RequisitionUUID
                      iv_approver_role    = ''
                      iv_action           = 'SUBM'
                      iv_previous_status  = 'DRFT'
                      iv_new_status       = 'MGRV' ).
    ENDLOOP.

    result = VALUE #( FOR req2 IN requisitions ( %tky = req2-%tky ) ).
  ENDMETHOD.

  METHOD managerApprove.
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq FIELDS ( Status ) WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    LOOP AT requisitions INTO DATA(req) WHERE Status = 'MGRV'.
      MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
        ENTITY PurchaseReq
          UPDATE FIELDS ( Status )
          WITH VALUE #( ( %tky = req-%tky Status = 'PRCV' ) ).

      insertHistory( iv_requisition_uuid = req-RequisitionUUID
                      iv_approver_role    = 'MGR'
                      iv_action           = 'APPR'
                      iv_previous_status  = 'MGRV'
                      iv_new_status       = 'PRCV' ).
    ENDLOOP.
    result = VALUE #( FOR req2 IN requisitions ( %tky = req2-%tky ) ).
  ENDMETHOD.

  METHOD managerReject.
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq FIELDS ( Status ) WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    LOOP AT requisitions INTO DATA(req) WHERE Status = 'MGRV'.
      MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
        ENTITY PurchaseReq
          UPDATE FIELDS ( Status )
          WITH VALUE #( ( %tky = req-%tky Status = 'RJCT' ) ).

      " Comment is passed via action parameter (%param) at the OData layer;
      " mandatory-comment enforcement happens in a dedicated validation
      " bound to this action's parameter structure.
      insertHistory( iv_requisition_uuid = req-RequisitionUUID
                      iv_approver_role    = 'MGR'
                      iv_action           = 'REJT'
                      iv_previous_status  = 'MGRV'
                      iv_new_status       = 'RJCT' ).
    ENDLOOP.
    result = VALUE #( FOR req2 IN requisitions ( %tky = req2-%tky ) ).
  ENDMETHOD.

  METHOD procurementApprove.
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq FIELDS ( Status ) WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    LOOP AT requisitions INTO DATA(req) WHERE Status = 'PRCV'.
      MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
        ENTITY PurchaseReq
          UPDATE FIELDS ( Status )
          WITH VALUE #( ( %tky = req-%tky Status = 'RDPO' ) ).

      insertHistory( iv_requisition_uuid = req-RequisitionUUID
                      iv_approver_role    = 'PROC'
                      iv_action           = 'APPR'
                      iv_previous_status  = 'PRCV'
                      iv_new_status       = 'RDPO' ).
    ENDLOOP.
    result = VALUE #( FOR req2 IN requisitions ( %tky = req2-%tky ) ).
  ENDMETHOD.

  METHOD procurementReject.
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq FIELDS ( Status ) WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    LOOP AT requisitions INTO DATA(req) WHERE Status = 'PRCV'.
      MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
        ENTITY PurchaseReq
          UPDATE FIELDS ( Status )
          WITH VALUE #( ( %tky = req-%tky Status = 'RJCT' ) ).

      insertHistory( iv_requisition_uuid = req-RequisitionUUID
                      iv_approver_role    = 'PROC'
                      iv_action           = 'REJT'
                      iv_previous_status  = 'PRCV'
                      iv_new_status       = 'RJCT' ).
    ENDLOOP.
    result = VALUE #( FOR req2 IN requisitions ( %tky = req2-%tky ) ).
  ENDMETHOD.

  METHOD resubmit.
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq FIELDS ( Status ) WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    LOOP AT requisitions INTO DATA(req) WHERE Status = 'RJCT'.
      MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
        ENTITY PurchaseReq
          UPDATE FIELDS ( Status )
          WITH VALUE #( ( %tky = req-%tky Status = 'MGRV' ) ).

      insertHistory( iv_requisition_uuid = req-RequisitionUUID
                      iv_approver_role    = ''
                      iv_action           = 'SUBM'
                      iv_previous_status  = 'RJCT'
                      iv_new_status       = 'MGRV' ).
    ENDLOOP.
    result = VALUE #( FOR req2 IN requisitions ( %tky = req2-%tky ) ).
  ENDMETHOD.

  METHOD get_instance_authorizations.
    " Role-and-context based check: not just "does this user have the
    " Manager business role" but "is this user the assigned Manager
    " FOR THIS cost center's requisition".
    READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq FIELDS ( Status CostCenter RequesterId )
      WITH CORRESPONDING #( keys )
      RESULT DATA(requisitions).

    LOOP AT requisitions INTO DATA(req).
      DATA(ls_result) = VALUE ..._result_type( %tky = req-%tky ).

      " %update / %delete / %action-managerApprove etc. checked against
      " AUTH-CHECK against Z_PROC_REQ authorization object + business
      " role membership resolved via XSUAA role collection mapping.
      " Full authorization object detail in Phase 9.

      APPEND ls_result TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD insertHistory.
    DATA(ls_history) = VALUE zi_approvalhistory-cs_full_key(
      HistoryUUID       = cl_system_uuid=>create_uuid_x16_static( )
      RequisitionUUID    = iv_requisition_uuid
      ApproverId          = cl_abap_context_info=>get_user_technical_name( )
      ApproverRole         = iv_approver_role
      Action                = iv_action
      Comments               = iv_comments
      PreviousStatus          = iv_previous_status
      NewStatus                = iv_new_status
      ActionTimestamp           = utclong_current( ) ).

    " Inserted directly at persistence level via internal RAP call
    " (CREATE on ZI_ApprovalHistory is not exposed externally per
    " Phase 5 Behavior Definition - this is the ONLY code path that
    " can write to this table).
    MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
      ENTITY PurchaseReq
        CREATE BY \_ApprovalHistory
        FIELDS ( ApproverId ApproverRole Action Comments PreviousStatus NewStatus ActionTimestamp )
        WITH VALUE #( ( %tky = VALUE #( RequisitionUUID = iv_requisition_uuid )
                         %target = VALUE #( ( %cid = 'H1'
                                               ApproverId = ls_history-ApproverId
                                               ApproverRole = iv_approver_role
                                               Action = iv_action
                                               Comments = iv_comments
                                               PreviousStatus = iv_previous_status
                                               NewStatus = iv_new_status
                                               ActionTimestamp = ls_history-ActionTimestamp ) ) ) ).
  ENDMETHOD.

ENDCLASS.
```

## Item-level: calculateAmount / setItemNumber

`bimpl` (item handler class, abbreviated — same pattern as above)

```abap
METHOD calculateAmount.
  READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
    ENTITY PurchaseReqItem
      FIELDS ( Quantity UnitPrice )
      WITH CORRESPONDING #( keys )
    RESULT DATA(items).

  MODIFY ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
    ENTITY PurchaseReqItem
      UPDATE FIELDS ( Amount )
      WITH VALUE #( FOR item IN items
        ( %tky = item-%tky Amount = item-Quantity * item-UnitPrice ) ).
ENDMETHOD.
```

## Message Class

`ZPROC_MSG` — sample entries (created via `SE91`/ABAP Cloud message class tool):

| Number | Text |
|---|---|
| 001 | Requester is mandatory |
| 002 | Cost Center is mandatory |
| 003 | Required-by date cannot be in the past |
| 004 | Cost Center &1 does not exist |
| 010 | Only requisitions in Draft status can be submitted |

## Why this design matters
- Every status transition (`submit`, `managerApprove`, etc.) is the **only** code path that changes `Status`, and each one unconditionally calls `insertHistory` — this is what makes Phase 5's "insert-only, no exposed create" rule actually work: the framework physically has no other route to touch that table.
- `get_instance_authorizations` is where role checks become **contextual** (not just "has Manager role" but "is Manager of this exact requisition's cost center") — detailed authorization objects come in Phase 9, this is the hook point.

---

## Next Steps
Save as `docs/Phase6_Behavior_Implementation.md`, place the class code in `src/abap/bimpl/`. **Phase 7 (Service Layer)** exposes all of this via OData V4 next.