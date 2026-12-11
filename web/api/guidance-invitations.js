'use strict';

const { admin, db } = require('./_lib');
const { createGuidanceAccessHandler } = require('./_guidance_access_handler');
const { createRetiredInvitationsHandler } = require('./_retired_invitations_handler');

module.exports = createRetiredInvitationsHandler({
  guidanceAccess: createGuidanceAccessHandler({ auth: admin.auth(), db }),
});
