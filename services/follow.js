// The target's followers are the source of truth for follow state and counts.
async function setFollowRelationship(User, actorId, targetId, requested) {
  const target = await User.findById(targetId).select('followers').lean();
  if (!target) return null;

  const containsActor = (followers) => (followers || []).some((id) => String(id) === String(actorId));
  const wasFollowing = containsActor(target.followers);
  const desired = typeof requested === 'boolean' ? requested : !wasFollowing;
  const operation = desired ? '$addToSet' : '$pull';
  const filter = { _id: targetId, followers: desired ? { $ne: actorId } : actorId };

  // Only the request that changes the target's list creates a notification.
  let updated = await User.findOneAndUpdate(filter, {
    [operation]: { followers: actorId },
  }, { new: true, projection: { followers: 1 } }).lean();
  const changed = Boolean(updated);
  if (!updated) updated = await User.findById(targetId).select('followers').lean();
  if (!updated) return null;

  const followed = containsActor(updated.followers);
  // Repair the reverse list even when a previous request already changed the target.
  await User.updateOne({ _id: actorId }, {
    [followed ? '$addToSet' : '$pull']: { following: targetId },
  });
  return { followed, followersCount: (updated.followers || []).length, changed };
}

module.exports = { setFollowRelationship };
