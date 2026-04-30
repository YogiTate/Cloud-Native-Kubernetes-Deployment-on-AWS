const http = require('http');

const PORT = process.env.PORT || 3000;
const VERSION = process.env.APP_VERSION || '1.0.0';
const HOSTNAME = require('os').hostname();

const server = http.createServer((req, res) => {
  if (req.url === '/healthz') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    return res.end(JSON.stringify({ status: 'ok' }));
  }
  if (req.url === '/ready') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    return res.end(JSON.stringify({ ready: true }));
  }
  res.writeHead(200, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({
    message: 'Cloud-Native Kubernetes Deployment on AWS',
    version: VERSION,
    pod: HOSTNAME,
    timestamp: new Date().toISOString(),
  }));
});

server.listen(PORT, () => {
  console.log(`Server v${VERSION} listening on :${PORT} (pod=${HOSTNAME})`);
});

const shutdown = (signal) => {
  console.log(`Received ${signal}, shutting down gracefully`);
  server.close(() => process.exit(0));
};
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
