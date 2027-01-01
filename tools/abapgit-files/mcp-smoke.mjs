#!/usr/bin/env node
// Smoke test for mcp-server.mjs: starts the server as a child process and talks
// MCP (newline-delimited JSON-RPC) to it, on a throw-away repo in the OS temp dir.
//
//   node mcp-smoke.mjs [--keep]
//
// Exit code 0 = all checks passed.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const keep = process.argv.includes('--keep');
let failures = 0;
const ok = (cond, what, detail) => {
  console.log(`${cond ? 'ok  ' : 'FAIL'} ${what}`);
  if (!cond) { failures++; if (detail !== undefined) console.log(String(detail).replace(/^/gm, '     ')); }
};

// --- throw-away repo --------------------------------------------------------
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'abapgit-mcp-smoke-'));
const repo = path.join(tmp, 'repo');
const BOM = '﻿';
fs.mkdirSync(path.join(repo, 'src'), { recursive: true });
fs.mkdirSync(path.join(repo, 'installer'), { recursive: true });
fs.writeFileSync(path.join(repo, '.abapgit.xml'), `${BOM}<?xml version="1.0" encoding="utf-8"?>
<asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
 <asx:values>
  <DATA>
   <MASTER_LANGUAGE>E</MASTER_LANGUAGE>
   <STARTING_FOLDER>/src/</STARTING_FOLDER>
   <FOLDER_LOGIC>FULL</FOLDER_LOGIC>
  </DATA>
 </asx:values>
</asx:abap>
`);
fs.writeFileSync(path.join(repo, 'src', 'package.devc.xml'), `${BOM}<?xml version="1.0" encoding="utf-8"?>
<abapGit version="v1.0.0" serializer="LCL_OBJECT_DEVC" serializer_version="v1.0.0">
 <asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
  <asx:values>
   <DEVC>
    <CTEXT>Smoke root</CTEXT>
   </DEVC>
  </asx:values>
 </asx:abap>
</abapGit>
`);
fs.writeFileSync(path.join(repo, 'installer', 'installation-descriptor.json'), JSON.stringify({
  schemaVersion: 1,
  packages: [{ name: 'ZSMOKE_APP', parent: 'ZSMOKE', languageVersion: 'abapCloud' }],
}, null, 2));

// git repo with a local bare remote (for commit_push)
const remote = path.join(tmp, 'remote.git');
const g = (cwd, ...a) => spawnSync('git', a, { cwd, encoding: 'utf8' });
const haveGit = g(tmp, '--version').status === 0;
if (haveGit) {
  g(tmp, 'init', '-q', '--bare', remote);
  g(repo, 'init', '-q');
  g(repo, 'config', 'user.email', 'smoke@example.invalid');
  g(repo, 'config', 'user.name', 'smoke');
  g(repo, 'config', 'core.autocrlf', 'false');
  g(repo, 'remote', 'add', 'origin', remote);
  g(repo, 'add', '.');
  g(repo, 'commit', '-q', '-m', 'init');
  g(repo, 'push', '-q', '-u', 'origin', 'HEAD');
}

// --- MCP client --------------------------------------------------------------
const server = spawn(process.execPath, [path.join(here, 'mcp-server.mjs')], { stdio: ['pipe', 'pipe', 'pipe'] });
let buf = ''; let stderr = '';
const pending = new Map();
server.stdout.on('data', (d) => {
  buf += d;
  let i;
  while ((i = buf.indexOf('\n')) >= 0) {
    const line = buf.slice(0, i); buf = buf.slice(i + 1);
    const msg = JSON.parse(line);
    pending.get(msg.id)?.(msg); pending.delete(msg.id);
  }
});
server.stderr.on('data', (d) => { stderr += d; });
let nextId = 1;
const rpc = (method, params) => new Promise((resolve, reject) => {
  const id = nextId++;
  const t = setTimeout(() => reject(new Error(`timeout: ${method}`)), 60000);
  pending.set(id, (m) => { clearTimeout(t); resolve(m); });
  server.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n');
});
const call = async (name, args) => {
  const m = await rpc('tools/call', { name, arguments: args });
  const text = m.result?.content?.[0]?.text ?? JSON.stringify(m.error);
  return { text, isError: !!m.result?.isError, raw: m };
};
const file = (...p) => path.join(repo, 'src', ...p);

