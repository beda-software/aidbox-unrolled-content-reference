// Constraining a child of PlanDefinition.action.action makes SUSHI unroll the content reference
// (#PlanDefinition.action) and write `type: BackboneElement` on that element in the differential.
Profile: NestedActionTitle
Parent: PlanDefinition
Id: nested-action-title
Title: "Nested action needs a title"
* action.action.title 1..1
