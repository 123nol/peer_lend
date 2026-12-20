const http = require('node:http');

const { calculateRepayment } = require('./repayment.js');

const server = http.createServer(async (req, res) => {
    const appOrigin = 'http://127.0.0.1:8082';
    if (req.url === '/repayment-preview' && req.headers.origin === appOrigin) {
        res.setHeader('Access-Control-Allow-Origin', appOrigin);
        res.setHeader('Vary', 'Origin');
        if (req.method === 'OPTIONS') {
            res.writeHead(204, {
            'Access-Control-Allow-Methods': 'POST',
            'Access-Control-Allow-Headers': 'Content-Type',
            });
            return res.end();
            }
    }
    if (req.method === 'POST' && req.url === '/repayment-preview') {
        try {
            let body = '';
            req.setEncoding('utf8');
            for await (const chunk of req.iterator({ destroyOnReturn: false })) {
                body += chunk;
                if (Buffer.byteLength(body) > 4096) {
                    res.writeHead(413, { Connection: 'close' });
                    return res.end('Request body is too large');
                }
            }

            const inputs = JSON.parse(body);
            if (!inputs || typeof inputs !== 'object' || Array.isArray(inputs)) {
                throw new SyntaxError('Send a JSON object');
            }
            const preview = calculateRepayment(inputs);
            res.writeHead(200, { 'Content-Type': 'application/json' });
            return res.end(JSON.stringify(preview));
            } catch (error) {
            if (res.destroyed) return;
            const badInput = error instanceof SyntaxError || error instanceof RangeError;
            res.writeHead(badInput ? 400 : 500, { 'Content-Type': 'application/json' });
            return res.end(JSON.stringify({ error: badInput ? error.message : 'Preview failed' }));
        }

    }
});

server.listen(8081, '127.0.0.1', () => {
  console.log('Listening on http://127.0.0.1:8081');
});