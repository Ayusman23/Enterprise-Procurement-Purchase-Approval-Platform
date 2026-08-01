# Combined Documentation

> This file consolidates all documents generated in this session: Project 1 (Enterprise Procurement & Purchase Approval Platform) Phase 12 docs, and Project 2 (AI-Powered Workforce Leave & Capacity Planning) Phase 1–2 docs generated so far.

---

# PART 1: Project 1 — Enterprise Procurement & Purchase Approval Platform (Phase 12 Docs)

# Architecture Diagram — Enterprise Procurement & Purchase Approval Platform

## 1. Purpose

This document consolidates the architecture defined across Phase 2 (Solution Architecture) and Phase 3 (Database Design) into a single, portfolio-facing reference. It is intended for reviewers who want to understand the system's shape in under two minutes, without reading the full phase-by-phase design set.

## 2. High-Level System Architecture

```mermaid
flowchart TB
    subgraph Client["Client Layer"]
        A[SAP Fiori Elements App - Web/Desktop]
        B[SAP Fiori Elements App - Mobile Responsive]
    end

    subgraph BTP["SAP Business Technology Platform"]
        subgraph Gateway["API / Service Layer"]
            C[OData V4 Service Binding]
        end

        subgraph RAP["ABAP Cloud / RAP Layer"]
            D[Behavior Definitions]
            E[Behavior Implementations]
            F[Determinations & Validations]
            G[Actions - Approve/Reject/Submit]
        end

        subgraph CDS["CDS View Layer"]
            H[Interface Views]
            I[Projection Views]
            J[Consumption Views]
        end

        subgraph DB["SAP HANA Database"]
            K[(Purchase Requisition Tables)]
            L[(Approval Workflow Tables)]
            M[(Employee/Role Tables)]
            N[(Audit Trail Tables)]
        end

        subgraph Auth["Authorization Layer"]
            O[PFCG Roles / Business Catalogs]
            P[Authorization Objects]
        end
    end

    A --> C
    B --> C
    C --> D
    D --> E
    E --> F
    F --> G
    G --> H
    H --> I
    I --> J
    J --> K
    J --> L
    J --> M
    J --> N
    C -.enforced by.-> O
    O --> P
    P -.checked in.-> E
```

## 3. Layered View

| Layer | Technology | Responsibility |
|---|---|---|
| Presentation | SAP Fiori Elements, SAPUI5 | List Report / Object Page rendering, filters, value helps |
| Service | OData V4 Service Definitions & Bindings | Entity exposure, CRUD + custom actions |
| Business Object | SAP RAP (Behavior Definitions/Implementations) | Validations, determinations, approval actions, draft handling |
| Data Model | CDS Views (Interface → Projection → Consumption) | Clean Core-compliant data modeling, associations |
| Persistence | SAP HANA | Transactional tables for requisitions, approvals, audit |
| Security | RBAC via PFCG roles & authorization objects | Role-based access enforcement per transaction |
| Platform | SAP BTP, ABAP Environment (Steampunk) | Hosting, transport management, Cloud Foundry runtime |

## 4. Entity Relationship Overview

```mermaid
erDiagram
    EMPLOYEE ||--o{ PURCHASE_REQUISITION : creates
    PURCHASE_REQUISITION ||--o{ REQUISITION_ITEM : contains
    PURCHASE_REQUISITION ||--o{ APPROVAL_STEP : "routed through"
    MANAGER ||--o{ APPROVAL_STEP : approves
    PROCUREMENT_OFFICER ||--o{ APPROVAL_STEP : approves
    PURCHASE_REQUISITION ||--o{ AUDIT_LOG : generates
    PURCHASE_REQUISITION ||--o| PURCHASE_ORDER : "converts to"
```

## 5. Business Workflow Sequence

```mermaid
sequenceDiagram
    participant E as Employee
    participant App as Fiori App
    participant Svc as OData Service
    participant BO as RAP Business Object
    participant Mgr as Manager
    participant Proc as Procurement Officer

    E->>App: Create Purchase Requisition
    App->>Svc: POST Requisition (draft)
    Svc->>BO: Trigger Validations
    BO-->>Svc: Draft Saved
    E->>App: Submit for Approval
    App->>Svc: Action - Submit
    Svc->>BO: Determination - Route to Manager
    BO-->>Mgr: Notification / Worklist Item
    Mgr->>App: Approve / Reject
    App->>Svc: Action - Manager Decision
    Svc->>BO: Update Status, Log Audit
    BO-->>Proc: Route to Procurement Officer
    Proc->>App: Final Approval
    App->>Svc: Action - Final Approve
    Svc->>BO: Status = Approved, Generate PO Reference
```

