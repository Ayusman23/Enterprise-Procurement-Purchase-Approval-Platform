# Phase 8 — SAP Fiori Elements

## 1. App Generation (BAS Fiori Application Generator)

In BAS terminal / Fiori generator wizard:
```
Template      : List Report Page (Fiori Elements, OData V4)
Data source   : Connect to a service (OData V4) → local ABAP Cloud service
Service       : ZUI_PURCHASEREQ_O4
Main entity   : PurchaseReq
Navigation    : Add Object Page for PurchaseReq → _Item and _ApprovalHistory as sub-sections
Module name   : purchasereq-approval-app
```

This scaffolds `src/fiori/purchasereq-approval-app/` per the Phase 2 folder structure.

## 2. `webapp/manifest.json` — key excerpts

```json
{
  "sap.app": {
    "id": "purchasereq.approval.app",
    "type": "application",
    "dataSources": {
      "mainService": {
        "uri": "/sap/opu/odata4/sap/zui_purchasereq_o4/srvd/sap/zui_purchasereq_o4/0001/",
        "type": "OData",
        "settings": { "odataVersion": "4.0" }
      }
    }
  },
  "sap.ui5": {
    "routing": {
      "routes": [
        {
          "pattern": ":?query:",
          "name": "PurchaseReqList",
          "target": "PurchaseReqList"
        },
        {
          "pattern": "PurchaseReq({key}):?query:",
          "name": "PurchaseReqObjectPage",
          "target": "PurchaseReqObjectPage"
        }
      ],
      "targets": {
        "PurchaseReqList": {
          "type": "Component",
          "id": "PurchaseReqList",
          "name": "sap.fe.templates.ListReport",
          "options": {
            "settings": {
              "entitySet": "PurchaseReq",
              "variantManagement": "Page",
              "navigation": {
                "PurchaseReq": { "detail": { "route": "PurchaseReqObjectPage" } }
              }
            }
          }
        },
        "PurchaseReqObjectPage": {
          "type": "Component",
          "id": "PurchaseReqObjectPage",
          "name": "sap.fe.templates.ObjectPage",
          "options": {
            "settings": { "entitySet": "PurchaseReq" }
          }
        }
      }
    }
  }
}
```

## 3. Object Page — Action Buttons Configuration

`webapp/annotations/annotations.xml` (local UI annotations layered on top of the backend's CDS annotations)

```xml
<Annotations Target="ZC_PurchaseReq.PurchaseReq">
  <Annotation Term="UI.Identification">
    <Collection>
      <Record Type="UI.DataFieldForAction">
        <PropertyValue Property="Action" String="ZUI_PURCHASEREQ_O4.submit"/>
        <PropertyValue Property="Label" String="Submit"/>
      </Record>
      <Record Type="UI.DataFieldForAction">
        <PropertyValue Property="Action" String="ZUI_PURCHASEREQ_O4.managerApprove"/>
        <PropertyValue Property="Label" String="Approve (Manager)"/>
      </Record>
      <Record Type="UI.DataFieldForAction">
        <PropertyValue Property="Action" String="ZUI_PURCHASEREQ_O4.managerReject"/>
        <PropertyValue Property="Label" String="Reject (Manager)"/>
      </Record>
      <Record Type="UI.DataFieldForAction">
        <PropertyValue Property="Action" String="ZUI_PURCHASEREQ_O4.procurementApprove"/>
        <PropertyValue Property="Label" String="Approve (Procurement)"/>
      </Record>
      <Record Type="UI.DataFieldForAction">
        <PropertyValue Property="Action" String="ZUI_PURCHASEREQ_O4.procurementReject"/>
        <PropertyValue Property="Label" String="Reject (Procurement)"/>
      </Record>
      <Record Type="UI.DataFieldForAction">
        <PropertyValue Property="Action" String="ZUI_PURCHASEREQ_O4.resubmit"/>
        <PropertyValue Property="Label" String="Resubmit"/>
      </Record>
    </Collection>
  </Annotation>
</Annotations>
```

**Note:** action buttons will only render/enable per-user based on OData `@Core.OperationAvailable` derived from the Behavior Definition's authorization checks (Phase 6/9) — a Manager will not see "Approve (Procurement)" as clickable, and an Employee sees none of the approval actions at all. This is enforced by the backend, the UI just reflects it.

## 4. List Report — Filters & Value Helps

Already largely driven by the CDS metadata extension from Phase 4 (`@UI.selectionField` on Status, RequesterId, CostCenter). Additional local tuning:

```xml
<Annotations Target="ZC_PurchaseReq.PurchaseReq">
  <Annotation Term="UI.SelectionFields">
    <Collection>
      <PropertyPath>Status</PropertyPath>
      <PropertyPath>RequesterId</PropertyPath>
      <PropertyPath>CostCenter</PropertyPath>
      <PropertyPath>RequiredByDate</PropertyPath>
    </Collection>
  </Annotation>
</Annotations>
```

Value helps for `CostCenter` and `RequesterId` come automatically from the `@Consumption.valueHelpDefinition` annotations already set in Phase 4's CDS — no additional Fiori-side config required (Clean Core principle: value help logic lives once, at the data model layer).

## 5. Responsive Layout

SAP Fiori Elements List Report + Object Page templates are **responsive by default** (desktop: two-column split; tablet: single column with back navigation; mobile: full-screen stacked). No custom CSS/media queries needed — this satisfies NFR-06 out of the box, which is one of the practical benefits of using Fiori Elements over freestyle SAPUI5 for a CRUD-heavy business app like this.

## 6. Dashboard (custom Fiori app, not Elements-generated)

The Dashboard (FR-13) needs role-specific KPIs that don't map cleanly to a List Report template, so it's built as a small **freestyle SAPUI5 app** consuming the same OData service via `$apply` aggregation queries, e.g.:

```http
GET /PurchaseReq?$apply=filter(Status eq 'MGRV')/aggregate($count as PendingCount)
```

This lives at `src/fiori/purchasereq-dashboard-app/` — kept as a separate small app rather than bloating the List Report app, per single-responsibility.

## 7. Deployment prep

```bash
cd src/fiori/purchasereq-approval-app
npm install
npm run build
```
Produces `dist/` — deployed to the HTML5 Application Repository in Phase 11.

---

## Next Steps
Save as `docs/Phase8_Fiori_Elements.md`. **Phase 9 (Authorization)** defines the actual RBAC objects, business catalogs, and roles that make the action-button visibility and instance authorization checks above actually work.