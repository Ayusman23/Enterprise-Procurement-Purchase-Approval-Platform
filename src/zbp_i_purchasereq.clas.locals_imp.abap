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

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR PurchaseReq
      RESULT result.

    METHODS insertHistory
      IMPORTING iv_requisition_uuid TYPE sysuuid_x16
                iv_approver_role    TYPE string
                iv_action           TYPE string
                iv_comments         TYPE string OPTIONAL
                iv_previous_status  TYPE string
                iv_new_status       TYPE string.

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
        " Removed state_area from this line!
        APPEND VALUE #( %tky = req-%tky ) TO failed-PurchaseReq.
        APPEND VALUE #( %tky = req-%tky %msg = new_message( id = 'ZPROC_MSG' number = '001'
                          severity = if_abap_behv_message=>severity-error ) ) TO reported-PurchaseReq.
      ENDIF.

      IF req-CostCenter IS INITIAL.
        " Removed state_area from this line!
        APPEND VALUE #( %tky = req-%tky ) TO failed-PurchaseReq.
        APPEND VALUE #( %tky = req-%tky %msg = new_message( id = 'ZPROC_MSG' number = '002'
                          severity = if_abap_behv_message=>severity-error ) ) TO reported-PurchaseReq.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD validateCostCenter.
    " Logic for validating cost center API goes here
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
    " Logic for number range generation goes here
  ENDMETHOD.

  METHOD submit.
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
    ENDLOOP.

    result = VALUE #( FOR req2 IN requisitions ( %tky = req2-%tky ) ).
  ENDMETHOD.

  METHOD managerApprove.
  ENDMETHOD.

  METHOD managerReject.
  ENDMETHOD.

  METHOD procurementApprove.
  ENDMETHOD.

  METHOD procurementReject.
  ENDMETHOD.

  METHOD resubmit.
  ENDMETHOD.

  METHOD get_instance_authorizations.
  ENDMETHOD.

  METHOD get_instance_features.
  ENDMETHOD.

  METHOD insertHistory.
  ENDMETHOD.

ENDCLASS.
