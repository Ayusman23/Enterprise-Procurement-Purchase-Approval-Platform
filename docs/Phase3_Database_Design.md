# Enterprise Procurement & Purchase Approval Platform
## Phase 3 — Database Design

---

## 1. Design Approach

In ABAP Cloud / RAP, persistence is modeled via **CDS Table Entities** (or classic DDIC tables exposed through CDS) — never raw HANA tables accessed directly. This keeps the persistence layer Clean Core-compliant and lets RAP manage buffering, locking, and draft tables automatically for the Managed BO.

Three persistence entities support this application:

| Table | Purpose | Type |
|---|---|---|
| `ZPROC_REQ_H` | Purchase Requisition header | Root entity |
| `ZPROC_REQ_I` | Purchase Requisition items | Child entity (composition) |
| `ZPROC_APPR_HIST` | Approval history log | Child entity (composition, append-only) |

Naming follows SAP customer namespace convention: `Z<AREA><OBJECT>`, all uppercase, underscore-separated, ≤ 16 characters where required by classic DDIC constraints.

---

## 2. Table: ZPROC_REQ_H (Purchase Requisition Header)

| Field | Type | Length | Key | Not Null | Description |
|---|---|---|---|---|---|
| `CLIENT` | `MANDT` (CLNT) | 3 | PK | Yes | Client (multi-tenancy standard field) |
| `REQUISITION_UUID` | `RAW16` | 16 | PK | Yes | Technical primary key (RAP requires UUID for Managed BOs) |
| `REQUISITION_NUMBER` | `CHAR` | 10 | — | Yes | Business-readable number, system-generated (e.g. PR0000001234) |
| `REQUESTER_ID` | `CHAR` | 12 | — | Yes | User ID of Employee (FK-style ref to Business User) |
| `COST_CENTER` | `CHAR` | 10 | — | Yes | Reference to standard Cost Center (association, not copy) |
| `STATUS` | `CHAR` | 4 | — | Yes | Domain-bound status code (see Section 5) |
| `REQUIRED_BY_DATE` | `DATS` | 8 | — | Yes | Date goods/services are needed by |
| `JUSTIFICATION` | `STRING` | — | — | No | Free-text business justification |
| `TOTAL_VALUE` | `CURR` (DEC 15,2) | 15,2 | — | Yes | Calculated sum of item amounts |
| `CURRENCY` | `CUKY` (CHAR 5) | 5 | — | Yes | Currency key |
| `LOCKED_BY_WORKFLOW` | `ABAP_BOOL` | 1 | — | Yes | True while pending approval (prevents concurrent edit) |
| `CREATED_BY` | `SYUNAME` | 12 | — | Yes | Standard RAP admin field |
| `CREATED_AT` | `TIMESTAMPL` | — | — | Yes | Standard RAP admin field |
| `LAST_CHANGED_BY` | `SYUNAME` | 12 | — | Yes | Standard RAP admin field |
| `LAST_CHANGED_AT` | `TIMESTAMPL` | — | — | Yes | Standard RAP admin field |
| `LOCAL_LAST_CHANGED_AT` | `TIMESTAMPL` | — | — | Yes | ETag field for optimistic concurrency control |

**Primary Key:** `CLIENT, REQUISITION_UUID`
**Unique Secondary Index:** `CLIENT, REQUISITION_NUMBER` (business key must be unique)

---

## 3. Table: ZPROC_REQ_I (Purchase Requisition Item)

| Field | Type | Length | Key | Not Null | Description |
|---|---|---|---|---|---|
| `CLIENT` | `MANDT` | 3 | PK | Yes | Client |
| `ITEM_UUID` | `RAW16` | 16 | PK | Yes | Technical primary key |
| `REQUISITION_UUID` | `RAW16` | 16 | FK | Yes | Foreign key to `ZPROC_REQ_H` |
| `ITEM_NUMBER` | `NUMC` | 4 | — | Yes | Sequential item number within requisition (0010, 0020...) |
| `DESCRIPTION` | `CHAR` | 100 | — | Yes | Item/material or service description |
| `QUANTITY` | `QUAN` (DEC 13,3) | 13,3 | — | Yes | Quantity requested |
| `UNIT_OF_MEASURE` | `UNIT` (CHAR 3) | 3 | — | Yes | Unit of measure key |
| `UNIT_PRICE` | `CURR` (DEC 15,2) | 15,2 | — | Yes | Price per unit |
| `AMOUNT` | `CURR` (DEC 15,2) | 15,2 | — | Yes | Calculated: QUANTITY × UNIT_PRICE |
| `CURRENCY` | `CUKY` | 5 | — | Yes | Currency key |
| `LAST_CHANGED_AT` | `TIMESTAMPL` | — | — | Yes | Standard RAP admin field |

