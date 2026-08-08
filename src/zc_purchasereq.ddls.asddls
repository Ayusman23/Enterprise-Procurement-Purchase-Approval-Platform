@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Purchase Requisition - Consumption View'
@Metadata.allowExtensions: true
@ObjectModel.semanticKey: ['RequisitionNumber']
@UI.headerInfo: {
  typeName: 'Purchase Requisition',
  typeNamePlural: 'Purchase Requisitions',
  title: { type: #STANDARD, value: 'RequisitionNumber' }
}
define root view entity ZC_PurchaseReq
  provider contract transactional_query
  as projection on ZI_PurchaseReq
{
      key RequisitionUUID,

      @UI.facet: [{ id: 'GeneralInfo', purpose: #STANDARD, type: #IDENTIFICATION_REFERENCE, label: 'General Information', position: 10 }]
      @UI.lineItem: [{ position: 10, importance: #HIGH }]
      @UI.identification: [{ position: 10 }]
      RequisitionNumber,

      @UI.lineItem: [{ position: 20 }]
      @UI.identification: [{ position: 20 }]
      RequesterId,

      @UI.lineItem: [{ position: 30 }]
      @UI.identification: [{ position: 30 }]
      CostCenter,

      @UI.lineItem: [{ position: 40, criticality: 'StatusCriticality' }]
      @UI.identification: [{ position: 40 }]
      Status,

      /* Now the display window just passes the color tag through! */
      @UI.hidden: true
      StatusCriticality,

      @UI.lineItem: [{ position: 50 }]
      @UI.identification: [{ position: 50 }]
      RequiredByDate,

      @UI.identification: [{ position: 60 }]
      @UI.fieldGroup: [{ position: 10, qualifier: 'Details' }]
      Justification,

      @UI.lineItem: [{ position: 60 }]
      @UI.identification: [{ position: 70 }]
      TotalValue,
      Currency,

      LockedByWorkflow,
      CreatedBy,
      CreatedAt,
      LastChangedBy,
      LastChangedAt,
      LocalLastChangedAt,

      /* Actions exposed to Fiori */
      _Item              : redirected to composition child ZC_PurchaseReqItem,
      _ApprovalHistory   : redirected to composition child ZC_ApprovalHistory
}
