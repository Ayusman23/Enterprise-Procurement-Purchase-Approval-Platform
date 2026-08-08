@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Approval History - Consumption View'
@UI.headerInfo: {
  typeName: 'Approval History Entry',
  typeNamePlural: 'Approval History'
}
define view entity ZC_ApprovalHistory
  as projection on ZI_ApprovalHistory
{
      key HistoryUUID,
      RequisitionUUID,

      @UI.lineItem: [{ position: 10 }]
      ApproverId,

      @UI.lineItem: [{ position: 20 }]
      ApproverRole,

      @UI.lineItem: [{ position: 30 }]
      Action,

      @UI.lineItem: [{ position: 40 }]
      Comments,

      PreviousStatus,
      NewStatus,

      @UI.lineItem: [{ position: 50 }]
      ActionTimestamp,

      _PurchaseReq : redirected to parent ZC_PurchaseReq
      // _Approver
}
