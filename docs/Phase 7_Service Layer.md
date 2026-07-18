# Phase 7 — Service Layer

## 1. Service Definition

`srv/zui_purchasereq_o4.srvd.asdd`

```abap
@EndUserText.label: 'Purchase Requisition - UI Service'
define service ZUI_PURCHASEREQ_O4 {
  expose ZC_PurchaseReq        as PurchaseReq;
  expose ZC_PurchaseReqItem     as PurchaseReqItem;
  expose ZC_ApprovalHistory      as ApprovalHistory;
  expose I_CostCenter             as CostCenter;
  expose I_BusinessUser             as BusinessUser;
}
```

## 2. Service Binding

`srv/zui_purchasereq_o4.srvb.assrvb`

```
Binding Type : OData V4 - UI
Service Definition : ZUI_PURCHASEREQ_O4
Binding Name : ZUI_PURCHASEREQ_O4_01
Version : 0001
```

(Service Bindings are created/activated via the BAS UI wizard — right-click `.srvd` file → "Publish Service Binding" — the resulting artifact is not free-text ABAP, but the above are the exact values to enter.)

**Published OData V4 endpoint (relative):**
```
/sap/opu/odata4/sap/zui_purchasereq_o4/srvd/sap/zui_purchasereq_o4/0001/
```

## 3. Entity Exposure Summary

| Entity Set | Operations Exposed | Notes |
|---|---|---|
| `PurchaseReq` | GET, POST, PATCH, DELETE, Actions (submit, managerApprove, managerReject, procurementApprove, procurementReject, resubmit) | Root — draft-enabled |
| `PurchaseReqItem` | GET, PATCH, DELETE (via parent) | Nested under PurchaseReq |
| `ApprovalHistory` | GET only | Read-only, per Phase 5/6 design |
| `CostCenter` | GET only | Value help source, standard released entity |
| `BusinessUser` | GET only | Value help source for Requester/Approver |

## 4. Sample OData V4 Calls

**Create a requisition (Draft):**
```http
POST /PurchaseReq
Content-Type: application/json

{
  "RequesterId": "EMP001",
  "CostCenter": "1000",
  "RequiredByDate": "2026-08-01",
  "Justification": "Replacement laptops for onboarding cohort"
}
```

**Add an item:**
```http
POST /PurchaseReq('<uuid>')/_Item
Content-Type: application/json

{
  "Description": "Laptop - Business Grade 14in",
  "Quantity": 5,
  "UnitOfMeasure": "EA",
  "UnitPrice": 950.00,
  "Currency": "USD"
}
```

**Submit:**
```http
POST /PurchaseReq('<uuid>')/com.sap.gateway.srvd.zui_purchasereq_o4.v0001.submit
```

**Manager approves:**
```http
POST /PurchaseReq('<uuid>')/com.sap.gateway.srvd.zui_purchasereq_o4.v0001.managerApprove
Content-Type: application/json

{ "Comments": "Approved - within Q3 budget" }
```

**Read approval history:**
```http
GET /PurchaseReq('<uuid>')/_ApprovalHistory
```

## 5. Testing the Service

**In BAS:** right-click the activated Service Binding → **"Preview"** — this opens the SAP Fiori Elements preview UI generated automatically from the CDS annotations (Phase 4), even before Phase 8's dedicated app project exists. This is a genuinely useful checkpoint: if List Report/Object Page render correctly here with working Create/Submit/Approve actions, the backend is proven solid before any frontend project work begins.

**Manual OData testing:** use the built-in **API test tool in BAS** (or Postman, if network policy allows) against the endpoint above with a valid XSUAA bearer token for a test user in each role (Employee, Manager, Procurement Officer) — confirms authorization is enforced correctly (Phase 9) even at this stage.

## 6. Why this matters for Clean Core

- The Service Definition exposes only the **Projection** views (`ZC_*`), never Interface views directly — Interface views are the private data-modeling layer; Projections are the public contract. This separation is what lets you later expose a *different* projection (e.g. a restricted API for external systems) without touching the core RAP BO at all.
- `CostCenter` and `BusinessUser` are exposed by **referencing SAP's own released CDS entities**, not duplicating master data locally — required for Clean Core and for staying upgrade-safe.

---

## Next Steps
Save as `docs/Phase7_Service_Layer.md`. **Phase 8 (SAP Fiori Elements)** builds the dedicated List Report + Object Page app project consuming this exact service.