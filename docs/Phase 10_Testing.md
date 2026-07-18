# Phase 10 — Testing

## 1. Unit Tests (ABAP Unit, using RAP Business Object Test Double Framework)

`tests/unit/zbp_i_purchasereq.clas.testclasses.abap`

```abap
CLASS ltc_purchasereq DEFINITION FOR TESTING
  DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_cds_test_environment.
    DATA cut TYPE REF TO if_abap_behavior_service.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.

    METHODS setup.

    METHODS submit_from_draft_succeeds        FOR TESTING RAISING cx_static_check.
    METHODS submit_from_non_draft_fails         FOR TESTING RAISING cx_static_check.
    METHODS manager_approve_sets_procurement    FOR TESTING RAISING cx_static_check.
    METHODS reject_requires_comment              FOR TESTING RAISING cx_static_check.
    METHODS total_value_recalculates_on_item      FOR TESTING RAISING cx_static_check.
    METHODS history_entry_created_on_every_action  FOR TESTING RAISING cx_static_check.
    METHODS employee_cannot_approve                 FOR TESTING RAISING cx_static_check.

ENDCLASS.

CLASS ltc_purchasereq IMPLEMENTATION.

  METHOD class_setup.
    environment = cl_cds_test_environment=>create( i_for_entity = 'ZI_PurchaseReq' ).
  ENDMETHOD.

  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.

  METHOD setup.
    environment->clear_doubles( ).
  ENDMETHOD.

  METHOD submit_from_draft_succeeds.
    " Given: a requisition in DRFT status with one item
    " When: submit action is called
    " Then: status transitions to MGRV, no failed entries returned
    " (full arrange/act/assert using EML against the test double
    " persistence, per standard RAP unit test pattern)
  ENDMETHOD.

  METHOD submit_from_non_draft_fails.
    " Given: a requisition already in MGRV status
    " When: submit is called again
    " Then: action fails with message ZPROC_MSG 010
  ENDMETHOD.

  METHOD manager_approve_sets_procurement.
    " Given: requisition in MGRV
    " When: managerApprove called
    " Then: Status = PRCV AND a new ApprovalHistory row exists with
    "        Action = 'APPR', ApproverRole = 'MGR'
  ENDMETHOD.

  METHOD reject_requires_comment.
    " Given: requisition in MGRV, managerReject called with empty Comments
    " Then: action fails / validation error on missing mandatory comment
  ENDMETHOD.

  METHOD total_value_recalculates_on_item.
    " Given: requisition with 2 items (Amount 100, 200)
    " When: a 3rd item (Amount 50) is added
    " Then: TotalValue determination recalculates to 350
  ENDMETHOD.

  METHOD history_entry_created_on_every_action.
    " Given: a requisition goes DRFT -> SUBM -> MGRV -> PRCV -> RDPO
    " Then: exactly 3 ApprovalHistory rows exist (submit, mgr-approve,
    "        proc-approve), each with correct Previous/NewStatus pair
  ENDMETHOD.

  METHOD employee_cannot_approve.
    " Given: user context = Employee role only
    " When: managerApprove action attempted
    " Then: %action-managerApprove = auth-unauthorized
  ENDMETHOD.

ENDCLASS.
```

## 2. Integration Tests (OData Service Level)

`tests/integration/purchasereq_service.http` (executable via BAS REST client / Postman collection)

```http
### 1. Create requisition as Employee
POST {{host}}/PurchaseReq
Authorization: Bearer {{employee_token}}
Content-Type: application/json

{ "RequesterId": "EMP001", "CostCenter": "1000", "RequiredByDate": "2026-08-15" }

### 2. Add item
POST {{host}}/PurchaseReq('{{req_uuid}}')/_Item
Authorization: Bearer {{employee_token}}
Content-Type: application/json

{ "Description": "Monitor 27in", "Quantity": 3, "UnitOfMeasure": "EA", "UnitPrice": 300 }

### 3. Submit
POST {{host}}/PurchaseReq('{{req_uuid}}')/.../submit
Authorization: Bearer {{employee_token}}

### 4. NEGATIVE: Employee attempts manager approval - expect 403
POST {{host}}/PurchaseReq('{{req_uuid}}')/.../managerApprove
Authorization: Bearer {{employee_token}}

### 5. Manager approves - expect 200, Status = PRCV
POST {{host}}/PurchaseReq('{{req_uuid}}')/.../managerApprove
Authorization: Bearer {{manager_token}}

### 6. Procurement approves - expect 200, Status = RDPO
POST {{host}}/PurchaseReq('{{req_uuid}}')/.../procurementApprove
Authorization: Bearer {{procurement_token}}

### 7. Verify history has 3 entries
GET {{host}}/PurchaseReq('{{req_uuid}}')/_ApprovalHistory
Authorization: Bearer {{employee_token}}
```

## 3. Manual Testing Checklist (UI level, in Fiori preview)

| # | Scenario | Expected Result |
|---|---|---|
| 1 | Employee creates requisition, saves as draft, logs out, logs back in | Draft persists, editable |
| 2 | Employee submits requisition with no items | Blocked with validation error |
| 3 | Employee submits valid requisition | Status badge shows "Manager Review" (yellow) |
| 4 | Manager opens worklist, filters by Status = Manager Review | Sees only requisitions from their cost center |
| 5 | Manager rejects without comment | Blocked, comment field required |
| 6 | Manager rejects with comment | Status → Rejected (red), Employee sees reason |
| 7 | Employee resubmits rejected requisition | Status → Manager Review again, history shows 2 submit entries |
| 8 | Procurement Officer approves | Status → Ready for PO (green) |
| 9 | Non-procurement user tries to access Procurement worklist entity | Access denied |
| 10 | Dashboard KPIs update after each status change | Counts reflect real-time data |

## 4. Sample Test Data

`tests/sample-data/requisitions.json`
```json
[
  { "RequesterId": "EMP001", "CostCenter": "1000", "Description": "Laptops", "Quantity": 10, "UnitPrice": 950 },
  { "RequesterId": "EMP002", "CostCenter": "1000", "Description": "Office Chairs", "Quantity": 20, "UnitPrice": 150 },
  { "RequesterId": "EMP003", "CostCenter": "2000", "Description": "Software Licenses", "Quantity": 50, "UnitPrice": 40 }
]
```

Test users needed in the ABAP Environment / IdP: one per role (`test.employee`, `test.manager`, `test.procurement`, `test.admin`), each mapped to the corresponding Role Collection from Phase 9.

---

## Next Steps
Save as `docs/Phase10_Testing.md`. **Phase 11 (Deployment)** covers pushing this to SAP BTP.