## 6. Deployment Topology

```mermaid
flowchart LR
    Dev[BAS Dev Space] -->|Git push| Repo[GitHub Repository]
    Repo -->|Transport| ABAPEnv[ABAP Environment - Steampunk]
    ABAPEnv --> CF[Cloud Foundry Org/Space]
    CF --> HANA[(SAP HANA Cloud)]
    Fiori[Fiori Launchpad] --> ABAPEnv
```

## 7. Notes

- All diagrams render natively on GitHub via Mermaid — no external tooling required.
- This document is a **summary view**. For full annotation-level detail (CDS annotations, behavior definition syntax, authorization object field values), see `Phase4_CDS Views.md` through `Phase9_Authorization.md`.

---

# Business Workflow — Enterprise Procurement & Purchase Approval Platform

## 1. Overview

This document describes the end-to-end business process the platform automates, independent of technical implementation. It is written for a business audience (functional consultants, process owners, reviewers) rather than developers.

## 2. Process Narrative

An **Employee** identifies a need to purchase goods or services and creates a **Purchase Requisition** in the system, specifying items, quantities, cost center, and business justification. The requisition starts in **Draft** status, allowing the employee to revise it before submission.

Once submitted, the system runs **business validations** — checking budget availability, mandatory fields, and cost center authorization — before the requisition can move forward. If validation fails, the requisition is returned to the employee with specific error messages.

A validated requisition is routed to the employee's **Manager** for review. The manager can approve, reject, or request changes. Rejections return the requisition to Draft with the manager's comments attached to the audit trail.

Manager-approved requisitions above defined thresholds are routed to a **Procurement Officer**, who evaluates vendor fit, pricing reasonableness, and compliance with procurement policy. The procurement officer's approval finalizes the requisition and triggers conversion into a **Purchase Order** reference.

Every status transition, approval decision, and field change is recorded in an **Audit Trail**, satisfying enterprise compliance requirements for traceability.

## 3. Process Flow

```mermaid
stateDiagram-v2
    [*] --> Draft
    Draft --> Submitted: Employee submits
    Submitted --> Draft: Validation fails
    Submitted --> PendingManagerApproval: Validation passes
    PendingManagerApproval --> Draft: Manager rejects
    PendingManagerApproval --> PendingProcurementApproval: Manager approves
    PendingProcurementApproval --> Draft: Procurement rejects
    PendingProcurementApproval --> Approved: Procurement approves
    Approved --> POGenerated: PO reference created
    POGenerated --> [*]
```

## 4. Roles and Responsibilities

| Role | Responsibilities | System Actions |
|---|---|---|
| Employee | Raise requisitions, respond to rejections | Create, Edit (Draft), Submit, View Status |
| Manager | First-level business approval | Approve, Reject, View Team Requisitions |
| Procurement Officer | Vendor/policy-level approval, PO conversion | Approve, Reject, Generate PO Reference, View All |
| Administrator | System configuration, role assignment | Manage Authorization, View Audit Trail |

## 5. Business Rules

1. A requisition cannot be submitted without at least one line item.
2. Requisitions exceeding the configured threshold require Procurement Officer approval in addition to Manager approval; below-threshold requisitions may auto-route to PO generation after Manager approval (configurable).
3. Rejected requisitions retain full history — nothing is deleted, only status-transitioned.
4. Only the original requester or an Administrator may edit a Draft requisition.
5. All monetary values are validated against the assigned cost center's remaining budget at submission time.

## 6. Exception Handling

- **Budget exceeded**: Submission blocked with a clear error message; employee must revise quantities/items or request a budget override (Administrator-only action).
- **Missing approver**: If no Manager is assigned to the employee's org unit, the requisition is routed to a fallback approval queue for Administrator triage.
- **Timeout/stale approvals**: Requisitions pending approval beyond a configurable SLA appear in a dashboard "Aging Requests" view for escalation (reporting feature, not enforced workflow logic).

