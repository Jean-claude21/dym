// Taille des fichiers Dart (spec 119) : 500 lignes au plus, code généré et tests exclus.
// Les exceptions sont des classes d'un seul tenant : leur plafond ne peut que baisser.
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';

const MAX = 500;
const EXCEPTIONS = {
  'apps/dym_admin/lib/features/ops/testing.dart': 2178,
  'packages/features/dym_chat/lib/src/chat_viewmodels.dart': 1038,
  'apps/dym_client/lib/ui/navigation.dart': 950,
  'apps/dym_client/lib/features/discovery/product/product_page_view.dart': 732,
  'packages/features/dym_chat/lib/src/testing.dart': 719,
  'packages/features/dym_auth/lib/src/auth_flow_viewmodel.dart': 661,
  'apps/dym_client/lib/features/cart/testing.dart': 623,
  'apps/dym_vendor/lib/ui/navigation.dart': 552,
  'packages/data/dym_data/lib/src/admin_repository.dart': 539,
  'packages/data/dym_data/lib/src/content_repository.dart': 517,
};
const SKIP = /\.(g|freezed|router|locator)\.dart$|\/generated\/|\/test\/|\/l10n\//;

const files = execFileSync('git', ['ls-files', '-co', '--exclude-standard', '*.dart'], { encoding: 'utf8' })
  .split('\n').filter((f) => f && !SKIP.test(f) && existsSync(f));
const errors = [];
for (const file of files) {
  const lines = readFileSync(file, 'utf8').split('\n').length - 1;
  const limit = EXCEPTIONS[file] ?? MAX;
  if (lines > limit) errors.push(`${file} : ${lines} lignes (plafond ${limit})`);
  if (file in EXCEPTIONS && lines <= MAX) errors.push(`${file} : passé sous ${MAX}, retirer son exception`);
}
if (errors.length) {
  console.error(`✗ Fichiers trop longs, à découper par sujet :\n  ${errors.join('\n  ')}`);
  process.exit(1);
}
console.log(`✓ ${files.length} fichiers Dart vérifiés, ${Object.keys(EXCEPTIONS).length} exceptions`);
