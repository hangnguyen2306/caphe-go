import express from 'express';

const port = Number(process.env.PORT) || 3000;
const app = express();

app.get('/api/v1/health', (req, res) => {
  res.json({ data: { status: 'ok' } });
});

// Chỉ nhận kết nối từ chính máy này. Máy ảo Android vẫn gọi được qua 10.0.2.2.
app.listen(port, '127.0.0.1', (error) => {
  if (error) throw error;
  console.log(`Server: http://localhost:${port}/api/v1/health`);
});
