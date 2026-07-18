# Enterprise Procurement & Purchase Approval Platform
## Phase 2 — Solution Architecture

---

## 1. Architectural Principles

This solution follows **SAP Clean Core** end to end:

- **No modifications** to SAP standard objects, tables, or code.
- All custom development lives in a **customer namespace** (e.g. `Z` / `ZPROC`) inside the **ABAP Cloud** development model.
- Only **released, stable APIs** (CDS-released entities, released BAPIs/RAP BOs) are consumed — never direct table access, never `SE11`/classic Dictionary access to standard tables.
- Extensibility happens via **side-by-side extension on SAP BTP** where the business logic doesn't belong inside the core system, and via **in-app extensibility (ABAP Cloud)** for the RAP application itself.
- Every layer is **upgrade-safe**: an S/4HANA upgrade must not break this application.

This project is built as an **in-app ABAP Cloud development** (RAP Business Object living in the ABAP Environment on BTP), with the **UI and orchestration** exposed via Fiori Elements/OData V4 — not a side-by-side Node.js/CAP app — because the core entity (Purchase Requisition) is fundamentally a business object that belongs in the ABAP Cloud development model with full RAP transactional/draft/authorization support.

---

## 2. SAP BTP Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│                         SAP BTP Subaccount                        │
│                                                                    │
│  ┌────────────────────┐        ┌─────────────────────────────┐  │
│  │  ABAP Environment    │        │   HTML5 Application         │  │
│  │  (Steampunk)          │◄──────►│   Repository / Fiori Launch │  │
│  │                       │  OData │   pad Site                  │  │
│  │  - CDS Views          │  V4    │                              │  │
│  │  - Behavior Defs       │        │   - Fiori Elements List     │  │
│  │  - Service Defs/Bind   │        │     Report + Object Page    │  │
│  │  - ABAP Business Logic │        │                              │  │
│  └──────────┬─────────────┘        └───────────────┬──────────────┘  │
│             │                                        │               │
│  ┌──────────▼─────────────┐        ┌─────────────────▼────────────┐ │
│  │  SAP HANA Cloud (embedded)│      │  Destination Service          │ │
│  │  - Persistence for        │      │  Connectivity Service          │ │
│  │    Requisition, Items,    │      └───────────────────────────────┘ │
│  │    Approval History       │                                       │
│  └────────────────────────┘        ┌───────────────────────────────┐ │
│                                       │  XSUAA (Authentication &      │ │
│                                       │  Authorization Service)       │ │
│                                       └───────────────────────────────┘ │
│                                                                    │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  SAP Business Application Studio (Dev Space)                │  │
│  │  - ABAP Cloud project, Fiori project development             │  │
│  └────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘
```

**Why each component:**

| Component | Role | Why |
|---|---|---|
| **ABAP Environment (Steampunk)** | Hosts the RAP Business Object and all backend logic. | Only place custom transactional business objects with draft handling, locking, and authorization can be built in a Clean Core way. |
| **HTML5 App Repository / Launchpad** | Hosts and serves the Fiori Elements app. | Standard BTP pattern for deploying UI content decoupled from the backend. |
| **XSUAA** | Issues OAuth2 tokens, maps BTP role collections to business roles. | Required for RBAC across UI and OData service layer — Clean Core security model. |
| **Destination/Connectivity Service** | Routes OData calls from the Fiori app to the ABAP Environment. | Standard integration pattern; keeps UI and backend loosely coupled. |
| **SAP HANA Cloud (embedded in ABAP Env)** | Physical persistence. | Native to the ABAP Environment; RAP manages this transparently via CDS-based persistence. |

---

## 3. RAP Architecture (Application Layering)

RAP enforces a strict layered model. Every layer has one job:

```
┌───────────────────────────────────────────────────────────┐
│  Service Layer                                              │
│  - Service Definition (exposes entities)                    │
│  - Service Binding (OData V4, UI)                            │
└───────────────────────▲───────────────────────────────────┘
┌───────────────────────┴───────────────────────────────────┐
│  Projection Layer (Consumption)                              │
│  - Projection CDS View (e.g. ZC_PurchaseRequisition)         │
│  - Metadata Extension (Fiori annotations: @UI, @Search)      │
│  - Behavior Projection (exposes actions/determinations to UI)│
└───────────────────────▲───────────────────────────────────┘
┌───────────────────────┴───────────────────────────────────┐
│  Interface Layer                                              │
│  - Interface CDS View (e.g. ZI_PurchaseRequisition)           │
│  - Behavior Definition (Managed) + Behavior Implementation     │
│    - Validations, Determinations, Actions                      │
│  - Associations to Items, Approval History                      │
└───────────────────────▲───────────────────────────────────┘
┌───────────────────────┴───────────────────────────────────┐
│  Persistence Layer                                             │
│  - Underlying CDS table entities (or classic DDIC tables)      │
│  - ZPROC_REQ_H (Header), ZPROC_REQ_I (Items),                  │
│    ZPROC_APPR_HIST (Approval History)                          │
└─────────────────────────────────────────────────────────────┘
```

**Development Model Decision: Managed RAP Business Object**

We use a **Managed** Business Object (not Unmanaged) because:
- RAP framework handles CRUD, draft, and buffer/lock management automatically.
- Custom logic is added only where it deviates from standard (validations, determinations, actions) — less code, less risk, fully SAP-standard.
- Managed BOs are the recommended approach for new Clean Core development unless you're wrapping a legacy BAPI (which we are not).

**Root/Child structure:**
- **Root Entity:** Purchase Requisition (header)
- **Child Entity (composition):** Requisition Items
- **Child Entity (composition):** Approval History (append-only, system-managed)

---

## 4. Entity Relationship Diagram

```
┌─────────────────────────────┐
│  Purchase Requisition (Root) │
│  ─────────────────────────── │
│  PK  RequisitionUUID          │
│      RequisitionNumber        │
│      RequesterID              │
│      CostCenter               │
│      Status                   │
│      RequiredByDate            │
│      Justification             │
│      TotalValue                │
│      CreatedAt / CreatedBy      │
│      LastChangedAt / By          │
└───────────────┬───────────────┘
                │ 1
                │
        ┌───────┴────────┐
        │ composition (N) │
        │                 │
