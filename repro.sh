#!/usr/bin/env bash
# Builds the profile with SUSHI, starts Aidbox, installs the profile as SUSHI writes it and with the unrolled
# element's `type` removed, then validates the same resources against both.
set -euo pipefail
cd "$(dirname "$0")"

AIDBOX=http://localhost:8090
AUTH=root:secret

[ -f .env ] || { echo "Create .env from .env.example with an Aidbox license" >&2; exit 2; }

npx -y fsh-sushi@3.20.0 build . > /dev/null
node scripts/pack.js
docker compose up -d --quiet-pull

printf 'Waiting for Aidbox'
until curl -sf "$AIDBOX/health" > /dev/null; do printf .; sleep 3; done
echo

for variant in typed untyped; do
  curl -sf -u "$AUTH" -X POST "$AIDBOX/fhir/\$fhir-package-install" -H 'content-type: application/json' \
    -d "{\"resourceType\":\"Parameters\",\"parameter\":[{\"name\":\"package\",\"valueString\":\"http://packages:8000/$variant.tgz\"}]}" \
    > /dev/null
done

for variant in typed untyped; do
  profile=http://example.org/repro/StructureDefinition/nested-action-title
  [ "$variant" = untyped ] && profile="$profile-untyped"
  for example in valid invalid; do
    echo "== $variant profile, examples/$example.json"
    curl -s -u "$AUTH" -X POST "$AIDBOX/fhir/PlanDefinition/\$validate?profile=$profile" \
      -H 'content-type: application/fhir+json' --data-binary "@examples/$example.json" |
      node -e 'const o = JSON.parse(require("fs").readFileSync(0)); for (const i of o.issue ?? [])
        console.log(`   ${i.severity} ${(i.expression ?? []).join(",")} ${i.diagnostics ?? ""}`)'
  done
done
