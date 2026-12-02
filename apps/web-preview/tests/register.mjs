// Lets node run the app's TypeScript with its extensionless imports: node --experimental-strip-types --import ./tests/register.mjs --test tests/*.test.ts
import { register } from 'node:module';
register('./resolve-hooks.mjs', import.meta.url);
