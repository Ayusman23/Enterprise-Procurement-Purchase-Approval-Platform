@AccessControl.authorizationCheck: #CHECK
/* Shortened to fit the 40 character limit */
@EndUserText.label: 'Purchase Req Item - Interface View'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_PurchaseReqItem
  as select from zproc_req_i
  association to parent ZI_PurchaseReq as _PurchaseReq
    on $projection.RequisitionUUID = _PurchaseReq.RequisitionUUID
{
  key item_uuid              as ItemUUID,
      requisition_uuid       as RequisitionUUID,
      item_number            as ItemNumber,
      description            as Description,
      
      @Semantics.quantity.unitOfMeasure: 'UnitOfMeasure'
      quantity               as Quantity,
      unit_of_measure        as UnitOfMeasure,
      
      @Semantics.amount.currencyCode: 'Currency'
      unit_price             as UnitPrice,
      
      @Semantics.amount.currencyCode: 'Currency'
      amount                 as Amount,
      currency               as Currency,

      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at        as LastChangedAt,

      _PurchaseReq
}
