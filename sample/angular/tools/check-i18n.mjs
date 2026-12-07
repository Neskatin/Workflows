import { readFileSync } from 'node:fs';

const [, , sourcePath, ...translationPaths] = process.argv;

if (!sourcePath || translationPaths.length === 0) {
  console.error('Usage: node tools/check-i18n.mjs <source.xlf> <translation.xlf> [...]');
  process.exit(1);
}

const getMessages = (filePath) => {
  const content = readFileSync(filePath, 'utf8');
  return [
    ...content.matchAll(/<trans-unit\b[^>]*\bid="([^"]+)"[^>]*>([\s\S]*?)<\/trans-unit>/g),
  ].map(([, id, body]) => ({
    id,
    hasTarget: /<target\b[^>]*>\s*[\s\S]*?\S[\s\S]*?<\/target>/.test(body),
  }));
};

const sourceIds = getMessages(sourcePath)
  .map((message) => message.id)
  .sort();
let hasError = false;

for (const translationPath of translationPaths) {
  const translationMessages = getMessages(translationPath);
  const translationIds = translationMessages.map((message) => message.id).sort();
  const missing = sourceIds.filter((id) => !translationIds.includes(id));
  const stale = translationIds.filter((id) => !sourceIds.includes(id));
  const untranslated = translationMessages
    .filter((message) => sourceIds.includes(message.id) && !message.hasTarget)
    .map((message) => message.id);

  if (missing.length > 0 || stale.length > 0 || untranslated.length > 0) {
    hasError = true;
    console.error(`Translation catalog is out of sync: ${translationPath}`);

    for (const id of missing) {
      console.error(`  missing: ${id}`);
    }

    for (const id of stale) {
      console.error(`  stale: ${id}`);
    }

    for (const id of untranslated) {
      console.error(`  untranslated: ${id}`);
    }
  }
}

if (hasError) {
  process.exit(1);
}

console.log(`i18n catalogs are in sync (${sourceIds.length} messages).`);
