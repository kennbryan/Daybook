// Deletes a Daybook account for people who no longer have the app. It signs in
// as that person, so firestore.rules apply here too.
const project = 'daybook-26ea9';
// Identifies the Firebase project, like in the app. It gives no access by itself.
const key = 'AIzaSyDQcCRS1oV1BZuxBo-x4J4Lfjo-loFE4Q4';
const auth = 'https://identitytoolkit.googleapis.com/v1/accounts:';
const documents = `projects/${project}/databases/(default)/documents`;
const firestore = 'https://firestore.googleapis.com/v1/';

async function call(url, body, token) {
  const answer = await fetch(url, {
    method: body ? 'POST' : 'GET',
    headers: {'content-type': 'application/json', ...(token && {authorization: `Bearer ${token}`})},
    body: body && JSON.stringify(body),
  });
  const data = await answer.json();
  if (!answer.ok) throw new Error(data.error?.message ?? answer.status);
  return data;
}

async function deleteAccount(email, password) {
  const {localId, idToken} = await call(`${auth}signInWithPassword?key=${key}`, {email, password, returnSecureToken: true});
  const me = `${documents}/users/${localId}`;
  const remove = (names) => call(`${firestore}${documents}:commit`, {writes: names.map((name) => ({delete: name}))}, idToken);
  for (const kind of ['habits', 'logs', 'journals']) {
    for (;;) {
      const page = await call(`${firestore}${me}/${kind}?pageSize=300&mask.fieldPaths=date`, null, idToken);
      if (!page.documents?.length) break;
      await remove(page.documents.map((d) => d.name));
    }
  }
  const [{found}] = await call(`${firestore}${documents}:batchGet`, {documents: [me]}, idToken);
  const username = found?.fields.username?.stringValue;
  await remove([me, ...(username ? [`${documents}/usernames/${username}`] : [])]);
  await call(`${auth}delete?key=${key}`, {idToken});
}

function explain(error) {
  if (/INVALID_LOGIN_CREDENTIALS|INVALID_PASSWORD|EMAIL_NOT_FOUND|INVALID_EMAIL/.test(error.message)) return 'Invalid email or password.';
  if (/TOO_MANY_ATTEMPTS/.test(error.message)) return 'Too many attempts. Try again later.';
  return 'Something went wrong. Check your connection and try again.';
}

if (typeof document !== 'undefined') {
  const form = document.querySelector('form');
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    const button = form.querySelector('button');
    const message = document.getElementById('message');
    button.disabled = true;
    message.textContent = 'Deleting…';
    try {
      await deleteAccount(form.email.value.trim(), form.password.value);
      form.reset();
      message.textContent = 'Your account is deleted.';
    } catch (error) {
      message.textContent = explain(error);
      button.disabled = false;
    }
  });
}
