const assert = require("node:assert/strict");
const { after, before, test } = require("node:test");
const { app } = require("../server");

let server;
let baseUrl;

before(async () => {
  server = app.listen(0);
  await new Promise((resolve) => server.once("listening", resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  await new Promise((resolve, reject) => {
    server.close((error) => error ? reject(error) : resolve());
  });
});

test("health reports the database as unavailable before connection", async () => {
  const response = await fetch(`${baseUrl}/api/health`);
  const body = await response.json();

  assert.equal(response.status, 503);
  assert.equal(body.database, "disconnected");
});

test("registration rejects invalid fields before touching the database", async () => {
  const response = await fetch(`${baseUrl}/api/auth/register`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email: "not-an-email", password: "short" }),
  });
  const body = await response.json();

  assert.equal(response.status, 400);
  assert.equal(body.message, "Kayıt bilgilerini kontrol edin.");
});

test("social endpoints reject requests without a bearer token", async () => {
  const response = await fetch(`${baseUrl}/api/users/me/social`);
  const body = await response.json();

  assert.equal(response.status, 401);
  assert.equal(body.message, "Geçerli bir Bearer token gereklidir.");
});

test("community endpoints reject requests without a bearer token", async () => {
  const paths = [
    "/api/posts",
    "/api/projects",
    "/api/messages",
    "/api/notifications",
    "/api/careers",
  ];
  const responses = await Promise.all(
    paths.map((path) => fetch(`${baseUrl}${path}`)),
  );
  const reportResponse = await fetch(`${baseUrl}/api/reports`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({}),
  });

  assert.deepEqual(responses.map((response) => response.status), [
    401, 401, 401, 401, 401,
  ]);
  assert.equal(reportResponse.status, 401);
});
