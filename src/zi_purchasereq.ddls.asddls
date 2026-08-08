@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Purchase Requisition - Interface View'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.semanticKey: ['RequisitionNumber']
define root view entity ZI_PurchaseReq
  as select from zproc_req_h
  composition [0..*] of ZI_PurchaseReqItem       as _Item
  composition [0..*] of ZI_ApprovalHistory       as _ApprovalHistory
{
  key requisition_uuid       as RequisitionUUID,
      requisition_number     as RequisitionNumber,
      requester_id           as RequesterId,
      cost_center            as CostCenter,
      status                 as Status,
      
      /* We moved the traffic-light color math here! */
      case status
        when 'DRFT' then 3
        when 'RJCT' then 1
        when 'RDPO' then 3
        when 'CMPL' then 3
        else 2
      end as StatusCriticality,

      required_by_date       as RequiredByDate,
      justification          as Justification,
      
      @Semantics.amount.currencyCode: 'Currency'
      total_value            as TotalValue,
      currency               as Currency,
      
      locked_by_workflow     as LockedByWorkflow,

      @Semantics.user.createdBy: true
      created_by             as CreatedBy,
      @Semantics.systemDateTime.createdAt: true
      created_at             as CreatedAt,
      @Semantics.user.lastChangedBy: true
      last_changed_by        as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at        as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at  as LocalLastChangedAt,

      /* Associations */
      _Item,
      _ApprovalHistory
}
