import http from 'node:http';
import { readFile } from 'node:fs/promises';

const port = Number(process.env.PORT || 3000);
const server = http.createServer(async (_request, response) => {
  try {
    const page = await readFile(new URL('./public/chatify.html', import.meta.url));
    response.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' });
    response.end(page);
  } catch (error) {
    response.writeHead(500, { 'content-type': 'text/plain; charset=utf-8' });
    response.end(`CHATIFY local app could not load: ${error.message}`);
  }
});
server.listen(port, '127.0.0.1', () => console.log(`CHATIFY is ready at http://localhost:${port}`));