**Primary Key:** `CLIENT, ITEM_UUID`
**Foreign Key:** `REQUISITION_UUID` → `ZPROC_REQ_H.REQUISITION_UUID` (cascading delete only permitted while parent status = Draft)
**Index:** `CLIENT, REQUISITION_UUID, ITEM_NUMBER` (fast lookup of items per requisition, in order)

---

## 4. Table: ZPROC_APPR_HIST (Approval History)

| Field | Type | Length | Key | Not Null | Description |
|---|---|---|---|---|---|
| `CLIENT` | `MANDT` | 3 | PK | Yes | Client |
| `HISTORY_UUID` | `RAW16` | 16 | PK | Yes | Technical primary key |
| `REQUISITION_UUID` | `RAW16` | 16 | FK | Yes | Foreign key to `ZPROC_REQ_H` |
| `APPROVER_ID` | `CHAR` | 12 | — | Yes | User ID of the Manager/Procurement Officer who acted |
| `APPROVER_ROLE` | `CHAR` | 4 | — | Yes | Domain-bound: MGR / PROC |
| `ACTION` | `CHAR` | 4 | — | Yes | Domain-bound: APPR / REJT / CHNG (approve/reject/request changes) |
| `COMMENTS` | `STRING` | — | No (Yes if ACTION = REJT/CHNG) | Conditionally required | Reason text |
| `PREVIOUS_STATUS` | `CHAR` | 4 | — | Yes | Status before this action |
| `NEW_STATUS` | `CHAR` | 4 | — | Yes | Status after this action |
| `ACTION_TIMESTAMP` | `TIMESTAMPL` | — | — | Yes | When the action occurred |

**Primary Key:** `CLIENT, HISTORY_UUID`
**Foreign Key:** `REQUISITION_UUID` → `ZPROC_REQ_H.REQUISITION_UUID` (no cascading delete — history is immutable and outlives any edit/delete on the parent's editable fields)
**Index:** `CLIENT, REQUISITION_UUID, ACTION_TIMESTAMP` (chronological history retrieval)

**Business Rule enforced at Behavior Implementation level (not DB constraint):** rows in this table are **insert-only**. No UPDATE or DELETE operation is ever exposed on this entity through the RAP BO — this guarantees audit integrity (NFR-07) at the application layer, since HANA-level triggers would violate Clean Core.

---

## 5. Status Domain (used in `ZPROC_REQ_H.STATUS` and history fields)

| Code | Meaning |
|---|---|
| `DRFT` | Draft — editable, not yet submitted |
| `SUBM` | Submitted — awaiting routing |
| `MGRV` | Manager Review — pending Manager decision |
| `PRCV` | Procurement Review — pending Procurement Officer decision |
| `RDPO` | Ready for PO Processing — fully approved |
| `RJCT` | Rejected — returned to Employee, editable |
| `CMPL` | Completed — PO processing finished |

Implemented as a fixed values domain (`ZPROC_DE_STATUS`) with value help annotations at the CDS layer, not a free-text field — this ensures only valid transitions are possible and gives Fiori Elements automatic dropdown/status-color rendering (`@Semantics.value: true` / criticality annotations in Phase 4).

---

## 6. Relationships Summary

```
ZPROC_REQ_H (1) ───composition──► ZPROC_REQ_I (N)
ZPROC_REQ_H (1) ───composition──► ZPROC_APPR_HIST (N)
ZPROC_REQ_H (N) ───association──► Cost Center (standard/released Finance entity)
ZPROC_REQ_H (N) ───association──► Business User (standard released entity, for Requester/Approver)
```

## 7. Normalization

The model is in **Third Normal Form (3NF)**:
- No repeating groups (items live in their own child table, not as flat columns on the header).
- `AMOUNT` on the item is a derived/calculated field (kept denormalized intentionally for query performance — this is a standard, accepted RAP pattern via a Determination that recalculates it whenever quantity/price change, not manual entry).
- `TOTAL_VALUE` on the header is similarly a derived aggregate, recalculated via Determination whenever items change — avoids expensive runtime aggregation on every read.

## 8. Naming Standards Applied

- Tables: `Z<AREA(4)>_<OBJECT>` → `ZPROC_REQ_H`, `ZPROC_REQ_I`, `ZPROC_APPR_HIST`
- Technical keys: always `<ENTITY>_UUID`, type `RAW16`
- Status/code fields: fixed-length `CHAR` backed by a Domain/Data Element with value help — never arbitrary strings
- Admin/audit fields (`CREATED_BY`, `CREATED_AT`, etc.): use RAP-standard field names so the framework auto-populates them via built-in Global/Local Change annotations — no custom logic needed for these

---

## Next Steps
Save as `docs/Phase3_Database_Design.md`, push it (pull first if needed, same as last time), and confirm.

**Phase 4: CDS Views** comes next — this is where we write the actual Interface Views, Projection Views, Associations, and Fiori annotations as real, complete ABAP Cloud code based directly on the tables and ER model defined here.