## 7. Reporting & Visibility

- **Employee**: sees only their own requisitions and status.
- **Manager**: sees requisitions from their direct reports, plus their own.
- **Procurement Officer**: sees all requisitions that have passed manager approval, plus organization-wide dashboards.
- **Administrator**: full visibility, including audit trail and rejected/cancelled requisitions.

---

# Deployment Guide — Enterprise Procurement & Purchase Approval Platform

## 1. Purpose

This is the polished, portfolio-facing deployment guide. It summarizes and reorganizes the deployment steps from `Phase 11_Deployment.md` into a task-oriented checklist a reader can follow without cross-referencing other phase docs.

## 2. Prerequisites

- SAP BTP Trial or Enterprise account with entitlement for:
  - ABAP Environment (Steampunk)
  - SAP Business Application Studio
  - Cloud Foundry runtime
- Cloud Foundry CLI installed locally (`cf --version` to verify)
- Git installed locally, GitHub account with repo access
- SAP Business Application Studio dev space of type **Full-Stack ABAP Cloud Application**

## 3. Environment Setup

1. **Provision ABAP Environment instance**
   - BTP Cockpit → your subaccount → Instances and Subscriptions → Create → ABAP Environment
   - Note the generated system ID and service key

2. **Retrieve service key**
   - BTP Cockpit → Service Instance → Create Service Key
   - Save the JSON — it contains `url`, `uaa.clientid`, `uaa.clientsecret`, `uaa.url`

3. **Create/verify BTP Destination** (required for BAS wizard connectivity)
   - Connectivity → Destinations → New Destination
   - URL = service key `url`
   - Authentication = `OAuth2ClientCredentials`
   - Client ID / Secret / Token Service URL = from service key `uaa` block

4. **Set up Cloud Foundry target**
   ```
   cf login -a <API_ENDPOINT>
   cf target -o <ORG> -s <SPACE>
   cf services
   ```

## 4. Project & Transport Setup

1. In BAS, open **New Project from Template → Full-Stack ABAP Cloud Project**
2. Select the system from the destination-backed dropdown
3. Create package `ZPROC_PROCUREMENT` (or environment-appropriate namespace)
4. Create/assign a transport request for the package

## 5. Activation Sequence

Deploy and activate in this order — later objects depend on earlier ones:

1. Database Tables (Phase 3 design)
2. CDS Interface Views → Projection Views → Consumption Views (Phase 4)
3. Behavior Definitions (Phase 5)
4. Behavior Implementation classes (Phase 6)
5. Service Definition → Service Binding, publish as OData V4 (Phase 7)
6. Fiori Elements app generation from the published service (Phase 8)
7. Authorization objects and PFCG role assignment (Phase 9)

## 6. Verification Checklist

- [ ] All CDS views activate without syntax errors
- [ ] Behavior Definition compiles; draft handling enabled where specified
- [ ] Service binding shows entities in the **Service Binding preview** (Fiori Elements preview renders)
- [ ] Test user can log in and see the List Report filtered by their role
- [ ] Submit → Approve → Approve flow completes end-to-end for a test requisition
- [ ] Audit trail entries are created for each transition
- [ ] Unauthorized role is correctly blocked from restricted actions (Phase 9 test cases)

## 7. Troubleshooting

| Symptom | Likely Cause | Fix |
|---|---|---|
| System dropdown empty in project wizard | No BTP Destination configured for the ABAP instance | Create destination per Section 3.3, refresh CF Targets panel |
| CDS view activation fails | Underlying table not yet activated | Activate tables first, then re-activate views bottom-up |
| Service binding shows no entities | Service Definition doesn't expose the projection view | Check `@UI` and service definition `expose` statements |
| Fiori app shows blank list | Authorization object missing for test user's role | Assign business catalog / role via PFCG-equivalent BTP role collection |

## 8. Rollback / Redeployment

- All changes are transport-based; failed activations can be reverted by releasing an empty/corrective transport.
- Recreate the BAS dev space if the wizard remains unresponsive after destination and CF Target fixes — trial dev spaces occasionally require a clean recreation after long idle periods.

---

# API Documentation — Enterprise Procurement & Purchase Approval Platform

