'use strict';

function createRetiredInvitationsHandler({ guidanceAccess }) {
  return async (req, res) => {
    if (req.method === 'POST' && req.body && req.body.action === 'capabilities') {
      const legacy = {
        setHeader: (...args) => res.setHeader(...args),
        status(code) { res.status(code); return this; },
        json(body) {
          return res.json(body && body.canManageStudentStatus === true ? { isHead: false } : body);
        },
        end: () => res.end(),
      };
      return guidanceAccess(req, legacy);
    }
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('Cache-Control', 'no-store');
    if (req.method === 'OPTIONS') return res.status(204).end();
    if (req.method !== 'POST') return res.status(405).json({ message: 'Method not allowed.' });
    return res.status(410).json({ message: 'Guidance invitations are no longer available.' });
  };
}

module.exports = { createRetiredInvitationsHandler };
