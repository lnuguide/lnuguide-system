'use strict';

function validGuidanceIdentity(actor) {
  return Boolean(actor && actor.role === 'guidance' &&
    typeof actor.uid === 'string' && actor.uid &&
    typeof actor.email === 'string' && actor.email &&
    !actor.email.includes('/') && actor.email === actor.email.trim().toLowerCase());
}

function isActiveGuidance(actor, staff) {
  return Boolean(validGuidanceIdentity(actor) && staff &&
    staff.uid === actor.uid && staff.active === true &&
    ['head_guidance_counselor', 'guidance_personnel'].includes(staff.role));
}

async function readActiveGuidance(db, actor, transaction) {
  if (!validGuidanceIdentity(actor)) return false;
  const ref = db.collection('staff').doc(actor.email);
  const staff = await (transaction ? transaction.get(ref) : ref.get());
  return isActiveGuidance(actor, staff.exists ? staff.data() : null);
}

class GuidanceAuthorizationError extends Error {}

async function requireActiveGuidance(db, actor, transaction) {
  if (!await readActiveGuidance(db, actor, transaction)) {
    throw new GuidanceAuthorizationError('Guidance account is inactive or unauthorized.');
  }
}

module.exports = {
  isActiveGuidance, readActiveGuidance, requireActiveGuidance,
  GuidanceAuthorizationError,
};