## 1. Overview

The platform exposes its business logic exclusively via **OData V4** services generated from the RAP Business Object layer. There is no separate REST API — the OData service *is* the API, consistent with SAP Clean Core and BTP ABAP Environment standards.

- **Protocol**: OData V4
- **Service Type**: Fully managed RAP-based, draft-enabled
- **Auth**: OAuth2 / SAML (via BTP destination or Fiori Launchpad session)

## 2. Service Root

```
/sap/opu/odata4/sap/zprocurement_o4/srvd/sap/zsd_procurement/0001/
```
*(Exact path depends on the activated Service Binding name — see Phase 7 doc for the generated binding.)*

## 3. Entities

### 3.1 PurchaseRequisition

| Field | Type | Description |
|---|---|---|
| RequisitionID | UUID | Primary key |
| EmployeeID | String | Requester |
| CostCenter | String | Budget allocation reference |
| Status | String (enum) | Draft, Submitted, PendingManagerApproval, PendingProcurementApproval, Approved, Rejected |
| TotalAmount | Decimal | Calculated from line items |
| CreatedAt / ChangedAt | Timestamp | Audit fields |

**Associations**: `_Items` (to RequisitionItem), `_ApprovalSteps` (to ApprovalStep)

### 3.2 RequisitionItem

| Field | Type | Description |
|---|---|---|
| ItemID | UUID | Primary key |
| RequisitionID | UUID | Foreign key |
| MaterialDescription | String | What is being purchased |
| Quantity | Decimal | |
| UnitPrice | Decimal | |
| LineAmount | Decimal | Quantity × UnitPrice |

### 3.3 ApprovalStep

| Field | Type | Description |
|---|---|---|
| StepID | UUID | Primary key |
| RequisitionID | UUID | Foreign key |
| ApproverRole | String | Manager / ProcurementOfficer |
| Decision | String | Pending / Approved / Rejected |
| Comments | String | Optional approver note |
| DecidedAt | Timestamp | |

## 4. Standard OData Operations

| Operation | HTTP Verb | Example |
|---|---|---|
| Read list | GET | `.../PurchaseRequisition?$filter=Status eq 'Submitted'` |
| Read single | GET | `.../PurchaseRequisition(<guid>)` |
| Create draft | POST | `.../PurchaseRequisition` |
| Update draft | PATCH | `.../PurchaseRequisition(<guid>)` |
| Expand items | GET | `.../PurchaseRequisition(<guid>)?$expand=_Items` |

## 5. Custom Actions (RAP Behavior Actions)

| Action | Bound To | Description |
|---|---|---|
| `Submit` | PurchaseRequisition | Moves Draft → Submitted, triggers validations |
| `ApproveAsManager` | PurchaseRequisition | Manager decision; requires Manager authorization |
| `RejectAsManager` | PurchaseRequisition | Returns to Draft with comment |
| `ApproveAsProcurement` | PurchaseRequisition | Final approval; requires Procurement Officer authorization |
| `RejectAsProcurement` | PurchaseRequisition | Returns to Draft with comment |

Example invocation:
```
POST /PurchaseRequisition(<guid>)/com.sap.zprocurement.Submit
```

## 6. Error Handling

Standard OData V4 error envelope is returned for all failures:

```json
{
  "error": {
    "code": "VALIDATION_FAILED",
    "message": "Cost center budget exceeded for line item 2",
    "target": "Items(2)/UnitPrice"
  }
}
```

Validation and determination logic (Phase 5/6) determines the specific error codes and messages returned.

## 7. Authorization Notes

Every entity and action is protected by the authorization objects defined in Phase 9. A `403 Forbidden` (or OData equivalent `no-permission` error) is returned when a user attempts an action outside their role's scope — e.g., an Employee calling `ApproveAsManager`.

## 8. Testing the API

Use the **Service Binding preview** in BAS, or an external client (Postman/VS Code REST client) against the deployed system URL with a valid OAuth2 token obtained via the BTP destination's token service.

---

# User Guide — Enterprise Procurement & Purchase Approval Platform

## 1. Who This Guide Is For

End users of the Fiori application: Employees, Managers, and Procurement Officers. Administrators should also refer to the Technical Documentation for configuration tasks.

## 2. Logging In

