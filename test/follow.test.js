const test = require('node:test');
const assert = require('node:assert/strict');
const { setFollowRelationship } = require('../services/follow');

function fakeUsers() {
  const users = new Map(['alice', 'bob', 'carol'].map((id) => [id, { _id: id, followers: [], following: [] }]));
  const apply = (user, update) => {
    for (const [operation, fields] of Object.entries(update)) {
      for (const [field, value] of Object.entries(fields)) {
        if (operation === '$addToSet' && !user[field].includes(value)) user[field].push(value);
        if (operation === '$pull') user[field] = user[field].filter((id) => id !== value);
      }
    }
  };
  const User = {
    findById(id) {
      return { select() { return this; }, async lean() { return users.get(id) ?? null; } };
    },
    findOneAndUpdate(filter, update) {
      return { async lean() {
        const user = users.get(filter._id);
        if (!user) return null;
        const matches = typeof filter.followers === 'object'
          ? !user.followers.includes(filter.followers.$ne)
          : user.followers.includes(filter.followers);
        if (!matches) return null;
        apply(user, update);
        return { ...user, followers: [...user.followers] };
      } };
    },
    async updateOne(filter, update) { apply(users.get(filter._id), update); },
  };
  return { User, users };
}

test('followers increase once per account and decrease on unfollow', async () => {
  const { User, users } = fakeUsers();
  assert.deepEqual(await setFollowRelationship(User, 'alice', 'carol', true), { followed: true, followersCount: 1, changed: true });
  assert.deepEqual(await setFollowRelationship(User, 'bob', 'carol', true), { followed: true, followersCount: 2, changed: true });
  assert.deepEqual(await setFollowRelationship(User, 'alice', 'carol', true), { followed: true, followersCount: 2, changed: false });
  assert.deepEqual(users.get('alice').following, ['carol']);
  assert.deepEqual(await setFollowRelationship(User, 'alice', 'carol', false), { followed: false, followersCount: 1, changed: true });
  assert.deepEqual(users.get('alice').following, []);
});

test('repairs reverse lists and handles missing users', async () => {
  const { User, users } = fakeUsers();
  users.get('carol').followers.push('alice');
  assert.equal((await setFollowRelationship(User, 'alice', 'carol', true)).changed, false);
  assert.deepEqual(users.get('alice').following, ['carol']);
  assert.equal(await setFollowRelationship(User, 'alice', 'missing', true), null);
});
