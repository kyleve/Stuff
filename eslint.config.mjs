import js from '@eslint/js';
import tseslint from 'typescript-eslint';
import astro from 'eslint-plugin-astro';

const typescript = ['Web/*/**/*.ts'];
export default [
    { ignores: ['**/node_modules/**', '**/.astro/**', '**/.build/**', '**/dist/**', '**/test-results/**'] },
    ...tseslint.configs.recommendedTypeChecked.map(config => ({ ...config, files: typescript })),
    {
        files: typescript,
        languageOptions: { parserOptions: { projectService: true, tsconfigRootDir: import.meta.dirname } },
    },
    ...astro.configs.recommended,
    {
        files: ['**/*.mjs'],
        ...js.configs.recommended,
        languageOptions: { globals: { process: 'readonly', Buffer: 'readonly', console: 'readonly', URL: 'readonly' } },
    },
];