1. Open the SAP Fiori Launchpad URL provided by your administrator.
2. Authenticate with your corporate SSO credentials.
3. Locate the **Purchase Requisition Management** tile on your launchpad home page.

## 3. Employee Workflow

### 3.1 Creating a Requisition
1. Open the app → click **Create**.
2. Fill in Cost Center, Business Justification, and add one or more line items (Material Description, Quantity, Unit Price).
3. The system auto-calculates the Total Amount as you enter items.
4. Click **Save** to keep it as a Draft, or **Submit** to send it for approval.

### 3.2 Tracking Status
- The **List Report** shows all your requisitions with a status column: Draft, Submitted, Pending Manager Approval, Pending Procurement Approval, Approved, Rejected.
- Click any row to open the **Object Page** for full detail, including approval history.

### 3.3 Handling a Rejection
- Rejected requisitions return to Draft status with the approver's comment visible on the Object Page under **Approval History**.
- Edit the flagged fields and resubmit.

## 4. Manager Workflow

### 4.1 Reviewing Requests
1. Open the **My Approvals** filter on the List Report (pre-filtered to your pending items).
2. Click a requisition to review line items and justification.
3. Click **Approve** or **Reject**. Rejections require a comment.

### 4.2 Team Visibility
- The **Team Dashboard** tile shows aggregate spend and pending approval counts for your direct reports.

## 5. Procurement Officer Workflow

### 5.1 Final Approval
1. Requisitions appear in your queue only after Manager approval.
2. Review vendor/price reasonableness and policy compliance.
3. **Approve** to finalize and generate a Purchase Order reference, or **Reject** to send back.

### 5.2 Organization-Wide Reporting
- Use the **Reporting** dashboard to view spend by cost center, department, and status across the organization.

## 6. Common Actions Reference

| I want to... | Where |
|---|---|
| Create a new requisition | List Report → Create |
| See only my pending approvals | List Report → Filter: My Approvals |
| Check why my requisition was rejected | Object Page → Approval History |
| Search for a requisition | List Report → Search bar (by ID, cost center, or requester) |
| See audit history | Object Page → Audit Trail section |

## 7. Troubleshooting for End Users

| Problem | What to do |
|---|---|
| I can't see the Approve button | You may not have the Manager/Procurement role assigned — contact your Administrator |
| Submit button is greyed out | Ensure at least one line item exists and all mandatory fields are filled |
| My requisition disappeared from my list | Check filters — it may have moved to Approved/Rejected status |

## 8. Support

For access issues, contact your system Administrator. For process questions (e.g., approval thresholds, budget rules), contact your Procurement department.

---

# Technical Documentation — Enterprise Procurement & Purchase Approval Platform

## 1. Purpose

This is the consolidated technical reference for developers and administrators maintaining the platform. It indexes and summarizes the detailed phase docs rather than duplicating them.

## 2. Repository Structure

```
Enterprise-Procurement-Purchase-Approval-Platform/
├── docs/
│   ├── Phase1_Business_Requirements.md
│   ├── Phase2_Solution_Architecture.md
│   ├── Phase3_Database_Design.md
│   ├── Phase4_CDS Views.md
│   ├── Phase5_ Behavior Definitions.md
│   ├── Phase6_Behavior Implementation.md
│   ├── Phase7_Service Layer.md
│   ├── Phase8_SAP Fiori Elements.md
│   ├── Phase9_Authorization.md
│   ├── Phase10_Testing.md
│   ├── Phase11_Deployment.md
│   ├── Phase12_Architecture_Diagram.md
│   ├── Phase12_Business_Workflow.md
│   ├── Phase12_Deployment_Guide.md
│   ├── Phase12_API_Documentation.md
│   ├── Phase12_User_Guide.md
│   └── Phase12_Technical_Documentation.md   (this file)
├── src/            (ABAP Cloud objects — populated during activation)
├── tests/          (Unit/integration test classes)
├── images/         (Screenshots, exported diagrams)
├── configuration/  (Role collections, destination templates)
└── README.md
```

## 3. Object Naming Conventions