┌───────▼───────────┐ ┌───▼──────────────────────┐
│  Requisition Item   │ │  Approval History Entry   │
│  ─────────────────  │ │  ────────────────────────  │
│  PK  ItemUUID        │ │  PK  HistoryUUID            │
│  FK  RequisitionUUID  │ │  FK  RequisitionUUID          │
│      ItemNumber        │ │      ApproverID                │
│      Description        │ │      ApproverRole               │
│      Quantity             │ │      Action (Approve/Reject)     │
│      UnitPrice              │ │      Comments                      │
│      Amount (calc)            │ │      ActionTimestamp                │
└─────────────────────────────┘ └─────────────────────────────────┘
```

**Relationships:**
- Purchase Requisition (1) → Requisition Item (N) — composition, cascading delete only in Draft state.
- Purchase Requisition (1) → Approval History (N) — composition, append-only, never deleted (audit integrity).
- Purchase Requisition → Cost Center — association (reference to a standard/released Finance CDS entity, not a custom copy — Clean Core principle).

---

## 5. Sequence Diagram — Approval Flow

```
Employee        Fiori App        OData Service      RAP BO (Behavior)      Manager        Procurement Officer
   │                │                   │                    │                 │                    │
   │ Create Req      │                   │                    │                 │                    │
   ├───────────────►│                   │                    │                 │                    │
   │                │ POST (create)      │                    │                 │                    │
   │                ├─────────────────►│                    │                 │                    │
   │                │                   │ create()+validate() │                 │                    │
   │                │                   ├──────────────────►│                 │                    │
   │                │                   │◄──────────────────┤                 │                    │
   │                │  201 Created       │  Status = Draft     │                 │                    │
   │                │◄─────────────────┤                    │                 │                    │
   │ Submit          │                   │                    │                 │                    │
   ├───────────────►│                   │                    │                 │                    │
   │                │ Action: Submit      │                    │                 │                    │
   │                ├─────────────────►│                    │                 │                    │
   │                │                   │ determination:       │                 │                    │
   │                │                   │ setManagerReview()    │                 │                    │
   │                │                   ├──────────────────►│                 │                    │
   │                │                   │  Status = ManagerReview                 │                    │
   │                │                   │                    │  Notify/Worklist│                    │
   │                │                   │                    ├────────────────►│                    │
   │                │                   │                    │                 │ Approve/Reject       │
   │                │                   │                    │◄────────────────┤                    │
   │                │                   │ action: managerApprove()│             │                    │
   │                │                   ├──────────────────►│                 │                    │
   │                │                   │  Status = ProcurementReview          │                    │
   │                │                   │                    │                                 Approve/Reject
   │                │                   │                    ├────────────────────────────────►│
   │                │                   │                    │◄────────────────────────────────┤
   │                │                   │ action: procurementApprove()          │                    │
   │                │                   ├──────────────────►│                 │                    │
   │                │                   │  Status = ReadyForPO, History logged │                    │
   │ View Status     │                   │                    │                 │                    │
   ├───────────────►│  GET (read)        │                    │                 │                    │
   │                ├─────────────────►│                    │                 │                    │
   │                │◄─────────────────┤                    │                 │                    │
