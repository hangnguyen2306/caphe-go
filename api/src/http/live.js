// Nhận và kiểm: kênh báo tin trực tiếp bằng WebSocket (docs/api.md, mục "Báo tin trực tiếp").
//
// 1. App nối vào ws(s)://<máy chủ>/api/v1/live.
// 2. Tin ĐẦU TIÊN phải là vé đăng nhập: {"type":"auth","access_token":"...","watch":[10,11]}.
//    Không đặt vé trên địa chỉ (địa chỉ hay bị ghi vào nhật ký), và trình duyệt không gửi được
//    header Authorization khi mở WebSocket. Quá 5 giây chưa có vé, vé sai, hết hạn: đóng kênh.
// 3. Đúng vé: gửi "ready", rồi trạng thái hiện tại của các đơn trong `watch` (chỉ đơn của chính
//    người này). Sau đó mỗi khi đơn của người này đổi trạng thái thì gửi tin "changed".
// 4. Vé hết hạn giữa chừng: đóng kênh; app đổi vé rồi nối lại (và nhận lại trạng thái hiện tại).
import { WebSocketServer } from 'ws';
import { config } from '../config.js';
import { findUserById } from '../data/auth.js';
import { findOrderById } from '../data/orders.js';
import { listenToUser, toStatusMessage } from '../logic/order-events.js';
import { verifyAccessToken } from '../logic/tokens.js';

export const LIVE_PATH = '/api/v1/live';

// Mã đóng kênh riêng của CàPhê Go (dải 4000–4999 dành cho ứng dụng).
export const CLOSE_CODES = {
  BAD_MESSAGE: 4400, // tin gửi lên sai dạng
  UNAUTHENTICATED: 4401, // thiếu vé, vé sai, vé hết hạn, quá giờ chưa gửi vé
  FORBIDDEN: 4403, // không phải tài khoản khách
};

const MAX_WATCH = 20; // tối đa số đơn xin trạng thái hiện tại trong một lần nối
const MAX_MESSAGE_BYTES = 4 * 1024;

const send = (ws, message) => {
  if (ws.readyState === ws.OPEN) ws.send(JSON.stringify(message));
};

// Báo lỗi bằng câu tiếng Việt (cùng khuôn lỗi của API) rồi đóng kênh.
function refuse(ws, closeCode, code, message) {
  send(ws, { type: 'error', error: { code, message } });
  ws.close(closeCode, code);
}

// Đọc danh sách đơn muốn xem. Không gửi thì coi như rỗng. Sai dạng thì null.
function readWatch(value) {
  if (value === undefined) return [];
  if (!Array.isArray(value) || value.length > MAX_WATCH) return null;
  if (!value.every((id) => Number.isInteger(id) && id >= 1 && id <= 2147483647)) return null;
  return [...new Set(value)];
}

// Gắn kênh vào máy chủ HTTP (cái mà app.listen() trả về). Hai tham số giờ chỉ bài kiểm tra mới thay.
export function attachLiveChannel(server, { authTimeoutMs = 5000, pingIntervalMs = 30_000 } = {}) {
  const wss = new WebSocketServer({ noServer: true, maxPayload: MAX_MESSAGE_BYTES });

  server.on('upgrade', (req, socket, head) => {
    const { pathname } = new URL(req.url, 'http://localhost');
    if (pathname !== LIVE_PATH) {
      socket.end('HTTP/1.1 404 Not Found\r\nConnection: close\r\nContent-Length: 0\r\n\r\n');
      return;
    }
    wss.handleUpgrade(req, socket, head, (ws) => onConnection(ws, authTimeoutMs));
  });

  // Hỏi thăm định kỳ: kết nối chết (mất sóng, tắt máy) thì dọn đi, không giữ mãi.
  const heartbeat = setInterval(() => {
    for (const ws of wss.clients) {
      if (!ws.isAlive) {
        ws.terminate();
        continue;
      }
      ws.isAlive = false;
      ws.ping();
    }
  }, pingIntervalMs);
  heartbeat.unref();
  server.on('close', () => {
    clearInterval(heartbeat);
    for (const ws of wss.clients) ws.terminate();
  });

  return wss;
}

