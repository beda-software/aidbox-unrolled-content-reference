#!/usr/bin/env bash
# For comparison: the HL7 Java validator, with the profile exactly as SUSHI writes it.
# Needs validator_cli.jar (https://github.com/hapifhir/org.hl7.fhir.core/releases/latest/download/validator_cli.jar)
# in this folder or at $VALIDATOR, and SUSHI output (run ./repro.sh, or npx fsh-sushi build .).
set -euo pipefail
cd "$(dirname "$0")"
VALIDATOR="${VALIDATOR:-validator_cli.jar}"
for example in valid invalid; do
  echo "== HL7 validator, typed profile, examples/$example.json"
  java -jar "$VALIDATOR" "examples/$example.json" -version 4.0.1 -tx n/a -ig fsh-generated/resources \
    -profile http://example.org/repro/StructureDefinition/nested-action-title 2>&1 |
    grep -E '^(Success|\*FAILURE\*|  (Error|Warning) @)' || true
done
