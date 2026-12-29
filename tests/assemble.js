// Test copy of the report: the shipped source plus the tests with table doubles (see README.md).
// node tests/assemble.js <target file>
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..');
let src = fs.readFileSync(path.join(root, 'src/zaik_install_and_repair.prog.abap'), 'utf8').replace(/\r/g, '');
const from = src.indexOf('CLASS lcl_kit DEFINITION FINAL.');
const to = src.indexOf('\nENDCLASS.', from);
let def = src.slice(from, to);
// the only change to the shipped code: the tests may call private methods
if (def.split('\n  PRIVATE SECTION.').length !== 2) throw new Error('PRIVATE SECTION of LCL_KIT not found once');
def = def.replace('\n  PRIVATE SECTION.', '\n  " tests: private methods are public in this copy');
src = src.slice(0, from) + def + src.slice(to);
const files = fs.readdirSync(__dirname).filter(f => f.endsWith('.abap')).sort();
for (const f of files) src += '\n' + fs.readFileSync(path.join(__dirname, f), 'utf8').replace(/\r/g, '');
src.split('\n').forEach((l, i) => { if (l.length > 255) throw new Error('line ' + (i + 1) + ' is longer than 255 characters'); });
fs.writeFileSync(process.argv[2], src);
console.log(files.length + ' test file(s), ' + src.split('\n').length + ' lines');