function onConnection(ws, authTimeoutMs) {
  ws.isAlive = true;
  ws.on('pong', () => {
    ws.isAlive = true;
  });

  let stopListening = null;
  let expiryTimer = null;
  const authTimer = setTimeout(() => {
    refuse(ws, CLOSE_CODES.UNAUTHENTICATED, 'UNAUTHENTICATED', 'Bạn cần gửi vé đăng nhập ngay khi nối kênh.');
  }, authTimeoutMs);

  ws.on('close', () => {
    clearTimeout(authTimer);
    clearTimeout(expiryTimer);
    stopListening?.();
  });
  ws.on('error', () => {}); // lỗi đường truyền: 'close' sẽ dọn dẹp

  // Chỉ đọc tin đầu tiên (vé). Các tin sau không dùng tới, bỏ qua.
  ws.once('message', async (raw, isBinary) => {
    clearTimeout(authTimer);
    try {
      let message = null;
      try {
        message = isBinary ? null : JSON.parse(raw.toString('utf8'));
      } catch {
        message = null;
      }
      if (message?.type !== 'auth' || typeof message.access_token !== 'string') {
        return refuse(
          ws,
          CLOSE_CODES.UNAUTHENTICATED,
          'UNAUTHENTICATED',
          'Tin đầu tiên phải là vé đăng nhập: {"type":"auth","access_token":"..."}.',
        );
      }

      // Vé phải đúng chữ ký, còn hạn; tài khoản còn tồn tại; vai trò lấy từ cơ sở dữ liệu.
      const payload = verifyAccessToken(message.access_token, config.authSecret);
      const user = payload ? await findUserById(payload.sub) : null;
      if (!user) return refuse(ws, CLOSE_CODES.UNAUTHENTICATED, 'UNAUTHENTICATED', 'Bạn cần đăng nhập lại.');
      if (user.role !== 'customer') {
        return refuse(ws, CLOSE_CODES.FORBIDDEN, 'FORBIDDEN', 'Bạn không có quyền làm việc này.');
      }
      const watch = readWatch(message.watch);
      if (!watch) {
        return refuse(
          ws,
          CLOSE_CODES.BAD_MESSAGE,
          'VALIDATION_FAILED',
          `"watch" phải là danh sách tối đa ${MAX_WATCH} số đơn (số nguyên dương).`,
        );
      }
      if (ws.readyState !== ws.OPEN) return; // app đã đóng trong lúc kiểm vé

      // Nghe tin TRƯỚC rồi mới đọc trạng thái hiện tại, để không lọt tin đổi xảy ra ở giữa.
      // Đơn nào vừa có tin "changed" trong lúc đọc thì không gửi trạng thái đã đọc (có thể cũ hơn).
      let changedWhileLoading = new Set();
      stopListening = listenToUser(user.id, (statusMessage) => {
        changedWhileLoading?.add(statusMessage.data.order_id);
        send(ws, statusMessage);
      });
      expiryTimer = setTimeout(() => {
        refuse(ws, CLOSE_CODES.UNAUTHENTICATED, 'UNAUTHENTICATED', 'Vé đăng nhập đã hết hạn, bạn nối lại bằng vé mới.');
      }, payload.exp * 1000 - Date.now());

      send(ws, { type: 'ready', data: { watch } });
      for (const orderId of watch) {
        const order = await findOrderById(orderId);
        // Đơn không có hoặc của người khác: im lặng bỏ qua, không lộ đơn có tồn tại hay không.
        if (!order || order.user_id !== user.id || changedWhileLoading.has(order.id)) continue;
        send(ws, toStatusMessage(order, 'current'));
      }
      changedWhileLoading = null; // đọc xong: thôi ghi nhớ
    } catch (error) {
      console.error('Kênh báo tin trực tiếp lỗi:', error);
      refuse(ws, 1011, 'SERVER_ERROR', 'Máy chủ đang gặp sự cố, thử lại sau.');
    }
  });
}
