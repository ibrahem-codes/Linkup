## Chat server (OpenAI) for Flutter app

This server keeps the OpenAI API key off the mobile app.

### Setup

1) Copy env file:

- Copy `.env.example` → `.env`
- Put your key in `OPENAI_API_KEY`

2) Install deps:

```bash
cd server
npm install
```

3) Run:

```bash
npm run dev
```

### Endpoints

- `GET /health` → `{ ok: true }`
- `POST /chat` → `{ response: "..." }`
- `POST /admin/login` → `{ token: "..." }`
- `GET /admin/users` → `{ users: [...] }` (requires admin token)
- `POST /admin/users` → `{ ok: true, id: "..." }` (requires admin token)
- `GET /admin/posts` → `{ posts: [...] }` (requires admin token)
- `GET /admin/comments` → `{ comments: [...] }` (requires admin token)

Body example:

```json
{ "message": "مرحبا", "language": "ar", "history": [] }
```

### Admin setup

Add these to `server/.env` (see `.env.example`):

- `SUPABASE_URL` (مثل `https://xxx.supabase.co`)
- `SUPABASE_SERVICE_ROLE_KEY`
- `ADMIN_PASSWORD`
- `ADMIN_TOKEN_SECRET`

### Deploy على Render (مهم)

التطبيق يتصل بـ `https://linkup-pzxf.onrender.com`. **يجب نشر أحدث نسخة من السيرفر** وإلا ستستمر أخطاء `users_id_fkey` / 23503.

1. ادفع التعديلات إلى Git واترك Render يعيد النشر، أو من لوحة Render: **Manual Deploy** → **Deploy latest commit**.
2. تأكد أن متغيرات البيئة على Render تحتوي: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `ADMIN_PASSWORD`, `ADMIN_TOKEN_SECRET`.
3. بعد النشر، جرّب إضافة موظف. من **Logs** في Render يجب أن ترى: `Auth user created with ID: ...` ثم `Final user ID to insert (from Auth): ...`. إذا ظهر `using random UUID` أو عدم ظهور `from Auth` فالسيرفر لا يزال قديماً.

### Flutter (Android)

- Android emulator: use `http://10.0.2.2:3000`
- Physical phone: use your PC LAN IP, e.g. `http://192.168.1.10:3000`

