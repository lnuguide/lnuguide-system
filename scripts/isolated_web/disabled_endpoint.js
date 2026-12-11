'use strict';

module.exports = (req, res) => {
  res.setHeader('Cache-Control', 'no-store');
  return res.status(503).json({
    error: 'isolated_service_disabled',
    message: 'This service is disabled in the isolated test environment.',
  });
};
