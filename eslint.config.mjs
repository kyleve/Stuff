import js from '@eslint/js';
import tseslint from 'typescript-eslint';
import astro from 'eslint-plugin-astro';

export default [
    { ignores: ['**/node_modules/**', '**/.astro/**', '**/.build/**', '**/dist/**', '**/test-results/**'] },
    ...tseslint.configs.recommendedTypeChecked.map(config => ({
        ...config,
        files: ['Web/*/**/*.ts'],
    })),
    {
        files: ['Web/*/**/*.ts'],
        languageOptions: { parserOptions: { projectService: true, tsconfigRootDir: import.meta.dirname } },
    },
    ...astro.configs.recommended,
    {
        files: ['**/*.mjs'],
        ...js.configs.recommended,
        languageOptions: { globals: { process: 'readonly', Buffer: 'readonly', console: 'readonly', URL: 'readonly' } },
    },
];
