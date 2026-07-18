# Phase 5 — Behavior Definitions

## 1. Interface Behavior Definition (Root)

`bdef/zi_purchasereq.bdef.asbdef`

```abap
managed implementation in class zbp_i_purchasereq unique;
strict(2);

define behavior for ZI_PurchaseReq alias PurchaseReq
persistent table zproc_req_h
draft table zproc_req_h_d
lock master
authorization master ( instance )
etag master LocalLastChangedAt
{
  create;
  update( features : instance );
  delete( features : instance );

  field ( readonly )
    RequisitionUUID, RequisitionNumber, Status, TotalValue,
    CreatedBy, CreatedAt, LastChangedBy, LastChangedAt;

  field ( mandatory )
    RequesterId, CostCenter, RequiredByDate;

  validation validateMandatoryFields on save { create; update; }
  validation validateCostCenter       on save { field CostCenter; create; update; }

  determination setInitialStatus     on modify { create; }
  determination generateReqNumber    on save    { create; }
  determination calculateTotalValue  on modify  { field Amount; }

  action ( features : instance ) submit         result [1] $self;
  action ( features : instance ) managerApprove  result [1] $self;
  action ( features : instance ) managerReject   result [1] $self;
  action ( features : instance ) procurementApprove result [1] $self;
  action ( features : instance ) procurementReject  result [1] $self;
  action ( features : instance ) resubmit         result [1] $self;

  side effects {
    determination calculateTotalValue affects TotalValue;
  }

  mapping for zproc_req_h
    {
      RequisitionUUID     = requisition_uuid;
      RequisitionNumber   = requisition_number;
      RequesterId         = requester_id;
      CostCenter          = cost_center;
      Status              = status;
      RequiredByDate      = required_by_date;
      Justification       = justification;
      TotalValue          = total_value;
      Currency            = currency;
      LockedByWorkflow    = locked_by_workflow;
    }

  association _Item             { create; with draft; }
  association _ApprovalHistory  { create; }
}

define behavior for ZI_PurchaseReqItem alias PurchaseReqItem
persistent table zproc_req_i
draft table zproc_req_i_d
lock dependent by _PurchaseReq
authorization dependent by _PurchaseReq
etag dependent by _PurchaseReq
{
  update;
  delete;

  field ( mandatory ) Description, Quantity, UnitPrice, UnitOfMeasure;
  field ( readonly )  Amount;

  validation validateQuantityPrice on save { field Quantity, UnitPrice; create; update; }
  determination calculateAmount    on modify { field Quantity, UnitPrice; }
  determination setItemNumber      on modify { create; }

  mapping for zproc_req_i
    {
      ItemUUID         = item_uuid;
      RequisitionUUID   = requisition_uuid;
      ItemNumber        = item_number;
      Description       = description;
      Quantity           = quantity;
      UnitOfMeasure       = unit_of_measure;
      UnitPrice            = unit_price;
      Amount                = amount;
      Currency               = currency;
    }

  association _PurchaseReq { with draft; }
}

define behavior for ZI_ApprovalHistory alias ApprovalHistory
persistent table zproc_appr_hist
lock dependent by _PurchaseReq
authorization dependent by _PurchaseReq
{
  /* NO create/update/delete exposed manually.
     Rows are inserted ONLY by internal determinations triggered from
     the parent's approval actions (see Phase 6). This is what makes
     the audit trail tamper-proof at the framework level. */

  mapping for zproc_appr_hist
    {
      HistoryUUID       = history_uuid;
      RequisitionUUID    = requisition_uuid;
      ApproverId          = approver_id;
      ApproverRole         = approver_role;
      Action                = action;
      Comments               = comments;
      PreviousStatus          = previous_status;
      NewStatus                = new_status;
      ActionTimestamp           = action_timestamp;
    }

  association _PurchaseReq { }
}
```

**Why `strict(2)`:** enforces the strictest RAP consistency checks at syntax level (immutable/readonly field violations, missing mappings, etc. caught at activation, not runtime).