```

Every status transition happens via a RAP **Action** (never direct field update), and every action triggers a **Determination** that appends an Approval History record — this is enforced at the Behavior Definition level, so it cannot be bypassed even by direct OData calls.

---

## 6. Application Layers Summary

| Layer | Technology | Responsibility |
|---|---|---|
| **Presentation** | SAP Fiori Elements (List Report + Object Page) | Role-aware UI, no custom JS business logic |
| **API/Service** | OData V4 (Service Definition + Binding) | Exposes entities and actions to UI/external consumers |
| **Business Logic** | RAP Behavior Definition + Implementation (ABAP Cloud) | Validations, determinations, actions, authorization checks |
| **Data Model** | CDS Views (Interface → Projection) | Entity modeling, associations, calculated fields |
| **Persistence** | HANA Cloud (via CDS table entities) | Physical storage |
| **Security** | XSUAA + PFCG-style Business Roles (Clean Core: Business Catalogs) | RBAC across all layers |

---

## 7. Folder Structure (`src/`)

```
procurement-approval-platform/
├── docs/
│   └── Phase1_Business_Requirements.md
│   └── Phase2_Solution_Architecture.md
├── src/
│   ├── abap/                              # ABAP Cloud RAP project
│   │   ├── ddl/                           # CDS Data Definitions
│   │   │   ├── zi_purchasereq.ddls.asddls        # Interface View (root)
│   │   │   ├── zi_purchasereqitem.ddls.asddls    # Interface View (item)
│   │   │   ├── zi_approvalhistory.ddls.asddls    # Interface View (history)
│   │   │   ├── zc_purchasereq.ddls.asddls        # Projection View (root)
│   │   │   ├── zc_purchasereqitem.ddls.asddls    # Projection View (item)
│   │   │   └── zc_approvalhistory.ddls.asddls    # Projection View (history)
│   │   ├── metadata_extensions/
│   │   │   └── zc_purchasereq.mdext.asmdext      # Fiori UI annotations
│   │   ├── bdef/
│   │   │   ├── zi_purchasereq.bdef.asbdef        # Behavior Definition (managed)
│   │   │   └── zc_purchasereq.bdef.asbdef        # Behavior Projection
│   │   ├── bimpl/
│   │   │   └── zbp_i_purchasereq.clas.abap       # Behavior Implementation class
│   │   ├── srv/
│   │   │   ├── zui_purchasereq_o4.srvd.asdd      # Service Definition
│   │   │   └── zui_purchasereq_o4.srvb.assrvb    # Service Binding
│   │   └── auth/
│   │       └── zproc_authorization_objects.txt
│   └── fiori/
│       └── purchasereq-approval-app/              # Fiori Elements app project
│           ├── webapp/
│           ├── package.json
│           └── ui5.yaml
├── tests/
│   ├── unit/
│   └── integration/
├── images/
│   └── architecture-diagrams/
└── configuration/
    └── role-collections.md
```

---

## Next Steps
This becomes `docs/Phase2_Solution_Architecture.md`. Commit and push it the same way as Phase 1 (remember: **paste → Ctrl+S to save → verify with `wc -l` → then commit**).

Once confirmed, **Phase 3: Database Design** begins — full table definitions (fields, types, keys, indexes) for `ZPROC_REQ_H`, `ZPROC_REQ_I`, and `ZPROC_APPR_HIST`.