// Tính toán: giới hạn số lần theo khóa (ví dụ theo địa chỉ IP) trong một khoảng thời gian trượt.
// Lưu trong bộ nhớ của tiến trình: tắt server là đếm lại từ đầu, và chạy nhiều server thì mỗi server đếm riêng.
// (Giới hạn theo email thì lưu trong cơ sở dữ liệu, xem data/auth.js.)

const MAX_KEYS = 10_000; // chặn bộ nhớ phình ra khi bị gửi từ rất nhiều địa chỉ

export function createRateLimiter({ max, windowSeconds, now = () => Date.now() }) {
  const hits = new Map(); // khóa -> các thời điểm (ms) đã tính, cũ nhất ở đầu

  function prune(key, nowMs) {
    const list = (hits.get(key) ?? []).filter((t) => nowMs - t < windowSeconds * 1000);
    if (list.length > 0) hits.set(key, list);
    else hits.delete(key);
    return list;
  }

  return {
    // Chỉ xem còn được hay không, KHÔNG tính thêm lần nào. Trả { ok: true } hoặc { ok: false, retryAfterSeconds }.
    peek(key) {
      const nowMs = now();
      const list = prune(key, nowMs);
      if (list.length < max) return { ok: true };
      const freeAt = list[list.length - max] + windowSeconds * 1000;
      return { ok: false, retryAfterSeconds: Math.max(1, Math.ceil((freeAt - nowMs) / 1000)) };
    },

    // Tính một lần xin. Trả { ok: true } hoặc { ok: false, retryAfterSeconds }. Bị từ chối thì KHÔNG tính thêm.
    hit(key) {
      const nowMs = now();
      const list = prune(key, nowMs);
      if (list.length >= max) {
        const freeAt = list[list.length - max] + windowSeconds * 1000;
        return { ok: false, retryAfterSeconds: Math.max(1, Math.ceil((freeAt - nowMs) / 1000)) };
      }
      if (hits.size >= MAX_KEYS) {
        for (const k of hits.keys()) prune(k, nowMs); // dọn khóa đã hết hạn trước
        if (hits.size >= MAX_KEYS) hits.delete(hits.keys().next().value); // vẫn đầy thì bỏ khóa cũ nhất
      }
      list.push(nowMs);
      hits.set(key, list);
      return { ok: true };
    },
  };
}
