@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Approval History - Interface View'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_ApprovalHistory
  as select from zproc_appr_hist
  association to parent ZI_PurchaseReq  as _PurchaseReq
    on $projection.RequisitionUUID = _PurchaseReq.RequisitionUUID
{
  key history_uuid           as HistoryUUID,
      requisition_uuid       as RequisitionUUID,
      approver_id            as ApproverId,
      approver_role          as ApproverRole,
      action                 as Action,
      comments               as Comments,
      previous_status        as PreviousStatus,
      new_status             as NewStatus,

      @Semantics.systemDateTime.createdAt: true
      action_timestamp       as ActionTimestamp,

      _PurchaseReq
}
