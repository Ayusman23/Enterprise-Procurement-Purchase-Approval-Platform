@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Purchase Requisition Item - Consumption'
@UI.headerInfo: {
  typeName: 'Item',
  typeNamePlural: 'Items'
}
define view entity ZC_PurchaseReqItem
  as projection on ZI_PurchaseReqItem
{
      key ItemUUID,
      RequisitionUUID,

      @UI.lineItem: [{ position: 10 }]
      ItemNumber,

      @UI.lineItem: [{ position: 20 }]
      Description,

      @UI.lineItem: [{ position: 30 }]
      Quantity,
      UnitOfMeasure,

      @UI.lineItem: [{ position: 40 }]
      UnitPrice,

      @UI.lineItem: [{ position: 50 }]
      Amount,
      Currency,
      LastChangedAt,

      _PurchaseReq : redirected to parent ZC_PurchaseReq
}
