# Phase 11 — Deployment

## 1. Prerequisites Checklist

- [ ] ABAP Environment (Steampunk) instance provisioned in your BTP subaccount
- [ ] HTML5 Application Repository service instance created
- [ ] XSUAA service instance created, `xs-security.json` from Phase 9 deployed
- [ ] Destination pointing from the Fiori app to the ABAP Environment
- [ ] Role Collections created and assigned to test/pilot users

## 2. Backend: Transport the ABAP Cloud Objects

In ABAP Cloud development, deployment happens via **ABAP Transport Requests**, same governance model as traditional SAP, just scoped to released APIs and customer-namespace objects.

```
1. In BAS, all your CDS/Behavior/Service objects should already be assigned
   to a transportable package (e.g. ZPROC_PROCUREMENT) created in Phase 2/4.
2. Release the transport request via the ABAP Development Tools transport
   organizer (or `abap-transport` CLI if using CI/CD).
3. Import into the target system (Test → then Production) following your
   system landscape's standard transport route.
```

## 3. Frontend: Deploy the Fiori App to HTML5 Repository

```bash
cd src/fiori/purchasereq-approval-app
npm install
npm run build

# Deploy using the MTA (Multi-Target Application) approach
mbt build
cf deploy mta_archives/purchasereq-approval-app_1.0.0.mtar
```

`mta.yaml` (excerpt):
```yaml
ID: purchasereq-approval-platform
_schema-version: "3.1"
version: 1.0.0

modules:
  - name: purchasereq-approval-app
    type: html5
    path: purchasereq-approval-app
    build-parameters:
      builder: custom
      commands:
        - npm install
        - npm run build
      supported-platforms: []

resources:
  - name: purchasereq-html5-repo-host
    type: org.cloudfoundry.managed-service
    parameters:
      service: html5-apps-repo
      service-plan: app-host
  - name: purchasereq-uaa
    type: org.cloudfoundry.managed-service
    parameters:
      service: xsuaa
      service-plan: application
      path: ./xs-security.json
  - name: purchasereq-destination
    type: org.cloudfoundry.managed-service
    parameters:
      service: destination
      service-plan: lite
```

## 4. Configure the Fiori Launchpad Site

1. In BTP Cockpit → **HTML5 Applications** → confirm `purchasereq-approval-app` is listed after deployment.
2. Go to **Launchpad Service** → create a new **Content Manager** entry: add the app as a tile, assign to a Launchpad Group and Catalog.
3. Assign the Catalog to the relevant **Role Collections** (`ZPROC_Employee_RC`, `ZPROC_Manager_RC`, etc.) from Phase 9 — this is what makes the tile visible only to users with the right role.
4. Publish the **Launchpad Site**; note the site URL for distribution to pilot users.

## 5. Environment Promotion Strategy

```
DEV (BAS dev space) → TEST (transport import) → PROD (transport import)
```

- **DEV:** where all Phase 4–9 development happens; unit tests run here continuously.
- **TEST:** pilot group (a few Employees, one Manager, one Procurement Officer) runs the full manual testing checklist from Phase 10 here before wider rollout.
- **PROD:** promoted only after TEST sign-off; transport requests carry the exact same objects, no re-development.

## 6. Post-Deployment Smoke Test

Re-run a subset of Phase 10's integration tests directly against the PROD OData endpoint (with dedicated smoke-test users, not real business data) immediately after go-live to confirm the deployment landed correctly before opening access broadly.

## 7. Rollback Plan

Since all custom objects live in a single transport-tracked package (`ZPROC_PROCUREMENT`), rollback is a standard transport revert: re-import the prior transport request (or restore from the last known-good transport) — no data migration concerns since this is a net-new application with no legacy data conversion involved.

---

## Next Steps
Save as `docs/Phase11_Deployment.md`. **Phase 12 (Documentation)** wraps everything into a final README and consolidated documentation set.