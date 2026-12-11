# Aidbox `$validate`: an unrolled content reference loses its base elements

When a profile constrains a child of an element defined by `contentReference`, and its differential gives that
element `type: BackboneElement`, Aidbox validates the element as a new backbone. That backbone knows only the children
the differential lists. Every other child of the referenced element is reported as `Unrecognized property`.

SUSHI always writes the differential this way. Any SUSHI profile that constrains the children of a content reference
(`PlanDefinition.action.action.*`, `Questionnaire.item.item.*`, `Composition.section.section.*`, …) gets this
differential. This repro shows the `PlanDefinition` case.

- Aidbox: `healthsamurai/aidboxone:2611`, FHIR 4.0.1, `AIDBOX_FHIR_SCHEMA_VALIDATION=true`
- SUSHI: 3.20.0

## The profile

```fsh
Profile: NestedActionTitle
Parent: PlanDefinition
Id: nested-action-title
* action.action.title 1..1
```

SUSHI unrolls `PlanDefinition.action.action` (`contentReference: #PlanDefinition.action`) to apply the rule, and writes
this differential:

```json
[
  { "id": "PlanDefinition.action.action", "path": "PlanDefinition.action.action",
    "type": [{ "code": "BackboneElement" }] },
  { "id": "PlanDefinition.action.action.title", "path": "PlanDefinition.action.action.title", "min": 1 }
]
```

The type is the referenced element's own type, so it narrows nothing. The HL7 snapshot generator unrolls the element
with all of `PlanDefinition.action`'s children, and the HL7 validator validates against it as expected (below).

## Reproduce

Needs Docker, Node (for `npx fsh-sushi`) and an Aidbox license.

```sh
cp .env.example .env    # put your license in AIDBOX_LICENSE
./repro.sh
```

`repro.sh` does the following:

1. Builds the profile with SUSHI.
2. Packs it twice (`scripts/pack.js`):
   - `typed`: exactly as SUSHI writes it;
   - `untyped`: renamed to `nested-action-title-untyped`, with only the `type` of `PlanDefinition.action.action`
     removed from the differential.
3. Starts Aidbox on port 8090 and installs both packages with `$fhir-package-install`.
4. Validates both examples against both profiles with `POST /fhir/PlanDefinition/$validate?profile=…`.

`docker compose down` stops it.

## Examples

`examples/valid.json`: the nested action has `title`, `description` and `textEquivalent`, all elements of
`PlanDefinition.action`.

`examples/invalid.json`: the nested action has no `title`, and has an unknown element `foo`.

## Expected

| | `valid.json` | `invalid.json` |
|---|---|---|
| both profiles | no errors | `title` is required; `foo` is unknown |

## Actual (Aidbox 2611)

Profile as SUSHI writes it (`typed`):

```
== typed profile, examples/valid.json
   fatal PlanDefinition.action[0].action[0].title Unrecognized property 'title'
   fatal PlanDefinition.action[0].action[0].description Unrecognized property 'description'
   fatal PlanDefinition.action[0].action[0].textEquivalent Unrecognized property 'textEquivalent'
== typed profile, examples/invalid.json
   fatal PlanDefinition.action[0].action[0].foo Unrecognized property 'foo'
   fatal PlanDefinition.action[0].action[0].foo Unrecognized property 'foo'
   fatal PlanDefinition.action[0].action[0].description Unrecognized property 'description'
   fatal PlanDefinition.action[0].action[0].foo Unrecognized property 'foo'
   fatal PlanDefinition.action[0].action[0].title The property 'title' is required
```

`title` is reported both as required (from the differential's `min: 1`) and as unrecognized: the differential gives it
no type, and the base children are not inherited.

The same profile with only the `type` removed (`untyped`) gives the expected result:

```
== untyped profile, examples/valid.json
   information  all ok
== untyped profile, examples/invalid.json
   fatal PlanDefinition.action[0].action[0].foo Unrecognized property 'foo'
   fatal PlanDefinition.action[0].action[0].foo Unrecognized property 'foo'
   fatal PlanDefinition.action[0].action[0].title The property 'title' is required
```

(`foo` is reported two or three times for one occurrence; this is a minor, separate issue.)

## HL7 validator, same typed profile

`./hl7-validator.sh` (needs `validator_cli.jar`):

```
== HL7 validator, typed profile, examples/valid.json
Success: 0 errors, 1 warnings, 0 notes
== HL7 validator, typed profile, examples/invalid.json
*FAILURE*: 2 errors, 1 warnings, 0 notes
  Error @ PlanDefinition.action[0].action[0] (line 10, col19): Unrecognized property 'foo'
  Error @ PlanDefinition.action[0].action[0] (line 8, col10): PlanDefinition.action.action.title: minimum required = 1, but only found 0
```

The warning is `dom-6` (no narrative).

## Expected fix

When a differential element's base definition is a `contentReference`, inherit the children of the referenced element,
whether or not the differential repeats the element's `type`. Then apply the differential's constraints on top, as
for any other backbone element.

## Workaround

Remove the `type` from such elements in the SUSHI output before packaging. That is the form HL7-published profiles
use: for example SDC `sdc-questionnaire` constrains `Questionnaire.item.item` with no type in the differential.
