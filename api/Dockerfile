# syntax=docker/dockerfile:1
# Image chạy API CàPhê Go (Node.js 22 + Express). Xây trong thư mục api/:
#   docker build -t caphego-api .
# Chạy (bí mật truyền lúc chạy, KHÔNG nằm trong image):
#   docker run -p 3000:3000 --env-file .env caphego-api
# Lưu ý: trong container, "localhost" là chính container. DATABASE_URL phải trỏ tới máy chạy
# PostgreSQL (ví dụ tên dịch vụ trong Docker Compose), không phải localhost.

# Node 22: khớp package.json (>= 22.9) và docs/adr/001-chon-cong-nghe.md. Bản alpine cho image nhỏ;
# các gói đang dùng (express, pg, ws, swagger-ui-express) đều thuần JavaScript, không cần biên dịch.
FROM node:22-alpine

# Chạy ở chế độ chạy thật (Express giảm thông tin lỗi lộ ra ngoài).
ENV NODE_ENV=production
WORKDIR /app

# 1) Chép RIÊNG hai file khai báo thư viện rồi cài trước. Mã đổi mà thư viện không đổi
#    thì Docker dùng lại lớp đã cài (nhanh hơn nhiều).
#    npm ci: cài đúng phiên bản trong package-lock.json; --omit=dev: bỏ thư viện chỉ dùng lúc phát triển.
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

# 2) Chép mã sau. .dockerignore chặn node_modules, tests, .env... nên không lọt vào image.
#    Mã và thư viện thuộc root: user node chỉ đọc được, không sửa được mã đang chạy.
COPY . .

# 3) Từ đây chạy bằng user node (có sẵn trong image node), không chạy bằng root.
USER node

EXPOSE 3000

# Docker tự hỏi thăm API mỗi 30 giây. Dùng chính Node (fetch có sẵn) để gọi, không cần cài curl/wget.
# GET /api/v1/health trả 200 {"data":{"status":"ok"}}; không trả được 2xx trong 5 giây thì tính là hỏng.
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:' + (process.env.PORT || 3000) + '/api/v1/health').then((r) => process.exit(r.ok ? 0 : 1), () => process.exit(1))"

# Chạy thẳng bằng node (không qua npm): tín hiệu dừng (docker stop) tới thẳng tiến trình server.
CMD ["node", "src/server.js"]