**Why the Approval History behavior exposes no `create`:** the only way a row appears in that table is via a determination fired inside `managerApprove`, `managerReject`, etc. This is the technical enforcement of NFR-07 (immutable audit trail) — no OData client, no matter how it's called, can insert/edit/delete history directly.

---

## 2. Projection Behavior Definition (Root)

`bdef/zc_purchasereq.bdef.asbdef`

```abap
projection;
strict(2);

define behavior for ZC_PurchaseReq alias PurchaseReq
{
  use create;
  use update;
  use delete;

  use action submit;
  use action managerApprove;
  use action managerReject;
  use action procurementApprove;
  use action procurementReject;
  use action resubmit;

  use association _Item             { create; with draft; }
  use association _ApprovalHistory;
}

define behavior for ZC_PurchaseReqItem alias PurchaseReqItem
{
  use update;
  use delete;

  use association _PurchaseReq { with draft; }
}

define behavior for ZC_ApprovalHistory alias ApprovalHistory
{
  /* read-only projection, nothing exposed */
  use association _PurchaseReq;
}
```

---

## 3. Validations (specification, implemented in Phase 6)

| Validation | Trigger | Rule |
|---|---|---|
| `validateMandatoryFields` | create, update | RequesterId, CostCenter, RequiredByDate not initial; RequiredByDate ≥ today |
| `validateCostCenter` | create, update | CostCenter must exist in `I_CostCenter` (association check, not hardcoded list — Clean Core) |
| `validateQuantityPrice` | item create, update | Quantity > 0 and UnitPrice > 0 |

## 4. Determinations (specification, implemented in Phase 6)

| Determination | Trigger | Logic |
|---|---|---|
| `setInitialStatus` | on create | Sets `Status = 'DRFT'` |
| `generateReqNumber` | on save (create) | Calls number range object `ZPROC_REQNR` to generate `RequisitionNumber` |
| `calculateTotalValue` | on modify (Amount changes on any item) | Sums all `_Item-Amount` into header `TotalValue` |
| `calculateAmount` | on modify (Quantity/UnitPrice change) | `Amount = Quantity * UnitPrice` |
| `setItemNumber` | on item create | Auto-increments `ItemNumber` in steps of 10 (0010, 0020...) |

## 5. Actions (specification, implemented in Phase 6)

| Action | Precondition | Effect |
|---|---|---|
| `submit` | Status = DRFT, at least 1 item exists | Status → SUBM → MGRV; history entry created |
| `managerApprove` | Status = MGRV, caller has Manager role for this cost center | Status → PRCV; history entry created |
| `managerReject` | Status = MGRV | Status → RJCT; mandatory comment; history entry created |
| `procurementApprove` | Status = PRCV, caller has Procurement Officer role | Status → RDPO; history entry created |
| `procurementReject` | Status = PRCV | Status → RJCT; mandatory comment; history entry created |
| `resubmit` | Status = RJCT, caller = original Requester | Status → SUBM → MGRV; history entry created |

## 6. Draft Handling

Draft handling is enabled (`draft table zproc_req_h_d` / `zproc_req_i_d`) so that:
- Employees can build a requisition across multiple sessions before submitting (aligns with FR-04).
- Once **submitted**, the entity is no longer in draft — it becomes an active instance, and further "edits" only happen through **actions** (approve/reject/resubmit), not free-form field edits. This is enforced by making most header fields `readonly` once the record leaves Draft status inside the Behavior Implementation (Phase 6), not by a static annotation, since the rule is state-dependent.

## 7. Locking & Authorization Model

- **`lock master`** on the root — RAP automatically locks the entire composition tree (header + items + history) during any modifying operation, preventing race conditions between e.g. an Employee editing an item while a Manager is approving.
- **`authorization master (instance)`** — instance-based authorization is checked via the Behavior Implementation's `get_instance_authorizations` method (Phase 6), which checks the caller's role **and** whether they're the assigned approver/requester for that specific requisition — not just a static role check.

---

## Next Steps
Save as `docs/Phase5_Behavior_Definitions.md`. **Phase 6 (Behavior Implementation)** provides the actual ABAP class code that implements every validation, determination, and action defined here.