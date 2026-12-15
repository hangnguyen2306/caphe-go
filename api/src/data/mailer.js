// Đọc ghi dữ liệu (cổng ra ngoài): gửi email qua SMTP. Chỉ dùng thư viện có sẵn của Node, không thêm gói.
// Thông tin kết nối đọc từ biến môi trường (config.smtp). Hàm này KHÔNG ghi nội dung email (có mã 6 số) ra nhật ký.
import net from 'node:net';
import tls from 'node:tls';
import { randomUUID } from 'node:crypto';
import { config } from '../config.js';

const TIMEOUT_MS = 15_000;
const isLoopback = (host) => ['127.0.0.1', '::1', 'localhost'].includes(host);

// Đọc từng "câu trả lời" của máy chủ SMTP (có thể nhiều dòng: "250-..." rồi "250 ...").
function createReader(socket) {
  let buffer = '';
  let waiting = null;
  let failure = null;
  const replies = [];
  const lines = [];

  const flush = () => {
    let nl;
    while ((nl = buffer.indexOf('\r\n')) !== -1) {
      const line = buffer.slice(0, nl);
      buffer = buffer.slice(nl + 2);
      lines.push(line);
      if (/^\d{3} /.test(line)) { // dòng cuối của một câu trả lời
        replies.push({ code: Number(line.slice(0, 3)), lines: lines.splice(0) });
      }
    }
    if (waiting && replies.length > 0) { const w = waiting; waiting = null; w.resolve(replies.shift()); }
    else if (waiting && failure) { const w = waiting; waiting = null; w.reject(failure); }
  };
  socket.on('data', (chunk) => { buffer += chunk.toString('utf8'); flush(); });
  const fail = (error) => { failure = error; flush(); };
  socket.on('error', fail);
  socket.on('timeout', () => { fail(new Error('Máy chủ email trả lời quá chậm.')); socket.destroy(); });
  socket.on('close', () => fail(new Error('Máy chủ email đóng kết nối giữa chừng.')));

  return {
    next: () => new Promise((resolve, reject) => {
      if (replies.length > 0) return resolve(replies.shift());
      if (failure) return reject(failure);
      waiting = { resolve, reject };
    }),
  };
}

const connect = (options) => new Promise((resolve, reject) => {
  const socket = options.secure
    ? tls.connect({ host: options.host, port: options.port, servername: options.host })
    : net.connect({ host: options.host, port: options.port });
  socket.setTimeout(TIMEOUT_MS);
  socket.once(options.secure ? 'secureConnect' : 'connect', () => resolve(socket));
  socket.once('error', reject);
});

async function session(socket, { host, user, pass, from, to, message, secure }) {
  let io = { socket, reader: createReader(socket) };
  const send = (line) => io.socket.write(`${line}\r\n`);
  const expect = async (...codes) => {
    const reply = await io.reader.next();
    if (!codes.includes(reply.code)) throw new Error(`Máy chủ email từ chối (${reply.code}): ${reply.lines.join(' ').slice(0, 120)}`);
    return reply;
  };

  await expect(220);
  send('EHLO caphego.local');
  let caps = (await expect(250)).lines.join('\n').toUpperCase();

  if (!secure) {
    if (caps.includes('STARTTLS')) {
      send('STARTTLS');
      await expect(220);
      io.socket.removeAllListeners('data'); // bộ đọc cũ không được đọc dữ liệu đã mã hóa
      const upgraded = tls.connect({ socket: io.socket, servername: host });
      await new Promise((resolve, reject) => { upgraded.once('secureConnect', resolve); upgraded.once('error', reject); });
      upgraded.setTimeout(TIMEOUT_MS);
      io = { socket: upgraded, reader: createReader(upgraded) };
      send('EHLO caphego.local');
      caps = (await expect(250)).lines.join('\n').toUpperCase();
    } else if (!isLoopback(host)) {
      // Không gửi mật khẩu hay nội dung email qua đường không mã hóa tới máy chủ ở xa.
      throw new Error('Máy chủ email không hỗ trợ mã hóa (STARTTLS), không gửi.');
    }
  }

  if (user) {
    send(`AUTH PLAIN ${Buffer.from(`\0${user}\0${pass ?? ''}`).toString('base64')}`);
    await expect(235);
  }
  send(`MAIL FROM:<${from}>`);
  await expect(250);
  send(`RCPT TO:<${to}>`);
  await expect(250, 251);
  send('DATA');
  await expect(354);
  io.socket.write(`${message.replace(/^\./gm, '..')}\r\n.\r\n`); // dòng bắt đầu bằng dấu chấm phải nhân đôi dấu chấm
  await expect(250);
  send('QUIT');
  io.socket.end();
}

const encodeHeader = (text) => `=?UTF-8?B?${Buffer.from(text, 'utf8').toString('base64')}?=`;
const wrap64 = (b64) => b64.match(/.{1,76}/g).join('\r\n');

function buildMessage({ from, to, subject, text }) {
  return [
    `From: ${from}`,
    `To: ${to}`,
    `Subject: ${encodeHeader(subject)}`,
    `Date: ${new Date().toUTCString()}`,
    `Message-ID: <${randomUUID()}@caphego.local>`,
    'MIME-Version: 1.0',
    'Content-Type: text/plain; charset=UTF-8',
    'Content-Transfer-Encoding: base64',
    '',
    wrap64(Buffer.from(text, 'utf8').toString('base64')),
  ].join('\r\n');
}

async function sendMail(mail, smtp = config.smtp) {
  if (!smtp.host) throw new Error('Chưa cấu hình gửi email (thiếu SMTP_HOST).');
  if (!smtp.from) throw new Error('Chưa cấu hình gửi email (thiếu MAIL_FROM).');
  if (/[\r\n<>]/.test(mail.to) || /[\r\n]/.test(smtp.from)) throw new Error('Địa chỉ email không hợp lệ.');
  const from = smtp.from.replace(/^.*<([^>]+)>.*$/, '$1');
  const socket = await connect(smtp);
  try {
    await session(socket, {
      host: smtp.host, user: smtp.user, pass: smtp.pass, secure: smtp.secure,
      from, to: mail.to,
      message: buildMessage({ from: smtp.from, to: mail.to, subject: mail.subject, text: mail.text }),
    });
  } finally {
    socket.destroy();
  }
}

// Gửi mã 6 số. Ném lỗi nếu không gửi được; câu lỗi KHÔNG chứa mã.
export function sendOtpEmail(email, code, ttlMinutes, smtp) {
  return sendMail(
    {
      to: email,
      subject: 'Mã đăng nhập CàPhê Go',
      text: `Mã đăng nhập CàPhê Go của bạn là: ${code}\n\nMã có hiệu lực trong ${ttlMinutes} phút và chỉ dùng được một lần.\nNếu bạn không yêu cầu mã này, hãy bỏ qua email này.\n`,
    },
    smtp,
  );
}
