import process from 'node:process';

function readHidden(promptText) {
  const input = process.stdin;
  if (!input.isTTY || typeof input.setRawMode !== 'function') return Promise.resolve(null);

  process.stdout.write(promptText);
  input.setRawMode(true);
  input.setEncoding('utf8');
  input.resume();

  return new Promise((resolve) => {
    let value = '';
    const finish = (result) => {
      input.off('data', onData);
      input.setRawMode(false);
      process.stdout.write('\n');
      resolve(result);
    };
    const onData = (chunk) => {
      for (const char of chunk) {
        if (char === '\u0003') return finish(null);
        if (char === '\r' || char === '\n') return finish(value);
        if (char === '\u007f' || char === '\b') {
          value = value.slice(0, -1);
        } else if (char >= ' ') {
          value += char;
        }
      }
    };
    input.on('data', onData);
  });
}

/** Explicitly authorizes at most one login request in this test's isolated context. */
export async function promptForTestCredentials() {
  const approval = await readHidden(
    'Type ALLOW ONE TEST LOGIN POST to enable one local test-account login for this context (input hidden): ',
  );
  if (approval !== 'ALLOW ONE TEST LOGIN POST') return null;

  const email = await readHidden('Dedicated test patient email (input hidden): ');
  if (!email) return null;
  const password = await readHidden('Dedicated test patient password (input hidden): ');
  if (!password) return null;

  return { email: email.trim(), password };
}