| Object Type | Prefix/Pattern | Example |
|---|---|---|
| Package | Z<DOMAIN> | ZPROC_PROCUREMENT |
| Database Table | ZPROC_<ENTITY> | ZPROC_REQUISITION |
| CDS Interface View | ZI_<ENTITY> | ZI_PURCHASEREQUISITION |
| CDS Projection View | ZC_<ENTITY> | ZC_PURCHASEREQUISITION |
| Behavior Definition | Same name as root CDS projection | ZC_PURCHASEREQUISITION |
| Service Definition | ZSD_<DOMAIN> | ZSD_PROCUREMENT |
| Service Binding | ZUI_<DOMAIN>_O4 | ZUI_PROCUREMENT_O4 |
| Authorization Object | Z_<DOMAIN> | Z_PROC_REQ |

## 4. Technology Decisions & Rationale

| Decision | Rationale |
|---|---|
| RAP Managed Business Objects (not Unmanaged) | Faster development, framework-handled persistence, aligns with Clean Core |
| Draft handling enabled | Employees need to save incomplete requisitions before submission |
| OData V4 (not V2) | Current SAP standard, required for BTP ABAP Environment services |
| Three-tier CDS view pattern (Interface → Projection → Consumption) | Separates reusable data model from UI-specific annotations, per SAP CDS best practice |
| Role-based authorization at Behavior Definition level | Enforces security at the business object layer, not just UI layer |

## 5. Environment Details

- **ABAP Environment**: Steampunk (SAP BTP ABAP Environment)
- **Runtime**: Cloud Foundry
- **IDE**: SAP Business Application Studio, dev space type Full-Stack ABAP Cloud Application
- **Database**: SAP HANA Cloud (managed by the ABAP Environment instance)

## 6. Known Limitations (Current State)

- Design is complete through Phase 11; **objects have not yet been activated** in a live ABAP Environment system — expect syntax corrections during first activation pass.
- No integration with an external ERP for actual Purchase Order posting; PO reference is a local field, not a live S/4HANA MM document.
- AI/ML-based approval recommendations are out of scope for this project (see the separate Workforce Leave & Capacity Planning project for that pattern).

## 7. Extension Points

- Threshold-based routing (Section 5, Business Workflow doc) is designed to be table-driven via a configuration table, not hardcoded, so approval limits can change without code changes.
- Authorization objects are structured to allow additional roles (e.g., Finance Auditor, read-only) without redesigning the Behavior Definition.

## 8. Related Documents

- Functional detail: `Phase1_Business_Requirements.md`
- Data model detail: `Phase3_Database_Design.md`, `Phase4_CDS Views.md`
- Security detail: `Phase9_Authorization.md`
- Test coverage: `Phase10_Testing.md`

---

# PART 2: Project 2 — AI-Powered Workforce Leave & Capacity Planning (Phases Generated So Far)

# Phase 1 — Business Requirements Document
## AI-Powered Workforce Leave & Capacity Planning

## 1. Executive Summary

This application enables employees to submit leave requests, managers to approve them through a structured workflow, HR administrators to monitor workforce availability, and SAP Generative AI to assist with capacity planning and approval decision support. It is built on SAP RAP, SAP Fiori Elements, and SAP BTP, following SAP Clean Core principles.

## 2. Business Problem

Organizations frequently approve leave requests without visibility into team capacity impact — leading to understaffing, missed deadlines, and reactive scrambling. HR administrators lack a single view of departmental availability, and managers make approval decisions based on incomplete information. This project addresses that gap by combining structured workflow with AI-assisted capacity insight.

## 3. Actors

| Actor | Description |
|---|---|
| Employee | Submits leave requests, views balance and status |
| Manager | Reviews requests with AI-generated capacity context, approves/rejects |
| HR Administrator | Monitors organization-wide availability, configures leave policies |
| System Administrator | Manages roles, AI service configuration, system health |

## 4. Functional Requirements

1. Employees can submit leave requests specifying type, date range, and reason.
2. System validates requests against leave balance and policy (e.g., blackout periods).
3. Manager reviews requests alongside an AI-generated capacity/conflict summary for the affected team and dates.
4. System detects scheduling conflicts (multiple team members out simultaneously) and flags them before approval.
5. HR Administrator can view department-level availability dashboards and historical leave trends.
6. AI layer generates natural-language summaries of capacity impact per request.
7. All decisions are logged in an audit trail.
8. Leave calendar updates automatically upon approval.

## 5. Non-Functional Requirements