// --- objects -----------------------------------------------------------------
const OBJECTS = [
  { type: 'TABL', name: 'ZSMOKE_ROOT', package: 'ZSMOKE_APP', description: 'Smoke root table',
    fields: [{ name: 'client', key: true, type: 'abap.clnt' }, { name: 'uuid', key: true, type: 'sysuuid_x16' },
      { name: 'note', type: 'abap.char(80)' }, { name: 'amount', type: 'abap.curr(15,2)', reference: 'currency' },
      { name: 'currency', type: 'abap.cuky' }] },
  { type: 'DDLS', name: 'ZI_SMOKE', package: 'ZSMOKE_APP', description: 'Smoke root view',
    source: "@AccessControl.authorizationCheck: #NOT_REQUIRED\n@EndUserText.label: 'Smoke'\ndefine root view entity ZI_Smoke\n  as select from zsmoke_root\n  association [0..1] to I_Currency as _Currency on $projection.Currency = _Currency.Currency\n{\n  key uuid as Uuid,\n  note as Note,\n  @Semantics.amount.currencyCode: 'Currency'\n  amount as Amount,\n  currency as Currency,\n  _Currency\n}" },
  { type: 'DDLS', name: 'ZC_SMOKE', package: 'ZSMOKE_APP', description: 'Smoke projection',
    source: "@AccessControl.authorizationCheck: #NOT_REQUIRED\n@EndUserText.label: 'Smoke'\ndefine root view entity ZC_Smoke\n  provider contract transactional_query\n  as projection on ZI_Smoke\n{\n  key Uuid,\n  Note,\n  Amount,\n  Currency\n}" },
  { type: 'BDEF', name: 'ZI_SMOKE', package: 'ZSMOKE_APP', description: 'Smoke behavior',
    source: "managed implementation in class zbp_i_smoke unique;\nstrict ( 2 );\n\ndefine behavior for ZI_Smoke alias Smoke\npersistent table zsmoke_root\nlock master\nauthorization master ( instance )\n{\n  create;\n  update;\n  delete;\n  field ( readonly, numbering : managed ) Uuid;\n}" },
  { type: 'CLAS', name: 'ZBP_I_SMOKE', package: 'ZSMOKE_APP', description: 'Smoke behavior pool',
    source: 'CLASS zbp_i_smoke DEFINITION PUBLIC ABSTRACT FINAL FOR BEHAVIOR OF zi_smoke.\nENDCLASS.\n\nCLASS zbp_i_smoke IMPLEMENTATION.\nENDCLASS.',
    localsImp: 'CLASS lhc_smoke DEFINITION INHERITING FROM cl_abap_behavior_handler.\n  PRIVATE SECTION.\n    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION\n      IMPORTING keys REQUEST requested_authorizations FOR Smoke RESULT result.\nENDCLASS.\n\nCLASS lhc_smoke IMPLEMENTATION.\n  METHOD get_instance_authorizations.\n  ENDMETHOD.\nENDCLASS.' },
  { type: 'SRVD', name: 'ZUI_SMOKE', package: 'ZSMOKE_APP', description: 'Smoke service',
    source: "@EndUserText.label: 'Smoke'\ndefine service ZUI_Smoke {\n  expose ZC_Smoke as Smoke;\n}" },
  { type: 'SRVB', name: 'ZUI_SMOKE_O4', package: 'ZSMOKE_APP', description: 'Smoke binding', serviceDefinition: 'ZUI_SMOKE' },
];

