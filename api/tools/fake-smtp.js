// Máy chủ SMTP GIẢ để thử và để dùng khi phát triển: nhận email nhưng không gửi đi đâu cả.
// Dùng cho bài kiểm tra tự động (tests/) và cho "hộp thư thử" (tools/dev-inbox.js).
// Không mã hóa, chỉ nên chạy trên máy này (127.0.0.1).
import net from 'node:net';

// Trả về { server, port, close }. onMail({ from, to, subject, text }) được gọi mỗi khi nhận được một email.
export function startFakeSmtp({ port = 0, host = '127.0.0.1', onMail, requireAuth = null } = {}) {
  const server = net.createServer((socket) => {
    let mailFrom = null;
    let rcpt = null;
    let inData = false;
    let data = '';
    let buffer = '';
    let authed = !requireAuth;
    const say = (line) => socket.write(`${line}\r\n`);

    const finishMail = () => {
      const [head, ...rest] = data.split('\r\n\r\n');
      const body = rest.join('\r\n\r\n');
      const header = (name) => (head.match(new RegExp(`^${name}: (.*)$`, 'im')) ?? [])[1] ?? '';
      const subjectRaw = header('Subject');
      const b64 = /^=\?UTF-8\?B\?(.*)\?=$/i.exec(subjectRaw);
      const text = /base64/i.test(head) ? Buffer.from(body.replace(/\r\n/g, ''), 'base64').toString('utf8') : body;
      onMail?.({ from: mailFrom, to: rcpt, subject: b64 ? Buffer.from(b64[1], 'base64').toString('utf8') : subjectRaw, text });
    };

    const handleLine = (line) => {
      if (inData) {
        if (line === '.') { inData = false; finishMail(); data = ''; return say('250 Da nhan'); }
        data += `${line.startsWith('..') ? line.slice(1) : line}\r\n`;
        return undefined;
      }
      const cmd = line.toUpperCase();
      if (cmd.startsWith('EHLO') || cmd.startsWith('HELO')) {
        return socket.write(`250-fake-smtp\r\n${requireAuth ? '250-AUTH PLAIN\r\n' : ''}250 8BITMIME\r\n`);
      }
      if (cmd.startsWith('AUTH PLAIN')) {
        const [, user, pass] = Buffer.from(line.slice(11).trim(), 'base64').toString('utf8').split('\0');
        authed = Boolean(requireAuth) && user === requireAuth.user && pass === requireAuth.pass;
        return say(authed ? '235 Da dang nhap' : '535 Sai tai khoan');
      }
      if (cmd.startsWith('MAIL FROM:')) {
        if (!authed) return say('530 Can dang nhap');
        mailFrom = line.slice(10).replace(/[<>\s]/g, '');
        return say('250 OK');
      }
      if (cmd.startsWith('RCPT TO:')) { rcpt = line.slice(8).replace(/[<>\s]/g, ''); return say('250 OK'); }
      if (cmd === 'DATA') { inData = true; return say('354 Gui di, ket thuc bang dong co dau cham'); }
      if (cmd === 'QUIT') { say('221 Tam biet'); return socket.end(); }
      return say('502 Khong ho tro');
    };

    say('220 fake-smtp san sang');
    socket.on('data', (chunk) => {
      buffer += chunk.toString('utf8');
      let nl;
      while ((nl = buffer.indexOf('\r\n')) !== -1) { const line = buffer.slice(0, nl); buffer = buffer.slice(nl + 2); handleLine(line); }
    });
    socket.on('error', () => {});
  });

  return new Promise((resolve) => {
    server.listen(port, host, () => resolve({
      server,
      port: server.address().port,
      close: () => new Promise((done) => { server.closeAllConnections?.(); server.close(done); }),
    }));
  });
}
