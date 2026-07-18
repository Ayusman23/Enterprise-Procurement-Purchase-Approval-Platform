# Phase 4 — CDS Views

## 1. Interface View: Purchase Requisition (Root)

`ddl/zi_purchasereq.ddls.asddls`

```abap
@AbapCatalog.sqlViewName: 'ZIPURCHREQ'
@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Purchase Requisition - Interface View'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.compositionRoot: true
@ObjectModel.semanticKey: ['RequisitionNumber']
define root view entity ZI_PurchaseReq
  as select from zproc_req_h
  composition [0..*] of ZI_PurchaseReqItem       as _Item
  composition [0..*] of ZI_ApprovalHistory       as _ApprovalHistory
  association [0..1] to I_CostCenter             as _CostCenter
    on $projection.CostCenter = _CostCenter.CostCenter
  association [0..1] to I_BusinessUser            as _Requester
    on $projection.RequesterId = _Requester.BusinessUserID
{
  key requisition_uuid       as RequisitionUUID,
      requisition_number     as RequisitionNumber,
      requester_id           as RequesterId,
      cost_center            as CostCenter,
      status                 as Status,
      required_by_date       as RequiredByDate,
      justification          as Justification,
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
      _ApprovalHistory,
      _CostCenter,
      _Requester
}
```

**Why these annotations:**
- `@ObjectModel.compositionRoot: true` — declares this as the RAP root entity, required for Managed BO.
- `@ObjectModel.semanticKey` — the business-readable key used in messages/logs, distinct from the technical UUID key.
- `@Semantics.user.createdBy/lastChangedBy` and `@Semantics.systemDateTime.*` — these let RAP auto-populate admin fields with zero custom code (handled by the framework's global Determination).
- `localInstanceLastChangedAt` — required field for ETag-based optimistic concurrency control (prevents two users overwriting each other's changes silently).

---

## 2. Interface View: Purchase Requisition Item

`ddl/zi_purchasereqitem.ddls.asddls`

```abap
@AbapCatalog.sqlViewName: 'ZIPURCHREQI'
@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Purchase Requisition Item - Interface View'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_PurchaseReqItem
  as select from zproc_req_i
  association [1..1] to ZI_PurchaseReq as _PurchaseReq
    on $projection.RequisitionUUID = _PurchaseReq.RequisitionUUID
{
  key item_uuid              as ItemUUID,
      requisition_uuid       as RequisitionUUID,
      item_number             as ItemNumber,
      description             as Description,
      quantity                as Quantity,
      unit_of_measure         as UnitOfMeasure,
      unit_price               as UnitPrice,
      amount                    as Amount,
      currency                  as Currency,

      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at          as LastChangedAt,

      _PurchaseReq
}
```

---

## 3. Interface View: Approval History

`ddl/zi_approvalhistory.ddls.asddls`

```abap
@AbapCatalog.sqlViewName: 'ZIAPPRHIST'
@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Approval History - Interface View'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_ApprovalHistory
  as select from zproc_appr_hist
  association [1..1] to ZI_PurchaseReq  as _PurchaseReq
    on $projection.RequisitionUUID = _PurchaseReq.RequisitionUUID
  association [0..1] to I_BusinessUser  as _Approver
    on $projection.ApproverId = _Approver.BusinessUserID
{
  key history_uuid           as HistoryUUID,
      requisition_uuid       as RequisitionUUID,
      approver_id             as ApproverId,
      approver_role            as ApproverRole,
      action                    as Action,
      comments                   as Comments,
      previous_status             as PreviousStatus,
      new_status                   as NewStatus,

      @Semantics.systemDateTime.createdAt: true
      action_timestamp              as ActionTimestamp,

      _PurchaseReq,
      _Approver
}
```

---

## 4. Projection View: Purchase Requisition (Root)

`ddl/zc_purchasereq.ddls.asddls`

```abap
@AbapCatalog.sqlViewName: 'ZCPURCHREQ'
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
      @Consumption.valueHelpDefinition: [{ entity: { name: 'I_CostCenter', element: 'CostCenter' } }]
      CostCenter,

      @UI.lineItem: [{ position: 40, criticality: 'StatusCriticality' }]
      @UI.identification: [{ position: 40 }]
      Status,

      @UI.hidden: true
      case Status
        when 'DRFT' then 3
        when 'RJCT' then 1
        when 'RDPO' then 3
        when 'CMPL' then 3
        else 2
      end as StatusCriticality,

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

      /* Actions exposed to Fiori (defined fully in Phase 5 Behavior) */
      _Item                : redirected to composition child ZC_PurchaseReqItem,
      _ApprovalHistory      : redirected to composition child ZC_ApprovalHistory,
      _CostCenter,
      _Requester
}
```

---

## 5. Projection View: Purchase Requisition Item

`ddl/zc_purchasereqitem.ddls.asddls`

```abap
@AbapCatalog.sqlViewName: 'ZCPURCHREQI'
@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Purchase Requisition Item - Consumption View'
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
```

---

## 6. Projection View: Approval History

`ddl/zc_approvalhistory.ddls.asddls`

```abap
@AbapCatalog.sqlViewName: 'ZCAPPRHIST'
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

      _PurchaseReq : redirected to parent ZC_PurchaseReq,
      _Approver
}
```

---

## 7. Metadata Extension (Search & List Report tuning)

`metadata_extensions/zc_purchasereq.mdext.asmdext`

```abap
@Metadata.layer: #CUSTOMER
@UI: {
  presentationVariant: [{
    sortOrder: [{ by: 'CreatedAt', direction: #DESC }],
    visualizations: [{ type: #AS_LINEITEM }]
  }]
}
annotate view ZC_PurchaseReq with
{
  @UI.selectionField: [{ position: 10 }]
  Status;

  @UI.selectionField: [{ position: 20 }]
  RequesterId;

  @UI.selectionField: [{ position: 30 }]
  CostCenter;

  @Search.defaultSearchElement: true
  RequisitionNumber;
}
```

---

## Explanation of key choices
- **`provider contract transactional_query`** on the root projection marks this as a RAP-managed transactional entity — required so Fiori Elements can perform create/update/action calls, not just read.
- **`redirected to composition child` / `redirected to parent`** — mandatory RAP pattern connecting the projection-layer associations back to each other so the whole composition tree is navigable from the root projection.
- **`StatusCriticality` calculated field** — drives the color-coded status badge in Fiori Elements (green/yellow/red) without any custom UI code, purely from CDS + annotations.
- **Interface Views never carry `@UI` annotations** — those live only in the Projection layer. This is a strict Clean Core/RAP separation: Interface = data model, Projection = consumption/UI concern.

---

## Next Steps
Save as `docs/Phase4_CDS_Views.md`, and place the actual `.ddls`/`.mdext` code blocks into the `src/abap/ddl/` and `src/abap/metadata_extensions/` folders per the structure from Phase 2, once you activate them in your ABAP Cloud project in BAS.