try {
  // 1. handshake
  const init = await rpc('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'smoke', version: '0' } });
  ok(init.result?.serverInfo?.name === 'abapgit-files' && init.result?.capabilities?.tools, 'initialize', JSON.stringify(init));
  server.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');
  ok(JSON.stringify((await rpc('ping')).result) === '{}', 'ping');
  const unknown = await rpc('foo/bar');
  ok(unknown.error?.code === -32601, 'unknown method -> -32601');

  const list = await rpc('tools/list');
  const tools = list.result?.tools || [];
  ok(tools.map((t) => t.name).join() === 'info,write_objects,read_objects,check,commit_push', 'tools/list: 5 tools', JSON.stringify(tools));
  console.log(`     tools/list result: ${JSON.stringify(list.result).length} chars; ${tools.map((t) => `${t.name} ${JSON.stringify(t).length}`).join(', ')}`);

  // 2. write_objects: new package + RAP stack in one call
  let r = await call('write_objects', { repo, packages: [{ name: 'ZSMOKE_APP', description: 'Smoke app', parent: 'ZSMOKE' }], objects: OBJECTS });
  ok(!r.isError && r.text.startsWith('OK: 8 created'), 'write_objects: package + 7 objects created', r.text);
  console.log(`     result ${r.text.length} chars:\n${r.text.replace(/^/gm, '       ')}`);
  ok(fs.existsSync(file('zsmoke_app', 'package.devc.xml')), 'package folder src/zsmoke_app created');
  const ddlsXml = fs.readFileSync(file('zsmoke_app', 'zi_smoke.ddls.xml'), 'utf8');
  ok(ddlsXml.includes('<ABAP_LANGUAGE_VERSION>5</ABAP_LANGUAGE_VERSION>'), 'DDLS gets ABAP Cloud from the descriptor');
  ok(fs.readFileSync(file('zsmoke_app', 'zbp_i_smoke.clas.xml'), 'utf8').includes('<CATEGORY>06</CATEGORY>'), 'behavior pool CATEGORY 06');
  ok(fs.existsSync(file('zsmoke_app', 'zbp_i_smoke.clas.locals_imp.abap')), 'CLAS localsImp written');

  // 3. unchanged on re-write
  r = await call('write_objects', { repo, objects: OBJECTS });
  ok(!r.isError && r.text.startsWith('OK: 7 unchanged'), 'write_objects again: 7 unchanged', r.text);

  // 4. errors: one bad object, one good one; message tells what to fix
  r = await call('write_objects', { repo, objects: [
    { type: 'CLAS', name: 'ZCL_SMOKE_BAD', package: 'ZSMOKE_APP', description: 'x', sorce: 'typo' },
    { type: 'DDLS', name: 'ZI_SMOKE_NOPKG', package: 'ZSMOKE_NOPE', description: 'x', source: 'define view entity ZI_Smoke_NoPkg as select from zsmoke_root { key uuid }' },
    { type: 'INTF', name: 'ZIF_SMOKE', package: 'ZSMOKE_APP', description: 'Smoke interface', source: 'INTERFACE zif_smoke PUBLIC.\nENDINTERFACE.' },
  ] });
  ok(r.isError && /^ERRORS: 2 of 3/.test(r.text), 'write_objects: errors reported, isError', r.text);
  ok(/ERROR CLAS:ZCL_SMOKE_BAD: unknown key "sorce" - did you mean "source"?/.test(r.text), 'error names the unknown key', r.text);
  ok(/ERROR DDLS:ZI_SMOKE_NOPKG: package ZSMOKE_NOPE not found/.test(r.text), 'error names the missing package', r.text);
  ok(/^created INTF:ZIF_SMOKE/m.test(r.text), 'valid object in the same call is written', r.text);
  console.log(`     result:\n${r.text.replace(/^/gm, '       ')}`);

  // 5. language version contradiction -> warning
  r = await call('write_objects', { repo, objects: [{ type: 'INTF', name: 'ZIF_SMOKE_STD', package: 'ZSMOKE_APP', description: 'x', abapLanguageVersion: 'standard', source: 'INTERFACE zif_smoke_std PUBLIC.\nENDINTERFACE.' }] });
  ok(!r.isError && /WARN: abapLanguageVersion "standard" differs from the package \(cloud/.test(r.text), 'language version contradiction -> WARN', r.text);

  // 6. read_objects -> edit -> write back
  r = await call('read_objects', { repo, objects: ['DDLS:ZI_SMOKE', 'ZBP_I_SMOKE', 'DDLS:ZI_NOPE'] });
  ok(!r.isError && r.text.startsWith('NOT FOUND: DDLS:ZI_NOPE\n'), 'read_objects: missing listed', r.text.slice(0, 200));
  const read = JSON.parse(r.text.slice(r.text.indexOf('\n') + 1));
  ok(read.objects.length === 2 && read.objects[0].source.includes('define root view entity ZI_Smoke') && read.objects[1].localsImp, 'read_objects: compact JSON with sources', r.text.slice(0, 300));
  ok(!read.objects.some((o) => o.xml), 'read_objects: no xml patch needed for new objects', JSON.stringify(read.objects.map((o) => o.xml)));
  const ddls = read.objects[0];
  ddls.source = ddls.source.replace('note as Note,', 'note as Note,\n  cast( amount as abap.dec(15,2) ) as AmountDec,');
  r = await call('write_objects', { repo, objects: [ddls, read.objects[1]] });
  ok(!r.isError && /^updated DDLS:ZI_SMOKE/m.test(r.text) && /^unchanged CLAS:ZBP_I_SMOKE/m.test(r.text), 'edited object written back', r.text);

  // 6b. edits instead of the whole source
  r = await call('write_objects', { repo, objects: [{ type: 'DDLS', name: 'ZI_SMOKE', edits: [{ old: 'note as Note,', new: 'note as Note,\n  counter as Counter2,' }] }] });
  ok(!r.isError && /^updated DDLS:ZI_SMOKE/m.test(r.text) && fs.readFileSync(file('zsmoke_app', 'zi_smoke.ddls.asddls'), 'utf8').includes('counter as Counter2,'), 'edits: replaced in source', r.text);
  r = await call('write_objects', { repo, objects: [{ type: 'DDLS', name: 'ZI_SMOKE', edits: [{ old: 'as', new: 'x' }] }] });
  ok(r.isError && /found \d+ times/.test(r.text), 'edits: ambiguous "old" is an error', r.text);
  r = await call('write_objects', { repo, objects: [{ type: 'DDLS', name: 'ZI_SMOKE', edits: [{ old: '  counter as Counter2,\n', new: '' }] }] });
  ok(!r.isError && !fs.readFileSync(file('zsmoke_app', 'zi_smoke.ddls.asddls'), 'utf8').includes('Counter2'), 'edits: removed again', r.text);

  // 7. check
  r = await call('check', { repo });
  ok(r.text.startsWith('OK: '), 'check: consistent repo is OK (SAP names like I_Currency ignored)', r.text);
  await call('write_objects', { repo, objects: [
    { type: 'DDLS', name: 'ZI_SMOKE_CHILD', package: 'ZSMOKE_APP', description: 'Child', source: "define view entity ZI_Smoke_Child as select from zsmoke_child\n  association to parent ZI_Smoke_Parent as _Parent on 1 = 1\n  // association to ZI_Commented as _C on 1 = 1\n{ key uuid as Uuid, _Parent }" },
    { type: 'DDLS', name: 'ZI_SMOKE_WRONGNAME', package: 'ZSMOKE_APP', description: 'Wrong', source: 'define view entity ZI_Smoke_Other as select from zsmoke_root { key uuid as Uuid }' },
  ] });
  r = await call('check', { repo, package: 'ZSMOKE_APP' });
  ok(r.text.startsWith('PROBLEMS: 3'), 'check: problems found', r.text);
  ok(/DDLS:ZI_SMOKE_CHILD: select from zsmoke_child - not in repo/.test(r.text) && /association to ZI_Smoke_Parent - not in repo/.test(r.text), 'check: missing table and association target listed', r.text);
  ok(!/ZI_Commented/.test(r.text), 'check: commented references ignored', r.text);
  ok(/ZI_SMOKE_WRONGNAME: source declares ZI_Smoke_Other/.test(r.text), 'check: name mismatch listed', r.text);
  console.log(`     result:\n${r.text.replace(/^/gm, '       ')}`);
  r = await call('check', { repo, package: 'ZNOPE' });
  ok(r.isError && /package ZNOPE not found/.test(r.text), 'check: unknown package is an error', r.text);
  await call('write_objects', { repo, objects: [{ type: 'DDLS', name: 'ZI_SMOKE_CHILD', delete: true }, { type: 'DDLS', name: 'ZI_SMOKE_WRONGNAME', delete: true }] });

  // 7b. file names from the input never leave the starting folder
  r = await call('write_objects', { repo, objects: [{ type: 'INTF', name: 'ZIF_SMOKE_X', package: 'ZSMOKE_APP', description: 'X', files: { '../../../evil': 'x' } }] });
  ok(r.isError && /not allowed in a file name/.test(r.text), 'write_objects: file suffix with a path is refused', r.text);
  r = await call('write_objects', { repo, objects: [{ type: '../X', name: 'ZFOO', package: 'ZSMOKE_APP' }] });
  ok(r.isError && /not allowed in a file name/.test(r.text), 'write_objects: type with a path is refused', r.text);

  // 8. commit_push
  if (haveGit) {
    r = await call('commit_push', { repo, message: 'Add smoke objects\n\nCreated by mcp-smoke.mjs.', push: true });
    const head = g(repo, 'rev-parse', '--short', 'HEAD').stdout.trim();
    const remoteHead = g(remote, 'rev-parse', '--short', 'HEAD').stdout.trim();
    ok(!r.isError && r.text.startsWith(`OK ${head} pushed`) && remoteHead === head, 'commit_push: committed and pushed', `${r.text} / remote ${remoteHead}`);
    ok(g(repo, 'log', '-1', '--format=%B').stdout.startsWith('Add smoke objects\n\nCreated by'), 'commit_push: message kept');
    r = await call('commit_push', { repo, message: 'nothing' });
    ok(r.isError && /nothing staged/.test(r.text), 'commit_push: nothing to commit is an error', r.text);
    // write_objects with "commit": checked, committed and pushed in one call
    r = await call('write_objects', { repo, commit: 'Add ZIF_SMOKE_C', push: true, objects: [{ type: 'INTF', name: 'ZIF_SMOKE_C', package: 'ZSMOKE_APP', description: 'Smoke C', source: 'INTERFACE zif_smoke_c PUBLIC.\nENDINTERFACE.' }] });
    const head2 = g(repo, 'rev-parse', '--short', 'HEAD').stdout.trim();
    ok(!r.isError && /check: OK \(1 written/.test(r.text) && r.text.includes(`OK ${head2} pushed`) && g(remote, 'rev-parse', '--short', 'HEAD').stdout.trim() === head2, 'write_objects commit: checked, committed, pushed', r.text);
    r = await call('write_objects', { repo, commit: 'Must not be committed', objects: [{ type: 'DDLS', name: 'ZI_SMOKE_BADREF', package: 'ZSMOKE_APP', description: 'Bad ref', source: 'define view entity ZI_Smoke_BadRef as select from zsmoke_nope { key uuid as Uuid }' }] });
    ok(r.isError && /CHECK: 1 problem/.test(r.text) && /not committed/.test(r.text) && g(repo, 'rev-parse', '--short', 'HEAD').stdout.trim() === head2, 'write_objects commit: problem -> not committed', r.text);
    await call('write_objects', { repo, objects: [{ type: 'DDLS', name: 'ZI_SMOKE_BADREF', delete: true }] });
    // without push: committed locally, remote unchanged
    r = await call('write_objects', { repo, commit: 'Add ZIF_SMOKE_D', objects: [{ type: 'INTF', name: 'ZIF_SMOKE_D', package: 'ZSMOKE_APP', description: 'Smoke D', source: 'INTERFACE zif_smoke_d PUBLIC.\nENDINTERFACE.' }] });
    ok(!r.isError && /committed on .* \(not pushed/.test(r.text) && g(remote, 'rev-parse', '--short', 'HEAD').stdout.trim() === head2, 'write_objects commit without push: local commit only', r.text);
  } else console.log('skip commit_push (git not found)');

  // 9. repository package below the root package (descriptor repositories[].package = src/)
  fs.writeFileSync(path.join(repo, 'installer', 'installation-descriptor.json'), JSON.stringify({
    schemaVersion: 1, rootPackage: 'ZSMOKE',
    packages: [{ name: 'ZSMOKE_INST', parent: 'ZSMOKE', languageVersion: 'abapCloud' },
      { name: 'ZSMOKE_APP', parent: 'ZSMOKE_INST', languageVersion: 'abapCloud' },
      { name: 'ZSMOKE_B', parent: 'ZSMOKE_INST', languageVersion: 'abapCloud', description: 'Smoke B (descriptor)' }],
    repositories: [{ name: 'Smoke', url: 'https://example.invalid/smoke', package: 'ZSMOKE_INST' }],
  }));
  r = await call('info', { repo });
  ok(!r.isError && /src\/ = package ZSMOKE_INST\n/.test(r.text) && /ZSMOKE_B: parent ZSMOKE_INST/.test(r.text), 'info: src/ = repository package, missing descriptor package listed', r.text);
  console.log(`     result:\n${r.text.replace(/^/gm, '       ')}`);
  r = await call('write_objects', { repo, packages: [{ name: 'ZSMOKE_B', description: 'Smoke B', parent: 'ZSMOKE_INST' }], objects: [
    { type: 'SRVB', name: 'ZUI_SMOKE_B_O4', package: 'ZSMOKE_B', description: 'Smoke B', serviceDefinition: 'ZUI_SMOKE', bindingType: 'ODATA_V4_UI' }] });
  ok(!r.isError && /created DEVC:ZSMOKE_B src\/zsmoke_b\//.test(r.text) && /created SRVB:ZUI_SMOKE_B_O4/.test(r.text), 'package under the repository package; bindingType spelling ODATA_V4_UI accepted', r.text);
  ok(r.text.includes(`replaced by the installation descriptor's "Smoke B (descriptor)"`) && fs.readFileSync(file('zsmoke_b', 'package.devc.xml'), 'utf8').includes('<CTEXT>Smoke B (descriptor)</CTEXT>'), 'package short text taken from the descriptor (abapGit would reset the package otherwise)', r.text);

  // 10. bad input
  r = await call('write_objects', { repo: path.join(tmp, 'nope'), objects: [] });
  ok(r.isError && /no \.abapgit\.xml/.test(r.text), 'write_objects: wrong repo path is an error', r.text);
  r = await call('write_objects', { repo, objects: [{ type: 'TABL', name: 'ZSMOKE_ALIAS', package: 'ZSMOKE_APP', description: 'Alias', extensible: 'not extensible', deliveryClass: 'A',
    fields: [{ name: 'client', key: true, type: 'abap.clnt' }, { name: 'id', key: true, type: 'abap.char(10)' }] }] });
  ok(!r.isError && /"extensible" read as "enhancementCategory"/.test(r.text), 'write_objects: alias key + loose enum value accepted with warning', r.text);
  r = await call('write_objects', { repo, objects: [{ type: 'TABL', name: 'ZSMOKE_ALIAS', enhancement: 'x' }] });
  ok(r.isError && /did you mean "enhancementCategory"/.test(r.text), 'write_objects: unknown key gets a hint', r.text);
  await call('write_objects', { repo, objects: [{ type: 'TABL', name: 'ZSMOKE_ALIAS', delete: true }] });
  // TABL as table DDL: same files as the JSON form, read back as DDL, changed by edits
  const tablFiles = (n) => fs.readdirSync(path.join(repo, 'src', 'zsmoke_app')).filter((f) => f.startsWith(`${n}.`))
    .map((f) => fs.readFileSync(path.join(repo, 'src', 'zsmoke_app', f), 'utf8').replaceAll(n.toUpperCase(), 'X').replaceAll(n, 'x')).join('|');
  r = await call('write_objects', { repo, objects: [
    { type: 'TABL', name: 'ZSMOKE_TJ', package: 'ZSMOKE_APP', description: 'Same',
      fields: [{ name: 'client', key: true, type: 'abap.clnt' }, { name: 'id', key: true, type: 'abap.char(10)' }, { name: 'due', type: 'abap.dats' }] },
    { type: 'TABL', name: 'ZSMOKE_TD', package: 'ZSMOKE_APP',
      source: "@EndUserText.label : 'Same'\n@AbapCatalog.enhancement.category : #NOT_EXTENSIBLE\n@AbapCatalog.tableCategory : #TRANSPARENT\n@AbapCatalog.deliveryClass : #A\n@AbapCatalog.dataMaintenance : #RESTRICTED\ndefine table zsmoke_td {\n  key client : abap.clnt not null;\n  key id : abap.char(10) not null;\n  due : abap.dats;\n}" }] });
  ok(!r.isError && tablFiles('zsmoke_tj') === tablFiles('zsmoke_td'), 'write_objects: TABL from DDL = TABL from fields', r.text);
  r = await call('read_objects', { repo, objects: ['TABL:ZSMOKE_TJ'] });
  ok(/define table zsmoke_tj/.test(r.text) && !/"fields"/.test(r.text), 'read_objects: TABL comes as DDL source', r.text);
  r = await call('write_objects', { repo, objects: [{ type: 'TABL', name: 'ZSMOKE_TJ', edits: [{ old: '  due : abap.dats;', new: '  due : abap.dats;\n  prio : abap.int1;' }] }] });
  ok(!r.isError && /updated TABL:ZSMOKE_TJ/.test(r.text) && /PRIO/.test(tablFiles('zsmoke_tj')), 'write_objects: TABL edits on the DDL', r.text);
  await call('write_objects', { repo, objects: [{ type: 'TABL', name: 'ZSMOKE_TJ', delete: true }, { type: 'TABL', name: 'ZSMOKE_TD', delete: true }] });
  r = await call('write_objects', { repo, package: 'ZSMOKE_APP', objects: [{ type: 'DDLS', name: 'ZI_SMOKE_DEF',
    source: "@EndUserText.label: 'Default label'\ndefine view entity ZI_Smoke_Def as select from zsmoke_root { key uuid as Uuid }" }] });
  ok(!r.isError && /created DDLS:ZI_SMOKE_DEF/.test(r.text), 'write_objects: package from "package" argument', r.text);
  r = await call('read_objects', { repo, objects: ['DDLS:ZI_SMOKE_DEF'] });
  ok(/"description":"Default label"/.test(r.text) && /"package":"ZSMOKE_APP"/.test(r.text), 'write_objects: description from @EndUserText.label', r.text);
  await call('write_objects', { repo, objects: [{ type: 'DDLS', name: 'ZI_SMOKE_DEF', delete: true }] });
  r = await call('info', { repo: path.join(repo, 'src') });
  ok(!r.isError && /folder logic/.test(r.text), 'info: subfolder of the repo finds the repo root', r.text);
  if (process.platform === 'win32') {
    const msys = repo.replace(/\\/g, '/').replace(/^([A-Za-z]):/, (m, d) => `/${d.toLowerCase()}`);
    r = await call('info', { repo: msys });
    ok(!r.isError && /folder logic/.test(r.text), `info: Git Bash path ${msys} works`, r.text);
  }
  // names SAP refuses: a transparent table holds 16 characters, a structure 30
  const longTabl = (name, extra) => ({ type: 'TABL', name, package: 'ZSMOKE_APP', description: 'Long', fields: [{ name: 'CLIENT', key: true, notNull: true, type: 'abap.clnt' }], ...extra });
  r = await call('write_objects', { repo, objects: [longTabl('ZSMOKE_TABLE_0017')] });
  ok(/17 characters, SAP allows 16/.test(r.text), 'write_objects: table name over 16 characters refused', r.text);
  // translations as abapGit writes them: sorted by msgid, one blank before the message number
  r = await call('write_objects', { repo, objects: [{ type: 'MSAG', name: 'ZSMOKE_PO', package: 'ZSMOKE_APP', description: 'Po', messages: { '001': 'b', '002': 'B' },
    po: { de: 'msgid ""\nmsgstr ""\n\n#: MESS/ZSMOKE_PO  001/TEXT, maxlen=73\nmsgid "b"\nmsgstr "x"\n\n#: MESS/ZSMOKE_PO  002/TEXT, maxlen=73\nmsgid "B"\nmsgstr "y"\n' } }] });
  const poFile = fs.readdirSync(repo, { recursive: true }).map(String).find((f) => /zsmoke_po\.msag\.i18n\.de\.po$/.test(f));
  const poText = poFile ? fs.readFileSync(path.join(repo, poFile), 'utf8') : '';
  ok(poText.indexOf('ZSMOKE_PO 002/') > 0 && poText.indexOf('ZSMOKE_PO 002/') < poText.indexOf('ZSMOKE_PO 001/'), 'write_objects: po sorted and normalised', r.text + poText);
  // one object per release: allowed in packages whose stacks exclude each other, "package" picks the copy
  fs.writeFileSync(path.join(repo, 'installer', 'installation-descriptor.json'), JSON.stringify({
    schemaVersion: 1,
    packages: [{ name: 'ZSMOKE_APP', parent: 'ZSMOKE', languageVersion: 'abapCloud' },
      { name: 'ZSMOKE_R23', parent: 'ZSMOKE', languageVersion: 'abapCloud', stacks: ['2023'] },
      { name: 'ZSMOKE_R25', parent: 'ZSMOKE', languageVersion: 'abapCloud', stacks: ['2025', '2026'] }],
  }, null, 2));
  const intf = (pkg, text) => ({ type: 'INTF', name: 'ZIF_SMOKE_REL', package: pkg, description: text, source: `INTERFACE zif_smoke_rel PUBLIC.\n  CONSTANTS c TYPE i VALUE ${text.length}.\nENDINTERFACE.\n` });
  r = await call('write_objects', { repo, packages: [{ name: 'ZSMOKE_R23', parent: 'ZSMOKE', description: 'R23' }, { name: 'ZSMOKE_R25', parent: 'ZSMOKE', description: 'R25' }], objects: [intf('ZSMOKE_R23', 'old'), intf('ZSMOKE_R25', 'newer')] });
  ok(!r.isError && (r.text.match(/^created INTF:ZIF_SMOKE_REL/gm) || []).length === 2, 'stacks: same object in two packages', r.text);
  r = await call('check', { repo });
  ok(!/two folders/.test(r.text), 'stacks: repository still opens', r.text);
  r = await call('read_objects', { repo, objects: ['INTF:ZIF_SMOKE_REL'] });
  ok(r.isError && /ZSMOKE_R23 and ZSMOKE_R25/.test(r.text), 'stacks: read without package names both', r.text);
  r = await call('read_objects', { repo, objects: ['INTF:ZIF_SMOKE_REL@ZSMOKE_R25'] });
  ok(!r.isError && /VALUE 5/.test(r.text) && !/VALUE 3/.test(r.text), 'stacks: read one copy', r.text);
  r = await call('write_objects', { repo, objects: [{ type: 'INTF', name: 'ZIF_SMOKE_REL', edits: [{ old: 'VALUE 5', new: 'VALUE 6' }] }] });
  ok(r.isError && /"package" is required/.test(r.text), 'stacks: change without package is an error', r.text);
  r = await call('write_objects', { repo, objects: [{ type: 'INTF', name: 'ZIF_SMOKE_REL', package: 'ZSMOKE_R25', edits: [{ old: 'VALUE 5', new: 'VALUE 6' }] }] });
  ok(!r.isError && /^updated INTF:ZIF_SMOKE_REL/m.test(r.text), 'stacks: change one copy', r.text);
  r = await call('write_objects', { repo, objects: [intf('ZSMOKE_APP', 'x')] });
  ok(r.isError && /ZSMOKE_R23 and ZSMOKE_R25/.test(r.text), 'stacks: no third copy in a package for all releases', r.text);
  // stacks on repositories and apps (schemaVersion 2)
  const descr = (x) => fs.writeFileSync(path.join(repo, 'installer', 'installation-descriptor.json'), JSON.stringify(x, null, 2));
  const rp = (name, pkg, stacks, dependsOn) => ({ name, url: `https://example.invalid/${pkg}`, package: pkg, ...(stacks && { stacks }), ...(dependsOn && { dependsOn }) });
  const twins = [rp('Data', 'ZSMOKE_R23', ['2023']), rp('Data', 'ZSMOKE_R25', ['2025']), rp('App', 'ZSMOKE_APP', null, ['Data'])];
  const twinPackages = ['ZSMOKE_APP', 'ZSMOKE_R23', 'ZSMOKE_R25'].map((name) => ({ name, parent: 'ZSMOKE', languageVersion: 'AC' }));
  const ownStacks = twinPackages.map((p) => ({ ...p, ...(p.name !== 'ZSMOKE_APP' && { stacks: [p.name === 'ZSMOKE_R23' ? '2023' : '2025'] }) }));
  const app = (stacks) => ({ serviceBinding: 'ZUI_S', launchpadApp: { semanticObject: 'ZS', action: 'show' }, ...(stacks && { stacks }) });
  const problems = async (x) => { descr({ schemaVersion: 2, packages: ownStacks, repositories: twins, ...x }); return (await call('check', { repo })).text; };
  let t = await problems({ packages: twinPackages, apps: [app(['2023']), app(['2025'])] });
  ok(/objects checked/.test(t) && !/descriptor:|two folders/.test(t), 'stacks on repositories: one per release is fine, packages take them over', t);
  t = await problems({ schemaVersion: 1, apps: [app(['2023'])] });
  ok(/repository Data: stacks here needs "schemaVersion": 2/.test(t) && /app ZUI_S ZS-show: stacks here needs/.test(t), 'stacks on repositories and apps need schemaVersion 2', t);
  t = await problems({ repositories: [rp('Data', 'ZSMOKE_R23', ['2023', '2025']), rp('Data', 'ZSMOKE_R25', ['2025'])] });
  ok(/repositories Data and Data: same name or package/.test(t), 'stacks: same repository twice on one release', t);
  t = await problems({ apps: [app(['2023']), app()] });
  ok(/app ZUI_S ZS-show stands there twice/.test(t), 'stacks: same app twice on one release', t);
  t = await problems({ repositories: [rp('Data', 'ZSMOKE_R23', ['2023']), rp('App', 'ZSMOKE_APP', ['2023', '2025'], ['Data'])] });
  ok(/repository App: dependsOn 'Data' is not there for 2025/.test(t) && !/for 2023/.test(t), 'stacks: dependsOn is checked for every release', t);
  t = await problems({ apps: [app(['2025'])], repositories: [rp('Data', 'ZSMOKE_R23', ['2023']), rp('App', 'ZSMOKE_APP', null, ['Data'])] });
  ok(/repository App: dependsOn 'Data' is not there for 2025/.test(t), 'stacks: dependsOn on a release only an app names', t);
  t = await problems({ repositories: [rp('Data', 'ZSMOKE_R23', ['soon', '2024']), rp('App', 'ZSMOKE_APP')] });
  ok(/stacks 'SOON' - valid values/.test(t) && /stacks '2024' - valid values/.test(t), 'stacks: wrong value', t);
  t = await problems({ repositories: [rp('Data', 'ZSMOKE_R23', '2023'), rp('App', 'ZSMOKE_APP')] });
  ok(/repository Data: stacks must be a list/.test(t), 'stacks: no list', t);
  t = await problems({ schemaVersion: 1, repositories: [rp('Data', 'ZSMOKE_R23'), rp('App', 'ZSMOKE_APP')] });
  ok(/objects checked/.test(t) && !/descriptor:/.test(t), 'descriptor with schemaVersion 1 as before', t);
  r = await call('read_objects', { repo });
  ok(r.isError && /"objects" \(array\) is required/.test(r.text), 'read_objects: missing argument is an error', r.text);
} catch (e) {
  ok(false, 'exception', e.stack);
} finally {
  server.stdin.end();
  if (stderr.trim()) console.log(`server stderr:\n${stderr}`);
  if (keep) console.log(`kept ${tmp}`); else fs.rmSync(tmp, { recursive: true, force: true });
}
console.log(failures ? `\nMCP SMOKE: ${failures} failure(s)` : '\nMCP SMOKE: OK');
process.exitCode = failures ? 1 : 0;