| Category | Requirement |
|---|---|
| Performance | List Report loads within 2 seconds for up to 500 concurrent leave records |
| Availability | 99.5% uptime during business hours (BTP SLA-dependent) |
| Security | Role-based access; AI service calls must not expose PII beyond what's necessary for the prompt |
| Modularity | AI layer must be swappable with a mock service if SAP Generative AI Hub is unavailable |
| Auditability | Every status transition and AI recommendation must be logged, including whether AI input was overridden by a human decision |
| Compliance | Leave data retention and access must follow standard HR data privacy practice |

## 6. User Stories

- As an **Employee**, I want to submit a leave request and see my remaining balance, so I can plan accurately.
- As a **Manager**, I want to see if approving a request creates a team coverage gap, so I can make an informed decision.
- As a **Manager**, I want an AI-generated plain-language summary of capacity impact, so I don't have to manually cross-reference the team calendar.
- As an **HR Administrator**, I want a department-wide dashboard, so I can spot systemic staffing risk before it becomes a problem.
- As a **System Administrator**, I want the AI layer to fail gracefully to a mock/manual mode, so the core workflow never blocks on AI availability.

## 7. Business Rules

1. Leave requests cannot overlap with an already-approved request from the same employee.
2. Leave balance cannot go negative unless explicitly overridden by HR Administrator.
3. AI recommendations are advisory only — a manager's decision always overrides the AI suggestion, and the override is logged.
4. Blackout periods (e.g., fiscal year-end) configured by HR block standard submission unless HR Administrator grants an exception.

## 8. Business Workflow (Summary)

Employee submits → Business validation → Manager review (with AI capacity analysis) → Manager decision → HR confirmation (for policy-flagged cases) → Leave calendar updated.

## 9. Acceptance Criteria

- [ ] Employee can submit, edit (while pending), and cancel a leave request.
- [ ] Manager sees an AI-generated capacity summary alongside every pending request.
- [ ] System correctly flags overlapping team leave as a conflict.
- [ ] HR dashboard reflects real-time department availability.
- [ ] AI layer can be disabled/mocked without breaking the approval workflow.
- [ ] All approvals, rejections, and AI recommendation overrides are visible in the audit trail.

## 10. Out of Scope (Phase 1)

- Payroll integration
- Public holiday calendar sync (assumed pre-configured)
- Predictive long-term workforce forecasting (candidate for future enhancement)

---

# Phase 2 — Solution Architecture
## AI-Powered Workforce Leave & Capacity Planning

## 1. Enterprise Architecture Overview

The solution follows a layered Clean Core architecture on SAP BTP: Fiori Elements UI → OData V4 service → RAP business objects → CDS data model → HANA persistence, with a parallel **AI Service Layer** that the RAP behavior implementation calls out to for capacity analysis and recommendation generation.

```mermaid
flowchart TB
    subgraph UI["Fiori Elements"]
        A[Employee App]
        B[Manager Dashboard]
        C[HR Dashboard]
    end

    subgraph SVC["Service Layer"]
        D[OData V4 Service Binding]
    end

    subgraph RAP["RAP Business Object Layer"]
        E[Behavior Definition - LeaveRequest]
        F[Determinations]
        G[Validations]
        H[Action: RequestCapacityAnalysis]
    end

    subgraph AI["AI Service Layer"]
        I[AI Integration Class]
        J[SAP Generative AI Hub Client]
        K[Mock AI Service - fallback]
    end

    subgraph CDS["CDS Views"]
        L[Interface Views]
        M[Projection Views]
    end

    subgraph DB["SAP HANA"]
        N[(Leave Request Table)]
        O[(Leave Balance Table)]
        P[(Capacity/Team Table)]
    end

    A --> D
    B --> D
    C --> D
    D --> E
    E --> F
    F --> G
    E --> H
    H --> I
    I -->|available| J
    I -->|fallback| K
    E --> L
    L --> M
    M --> N
    M --> O
    M --> P
```

## 2. SAP BTP Architecture

| Component | Service |
|---|---|
| Application runtime | ABAP Environment (Steampunk) |
| AI capability | SAP Generative AI Hub (via BTP subscription); modular fallback to mock service |
| UI hosting | SAP Fiori Launchpad |
| Identity | SAP BTP Identity Authentication (or corporate SSO passthrough) |
| Connectivity | BTP Destination service (for AI Hub endpoint) |

