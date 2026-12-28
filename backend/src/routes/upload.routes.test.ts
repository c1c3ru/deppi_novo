import express from 'express';
import fs from 'fs';
import http from 'http';
import { AddressInfo } from 'net';
import os from 'os';
import path from 'path';
import request from 'supertest';

jest.mock('../database/db', () => ({ __esModule: true, default: jest.fn() }));

const pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'deppi-upload-'));
process.env['UPLOADS_PATH'] = pasta;

// Carregados depois de definir UPLOADS_PATH, que a rota lê ao ser importada.
// eslint-disable-next-line @typescript-eslint/no-require-imports
const uploadRoutes = require('./upload.routes').default;
// eslint-disable-next-line @typescript-eslint/no-require-imports
const db = require('../database/db').default as jest.Mock;

const app = express();
app.use('/upload', uploadRoutes);

async function esperar(condicao: () => boolean): Promise<void> {
  for (let i = 0; i < 100 && !condicao(); i++) {
    await new Promise((r) => setTimeout(r, 20));
  }
}

describe('Rotas de upload', () => {
  beforeEach(() => {
    fs.readdirSync(pasta).forEach((f) => fs.unlinkSync(path.join(pasta, f)));
    db.mockImplementation(() => ({
      insert: (dados: object) => ({ returning: async () => [dados] }),
    }));
  });

  afterAll(() => fs.rmSync(pasta, { recursive: true, force: true }));

  it('grava o PDF enviado e devolve o registro', async () => {
    const res = await request(app)
      .post('/upload/file')
      .attach('file', Buffer.from('%PDF-1.4'), {
        filename: 'edital.pdf',
        contentType: 'application/pdf',
      });

    expect(res.status).toBe(200);
    expect(res.body.original_name).toBe('edital.pdf');
    expect(fs.readFileSync(path.join(pasta, res.body.filename), 'utf8')).toBe(
      '%PDF-1.4'
    );
  });

  it('recusa tipo não permitido sem deixar arquivo na pasta', async () => {
    const res = await request(app)
      .post('/upload/file')
      .attach('file', Buffer.from('<script>'), {
        filename: 'x.html',
        contentType: 'text/html',
      });

    expect(res.status).toBe(400);
    expect(fs.readdirSync(pasta)).toEqual([]);
  });

  it('recusa arquivo acima de 15 MB e apaga o que já tinha gravado', async () => {
    const res = await request(app)
      .post('/upload/file')
      .attach('file', Buffer.alloc(15 * 1024 * 1024 + 1), {
        filename: 'grande.pdf',
        contentType: 'application/pdf',
      });

    expect(res.status).toBe(400);
    expect(fs.readdirSync(pasta)).toEqual([]);
  });

  it('apaga o arquivo parcial quando o envio é cancelado', async () => {
    const servidor = app.listen(0);
    try {
      const req = http.request({
        port: (servidor.address() as AddressInfo).port,
        path: '/upload/file',
        method: 'POST',
        headers: { 'content-type': 'multipart/form-data; boundary=xx' },
      });
      req.on('error', () => undefined);
      req.write(
        '--xx\r\nContent-Disposition: form-data; name="file"; filename="a.pdf"\r\n' +
          'Content-Type: application/pdf\r\n\r\n%PDF-1.4 parcial'
      );
      await esperar(() => fs.readdirSync(pasta).length === 1);
      expect(fs.readdirSync(pasta)).toHaveLength(1);

      req.destroy();
      await esperar(() => fs.readdirSync(pasta).length === 0);
      expect(fs.readdirSync(pasta)).toEqual([]);
    } finally {
      servidor.closeAllConnections();
      await new Promise((r) => servidor.close(r));
    }
  });
});
