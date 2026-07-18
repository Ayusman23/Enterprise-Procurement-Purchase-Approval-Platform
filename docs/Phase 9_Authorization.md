# Phase 9 — Authorization

## 1. Authorization Objects

In ABAP Cloud, custom authorization objects are defined via the **Custom Authorization Object** editor in BAS (not classic `SU21`).

**`ZPROC_REQ`** — main object controlling access to Purchase Requisitions

| Field | Description | Values |
|---|---|---|
| `ACTVT` | Activity | 01 (Create), 02 (Change), 03 (Display), 06 (Delete) |
| `ZZ_ROLE` | Functional role in this app | EMPL, MGR, PROC, ADMIN |
| `ZZ_CCTR` | Cost Center (org-level restriction) | any valid cost center, or `*` |

**`ZPROC_APPR`** — controls the approval actions specifically (separate from generic CRUD, since approving is a distinct business privilege from editing)

| Field | Description | Values |
|---|---|---|
| `ACTVT` | Activity | 91 (Manager Approve/Reject - custom activity), 92 (Procurement Approve/Reject) |
| `ZZ_CCTR` | Cost Center scope | any valid cost center, or `*` |

## 2. Business Catalogs & Business Roles

| Business Catalog | Restriction Type | Assigned Business Role |
|---|---|---|
| `ZPROC_BC_EMPLOYEE` | Instance-restricted (own requisitions only) | `ZPROC_EMPLOYEE` |
| `ZPROC_BC_MANAGER` | Instance-restricted (own cost center's requisitions) | `ZPROC_MANAGER` |
| `ZPROC_BC_PROCUREMENT` | Instance-restricted (all requisitions in PRCV status) | `ZPROC_PROCUREMENT` |
| `ZPROC_BC_ADMIN` | Unrestricted (master data, role mapping) | `ZPROC_ADMINISTRATOR` |

## 3. Role-to-Action Mapping

| Business Role | Can Create | Can Submit | Can Manager-Approve | Can Procurement-Approve | Can View All |
|---|---|---|---|---|---|
| `ZPROC_EMPLOYEE` | Yes (own) | Yes (own) | No | No | No (own only) |
| `ZPROC_MANAGER` | No | No | Yes (own cost center) | No | Own cost center's requisitions |
| `ZPROC_PROCUREMENT` | No | No | No | Yes | All requisitions in PRCV+ status |
| `ZPROC_ADMINISTRATOR` | No | No | No | No | All (read + master data config) |

## 4. Implementation Hook — `get_instance_authorizations` (completing Phase 6's stub)

```abap
METHOD get_instance_authorizations.
  READ ENTITIES OF ZI_PurchaseReq IN LOCAL MODE
    ENTITY PurchaseReq
      FIELDS ( Status CostCenter RequesterId )
      WITH CORRESPONDING #( keys )
    RESULT DATA(requisitions).

  DATA(lv_user) = cl_abap_context_info=>get_user_technical_name( ).

  LOOP AT requisitions INTO DATA(req).
    DATA(ls_result) = VALUE #( %tky = req-%tky ).

    " Generic CRUD check
    AUTHORITY-CHECK OBJECT 'ZPROC_REQ'
      ID 'ACTVT'   FIELD '02'
      ID 'ZZ_CCTR' FIELD req-CostCenter.

    IF sy-subrc = 0.
      ls_result-%update = if_abap_behv=>auth-allowed.
    ELSE.
      ls_result-%update = if_abap_behv=>auth-unauthorized.
    ENDIF.

    " Manager approve: role check AND is-this-my-cost-center check
    AUTHORITY-CHECK OBJECT 'ZPROC_APPR'
      ID 'ACTVT'   FIELD '91'
      ID 'ZZ_CCTR' FIELD req-CostCenter.

    ls_result-%action-managerApprove =
      COND #( WHEN sy-subrc = 0 AND req-Status = 'MGRV'
              THEN if_abap_behv=>auth-allowed
              ELSE if_abap_behv=>auth-unauthorized ).

    " Procurement approve
    AUTHORITY-CHECK OBJECT 'ZPROC_APPR'
      ID 'ACTVT'   FIELD '92'
      ID 'ZZ_CCTR' FIELD req-CostCenter.

    ls_result-%action-procurementApprove =
      COND #( WHEN sy-subrc = 0 AND req-Status = 'PRCV'
              THEN if_abap_behv=>auth-allowed
              ELSE if_abap_behv=>auth-unauthorized ).

    " Employee-only actions: submit/resubmit restricted to requester
    ls_result-%action-submit =
      COND #( WHEN req-RequesterId = lv_user AND req-Status = 'DRFT'
              THEN if_abap_behv=>auth-allowed
              ELSE if_abap_behv=>auth-unauthorized ).

    APPEND ls_result TO result.
  ENDLOOP.
ENDMETHOD.
```

This is the concrete mechanism that makes the Fiori action buttons from Phase 8 correctly enable/disable per role **and per instance** — a Manager sees the Approve button only on requisitions from their own cost center, not globally.

## 5. XSUAA / Role Collection Mapping

`xs-security.json` (relevant excerpt, in the ABAP Environment's security configuration):

```json
{
  "xsappname": "procurement-approval",
  "scopes": [
    { "name": "$XSAPPNAME.Employee", "description": "Create and track own requisitions" },
    { "name": "$XSAPPNAME.Manager", "description": "Approve requisitions for own cost center" },
    { "name": "$XSAPPNAME.Procurement", "description": "Final approval before PO" },
    { "name": "$XSAPPNAME.Administrator", "description": "Full configuration access" }
  ],
  "role-templates": [
    { "name": "Employee", "scope-references": ["$XSAPPNAME.Employee"] },
    { "name": "Manager", "scope-references": ["$XSAPPNAME.Manager"] },
    { "name": "Procurement", "scope-references": ["$XSAPPNAME.Procurement"] },
    { "name": "Administrator", "scope-references": ["$XSAPPNAME.Administrator"] }
  ]
}
```

In **BTP Cockpit**, these role templates become **Role Collections** (`ZPROC_Employee_RC`, `ZPROC_Manager_RC`, etc.), which are then assigned to actual users or groups — this is the final step connecting a real login identity to the business roles defined above.

## 6. Security Validation Checklist

- [ ] Employee cannot call `managerApprove`/`procurementApprove` actions even via direct OData POST (blocked at `get_instance_authorizations`, not just hidden in UI)
- [ ] Manager cannot approve a requisition from a cost center outside their assignment
- [ ] Procurement Officer cannot act on a requisition still in `MGRV` status (action returns unauthorized, not just business-logic error)
- [ ] No role can create/update/delete rows in `ZI_ApprovalHistory` directly (enforced structurally in Phase 5/6, verified again here)
- [ ] Administrator role has no direct approval powers — separation of duties by design

---

## Next Steps
Save as `docs/Phase9_Authorization.md`. **Phase 10 (Testing)** builds unit and integration tests that verify every item on the checklist above.