## 3. AI Architecture Pattern

The AI layer is isolated behind an **AI Integration Class** so the RAP behavior implementation never calls the AI Hub directly. This satisfies the requirement that the AI layer be modular and replaceable:

```mermaid
flowchart LR
    BO[RAP Behavior: RequestCapacityAnalysis Action] --> IFACE[ZIF_AI_CAPACITY_SERVICE Interface]
    IFACE --> IMPL1[ZCL_AI_GENAI_HUB_CLIENT]
    IFACE --> IMPL2[ZCL_AI_MOCK_SERVICE]
```

- `ZIF_AI_CAPACITY_SERVICE` defines the contract: input (team roster, date range, existing approved leave), output (conflict flag, natural-language summary, recommendation).
- Switching implementations is a configuration change, not a code change — supports environments without live AI Hub access.

## 4. RAP Architecture

- **Managed Business Object**: LeaveRequest, draft-enabled.
- **Composition**: LeaveRequest → LeaveApprovalStep (1:N)
- **Actions**: `Submit`, `Approve`, `Reject`, `RequestCapacityAnalysis` (non-standard action invoking the AI layer before the manager decision).
- **Determination**: `CalculateLeaveDuration` (on save), `TriggerCapacityAnalysis` (on submit).
- **Validation**: `CheckBalanceSufficient`, `CheckNoOverlap`, `CheckBlackoutPeriod`.

## 5. Application Layers

| Layer | Objects |
|---|---|
| UI | Fiori Elements List Report/Object Page × 3 apps (Employee, Manager, HR) |
| Service | 1 Service Definition, 1 Service Binding (OData V4) |
| Business Logic | 1 root Behavior Definition + Implementation, 1 child (Approval Step) |
| AI Integration | 1 interface, 2 implementing classes |
| Data Model | 3 Interface CDS views, 3 Projection views, metadata extensions |
| Persistence | 3 core tables + 1 audit table |

## 6. Database Design Preview

See Phase 3 for full detail. Core entities: `LeaveRequest`, `LeaveBalance`, `Department/TeamCapacity`, `AuditLog`.

## 7. Entity Relationship Diagram

```mermaid
erDiagram
    EMPLOYEE ||--o{ LEAVE_REQUEST : submits
    EMPLOYEE ||--|| LEAVE_BALANCE : has
    LEAVE_REQUEST ||--o{ APPROVAL_STEP : "routed through"
    LEAVE_REQUEST ||--o| AI_RECOMMENDATION : "analyzed by"
    DEPARTMENT ||--o{ EMPLOYEE : contains
    DEPARTMENT ||--|| CAPACITY_SNAPSHOT : tracked_by
```

## 8. Sequence Diagram — AI-Assisted Approval

```mermaid
sequenceDiagram
    participant E as Employee
    participant Svc as OData Service
    participant BO as RAP Business Object
    participant AI as AI Service Layer
    participant M as Manager

    E->>Svc: Submit Leave Request
    Svc->>BO: Determination: TriggerCapacityAnalysis
    BO->>AI: RequestCapacityAnalysis(team, dates)
    AI-->>BO: Conflict flag + NL summary
    BO-->>M: Worklist item with AI summary attached
    M->>Svc: Approve/Reject (with optional override note)
    Svc->>BO: Log decision + AI-agreement flag
```

## 9. Folder Structure

```
AI-Powered-Workforce-Leave-Capacity-Planning/
├── docs/
├── src/
│   ├── ddl/            (CDS)
│   ├── bdef/            (Behavior Definitions)
│   ├── classes/          (Behavior Implementation, AI Integration)
│   └── services/
├── tests/
├── images/
└── configuration/
```

## 10. Architectural Decisions

| Decision | Reason |
|---|---|
| AI called via action, not synchronous determination | Determinations must be fast/deterministic; AI calls can be slow — using an explicit action keeps UX responsive with a loading state |
| Interface-based AI abstraction | Satisfies "modular, replaceable with mock" requirement without conditional logic scattered across the codebase |
| AI recommendation stored, not just displayed | Enables audit trail entry showing whether the manager agreed with or overrode the AI |

---
