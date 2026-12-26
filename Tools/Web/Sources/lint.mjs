import { spawnSync } from 'node:child_process';
import pkg from '../../../package.json' with { type: 'json' };

const paths = pkg.workspaces;
if (!paths.length || paths.some(path => !/^Web\/[A-Za-z0-9_-]+$/.test(path))) {
    throw new Error('Expected literal Web workspace paths');
}
const tool = process.argv[2];
const inputs = {
    eslint: [...paths, 'Tools/Web/**/*.mjs', '*.config.mjs'],
    stylelint: paths.map(path => `${path}/src/**/*.css`),
}[tool];

const result = spawnSync(tool, [...inputs, '--max-warnings', '0'], { stdio: 'inherit' });
if (result.error) throw result.error;
process.exitCode = result.status ?? 1;
