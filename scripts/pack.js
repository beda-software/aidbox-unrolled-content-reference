#!/usr/bin/env node
// Packs the SUSHI output twice, as FHIR packages Aidbox can install:
//   build/typed.tgz    the profile exactly as SUSHI writes it (unrolled element has type: BackboneElement)
//   build/untyped.tgz  the same profile, renamed, with only that `type` removed from the differential
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const sd = JSON.parse(fs.readFileSync('fsh-generated/resources/StructureDefinition-nested-action-title.json', 'utf8'));

function pack(variant, profile) {
    const dir = path.join('build', variant);
    fs.rmSync(dir, { recursive: true, force: true });
    fs.mkdirSync(path.join(dir, 'package'), { recursive: true });
    fs.writeFileSync(path.join(dir, 'package', 'package.json'), JSON.stringify({
        name: `repro.unrolled.${variant}`,
        version: '0.1.0',
        fhirVersions: ['4.0.1'],
        dependencies: { 'hl7.fhir.r4.core': '4.0.1' },
    }, null, 2));
    fs.writeFileSync(path.join(dir, 'package', `StructureDefinition-${profile.id}.json`), JSON.stringify(profile, null, 2));
    execFileSync('tar', ['czf', `../${variant}.tgz`, 'package'], { cwd: dir });
}

pack('typed', sd);

const untyped = JSON.parse(JSON.stringify(sd));
untyped.id += '-untyped';
untyped.url += '-untyped';
untyped.name += 'Untyped';
const unrolled = untyped.differential.element.find((e) => e.id === 'PlanDefinition.action.action');
delete unrolled.type;
pack('untyped', untyped);

console.log('differential as SUSHI writes it:');
console.log(JSON.stringify(sd.differential.element.filter((e) => e.id !== 'PlanDefinition'), null, 2));
